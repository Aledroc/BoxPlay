extends Node
## Existing fictional archive minigame and actual mission HUD.
const SCENE:=preload("res://world/missions/mission_world.tscn")
func _ready()->void:_run.call_deferred()
func status_matches(w:MissionWorld,obj:MissionObjective,expected:String,description_part:String)->bool:
	w._update_station_markers();w._update_minimap(1.)
	var row:Dictionary=w._hud.station_rows[obj.index]
	var ok:bool=row.status.text.contains(expected) and w._hud.active_desc_label.text.contains(description_part) and absf(float(row.bar.value)-obj.progress_ratio()*100.)<=.51
	print("UPLOAD_GUIDE expected=",expected," row=",row.status.text," description=",w._hud.active_desc_label.text," progress=",row.bar.value," ok=",ok)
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
	get_viewport().get_texture().get_image().save_png("/tmp/lotus-upload/"+filename+".png")
	p.global_position=saved
func _run()->void:
	var seed_value:=-1
	for seed in [13,23,22,777,7,9,1,2,3,431]:
		if MissionGenerator.generate_summary(seed,4).stations.any(func(st):return st.objective.mode=="upload"):seed_value=seed;break
	if seed_value<0:get_tree().quit(1);return
	var w:=SCENE.instantiate() as MissionWorld
	w.mission_seed=seed_value;w.difficulty_index=4;add_child(w)
	await get_tree().process_frame;await get_tree().physics_frame;await get_tree().physics_frame
	w.set_process(false);w.set_physics_process(false);w._end_intro();w.phase="station"
	var obj:MissionObjective
	for task in w.objectives:
		if task.mode=="upload":obj=task;break
	if obj==null:get_tree().quit(1);return
	var p:=w._get_local_player();p.set_physics_process(false)
	w._hud.set_insertion_hud_alpha(1.);w._hud.command_surface.set_reveal(1.)
	p.global_position=obj.zone;w._tick_station(0.)
	var pos:Vector2=obj.state.upload_record_pos
	p.global_position=pos;obj.tick(3.)
	var entry:bool=obj.state.upload_record_time==0. and status_matches(w,obj,"Ввод [E]","груз") and w._objective_map_data(obj.index,obj).pos==pos
	p.global_position=obj.cargo[0].box.global_position;obj.tick(.1)
	var carry:bool=p.carrying_cargo and status_matches(w,obj,"Груз","Принесите груз") and w._objective_map_data(obj.index,obj).pos==obj.dropoff
	p.global_position=obj.dropoff;obj.tick(.1)
	p.global_position=pos;obj.tick(3.)
	var waiting:bool=obj.stage==1 and obj.state.upload_record_time==0. and status_matches(w,obj,"Ввод [E]","контрольная запись") and w._objective_map_data(obj.index,obj).pos==pos
	await capture(w,p,"01-input",pos)
	if not w._open_field_terminal(p):get_tree().quit(1);return
	var panel:Control=w._field_terminal
	var target:Array=panel.puzzle.target
	panel.command("confirm")
	var wrong:bool=panel.visible and not bool(panel.puzzle.solved)
	panel.cursor=0
	while int(panel.puzzle.values[0])!=int(target[0]):panel.command("up")
	panel.leave_requested.emit();w._open_field_terminal(p)
	var saved:bool=panel.puzzle.values[0]==target[0]
	for i in [1,2]:
		panel.cursor=i
		while int(panel.puzzle.values[i])!=int(target[i]):panel.command("up")
	panel.command("confirm")
	p.global_position=pos+Vector2(120,120);obj.tick(4.)
	var working:bool=obj.state.upload_record_time==4. and status_matches(w,obj,"Запись 14с","можно отойти")
	var a:bool=entry and carry and waiting and wrong and saved and working and not p.input_locked
	await capture(w,p,"02-processing",pos)
	obj.tick(14.1)
	var transfer_start:bool=obj.stage==2 and obj.state.upload_record_ready and obj.state.upload_cargo_ready
	for enemy in w.enemies():enemy.queue_free()
	await get_tree().process_frame
	p.global_position=obj.zone+Vector2(200,200);obj.tick(1.)
	var paused:bool=is_zero_approx(float(obj.state.progress)) and status_matches(w,obj,"Пауза","вернитесь")
	p.global_position=obj.zone;obj.tick(2.)
	var progress:float=obj.state.progress
	var resumed:bool=progress>0. and status_matches(w,obj,"3/3","оставайтесь")
	p.global_position=obj.zone+Vector2(200,200);obj.tick(4.)
	var b:bool=transfer_start and paused and resumed and is_equal_approx(float(obj.state.progress),progress)
	p.global_position=obj.zone
	for i in 3:
		obj.tick(12.);obj.tick(1.3)
	var pending:bool=obj.state.packets==3 and not obj.done and status_matches(w,obj,"Печати [E]","контрольные печати") and w._objective_map_data(obj.index,obj).pos==obj.zone
	await capture(w,p,"03-stamps",obj.zone)
	if not w._open_field_terminal(p):get_tree().quit(1);return
	var timing:bool=panel.puzzle.kind=="timing"
	panel.command("left");panel.command("confirm")
	var rejected:bool=panel.puzzle.values[0]==-1
	for i in panel.puzzle.target.size():
		while panel._timing_position>.001:panel.command("left")
		for n in int(panel.puzzle.target[i]+1)*4:panel.command("right")
		panel.command("confirm")
	obj.tick(.1)
	var c:bool=pending and timing and rejected and obj.done and not panel.visible and not p.input_locked
	print("UPLOAD_GUIDANCE_RESULT seed=",seed_value," input_processing=",a," real_pause=",b," final_stamp=",c)
	get_tree().quit(0 if a and b and c else 1)
