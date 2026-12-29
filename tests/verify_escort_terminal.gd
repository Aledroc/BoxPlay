extends Node
## Three targeted terminal scenarios; route physics already covered separately.
const SCENE:=preload("res://world/missions/mission_world.tscn")
func _ready()->void:_run.call_deferred()
func _run()->void:
	var seed_value:=-1
	for level in [1,5,8]:
		var found:=false
		for seed in range(1,81):
			if not MissionGenerator.generate_summary(seed,level).stations.any(func(st):return st.objective.mode=="escort"):continue
			var plan:=MissionGenerator.generate(seed,level)
			for st in plan.stations:
				if st.objective.mode!="escort":continue
				var site:Dictionary=plan.mission_sites.get(st.index,{})
				if site.is_empty():continue
				found=site.stage_points.size()==1 and site.parts.size()==2 and float(site.parts[0].width)>=225. and float(site.parts[1].width)>=147. and site.border_count==0 and site.access_path.size()>=2 and site.escort_check!=Vector2.INF
				print("ESCORT_SITE_PLAN seed=",seed," level=",level," ok=",found)
				if found and level==1:seed_value=seed
				if found:break
			if found:break
		if not found:get_tree().quit(1);return
	var world:=SCENE.instantiate() as MissionWorld
	world.mission_seed=seed_value;world.difficulty_index=1
	add_child(world)
	var deadline:=Time.get_ticks_msec()+30000
	while world.phase!="station" and Time.get_ticks_msec()<deadline:await get_tree().process_frame
	if world.phase!="station":get_tree().quit(1);return
	world.set_process(false);world.set_physics_process(false)
	var obj:MissionObjective
	for task in world.objectives:
		if task.mode=="escort":obj=task;break
	if obj==null:
		print("ESCORT_TERMINAL no objective");get_tree().quit(1);return
	var p:=world._get_local_player();p.set_physics_process(false)
	p.global_position=obj.zone;world._tick_station(0.0)
	var pos:Vector2=obj.state.escort_check_pos
	var site:Dictionary=world.plan.mission_sites.get(obj.index,{})
	var nav:RID=world.current_room.nav_region.get_navigation_map()
	var route_ok:bool=not site.is_empty() and pos==site.escort_check and obj.cargo[0].box.global_position==site.stage_points[0] and site.parts.all(func(part):return not world.is_spawn_pos_walkable(part.pos,0.))
	for point in [pos,site.stage_points[0],obj.zone]:
		var path:=NavigationServer2D.map_get_path(nav,world.landing_pos,point,true)
		route_ok=route_ok and world.is_spawn_pos_walkable(point) and path.size()>1 and Vector2(path[-1]).distance_to(point)<3.
	var waypoints:PackedVector2Array=obj.state.waypoints
	for part in site.parts:
		var footprint:=Rect2(Vector2(part.pos)-Vector2(part.foot)*.5,part.foot).grow(18.)
		for i in range(waypoints.size()-1):
			for j in maxi(1,ceili(waypoints[i].distance_to(waypoints[i+1])/12.))+1:
				var point:=waypoints[i].lerp(waypoints[i+1],float(j)/maxi(1,ceili(waypoints[i].distance_to(waypoints[i+1])/12.)))
				route_ok=route_ok and not footprint.has_point(point)
	print("ESCORT_SITE_ROUTE ok=",route_ok)
	if not route_ok:get_tree().quit(1);return
	world.station_index=obj.index;world._hud.clear_messages();world._hud.set_insertion_hud_alpha(1.);world._hud.command_surface.set_reveal(1.);world._update_hud(1.);world._update_minimap(1.)
	if OS.get_cmdline_user_args().has("--capture"):
		world.camera.zoom=Vector2(.94,.94)
		p.global_position=obj.zone+Vector2(12,50)
		world.camera.global_position=Vector2(site.compound_bounds.get_center())+Vector2(0,-25);world.camera.reset_smoothing();world.camera.force_update_scroll()
		world._markers.queue_redraw()
		for i in 12:await get_tree().process_frame
		await RenderingServer.frame_post_draw;get_viewport().get_texture().get_image().save_png("/tmp/bl-escort/capture.png")
	p.global_position=pos;obj.tick(2.0)
	var gate:bool=obj.state.escort_check_time==0.0
	var opened:=world._open_field_terminal(p)
	var panel:Control=world._field_terminal
	var actual_road:PackedVector2Array=obj.state.waypoints
	var actual:bool=panel.puzzle.kind=="escort_route_chart" and panel.puzzle.road==actual_road and panel.puzzle.target==[hash(actual_road),0,1] and actual_road[-1]==obj.state.target_pos
	panel.command("right");panel.command("confirm")
	var wrong:bool=panel.visible and panel.puzzle.values==[hash(actual_road)] and not obj.state.escort_terminal_started
	panel.command("left")
	world._close_field_terminal();world._open_field_terminal(p)
	var saved:bool=panel.puzzle.values==[hash(actual_road),0]
	panel.command("right");panel.command("confirm")
	var a:bool=gate and opened and actual and wrong and saved and not p.input_locked
	var duration:=float(obj.route[1][3])
	p.global_position=obj.cargo[0].box.global_position;obj.tick(.1)
	p.global_position=obj.dropoff;obj.tick(.1)
	for enemy in world.enemies():enemy.queue_free()
	await get_tree().process_frame
	p.global_position=pos+Vector2(120,120);obj.tick(duration+.1)
	var b:bool=obj.stage==2 and obj.state.escort_check_ready and obj.state.escort_cargo_ready and is_instance_valid(obj.state.jeep)
	# Controlled arrival fixture: no change to vehicle route/physics.
	var jeep:Node2D=obj.state.jeep
	p.global_position=jeep.global_position
	obj._begin_escort_unload()
	obj.tick(7.9)
	var premature:bool=obj.field_terminal_offer().is_empty()
	obj.tick(.2)
	var pending:bool=obj.state.unloading and obj.state.unload_progress==1.0 and not obj.done
	var offer:=obj.field_terminal_offer()
	var opened_intake:=world._open_field_terminal(p)
	var authentic:bool=offer.get("key","")=="escort_intake" and offer.target==[1] and obj.state.escort_loaded_lots==1 and panel.puzzle.kind=="escort_intake"
	panel.command("confirm")
	var wrong_count:bool=panel.visible and not obj.state.escort_terminal_received
	panel.command("right")
	world._close_field_terminal();world._open_field_terminal(p)
	var count_saved:bool=panel.puzzle.values==[1]
	panel.command("confirm")
	obj.tick(.1)
	var c:bool=premature and pending and opened_intake and authentic and wrong_count and count_saved and obj.done and obj.state.escort_terminal_received and not panel.visible and not p.input_locked
	print("ESCORT_TERMINAL open_resume=",a," automatic_paper_and_cargo=",b," arrival_fixture_unload_and_receipt=",c)
	obj.cleanup();obj=null;world.queue_free();await get_tree().process_frame
	get_tree().quit(0 if a and b and c else 1)
