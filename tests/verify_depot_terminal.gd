extends Node
## Three fictional archive scenarios only, stop before the original final.
const SCENE:=preload("res://world/missions/mission_world.tscn")
func _ready()->void:_run.call_deferred()
func _run()->void:
	var seed_value:=-1
	if "--compact" in OS.get_cmdline_user_args():seed_value=3
	else:
		for level in [2,5,8]:
			var found:=false
			for seed in range(1,81):
				if not MissionGenerator.generate_summary(seed,level).stations.any(func(st):return st.objective.mode=="demolition"):continue
				var plan:=MissionGenerator.generate(seed,level)
				for st in plan.stations:
					if st.objective.mode!="demolition":continue
					var site:Dictionary=plan.mission_sites.get(st.index,{})
					if site.is_empty():continue
					found=site.parts.any(func(part):return part.role=="depot_archive_annex" and float(part.width)>=180.) and site.parts.any(func(part):return part.role=="depot_receiving_booth" and float(part.width)>=146.) and site.stage_points.size()==3 and site.parts.size()>=3 and site.border_count>=2 and site.access_path.size()>=2
					print("DEPOT_SITE_PLAN seed=",seed," level=",level," ok=",found)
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
		if task.mode=="demolition":obj=task;break
	if obj==null:get_tree().quit(1);return
	var p:=world._get_local_player();p.set_physics_process(false)
	p.global_position=obj.zone;world._tick_station(0.0)
	var site:Dictionary=world.plan.mission_sites.get(obj.index,{})
	var nav:RID=world.current_room.nav_region.get_navigation_map()
	var route_ok:bool=not site.is_empty() and obj._stage_points==site.stage_points and obj.state.receipt_pos==site.stage_points[2] and site.parts.all(func(part):return not world.is_spawn_pos_walkable(part.pos,0.))
	for point in site.get("stage_points",[]):
		var path:=NavigationServer2D.map_get_path(nav,world.landing_pos,point,true)
		route_ok=route_ok and world.is_spawn_pos_walkable(point) and path.size()>1 and Vector2(path[-1]).distance_to(point)<3.
	print("DEPOT_SITE_ROUTE ok=",route_ok)
	if not route_ok:get_tree().quit(1);return
	world.station_index=obj.index;world._hud.clear_messages();world._hud.set_insertion_hud_alpha(1.);world._hud.command_surface.set_reveal(1.);world._update_hud(1.);world._update_minimap(1.)
	if OS.get_cmdline_user_args().has("--capture"):
		world.camera.zoom=Vector2(.86,.86)
		p.global_position=obj.checkpoint+Vector2(12,30)
		world.camera.global_position=Vector2(site.compound_bounds.get_center())+Vector2(0,-25);world.camera.reset_smoothing();world.camera.force_update_scroll()
		world._markers.queue_redraw()
		for i in 12:await get_tree().process_frame
		await RenderingServer.frame_post_draw;get_viewport().get_texture().get_image().save_png("/tmp/bl-depot/capture.png")
	p.global_position=obj.checkpoint;obj.tick(7.0)
	var gate:=is_zero_approx(obj.stage_time)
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
	var a:bool=gate and wrong and saved and obj.state.depot_terminal_started and not p.input_locked
	var desk_pos:Vector2=obj.state.receipt_pos
	p.global_position=desk_pos;obj.tick(12.1)
	var auto:bool=obj.stage==0 and obj.stage_time>=12.0 and obj.state.receipt_prepared_time>=12.0
	for enemy in world.enemies():enemy.queue_free()
	await get_tree().process_frame
	obj.tick(7.1)
	for enemy in world.enemies():enemy.queue_free()
	await get_tree().process_frame
	obj.tick(.1)
	var b:bool=auto and obj.stage==1 and obj.state.archive_secured and obj.cargo.size()==1
	if not b:print("DEPOT_TERMINAL failed archive ",obj.stage);get_tree().quit(1);return
	p.global_position=obj.cargo[0].box.global_position;obj.tick(.1)
	var carry:=p.carrying_cargo
	p.global_position=obj.dropoff;obj.tick(.1)
	p.global_position=desk_pos;obj.tick(10.0)
	var pending:bool=obj.stage==2 and obj.state.archive_received and not obj.state.get("archive_verified",false) and is_equal_approx(obj.stage_time,12.0)
	var final_open:=world._open_field_terminal(p)
	if not final_open:get_tree().quit(1);return
	for v in panel.puzzle.target:
		panel.cursor=int(v);panel.command("confirm")
	p.global_position=desk_pos+Vector2(120,120)
	obj.tick(6.1)
	var c:bool=carry and pending and obj.stage==3 and obj.state.archive_verified and not obj.done and not panel.visible and not p.input_locked
	print("DEPOT_TERMINAL entry_resume=",a," automatic_and_independent=",b," paper_receipt=",c)
	obj.cleanup();obj=null;world.queue_free();await get_tree().process_frame
	get_tree().quit(0 if a and b and c else 1)
