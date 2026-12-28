extends Node
const RESTORE:=preload("res://tests/restore_puzzle_driver.gd")
## Three targeted scenarios on the actual fictional archive mission.
const SCENE:=preload("res://world/missions/mission_world.tscn")
func _ready()->void:_run.call_deferred()
func status_matches(world:MissionWorld,obj:MissionObjective,expected:String,description_part:String)->bool:
	world._update_station_markers()
	var hud:=world._hud
	var row:Dictionary=hud.station_rows[obj.index]
	var ok:bool=row.status.text.contains(expected) and hud.active_desc_label.text.contains(description_part) and absf(float(row.bar.value)-obj.progress_ratio()*100.)<=.51
	print("PLANE_HUD expected=",expected," row=",row.status.text," description=",hud.active_desc_label.text," progress=",row.bar.value," authoritative=",obj.progress_ratio()*100.," ok=",ok)
	return ok
func capture(world:MissionWorld,filename:String,point:Vector2)->void:
	if not OS.get_cmdline_user_args().has("--capture"):return
	var player:=world._get_local_player()
	var saved:=player.global_position
	player.global_position=point+Vector2(12.,20.)
	world._update_dispatch_prompt(player)
	world.camera.global_position=point;world.camera.reset_smoothing();world.camera.force_update_scroll()
	for i in 3:await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("/tmp/lotus-plane/"+filename+".png")
	player.global_position=saved
func _run()->void:
	var seed_value:=-1
	for seed in range(1,100):
		var summary:=MissionGenerator.generate_summary(seed,4)
		if summary.stations.any(func(st):return st.objective.mode=="blackbox_hack"):
			seed_value=seed;break
	if seed_value<0:
		print("PLANE_TERMINAL no fixture");get_tree().quit(1);return
	var world:=SCENE.instantiate() as MissionWorld
	world.mission_seed=seed_value;world.difficulty_index=4
	add_child(world);await get_tree().process_frame;await get_tree().process_frame
	world.set_process(false);world.set_physics_process(false);world._end_intro();world.phase="station"
	world._hud.set_insertion_hud_alpha(1.)
	world._hud.command_surface.set_reveal(1.)
	var obj:MissionObjective
	for task in world.objectives:
		if task.mode=="blackbox_hack":obj=task;break
	if obj==null:
		print("PLANE_TERMINAL no mission");get_tree().quit(1);return
	var p:=world._get_local_player()
	p.set_physics_process(false)
	p.global_position=obj.zone;world._tick_station(0.0)
	var early:=not world._open_field_terminal(p)
	for point in obj.state.plane_record_points:
		p.global_position=point;obj.tick(float(obj.route[1][3])/2.0+.1)
	p.global_position=obj.cargo[0].box.global_position;obj.tick(.1)
	p.global_position=obj.dropoff;obj.tick(.1)
	p.global_position=obj.zone
	obj.tick(2.0)
	var idle:bool=obj.state.progress==0.0 and not obj.state.reading and status_matches(world,obj,"Ввод [E]","очистите бортовой журнал") and world._objective_map_data(obj.index,obj).pos==obj.zone
	await capture(world,"01-enter",obj.zone)
	var opened:=RESTORE.open_e(world)
	var panel:Control=world._field_terminal
	var a:bool=early and idle and opened and panel.puzzle.kind=="restore" and p.input_locked
	print("PLANE_PREP early=",early," idle=",idle," opened=",opened," kind=",panel.puzzle.kind," locked=",p.input_locked)
	# A held mouse stroke actually removes parts of the dirty page.
	await capture(world,"00-dirty-journal",obj.zone)
	panel.command("confirm")
	var wrong:bool=panel.visible and not obj.state.plane_terminal_started
	var partial:bool=RESTORE.partial(panel,true)
	var retained:Array=panel.puzzle.values.duplicate()
	world._close_field_terminal();RESTORE.open_e(world)
	var resumed:bool=panel.puzzle.values==retained
	await capture(world,"00-restoring-journal",obj.zone)
	var restore_done:bool=RESTORE.solve(panel,true)
	var b:bool=wrong and partial and resumed and restore_done and not panel.visible and not p.input_locked and obj.state.plane_terminal_started
	# The original processing time advances away from the screen, but the
	# document isn't obtainable until the separate fictional verification.
	p.global_position=obj.zone+Vector2(120,120)
	obj.tick(20.0)
	var working:bool=obj.state.progress>0.0 and obj.state.progress<1.0 and obj.state.reading and status_matches(world,obj,"Чтение %dс"%obj._plane_read_seconds(),"можно отойти")
	await capture(world,"02-read",obj.zone)
	obj.tick(45.1)
	var waiting:bool=obj.state.plane_terminal_read_complete and not obj.state.data_retrieved and obj.cargo.is_empty() and not obj.state.fog_active and status_matches(world,obj,"Лента [E]","Чтение окончено") and world._objective_map_data(obj.index,obj).pos==obj.zone
	await capture(world,"03-verify",obj.zone)
	p.global_position=obj.zone
	world._open_field_terminal(p)
	var strip:bool=panel.puzzle.kind=="arcade"
	if not strip:get_tree().quit(1);return
	var first:int=panel.puzzle.target[0]
	panel.puzzle.lane=(first+1)%3;panel._process(2.6)
	var rejected:bool=panel.puzzle.values[0]==-1
	while int(panel.puzzle.lane)<first:panel.command("down")
	while int(panel.puzzle.lane)>first:panel.command("up")
	await capture(world,"04-archive-strip",obj.zone)
	panel._process(2.6)
	var automatic:bool=panel.puzzle.values[0]==first
	panel.command("left")
	for v in panel.puzzle.target.slice(1):
		while int(panel.puzzle.lane)<int(v):panel.command("down")
		while int(panel.puzzle.lane)>int(v):panel.command("up")
		panel.command("confirm")
	obj.tick(.1)
	var ready:bool=obj.state.data_retrieved and obj.cargo.size()==1 and status_matches(world,obj,"Забрать","Подберите архив")
	if ready:
		p.global_position=obj.cargo[0].box.global_position;obj.tick(.1)
		ready=ready and status_matches(world,obj,"К маяку","Отнесите архив") and world._objective_map_data(obj.index,obj).pos==obj.dropoff
		p.global_position=obj.dropoff;obj.tick(.1)
	var c:bool=strip and rejected and automatic and working and waiting and ready and obj.done and not panel.visible and not p.input_locked
	print("PLANE_FINAL working=",working," waiting=",waiting," ready=",ready," done=",obj.done," panel=",panel.visible," locked=",p.input_locked)
	print("PLANE_TERMINAL opens_after_preparation=",a," wrong_exit_resume=",b," process_verify_deliver=",c)
	obj.cleanup();obj=null;world.queue_free();await get_tree().process_frame
	get_tree().quit(0 if a and b and c else 1)
