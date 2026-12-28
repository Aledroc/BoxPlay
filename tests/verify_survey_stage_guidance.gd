extends Node
## Civilian paper survey: two local roles, then a single operative.
const WORLD:=preload("res://world/missions/mission_world.tscn")
func _ready()->void:_run.call_deferred()
func status_matches(w:MissionWorld,obj:MissionObjective,expected:String,description_part:String,point:Vector2)->bool:
	w._update_station_markers();w._update_minimap(1.)
	var row:Dictionary=w._hud.station_rows[obj.index]
	var target:Vector2=w._objective_map_data(obj.index,obj).pos
	var ok:bool=row.status.text.contains(expected) and w._hud.active_desc_label.text.contains(description_part) and target.distance_to(point)<.1 and absf(float(row.bar.value)-obj.progress_ratio()*100.)<=.51
	print("SURVEY_GUIDE expected=",expected," row=",row.status.text," description=",w._hud.active_desc_label.text," target=",target," wanted=",point," difference=",target.distance_to(point)," progress=",row.bar.value," ok=",ok)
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
	get_viewport().get_texture().get_image().save_png("/tmp/lotus-survey/"+filename+".png")
	p.global_position=saved
func _run()->void:
	var seed_value:=-1
	for seed in range(1,81):
		if MissionGenerator.generate_summary(seed,2).stations.any(func(st):return st.objective.mode=="clear"):seed_value=seed;break
	if seed_value<0:get_tree().quit(1);return
	var w:=WORLD.instantiate() as MissionWorld
	w.mission_seed=seed_value;w.difficulty_index=2;add_child(w)
	var begin:=Time.get_ticks_msec()
	while w.phase=="landing" and Time.get_ticks_msec()-begin<55000:await get_tree().process_frame
	w.set_process(false);w.set_physics_process(false)
	var obj:MissionObjective
	for task in w.objectives:
		if task.mode=="clear":obj=task;break
	if obj==null:get_tree().quit(1);return
	var p:=w._get_local_player();p.set_physics_process(false)
	w._hud.set_insertion_hud_alpha(1.);w._hud.command_surface.set_reveal(1.)
	p.global_position=obj.zone;w._tick_station(0.)
	var points:Array=obj.state.survey_points
	p.global_position=points[0];obj.tick(18.1)
	var gate:bool=obj.state.survey_count==0 and obj.state.survey_times[0]==0. and status_matches(w,obj,"Планшет [E]","полевой планшет",obj.zone)
	p.global_position=obj.zone
	if not w._open_field_terminal(p):get_tree().quit(1);return
	var panel:Control=w._field_terminal
	var target:Array=panel.puzzle.target
	var expected:Array=[]
	for point in points:
		var relative:Vector2=(Vector2(point)-obj.zone+Vector2.ONE*450.)/100.
		expected.append(clampi(floori(relative.x),0,8)+9*clampi(floori(relative.y),0,8))
	var actual:bool=panel.puzzle.kind=="survey_chart" and target==expected
	panel._survey_select((int(expected[0])+1)%81);panel.command("confirm")
	var wrong:bool=panel.puzzle.values[0]==-1
	panel._survey_select(int(expected[0]));panel.command("confirm")
	panel.leave_requested.emit();w._open_field_terminal(p)
	var saved:bool=panel.puzzle.values[0]==expected[0]
	if OS.get_cmdline_user_args().has("--capture"):
		for i in 5:await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("/tmp/lotus-survey/chart.png")
	var panel_fit:bool=Rect2(Vector2.ZERO,get_viewport().get_visible_rect().size).encloses(panel._panel.get_global_rect())
	var vp:=SubViewport.new();vp.disable_3d=true;vp.size=Vector2i(800,600);add_child(vp)
	var panel_script:=preload("res://ui/field_terminal_panel.gd")
	var compact:Control=panel_script.new();vp.add_child(compact)
	compact.configure_survey_chart(w.plan,obj.zone)
	compact.open_panel(panel_script.make_survey_chart(expected),0,"КАРТОТЕКА  /  ПОЛЕВОЙ ПЛАНШЕТ")
	for i in 5:await get_tree().process_frame
	var compact_fit:bool=Rect2(Vector2.ZERO,Vector2(800,600)).encloses(compact._panel.get_global_rect())
	print("SURVEY_LAYOUT full=",panel_fit," compact=",compact_fit," bounds=",compact._panel.get_global_rect())
	actual=actual and panel_fit and compact_fit
	vp.queue_free()
	var codec:=preload("res://world/missions/field_terminal_wire.gd")
	var offer:=obj.field_terminal_offer();var wire:=codec.pack_state({"fto":{obj.index:offer}})
	actual=actual and wire.has("ftc") and codec.unpack_state(wire).fto[obj.index]==offer
	# Mouse selects a real cell on the native rendered chart.
	var click:=InputEventMouseButton.new();click.button_index=MOUSE_BUTTON_LEFT;click.pressed=true
	click.position=panel._survey_chart.cell_center(int(expected[1]))
	panel._survey_chart._gui_input(click);panel.command("confirm")
	panel._survey_select(int(expected[2]));panel.command("confirm")
	var confirm_gate:bool=panel.visible and not obj.state.survey_terminal_started
	panel.command("confirm")
	obj.tick(0.)
	var a:bool=gate and actual and confirm_gate and wrong and saved and not p.input_locked and status_matches(w,obj,"0/3","в любом порядке",points[0])
	# Different local operatives independently mark two distinct positions.
	for enemy in w.enemies():enemy.queue_free()
	await get_tree().process_frame
	var peer:=w._spawn_player_for_slot(2);peer.set_physics_process(false)
	p.global_position=points[2];peer.global_position=points[0]
	obj.tick(maxf(float(obj.state.survey_durations[0]),float(obj.state.survey_durations[2]))+.1)
	var two:bool=obj.state.survey_confirmed[0] and obj.state.survey_confirmed[2] and not obj.state.survey_confirmed[1] and status_matches(w,obj,"2/3","в любом порядке",points[1])
	await capture(w,p,"remaining",points[1])
	w.players.erase(peer);peer.queue_free()
	for enemy in w.enemies():enemy.queue_free()
	await get_tree().process_frame
	p.global_position=points[1];obj.tick(float(obj.state.survey_durations[1])+.1)
	var b:bool=two and obj.state.survey_count==3 and obj.state.survey_confirmed==[true,true,true] and obj.stage==0
	p.global_position=obj.zone
	var waiting:bool=status_matches(w,obj,"Реестр [E]","согласуйте печати реестра",obj.zone)
	await capture(w,p,"registry",obj.zone)
	if not w._open_field_terminal(p):get_tree().quit(1);return
	var stamps:bool=panel.puzzle.kind=="stamps"
	if not stamps:get_tree().quit(1);return
	for v in panel.puzzle.scramble.duplicate():panel._stamp_press(int(v))
	obj.tick(.1)
	var c:bool=waiting and obj.stage==1 and obj.state.survey_terminal_verified and not obj.done and not panel.visible and not p.input_locked
	print("SURVEY_GUIDANCE_RESULT seed=",seed_value," input=",a," two_local_then_solo=",b," registry=",c)
	get_tree().quit(0 if a and b and c else 1)
