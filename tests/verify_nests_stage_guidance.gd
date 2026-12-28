extends Node
## Three purely fictional sample registration scenarios.
const SCENE:=preload("res://world/missions/mission_world.tscn")
func _ready()->void:_run.call_deferred()
func status_matches(w:MissionWorld,obj:MissionObjective,expected:String,description_part:String,point:Vector2)->bool:
	w._update_station_markers();w._update_minimap(1.)
	var row:Dictionary=w._hud.station_rows[obj.index]
	var target:Vector2=w._objective_map_data(obj.index,obj).pos
	var ok:bool=row.status.text.contains(expected) and w._hud.active_desc_label.text.contains(description_part) and target.distance_to(point)<.1 and absf(float(row.bar.value)-obj.progress_ratio()*100.)<=.51
	print("SAMPLE_GUIDE expected=",expected," row=",row.status.text," description=",w._hud.active_desc_label.text," target=",target," wanted=",point," difference=",target.distance_to(point)," progress=",row.bar.value," ok=",ok)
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
	get_viewport().get_texture().get_image().save_png("/tmp/lotus-sample/"+filename+".png")
	p.global_position=saved
func _run()->void:
	var seed_value:=-1
	for seed in range(1,81):
		for st in MissionGenerator.generate_summary(seed,4).get("stations",[]):
			if str(st.get("objective",{}).get("mode",""))=="nests":seed_value=seed;break
		if seed_value>=0:break
	if seed_value<0:get_tree().quit(1);return
	var world:=SCENE.instantiate() as MissionWorld
	world.mission_seed=seed_value;world.difficulty_index=4
	add_child(world);await get_tree().process_frame;await get_tree().process_frame
	world.set_process(false);world.set_physics_process(false);world._end_intro();world.phase="station"
	var obj:MissionObjective
	for task in world.objectives:
		if task.mode=="nests":obj=task;break
	if obj==null:get_tree().quit(1);return
	var p:=world._get_local_player();p.set_physics_process(false)
	world._hud.set_insertion_hud_alpha(1.);world._hud.command_surface.set_reveal(1.)
	p.global_position=obj.zone;world._tick_station(0.0)
	var points:Array=obj.state.trace_points
	p.global_position=points[0];obj.tick(.1)
	var gate:bool=obj.state.traces==0
	var first_hint:=status_matches(world,obj,"Планшет [E]","планшет условных",obj.zone)
	p.global_position=obj.zone
	if not world._open_field_terminal(p):get_tree().quit(1);return
	var panel:Control=world._field_terminal
	panel.command("confirm")
	var wrong:bool=panel.visible and not obj.state.trace_terminal_started
	panel.cursor=0;panel.command("up")
	var retained:Array=panel.puzzle.values.duplicate()
	world._close_field_terminal();world._open_field_terminal(p)
	var saved:bool=panel.puzzle.values==retained
	for i in panel.puzzle.values.size():
		panel.cursor=i
		while int(panel.puzzle.values[i])!=int(panel.puzzle.target[i]):panel.command("up")
	panel.command("confirm")
	obj.tick(0.)
	var second_hint:=status_matches(world,obj,"0/3","в любом порядке",points[0])
	var a:bool=gate and wrong and saved and obj.state.trace_terminal_started and not p.input_locked and first_hint and second_hint
	var remaining:=false
	for i in [2,0,1]:
		p.global_position=points[i];obj.tick(.1)
		if i==2:remaining=status_matches(world,obj,"1/3","в любом порядке",points[0])
	var b:bool=obj.stage==1 and obj.state.trace_confirmed==[true,true,true] and obj.cargo.size()==1
	if not b:get_tree().quit(1);return
	var pickup:Vector2=obj.cargo[0].box.global_position
	var pickup_hint:=status_matches(world,obj,"Образец · забрать","Подберите",pickup)
	p.global_position=pickup;obj.tick(.1)
	var carried:=p.carrying_cargo
	var carry_hint:=status_matches(world,obj,"Образец · нести","Отнесите",obj.dropoff)
	b=b and remaining and pickup_hint and carry_hint
	p.global_position=obj.dropoff;obj.tick(.1)
	p.global_position=obj.checkpoint
	var early:=not world._open_field_terminal(p)
	for enemy in world.enemies():enemy.queue_free()
	await get_tree().process_frame
	var before:=obj.stage_time
	p.global_position=obj.checkpoint+Vector2(200.,0.);obj.tick(2.)
	var away:=is_equal_approx(obj.stage_time,before)
	p.global_position=obj.checkpoint;obj.tick(4.)
	var time_hint:=status_matches(world,obj,"Анализ 12с","оставайтесь",obj.checkpoint)
	var elapsed:=obj.stage_time
	p.global_position=obj.checkpoint+Vector2(200.,0.);obj.tick(3.)
	var paused:=is_equal_approx(obj.stage_time,elapsed)
	p.global_position=obj.checkpoint;obj.tick(12.1)
	for enemy in world.enemies():enemy.queue_free()
	await get_tree().process_frame
	obj.tick(.1)
	var pending:bool=obj.stage==2 and obj.state.trace_analysis_ready
	var ready_hint:=status_matches(world,obj,"Печати [E]","контрольные печати",obj.checkpoint)
	await capture(world,p,"analysis_ready",obj.checkpoint)
	if not world._open_field_terminal(p):print("NESTS_TERMINAL analysis blocked");get_tree().quit(1);return
	var timing:bool=panel.puzzle.kind=="timing"
	if not timing:get_tree().quit(1);return
	panel.command("left")
	panel.command("confirm")
	var missed:bool=panel.puzzle.values[0]==-1
	await capture(world,p,"analysis-stamps",obj.checkpoint)
	for v in panel.puzzle.target:
		var center:float=(float(v)+1.)/5.
		while absf(panel._timing_position-center)>.026:
			panel.command("right" if panel._timing_position<center else "left")
		panel.command("confirm")
	obj.tick(.1)
	var c:bool=timing and missed and carried and early and pending and away and paused and time_hint and ready_hint and obj.stage==3 and obj.state.trace_terminal_verified and not obj.done and not panel.visible and not p.input_locked
	print("NESTS_GUIDANCE_RESULT seed=",seed_value," entry_resume=",a," independent_traces=",b," analysis_registry=",c)
	obj.cleanup();obj=null;world.queue_free();await get_tree().process_frame
	get_tree().quit(0 if a and b and c else 1)
