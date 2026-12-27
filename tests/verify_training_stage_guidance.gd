extends Node
## Three scenarios on actual generated fictional training panels.
const SCENE:=preload("res://world/missions/mission_world.tscn")
func _ready()->void:_run.call_deferred()
func status_matches(w:MissionWorld,obj:MissionObjective,expected:String,description_part:String,point:Vector2)->bool:
	w._update_station_markers();w._update_minimap(1.)
	var row:Dictionary=w._hud.station_rows[obj.index]
	var target:Vector2=w._objective_map_data(obj.index,obj).pos
	var ok:bool=row.status.text.contains(expected) and w._hud.active_desc_label.text.contains(description_part) and target.distance_to(point)<.1 and absf(float(row.bar.value)-obj.progress_ratio()*100.)<=.51
	print("TRAINING_GUIDE expected=",expected," row=",row.status.text," description=",w._hud.active_desc_label.text," target=",target," wanted=",point," difference=",target.distance_to(point)," progress=",row.bar.value," ok=",ok)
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
	get_viewport().get_texture().get_image().save_png("/tmp/lotus-training/"+filename+".png")
	p.global_position=saved
func _run()->void:
	var seed_value:=-1
	for seed in range(1,81):
		if MissionGenerator.generate_summary(seed,2).stations.any(func(st):return st.objective.mode=="defuse"):seed_value=seed;break
	if seed_value<0:get_tree().quit(1);return
	var world:=SCENE.instantiate() as MissionWorld
	world.mission_seed=seed_value;world.difficulty_index=2
	add_child(world);await get_tree().process_frame;await get_tree().process_frame
	world.set_process(false);world.set_physics_process(false);world._end_intro();world.phase="station"
	var obj:MissionObjective
	for task in world.objectives:
		if task.mode=="defuse":obj=task;break
	if obj==null:
		print("TERMINAL no training mission");get_tree().quit(1);return
	var p:=world._get_local_player();p.set_physics_process(false)
	world._hud.set_insertion_hud_alpha(1.);world._hud.command_surface.set_reveal(1.)
	p.global_position=obj.zone;world._tick_station(0.0)
	var pickup:Vector2=obj.cargo[0].box.global_position
	var pickup_hint:=status_matches(world,obj,"Карточка · забрать","Подберите",pickup)
	p.global_position=pickup;obj.tick(.1)
	var carry_hint:=p.carrying_cargo and status_matches(world,obj,"Карточка · нести","Принесите",obj.dropoff)
	p.global_position=obj.dropoff;obj.tick(.1)
	var board_position:Vector2=obj.state.training_terminal_pos
	var first_hint:=status_matches(world,obj,"Панель [E]","учебный терминал",board_position)
	p.global_position=board_position+Vector2(120,120)
	var remote_blocked:=not world._open_field_terminal(p)
	p.global_position=board_position
	var opened:=world._open_field_terminal(p)
	var panel:Control=world._field_terminal
	var a:=pickup_hint and carry_hint and first_hint and remote_blocked and opened and p.input_locked and panel.visible and not bool(obj.state.training_terminal_running)
	# A wrong choice cannot progress; correct first symbol persists on exit.
	var target:Array=panel.puzzle.target
	panel.cursor=(int(target[0])+1)%4;panel.command("confirm")
	var wrong:bool=panel.puzzle.values==[-1,-1,-1]
	panel.cursor=int(target[0]);panel.command("confirm")
	world._close_field_terminal()
	var exit_ok:bool=not p.input_locked and not panel.visible and panel.puzzle.values[0]==target[0]
	world._open_field_terminal(p)
	var b:bool=wrong and exit_ok and panel.puzzle.values[0]==target[0]
	for i in [1,2]:panel.cursor=int(target[i]);panel.command("confirm")
	var solved_first:=not panel.visible and not p.input_locked and bool(obj.state.training_terminal_running)
	p.global_position=board_position+Vector2(120,120);obj.tick(7.0)
	var working:bool=obj.stage==1 and obj.state.training_step==1
	var first_processing:=status_matches(world,obj,"Обработка 11с","можно отойти",board_position)
	b=b and solved_first and working and first_processing
	obj.tick(11.1)
	var second:bool=obj.stage==2 and not obj.state.training_terminal_running
	var second_pos:Vector2=obj.state.training_terminal_pos
	var second_hint:=status_matches(world,obj,"Панель [E]","учебный терминал",second_pos)
	p.global_position=second_pos
	await capture(world,p,"training_panel",second_pos)
	if not world._open_field_terminal(p):get_tree().quit(1);return
	var rotating:bool=panel.puzzle.kind=="rotate"
	for i in 3:
		panel.cursor=i
		while int(panel.puzzle.values[i])!=int(panel.puzzle.target[i]):panel.command("up")
	panel.command("confirm")
	p.global_position+=Vector2(120,120);obj.tick(4.)
	var second_processing:=status_matches(world,obj,"Обработка 14с","можно отойти",second_pos)
	obj.tick(14.1)
	var c:bool=second_hint and second_processing and second and rotating and obj.stage==3 and not obj.done and not panel.visible and not p.input_locked
	print("TRAINING_GUIDANCE_RESULT seed=",seed_value," open=",a," wrong_exit_resume=",b," both_panels_process=",c)
	obj.cleanup();obj=null;world.queue_free();await get_tree().process_frame
	get_tree().quit(0 if a and b and c else 1)
