extends Node
const INSPECT:=preload("res://tests/inspect_puzzle_driver.gd")
## Three targeted fictional archive terminal scenarios, no final combat.
const SCENE:=preload("res://world/missions/mission_world.tscn")
func _ready()->void:_run.call_deferred()
func status_matches(w:MissionWorld,obj:MissionObjective,expected:String,description_part:String,point:Vector2)->bool:
	w._update_station_markers();w._update_minimap(1.)
	var row:Dictionary=w._hud.station_rows[obj.index]
	var target:Vector2=w._objective_map_data(obj.index,obj).pos
	var ok:bool=row.status.text.contains(expected) and w._hud.active_desc_label.text.contains(description_part) and target.distance_to(point)<.1 and absf(float(row.bar.value)-obj.progress_ratio()*100.)<=.51
	print("ARCHIVE_GUIDE expected=",expected," row=",row.status.text," description=",w._hud.active_desc_label.text," target=",target," wanted=",point," difference=",target.distance_to(point)," progress=",row.bar.value," ok=",ok)
	return ok
func capture(w:MissionWorld,p:PlayerEntity,filename:String,point:Vector2)->void:
	if not OS.get_cmdline_user_args().has("--capture"):return
	var saved:=p.global_position
	p.global_position=point+Vector2(12.,20.)
	w._update_dispatch_prompt(p)
	w.camera.global_position=point;w.camera.reset_smoothing();w.camera.force_update_scroll()
	w._hud.command_surface.queue_redraw()
	for i in 4:await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("/tmp/lotus-archive/"+filename+".png")
	p.global_position=saved
func _run()->void:
	var seed_value:=-1
	for seed in range(1,81):
		for st in MissionGenerator.generate_summary(seed,2).get("stations",[]):
			if str(st.get("objective",{}).get("mode",""))=="boss":seed_value=seed;break
		if seed_value>=0:break
	if seed_value<0:get_tree().quit(1);return
	var world:=SCENE.instantiate() as MissionWorld
	world.mission_seed=seed_value;world.difficulty_index=2
	add_child(world);await get_tree().process_frame;await get_tree().process_frame
	world.set_process(false);world.set_physics_process(false);world._end_intro();world.phase="station"
	var obj:MissionObjective
	for task in world.objectives:
		if task.mode=="boss":obj=task;break
	if obj==null:
		print("COMMANDER_TERMINAL no objective");get_tree().quit(1);return
	var p:=world._get_local_player();p.set_physics_process(false)
	world._hud.set_insertion_hud_alpha(1.);world._hud.command_surface.set_reveal(1.)
	p.global_position=obj.zone;world._tick_station(0.0)
	p.global_position=obj.checkpoint;obj.tick(2.0)
	var gate:=obj.stage==0 and obj.stage_time==0.0
	var first_hint:=status_matches(world,obj,"Донесение [E]","осмотрите найденные материалы",obj.checkpoint)
	var opened:=INSPECT.open_e(world)
	if not opened:get_tree().quit(1);return
	var panel:Control=world._field_terminal
	var partial:bool=INSPECT.partial(panel) and not bool(obj.state.get("commander_terminal_started",false))
	var retained:Array=panel.puzzle.values.duplicate()
	world._close_field_terminal();INSPECT.open_e(world)
	var saved:bool=panel.puzzle.values==retained
	var inspected:bool=INSPECT.solve(panel)
	var a:bool=gate and opened and partial and saved and inspected and not p.input_locked and first_hint
	p.global_position+=Vector2(120,120);obj.tick(4.)
	var processing:=status_matches(world,obj,"Обработка 14с","можно отойти",obj.checkpoint) and obj.stage_time==4.
	obj.tick(14.1)
	if obj.stage!=1 or obj.cargo.is_empty():get_tree().quit(1);return
	var pickup:Vector2=obj.cargo[0].box.global_position
	var pickup_hint:=status_matches(world,obj,"Журнал · забрать","Подберите журнал",pickup)
	p.global_position=obj.cargo[0].box.global_position;obj.tick(.1)
	var carry_hint:=p.carrying_cargo and status_matches(world,obj,"Журнал · нести","Принесите журнал",obj.dropoff)
	p.global_position=obj.dropoff;obj.tick(.1)
	var b:bool=obj.stage==2 and obj.state.archive_times==[0.0,0.0,0.0] and not p.carrying_cargo and processing and pickup_hint and carry_hint
	var points:Array=obj.state.archive_points
	var remaining:=false
	for i in [2,0,1]:
		p.global_position=points[i];obj.tick(7.1)
		if i==2:remaining=status_matches(world,obj,"1/3","в любом порядке",points[0])
	var pending:bool=obj.stage==2 and obj.state.archive_step==3
	var receipt:=status_matches(world,obj,"Хронология [E]","хронологию записей",obj.zone)
	await capture(world,p,"archive_receipt",obj.zone)
	p.global_position=obj.zone
	if not world._open_field_terminal(p):get_tree().quit(1);return
	var source:Array=panel.puzzle.source.duplicate();var target:Array=panel.puzzle.target.duplicate()
	var offer_ok:bool=panel.puzzle.kind=="chronicle" and source==obj.state.archive_record_ids and target==MissionObjective.CHRONICLE.chronological(source)
	var wrong:Array=target.duplicate();wrong.reverse()
	for id in wrong:panel._choose_chronicle(source.find(id))
	panel.command("confirm")
	var rejected:bool=panel.visible and not obj.state.commander_terminal_verified
	for id in wrong:panel._choose_chronicle(source.find(id))
	panel._choose_chronicle(source.find(target[0]))
	world._close_field_terminal();world._open_field_terminal(p)
	var retained_order:bool=panel.puzzle.values==[target[0]]
	for id in target.slice(1):panel._choose_chronicle(source.find(id))
	if OS.get_cmdline_user_args().has("--capture"):
		for i in 4:await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("/tmp/lotus-archive/chronicle.png")
	panel.command("confirm");obj.tick(.1)
	var c:bool=offer_ok and rejected and retained_order and pending and remaining and receipt and obj.stage==3 and obj.state.commander_terminal_verified and not panel.visible and not p.input_locked
	print("ARCHIVE_GUIDANCE_RESULT seed=",seed_value," entry_resume=",a," processing_and_document=",b," archive_and_registration=",c)
	obj.cleanup();obj=null;world.queue_free();await get_tree().process_frame
	get_tree().quit(0 if a and b and c else 1)
