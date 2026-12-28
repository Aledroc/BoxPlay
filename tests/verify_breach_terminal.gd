extends Node
## Three fictional waybill and paper delivery checks; do not enter final combat.
const SCENE:=preload("res://world/missions/mission_world.tscn")
func _ready()->void:_run.call_deferred()
func _run()->void:
	var seed_value:=-1
	for level in [2,5,8]:
		var found:=false
		for seed in range(1,81):
			if not MissionGenerator.generate_summary(seed,level).stations.any(func(st):return st.objective.mode=="breach"):continue
			var plan:=MissionGenerator.generate(seed,level)
			for st in plan.stations:
				if st.objective.mode!="breach":continue
				var site:Dictionary=plan.mission_sites.get(st.index,{})
				if site.is_empty():continue
				found=site.stage_points.size()==3 and site.parts.size()==3 and float(site.parts[2].width)>=198. and site.border_count==0 and site.access_path.size()>=2
				print("ROUTE_SITE_PLAN seed=",seed," level=",level," ok=",found)
				if found and level==2:seed_value=seed
				if found:break
			if found:break
		if not found:get_tree().quit(1);return
	if seed_value<0:get_tree().quit(1);return
	var world:=SCENE.instantiate() as MissionWorld
	world.mission_seed=seed_value;world.difficulty_index=2
	add_child(world)
	var deadline:=Time.get_ticks_msec()+30000
	while world.phase!="station" and Time.get_ticks_msec()<deadline:await get_tree().process_frame
	if world.phase!="station":get_tree().quit(1);return
	world.set_process(false);world.set_physics_process(false)
	var obj:MissionObjective
	for task in world.objectives:
		if task.mode=="breach":obj=task;break
	if obj==null:get_tree().quit(1);return
	var p:=world._get_local_player();p.set_physics_process(false)
	p.global_position=obj.zone;world._tick_station(0.0)
	var points:Array=obj.state.route_points
	var site:Dictionary=world.plan.mission_sites.get(obj.index,{})
	var nav:RID=world.current_room.nav_region.get_navigation_map()
	var route_ok:bool=not site.is_empty() and obj._stage_points==site.stage_points and points==site.stage_points.slice(0,2) and site.parts.all(func(part):return not world.is_spawn_pos_walkable(part.pos,0.))
	for point in site.get("stage_points",[]):
		var path:=NavigationServer2D.map_get_path(nav,world.landing_pos,point,true)
		route_ok=route_ok and world.is_spawn_pos_walkable(point) and path.size()>1 and Vector2(path[-1]).distance_to(point)<3.
	print("ROUTE_SITE_ROUTE ok=",route_ok)
	if not route_ok:get_tree().quit(1);return
	world.station_index=obj.index;world._hud.clear_messages();world._hud.set_insertion_hud_alpha(1.);world._hud.command_surface.set_reveal(1.);world._update_hud(1.);world._update_minimap(1.)
	if OS.get_cmdline_user_args().has("--capture"):
		world.camera.zoom=Vector2(.94,.94)
		p.global_position=points[0]+Vector2(12,30)
		world.camera.global_position=Vector2(site.compound_bounds.get_center())+Vector2(0,-25);world.camera.reset_smoothing();world.camera.force_update_scroll()
		world._markers.queue_redraw()
		for i in 12:await get_tree().process_frame
		await RenderingServer.frame_post_draw;get_viewport().get_texture().get_image().save_png("/tmp/bl-route/capture.png")
	p.global_position=points[0];obj.tick(18.1)
	var gate:bool=obj.state.route_times[0]==0.0
	var opened:=world._open_field_terminal(p)
	if not opened:get_tree().quit(1);return
	var panel:Control=world._field_terminal
	var start:int=panel.puzzle.values[0]
	var end:int=panel.puzzle.target[0]
	panel.command("confirm")
	var wrong:bool=panel.visible and not bool(panel.puzzle.solved)
	# Solve the abstract maze through its normal input callbacks.
	var frontier:Array[int]=[start]
	var previous:Dictionary={start:-1}
	while not frontier.is_empty() and not previous.has(end):
		var at:int=frontier.pop_front()
		for n in [at-1,at+1,at-5,at+5]:
			if n<0 or n>=25 or absi(n%5-at%5)+absi(floori(n/5.0)-floori(at/5.0))!=1 or n in panel.puzzle.blocked or previous.has(n):continue
			previous[n]=at;frontier.append(n)
	if not previous.has(end):get_tree().quit(1);return
	var steps:Array[int]=[]
	var back:=end
	while back!=start:
		steps.push_front(back);back=previous[back]
	panel._path_step(steps[0])
	world._close_field_terminal();world._open_field_terminal(p)
	var saved:bool=panel.puzzle.values==[start,steps[0]]
	for i in range(1,steps.size()):panel._path_step(steps[i])
	panel.command("confirm")
	var a:bool=gate and wrong and saved and obj.state.route_terminal_started and not p.input_locked
	for i in [1,0]:
		for enemy in world.enemies():enemy.queue_free()
		await get_tree().process_frame
		p.global_position=points[i];obj.tick(18.1)
		for enemy in world.enemies():enemy.queue_free()
		await get_tree().process_frame
		obj.tick(.1)
	var b:bool=obj.stage==2 and obj.state.route_checked==[true,true] and obj.cargo.size()==1 and obj.cargo[0].box.visible
	if not b:print("BREACH_TERMINAL failed markers ",obj.stage);get_tree().quit(1);return
	p.global_position=obj.cargo[0].box.global_position;obj.tick(.1)
	var carried:=p.carrying_cargo
	p.global_position=obj.dropoff;obj.tick(.1)
	var pending:bool=obj.stage==2 and obj.state.route_sheet_delivered and not p.carrying_cargo
	var final_open:=world._open_field_terminal(p)
	if not final_open:get_tree().quit(1);return
	var stamps:bool=panel.puzzle.kind=="stamps"
	if not stamps:get_tree().quit(1);return
	for v in panel.puzzle.scramble.duplicate():panel._stamp_press(int(v))
	obj.tick(.1)
	var c:bool=carried and pending and obj.stage==3 and obj.state.route_terminal_received and not obj.done and not panel.visible and not p.input_locked
	print("BREACH_TERMINAL entry_resume=",a," independent_markers=",b," paper_receipt=",c)
	obj.cleanup();obj=null;world.queue_free();await get_tree().process_frame
	get_tree().quit(0 if a and b and c else 1)
