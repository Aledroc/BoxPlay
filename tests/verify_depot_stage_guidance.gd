extends Node
## Three fictional archive scenarios only, stop before the original final.
const SCENE:=preload("res://world/missions/mission_world.tscn")
func _ready()->void:_run.call_deferred()
func status_matches(w:MissionWorld,obj:MissionObjective,expected:String,description_part:String,point:Vector2)->bool:
	w._update_station_markers();w._update_minimap(1.)
	var row:Dictionary=w._hud.station_rows[obj.index]
	var target:Vector2=w._objective_map_data(obj.index,obj).pos
	var ok:bool=row.status.text.contains(expected) and w._hud.active_desc_label.text.contains(description_part) and target.distance_to(point)<.1 and absf(float(row.bar.value)-obj.progress_ratio()*100.)<=.51
	print("DEPOT_GUIDE expected=",expected," row=",row.status.text," description=",w._hud.active_desc_label.text," target=",target," wanted=",point," difference=",target.distance_to(point)," progress=",row.bar.value," ok=",ok)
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
	get_viewport().get_texture().get_image().save_png("/tmp/lotus-depot/"+filename+".png")
	p.global_position=saved
func _run()->void:
	var seed_value:=-1
	for seed in range(1,81):
		for st in MissionGenerator.generate_summary(seed,2).get("stations",[]):
			if str(st.get("objective",{}).get("mode",""))=="demolition":seed_value=seed;break
		if seed_value>=0:break
	if seed_value<0:get_tree().quit(1);return
	var world:=SCENE.instantiate() as MissionWorld
	world.mission_seed=seed_value;world.difficulty_index=2
	add_child(world);await get_tree().process_frame;await get_tree().process_frame
	world.set_process(false);world.set_physics_process(false);world._end_intro();world.phase="station"
	var obj:MissionObjective
	for task in world.objectives:
		if task.mode=="demolition":obj=task;break
	if obj==null:get_tree().quit(1);return
	var p:=world._get_local_player();p.set_physics_process(false)
	world._hud.set_insertion_hud_alpha(1.);world._hud.command_surface.set_reveal(1.)
	p.global_position=obj.zone;world._tick_station(0.0)
	p.global_position=obj.checkpoint;obj.tick(7.0)
	var gate:=is_zero_approx(obj.stage_time)
	var first_hint:=status_matches(world,obj,"Страницы [E]","порядок страниц",obj.checkpoint)
	var opened:=world._open_field_terminal(p)
	if not opened:get_tree().quit(1);return
	var panel:Control=world._field_terminal
	panel.command("confirm")
	var wrong:bool=panel.visible and not obj.state.depot_terminal_started
	var target:Array=panel.puzzle.target
	var values:Array=panel.puzzle.values
	for i in values.size():
		panel.cursor=i
		while int(values[i])!=int(target[i]):panel.command("up")
	var retained:Array=panel.puzzle.values.duplicate()
	world._close_field_terminal();world._open_field_terminal(p)
	var saved:bool=panel.puzzle.values==retained
	panel.command("confirm")
	var a:bool=gate and wrong and saved and obj.state.depot_terminal_started and not p.input_locked and first_hint
	var desk_pos:Vector2=obj.state.receipt_pos
	p.global_position=desk_pos;obj.tick(12.1)
	var auto:bool=obj.stage==0 and obj.stage_time>=12.0 and obj.state.receipt_prepared_time>=12.0
	var processing:=status_matches(world,obj,"Обработка 7с","можно отойти",obj.checkpoint)
	for enemy in world.enemies():enemy.queue_free()
	await get_tree().process_frame
	obj.tick(7.1)
	for enemy in world.enemies():enemy.queue_free()
	await get_tree().process_frame
	obj.tick(.1)
	var b:bool=auto and obj.stage==1 and obj.state.archive_secured and obj.cargo.size()==1
	if not b:print("DEPOT_TERMINAL failed archive ",obj.stage);get_tree().quit(1);return
	var pickup:Vector2=obj.cargo[0].box.global_position
	var pickup_hint:=status_matches(world,obj,"Ведомость · забрать","Заберите",pickup)
	p.global_position=pickup;obj.tick(.1)
	var carry:=p.carrying_cargo
	var carry_hint:=status_matches(world,obj,"Ведомость · нести","Отнесите ведомость",obj.dropoff)
	b=b and processing and pickup_hint and carry_hint
	p.global_position=obj.dropoff;obj.tick(.1)
	p.global_position=desk_pos;obj.tick(10.0)
	var pending:bool=obj.stage==2 and obj.state.archive_received and not obj.state.get("archive_verified",false) and is_equal_approx(obj.stage_time,12.0)
	var receipt:=status_matches(world,obj,"Приём [E]","подпишите приём",obj.checkpoint)
	await capture(world,p,"depot_receipt",obj.checkpoint)
	var final_open:=world._open_field_terminal(p)
	if not final_open:get_tree().quit(1);return
	for v in panel.puzzle.target:
		panel.cursor=int(v);panel.command("confirm")
	p.global_position=desk_pos+Vector2(120,120)
	obj.tick(2.)
	var final_processing:=status_matches(world,obj,"Приёмка 4с","можно отойти",obj.checkpoint) and is_equal_approx(obj.stage_time,14.0)
	obj.tick(4.1)
	var c:bool=carry and pending and receipt and final_processing and obj.stage==3 and obj.state.archive_verified and not obj.done and not panel.visible and not p.input_locked
	print("DEPOT_GUIDANCE_RESULT seed=",seed_value," entry_resume=",a," automatic_and_independent=",b," paper_receipt=",c)
	obj.cleanup();obj=null;world.queue_free();await get_tree().process_frame
	get_tree().quit(0 if a and b and c else 1)
