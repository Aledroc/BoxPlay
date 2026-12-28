extends Node
## Existing fictional objective state and its authored physical environment.
const WORLD:=preload("res://world/missions/mission_world.tscn")
func _ready()->void:_run.call_deferred()
func _run()->void:
	var seed_value:=-1
	for level in [4,5,8]:
		var found:=false
		for seed in range(1,81):
			if not "side_infected_camp" in MissionGenerator.generate_summary(seed,level).side_types:continue
			var plan:=MissionGenerator.generate(seed,level)
			for entry in plan.side_objectives:
				if entry.id!="side_infected_camp":continue
				var site:Dictionary=plan.mission_side_sites.get(entry.index,{})
				if site.is_empty():continue
				found=site.parts.any(func(part):return part.role=="infected_weathered_hut" and float(part.width)>=165.) and site.parcel_points.size()==3 and site.parts.size()==3
				print("INFECTED_SITE_PLAN seed=",seed," level=",level," ok=",found)
				if found and level==4:seed_value=seed
				if found:break
			if found:break
		if not found:get_tree().quit(1);return
	var w:=WORLD.instantiate() as MissionWorld
	w.mission_seed=seed_value;w.difficulty_index=4;add_child(w)
	var deadline:=Time.get_ticks_msec()+30000
	while w.phase!="station" and Time.get_ticks_msec()<deadline:await get_tree().process_frame
	if w.phase!="station":get_tree().quit(1);return
	w.set_process(false);w.set_physics_process(false)
	var job:RefCounted
	for j in w.side_jobs:
		if j.id=="side_infected_camp":job=j;break
	if job==null:get_tree().quit(1);return
	var p:=w._get_local_player();p.set_physics_process(false)
	var entry:Dictionary={}
	for candidate in w.plan.side_objectives:
		if candidate.id=="side_infected_camp" and Vector2(candidate.pos)==job.zone:entry=candidate;break
	var site:Dictionary=w.plan.mission_side_sites.get(entry.get("index",-1),{})
	var nav:RID=w.current_room.nav_region.get_navigation_map()
	var route_ok:bool=not site.is_empty() and job.points==site.parcel_points and site.parts.all(func(part):return not w.is_spawn_pos_walkable(part.pos,0.)) and not job.rest_lamp.visible and not job.done
	for point in job.points:
		var path:=NavigationServer2D.map_get_path(nav,w.landing_pos,point,true)
		print("INFECTED_POINT ",point," walkable=",w.is_spawn_pos_walkable(point,8.)," path_size=",path.size()," endpoint=",Vector2(path[-1]).distance_to(point) if path.size()>0 else -1.)
		route_ok=route_ok and w.is_spawn_pos_walkable(point,8.) and path.size()>1 and Vector2(path[-1]).distance_to(point)<3.
	print("INFECTED_SITE_ROUTE ok=",route_ok)
	if not route_ok:get_tree().quit(1);return
	w._hud.set_insertion_hud_alpha(1.);w._hud.command_surface.set_reveal(1.)
	p.global_position=job.points[0]+Vector2(job.points[0]).direction_to(job.zone)*36.
	w._refresh_side_intel();w._update_minimap(1.)
	if "--capture" in OS.get_cmdline_user_args():
		w.camera.zoom=Vector2(1.02,1.02);w.camera.global_position=job.zone+Vector2(0,-25);w.camera.reset_smoothing();w.camera.force_update_scroll()
		w._markers.queue_redraw()
		for i in 12:await get_tree().process_frame
		await RenderingServer.frame_post_draw;get_viewport().get_texture().get_image().save_png("/tmp/bl-infected/capture.png")
	# Controlled virtual completion state, not a projectile test.
	for i in 3:
		for j in job.GAME_HITS:job.mark_growth(i)
	var ok:bool=job.done and job.rest_seconds()==35 and job.rest_lamp.visible and w._side_bonus()==job.bonus_xp and job.growths.all(func(g):return g.texture==job.HUSK)
	job.tick(35.1)
	ok=ok and not job.rest_lamp.visible and job.done and w._side_bonus()==job.bonus_xp
	print("INFECTED_SITE_REST ok=",ok)
	w.queue_free();await get_tree().process_frame
	get_tree().quit(0 if ok else 1)
