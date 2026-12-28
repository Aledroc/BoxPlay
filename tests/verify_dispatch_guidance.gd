extends Node
## Existing fictional paper-only objective, no later device activity.
const SCENE:=preload("res://world/missions/mission_world.tscn")
func _ready()->void:_run.call_deferred()
func status_matches(w:MissionWorld,obj:MissionObjective,expected:String,description_part:String,point:Vector2)->bool:
	w._update_station_markers();w._update_minimap(1.)
	var row:Dictionary=w._hud.station_rows[obj.index]
	var target:Vector2=w._objective_map_data(obj.index,obj).pos
	var ok:bool=row.status.text.contains(expected) and w._hud.active_desc_label.text.contains(description_part) and target.distance_to(point)<.1 and absf(float(row.bar.value)-obj.progress_ratio()*100.)<=.51
	print("DISPATCH_GUIDE expected=",expected," row=",row.status.text," description=",w._hud.active_desc_label.text," target=",target," wanted=",point," progress=",row.bar.value," ok=",ok)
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
	get_viewport().get_texture().get_image().save_png("/tmp/lotus-dispatch/"+filename+".png")
	p.global_position=saved
func _run()->void:
	var picked:=-1
	for seed_value in range(1,81):
		if MissionGenerator.generate_summary(seed_value,2).stations.any(func(st):return str(st.objective.mode)=="deliver"):picked=seed_value;break
	if picked<0:get_tree().quit(1);return
	var w:=SCENE.instantiate() as MissionWorld
	w.mission_seed=picked;w.difficulty_index=2;add_child(w)
	await get_tree().process_frame;await get_tree().physics_frame;await get_tree().physics_frame
	w.set_process(false);w.set_physics_process(false);w._end_intro();w.phase="station"
	var obj:MissionObjective
	for task in w.objectives:
		if task.mode=="deliver":obj=task;break
	if obj==null:get_tree().quit(1);return
	var p:=w._get_local_player();p.set_physics_process(false)
	w._hud.set_insertion_hud_alpha(1.);w._hud.command_surface.set_reveal(1.)
	var desk:Vector2=obj.state.dispatch_base
	p.global_position=desk;w._tick_station(0.);w._update_dispatch_prompt(p)
	var start:bool=status_matches(w,obj,"Ввод [E]","сверка квитанций",desk) and w._dispatch_prompt.visible
	var points:Array=obj.state.dispatch_points
	p.global_position=points[0];obj.tick(2.)
	var gate:bool=obj.state.dispatch_count==0 and obj.stage_time==0.
	p.global_position=desk
	if not w._open_field_terminal(p):get_tree().quit(1);return
	var panel:Control=w._field_terminal
	var target:Array=panel.puzzle.target
	panel.cursor=(int(target[0])+1)%3;panel.command("confirm")
	var wrong:bool=panel.puzzle.values[0]==-1
	panel.cursor=int(target[0]);panel.command("confirm")
	panel.leave_requested.emit();w._open_field_terminal(p)
	var saved:bool=panel.puzzle.values[0]==target[0]
	for i in [1,2]:panel.cursor=int(target[i]);panel.command("confirm")
	obj.tick(.1)
	var after_entry:bool=status_matches(w,obj,"0/3","квитанциям",points[0])
	var a:bool=start and gate and wrong and saved and after_entry and not p.input_locked
	for i in [2,0]:
		p.global_position=points[i];obj.tick(.1)
	var remaining:bool=status_matches(w,obj,"2/3","квитанциям",points[1])
	p.global_position=points[1];obj.tick(.1)
	p.global_position=desk;obj.tick(2.)
	var waiting:bool=obj.stage==0 and obj.state.dispatch_count==3 and obj.state.dispatch_hold==0.0 and status_matches(w,obj,"Реестр [E]","согласуйте печати",desk)
	var b:bool=remaining and waiting
	await capture(w,p,"01-registry",desk)
	if not w._open_field_terminal(p):get_tree().quit(1);return
	var stamps:bool=panel.puzzle.kind=="stamps"
	if not stamps:get_tree().quit(1);return
	var original:Array=panel.puzzle.values.duplicate()
	var scramble:Array=panel.puzzle.scramble.duplicate()
	var mistake:=-1
	for i in 9:
		if i not in scramble:mistake=i;break
	panel._stamp_press(mistake)
	var changed:bool=panel.visible and panel.puzzle.values!=original
	var retained:Array=panel.puzzle.values.duplicate()
	w._close_field_terminal();w._open_field_terminal(p)
	var restored:bool=panel.puzzle.values==retained
	panel._stamp_press(mistake)
	var logic:bool=changed and restored and panel.puzzle.values==original
	if not logic:get_tree().quit(1);return
	await capture(w,p,"stamp-register",desk)
	for v in panel.puzzle.scramble.duplicate():panel._stamp_press(int(v))
	p.global_position=desk+Vector2(120,120);obj.tick(2.)
	var advancing:bool=is_equal_approx(float(obj.state.dispatch_hold),2.) and status_matches(w,obj,"Реестр 4с","можно отойти",desk)
	await capture(w,p,"02-processing",desk)
	obj.tick(4.1)
	var c:bool=advancing and obj.stage==1 and obj.state.dispatch_verified and not obj.done and not panel.visible and not p.input_locked
	print("DISPATCH_GUIDANCE_RESULT seed=",picked," input=",a," count_then_registry=",b," processing=",c)
	get_tree().quit(0 if a and b and c else 1)
