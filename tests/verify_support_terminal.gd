extends Node
## Three fictional camp paper and lantern checks only.
const SCENE:=preload("res://world/missions/mission_world.tscn")
func _ready()->void:_run.call_deferred()
func _run()->void:
	var seed_value:=-1
	for level in [4,5,8]:
		var found:=false
		for seed in range(1,81):
			if not MissionGenerator.generate_summary(seed,level).stations.any(func(st):return st.objective.mode=="artillery_battery"):continue
			var plan:=MissionGenerator.generate(seed,level)
			for st in plan.stations:
				if st.objective.mode!="artillery_battery":continue
				var site:Dictionary=plan.mission_sites.get(st.index,{})
				if site.is_empty():continue
				found=site.parts.any(func(part):return part.role=="support_journal_hall" and float(part.width)>=189.) and site.parts.any(func(part):return part.role=="support_lantern_shelter" and float(part.width)>=149.) and site.stage_points.size()==1 and site.support_points.size()==2 and site.parts.size()>=3 and site.border_count>=2 and site.access_path.size()>=2
				print("SUPPORT_SITE_PLAN seed=",seed," level=",level," ok=",found)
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
		if task.mode=="artillery_battery":obj=task;break
	if obj==null:get_tree().quit(1);return
	var p:=world._get_local_player();p.set_physics_process(false)
	p.global_position=obj.zone;world._tick_station(0.0)
	var points:Array=obj.state.support_points
	var site:Dictionary=world.plan.mission_sites.get(obj.index,{})
	var nav:RID=world.current_room.nav_region.get_navigation_map()
	var route_ok:bool=not site.is_empty() and points==site.support_points and obj.state.support_base==site.stage_points[0] and site.parts.all(func(part):return not world.is_spawn_pos_walkable(part.pos,0.))
	for point in site.stage_points+points:
		var path:=NavigationServer2D.map_get_path(nav,world.landing_pos,point,true)
		route_ok=route_ok and world.is_spawn_pos_walkable(point) and path.size()>1 and Vector2(path[-1]).distance_to(point)<3.
	print("SUPPORT_SITE_ROUTE ok=",route_ok)
	if not route_ok:get_tree().quit(1);return
	world.station_index=obj.index;world._hud.clear_messages();world._hud.set_insertion_hud_alpha(1.);world._hud.command_surface.set_reveal(1.);world._update_hud(1.);world._update_minimap(1.)
	if OS.get_cmdline_user_args().has("--capture"):
		world.camera.zoom=Vector2(.86,.86)
		p.global_position=obj.state.support_base+Vector2(12,30)
		world.camera.global_position=Vector2(site.compound_bounds.get_center())+Vector2(0,-25);world.camera.reset_smoothing();world.camera.force_update_scroll()
		world._markers.queue_redraw()
		for i in 12:await get_tree().process_frame
		await RenderingServer.frame_post_draw;get_viewport().get_texture().get_image().save_png("/tmp/bl-support/capture.png")
	p.global_position=points[0];obj.tick(8.1)
	var gate:bool=obj.state.support_times[0]==0.0
	p.global_position=obj.state.support_base
	if not world._open_field_terminal(p):get_tree().quit(1);return
	var panel:Control=world._field_terminal
	var target:Array=panel.puzzle.target
	panel.cursor=(int(target[0])+1)%4;panel.command("confirm")
	var wrong:bool=panel.puzzle.values[0]==-1
	panel.cursor=int(target[0]);panel.command("confirm")
	world._close_field_terminal();world._open_field_terminal(p)
	var saved:bool=panel.puzzle.values[0]==target[0]
	for i in [1,2]:panel.cursor=int(target[i]);panel.command("confirm")
	var a:bool=gate and wrong and saved and obj.state.support_terminal_started and not p.input_locked
	for i in [1,0]:
		p.global_position=points[i];obj.tick(8.1)
	var b:bool=obj.stage==0 and obj.state.support_acked==[true,true] and obj.state.support_count==2
	if not b:get_tree().quit(1);return
	p.global_position=obj.state.support_base;obj.tick(9.0)
	var pending:bool=obj.stage==0 and obj.state.support_hold==0.0
	if not world._open_field_terminal(p):get_tree().quit(1);return
	for v in panel.puzzle.target:
		panel.cursor=int(v);panel.command("confirm")
	p.global_position+=Vector2(120,120);obj.tick(6.1)
	var c:bool=pending and obj.stage==1 and obj.state.support_verified and not obj.done and not panel.visible and not p.input_locked
	print("SUPPORT_TERMINAL entry_resume=",a," independent_lanterns=",b," journal_process=",c)
	obj.cleanup();obj=null;world.queue_free();await get_tree().process_frame
	get_tree().quit(0 if a and b and c else 1)
