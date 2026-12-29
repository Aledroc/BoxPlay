extends Node
## Native terrain-integrated supply site. Three representative seeded
## operation plans, actual navigation + existing objective interaction.
const WORLD:=preload("res://world/missions/mission_world.tscn")
var failures:=0
func _ready()->void:_run.call_deferred()
func check(ok:bool,label:String)->void:
	print("MISSION_SITE ",label," ok=",ok)
	if not ok:failures+=1
func _run()->void:
	var actual_seed:=-1
	var actual_level:=2
	for level in [2,5,8]:
		var seed_value:=-1
		for seed in [4,13,22,777,7,9,1,2,3,431,14,27,19,23,29,30]:
			if MissionGenerator.generate_summary(seed,level).stations.any(func(st):return str(st.objective.mode)=="deliver"):seed_value=seed;break
		if seed_value<0:get_tree().quit(1);return
		var plan:=MissionGenerator.generate(seed_value,level)
		var count:=0
		for station in plan.stations:
			if str(station.objective.mode)!="deliver":continue
			var index:=int(station.index)
			var site:Dictionary=plan.mission_sites.get(index,{})
			check(not site.is_empty(),"seed %d level %d deliver site exists"%[seed_value,level])
			if site.is_empty():continue
			count+=1
			var art_count:=0;var solid_count:=0
			for prop in plan.props:
				if int(prop.get("site_index",-1))!=index:continue
				art_count+=1
				if prop.solid:solid_count+=1
			var col_count:int=plan.chunk_colliders.filter(func(c):return int(c.get("site_index",-1))==index).size()
			print("COMPOUND_BORDER ",site.border_count)
			check(site.parts.any(func(part):return part.role=="shelter" and float(part.width)>=200.) and site.parts.any(func(part):return part.role=="lean_to" and float(part.width)>=145.),"full-sized warehouse and receiving office")
			check(site.expanded and art_count==site.parts.size()+2 and solid_count==site.parts.size() and col_count==site.parts.size() and site.border_count>=2,"complete built courtyard and real collision records")
			check(site.access_path.size()>=2 and Vector2(site.access_path[-1]).distance_to(site.anchor)<.1,"worn approach reaches real post")
			check(site.parts.all(func(part):return Vector2(part.pos).distance_to(Vector2(site.anchor))>110.),"open inner receipt yard")
		check(count>0,"actual populated site")
		if actual_seed<0 and count>0:actual_seed=seed_value;actual_level=level
	if actual_seed<0:get_tree().quit(1);return
	var w:=WORLD.instantiate() as MissionWorld
	w.mission_seed=actual_seed;w.difficulty_index=actual_level;add_child(w)
	var deadline:=Time.get_ticks_msec()+30000
	while w.phase!="station" and Time.get_ticks_msec()<deadline:await get_tree().process_frame
	if w.phase!="station":get_tree().quit(1);return
	w.set_process(false);w.set_physics_process(false)
	var task:MissionObjective
	for obj in w.objectives:
		if obj.mode=="deliver":task=obj;break
	if task==null:get_tree().quit(1);return
	var placement:Dictionary=w.plan.mission_sites.get(task.index,{})
	if placement.is_empty():get_tree().quit(1);return
	var base:Vector2=task.state.dispatch_base
	check(base.distance_to(placement.anchor)<.1,"actual dispatch desk at authored yard")
	check(placement.expanded and w.current_room.elevation_at(base)>.75 and w.current_room.elevation_at(base+Vector2(185,0))<.75,"real continuous game elevation from yard top toward slope")
	var approach:PackedVector2Array=placement.access_path
	check(approach.size()>=2 and w.current_room._site_trails.has(approach),"actual rendered approach path")
	var nav:RID=w.current_room.nav_region.get_navigation_map()
	var all_walkable:=true
	if approach.size()>=2:
		var approach_route:=NavigationServer2D.map_get_path(nav,approach[0],base,true)
		check(approach_route.size()>1 and Vector2(approach_route[-1]).distance_to(base)<3.,"route from original track to raised yard walkable")
	for point in [base]+task.state.dispatch_points:
		var path:=NavigationServer2D.map_get_path(nav,w.landing_pos,point,true)
		all_walkable=all_walkable and w.is_spawn_pos_walkable(point) and path.size()>1 and Vector2(path[-1]).distance_to(point)<3.
	check(all_walkable,"real connected desk and three actual receipts")
	check(task.state.dispatch_points==placement.receipt_points,"receipts physically match shelter, water and ration crates")
	var art_roles:Array=[]
	for node in w.current_room._props_root.get_children():
		if not node is Sprite2D or int(node.get_meta("mission_site_index",-1))!=task.index:continue
		art_roles.append(str(node.get_meta("mission_site_role","")))
		if node.get_meta("mission_site_role") in ["ground","apron"]:check(node.z_index<=-8 and node.texture!=null,"terraced and apron ground below marks and interactive sprites")
		else:check(node.z_index==0 and node.texture!=null and node.texture.resource_path.ends_with(".svg"),"native prop and y sort "+str(node.get_meta("mission_site_role")))
	check(art_roles.size()==placement.parts.size()+2 and "sandbags_north" in art_roles and "sandbags_east" in art_roles and "lean_to" in art_roles,"all native elements and two shelters")
	for part in placement.parts:
		check(not w.is_spawn_pos_walkable(part.pos,0.),"physical obstruction "+str(part.role))
	var p:=w._get_local_player();p.set_physics_process(false)
	p.global_position=base+Vector2(0,34)
	w._tick_station(0.);w._hud.set_insertion_hud_alpha(1.);w._hud.command_surface.set_reveal(1.)
	w._update_hud(1.);w._update_minimap(1.);w._update_dispatch_prompt(p)
	check(w._dispatch_prompt.visible and w._dispatch_prompt.text.begins_with("[E]"),"actual journal reachable and readable")
	if "--capture" in OS.get_cmdline_user_args():
		w.camera.global_position=base+Vector2(20,-25);w.camera.zoom=Vector2(.86,.86);w.camera.reset_smoothing();w.camera.force_update_scroll()
		w._markers.queue_redraw()
		for i in 12:await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("/tmp/bl-compound/supply.png")
	check(w._perform_dispatch_action(p,task.index*4),"real original journal interaction")
	for i in 3:
		p.global_position=task.state.dispatch_points[i]
		check(w._perform_dispatch_action(p,task.index*4+i+1),"real receipt %d"%i)
	check(task.state.dispatch_count==3 and task.field_terminal_offer().get("key","")=="dispatch_receipts","same original final receipt")
	print("MISSION_SITE_RESULT seed=",actual_seed," level=",actual_level," failures=",failures)
	w.queue_free();await get_tree().process_frame
	get_tree().quit(0 if failures==0 else 1)
