extends Node
## Civilian logistics, preparation and controlled arrival, not a route physics test.
const WORLD:=preload("res://world/missions/mission_world.tscn")
func _ready()->void:_run.call_deferred()
func status_matches(w:MissionWorld,obj:MissionObjective,expected:String,description_part:String,point:Vector2)->bool:
	w._update_station_markers();w._update_minimap(1.)
	var row:Dictionary=w._hud.station_rows[obj.index]
	var target:Vector2=w._objective_map_data(obj.index,obj).pos
	var ok:bool=row.status.text.contains(expected) and w._hud.active_desc_label.text.contains(description_part) and target.distance_to(point)<.1 and absf(float(row.bar.value)-obj.progress_ratio()*100.)<=.51
	print("ESCORT_GUIDE expected=",expected," row=",row.status.text," description=",w._hud.active_desc_label.text," target=",target," wanted=",point," difference=",target.distance_to(point)," progress=",row.bar.value," ok=",ok)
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
	get_viewport().get_texture().get_image().save_png("/tmp/lotus-escort/"+filename+".png")
	p.global_position=saved
func _run()->void:
	var seed_value:=-1
	for seed in range(1,81):
		if MissionGenerator.generate_summary(seed,1).stations.any(func(st):return st.objective.mode=="escort"):seed_value=seed;break
	if seed_value<0:get_tree().quit(1);return
	var w:=WORLD.instantiate() as MissionWorld
	w.mission_seed=seed_value;w.difficulty_index=1;add_child(w)
	await get_tree().process_frame;await get_tree().physics_frame;await get_tree().physics_frame
	w.set_process(false);w.set_physics_process(false);w._end_intro();w.phase="station"
	var obj:MissionObjective
	for task in w.objectives:
		if task.mode=="escort":obj=task;break
	if obj==null:get_tree().quit(1);return
	var p:=w._get_local_player();p.set_physics_process(false)
	w._hud.set_insertion_hud_alpha(1.);w._hud.command_surface.set_reveal(1.)
	p.global_position=w._station_entry_position(obj);w._tick_station(0.)
	var pos:Vector2=obj.state.escort_check_pos
	p.global_position=pos;obj.tick(2.)
	var gate:bool=obj.state.escort_check_time==0. and status_matches(w,obj,"Лист [E]","путевой лист",pos)
	# Cargo delivery may come first. The terminal must not bait a loaded actor.
	p.global_position=obj.cargo[0].box.global_position;obj.tick(.1)
	var carry:bool=p.carrying_cargo and status_matches(w,obj,"Груз","Донесите груз",obj.dropoff)
	obj.put_down(p)
	p.global_position=pos
	if not w._open_field_terminal(p):get_tree().quit(1);return
	var panel:Control=w._field_terminal
	var target:Array=panel.puzzle.target
	panel.cursor=(int(target[0])+1)%3;panel.command("confirm")
	var wrong:bool=panel.puzzle.values[0]==-1
	panel.cursor=int(target[0]);panel.command("confirm")
	panel.leave_requested.emit();w._open_field_terminal(p)
	var saved:bool=panel.puzzle.values[0]==target[0]
	for i in [1,2]:panel.cursor=int(target[i]);panel.command("confirm")
	p.global_position=pos+Vector2(120,120);obj.tick(4.)
	var box:Vector2=obj.cargo[0].box.global_position
	var pickup:bool=status_matches(w,obj,"Груз","можно отойти",box)
	var a:bool=gate and carry and wrong and saved and pickup and not p.input_locked
	await capture(w,p,"cargo",box)
	p.global_position=box;obj.tick(.1)
	var toward_jeep:bool=p.carrying_cargo and status_matches(w,obj,"Груз","Донесите груз",obj.dropoff)
	p.global_position=obj.dropoff;obj.tick(.1)
	p.global_position=pos+Vector2(120,120);obj.tick(2.)
	var seconds:=maxi(0,ceili(float(obj.route[1][3])-float(obj.state.escort_check_time)))
	var working:bool=obj.stage==1 and obj.state.escort_cargo_ready and status_matches(w,obj,"Ведомость %dс"%seconds,"можно отойти",pos)
	for enemy in w.enemies():enemy.queue_free()
	await get_tree().process_frame
	obj.tick(float(obj.route[1][3])+.1)
	var jeep:Node2D=obj.state.jeep
	var started:bool=obj.stage==2 and obj.state.escort_check_ready and obj.state.escort_cargo_ready and is_instance_valid(jeep) and status_matches(w,obj,"3/4","Сопровождайте джип",jeep.global_position)
	var b:bool=toward_jeep and working and started
	p.global_position=jeep.global_position
	# Existing controlled arrival; do not modify vehicle physics.
	obj._begin_escort_unload();obj.tick(8.1)
	var pending:bool=obj.state.unloading and obj.state.unload_progress==1.0 and not obj.done and status_matches(w,obj,"Приёмка [E]","приёмку груза",jeep.global_position)
	await capture(w,p,"receipt",jeep.global_position)
	if not w._open_field_terminal(p):get_tree().quit(1);return
	for v in panel.puzzle.target:panel.cursor=int(v);panel.command("confirm")
	obj.tick(.1)
	var c:bool=pending and obj.done and obj.state.escort_terminal_received and not panel.visible and not p.input_locked
	print("ESCORT_GUIDANCE_RESULT seed=",seed_value," input_and_cargo=",a," processing_and_route=",b," receipt=",c)
	get_tree().quit(0 if a and b and c else 1)
