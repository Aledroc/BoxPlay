extends Node
## Three purely fictional sample registration scenarios.
const SCENE:=preload("res://world/missions/mission_world.tscn")
func _ready()->void:_run.call_deferred()
func _run()->void:
	var seed_value:=-1
	for level in [4,5,8]:
		var found:=false
		for seed in range(1,81):
			if not MissionGenerator.generate_summary(seed,level).stations.any(func(st):return st.objective.mode=="nests"):continue
			var plan:=MissionGenerator.generate(seed,level)
			for st in plan.stations:
				if st.objective.mode!="nests":continue
				var site:Dictionary=plan.mission_sites.get(st.index,{})
				if site.is_empty():continue
				found=site.trace_points.size()==3 and site.parts.size()==3 and site.border_count==0 and site.access_path.size()>=2
				print("NEST_FOREST_PLAN seed=",seed," level=",level," ok=",found)
				if found and level==4:seed_value=seed
				if found:break
			if found:break
		if not found:get_tree().quit(1);return
	if seed_value<0:get_tree().quit(1);return
	var world:=SCENE.instantiate() as MissionWorld
	world.mission_seed=seed_value;world.difficulty_index=4
	add_child(world)
	var deadline:=Time.get_ticks_msec()+30000
	while world.phase!="station" and Time.get_ticks_msec()<deadline:await get_tree().process_frame
	if world.phase!="station":get_tree().quit(1);return
	world.set_process(false);world.set_physics_process(false)
	var obj:MissionObjective
	for task in world.objectives:
		if task.mode=="nests":obj=task;break
	if obj==null:get_tree().quit(1);return
	var p:=world._get_local_player();p.set_physics_process(false)
	p.global_position=obj.zone;world._tick_station(0.0)
	var points:Array=obj.state.trace_points
	var site:Dictionary=world.plan.mission_sites.get(obj.index,{})
	var nav:RID=world.current_room.nav_region.get_navigation_map()
	var route_ok:bool=not site.is_empty() and points==site.trace_points and site.parts.all(func(part):return not world.is_spawn_pos_walkable(part.pos,0.))
	for point in points:
		var path:=NavigationServer2D.map_get_path(nav,world.landing_pos,point,true)
		route_ok=route_ok and world.is_spawn_pos_walkable(point) and path.size()>1 and Vector2(path[-1]).distance_to(point)<3.
	for nest in obj.state.nests:
		route_ok=route_ok and world.is_spawn_pos_walkable(nest.pos,0.) and points.all(func(pt):return Vector2(pt).distance_to(Vector2(nest.pos))>35.)
	print("NEST_FOREST_ROUTE ok=",route_ok)
	if not route_ok:get_tree().quit(1);return
	world.station_index=obj.index;world._hud.clear_messages();world._hud.set_insertion_hud_alpha(1.);world._hud.command_surface.set_reveal(1.);world._update_hud(1.);world._update_minimap(1.)
	if OS.get_cmdline_user_args().has("--capture"):
		world.camera.zoom=Vector2(.94,.94)
		p.global_position=points[0]+Vector2(12,30)
		world.camera.global_position=Vector2(site.compound_bounds.get_center())+Vector2(0,-25);world.camera.reset_smoothing();world.camera.force_update_scroll()
		world._markers.queue_redraw()
		for i in 12:await get_tree().process_frame
		await RenderingServer.frame_post_draw;get_viewport().get_texture().get_image().save_png("/tmp/bl-nests/capture.png")
	p.global_position=points[0];obj.tick(.1)
	var gate:bool=obj.state.traces==0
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
	var a:bool=gate and wrong and saved and obj.state.trace_terminal_started and not p.input_locked
	for i in [2,0,1]:
		p.global_position=points[i];obj.tick(.1)
	var b:bool=obj.stage==1 and obj.state.trace_confirmed==[true,true,true] and obj.cargo.size()==1
	if not b:get_tree().quit(1);return
	p.global_position=obj.cargo[0].box.global_position;obj.tick(.1)
	var carried:=p.carrying_cargo
	p.global_position=obj.dropoff;obj.tick(.1)
	p.global_position=obj.checkpoint
	var early:=not world._open_field_terminal(p)
	for enemy in world.enemies():enemy.queue_free()
	await get_tree().process_frame
	obj.tick(16.1)
	for enemy in world.enemies():enemy.queue_free()
	await get_tree().process_frame
	obj.tick(.1)
	var pending:bool=obj.stage==2 and obj.state.trace_analysis_ready
	if not world._open_field_terminal(p):print("NESTS_TERMINAL analysis blocked");get_tree().quit(1);return
	var timing:bool=panel.puzzle.kind=="timing"
	if not timing:get_tree().quit(1);return
	panel.command("left")
	panel.command("confirm")
	var missed:bool=panel.puzzle.values[0]==-1
	for v in panel.puzzle.target:
		var center:float=(float(v)+1.)/5.
		while absf(panel._timing_position-center)>.026:
			panel.command("right" if panel._timing_position<center else "left")
		panel.command("confirm")
	obj.tick(.1)
	var c:bool=timing and missed and carried and early and pending and obj.stage==3 and obj.state.trace_terminal_verified and not obj.done and not panel.visible and not p.input_locked
	print("NESTS_TERMINAL entry_resume=",a," independent_traces=",b," analysis_registry=",c)
	obj.cleanup();obj=null;world.queue_free();await get_tree().process_frame
	get_tree().quit(0 if a and b and c else 1)
