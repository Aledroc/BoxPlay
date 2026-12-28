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
			check(art_count==5 and solid_count==4 and col_count==4 and site.parts.size()==4,"all authored parts and real collision records")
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
	var nav:RID=w.current_room.nav_region.get_navigation_map()
	var all_walkable:=true
	for point in [base]+task.state.dispatch_points:
		var path:=NavigationServer2D.map_get_path(nav,w.landing_pos,point,true)
		all_walkable=all_walkable and w.is_spawn_pos_walkable(point) and path.size()>1 and Vector2(path[-1]).distance_to(point)<3.
	check(all_walkable,"real connected desk and three actual receipts")
	check(task.state.dispatch_points==placement.receipt_points,"receipts physically match shelter, water and ration crates")
	var art_roles:Array=[]
	for node in w.current_room._props_root.get_children():
		if not node is Sprite2D or int(node.get_meta("mission_site_index",-1))!=task.index:continue
		art_roles.append(str(node.get_meta("mission_site_role","")))
		if node.get_meta("mission_site_role")=="ground":check(node.z_index==-6 and node.texture!=null,"ground decal below interactive sprites")
		else:check(node.z_index==0 and node.texture!=null and node.texture.resource_path.ends_with(".svg"),"native prop and y sort "+str(node.get_meta("mission_site_role")))
	check(art_roles.size()==5,"actual five distinct native sprites")
	for part in placement.parts:
		check(not w.is_spawn_pos_walkable(part.pos,0.),"physical obstruction "+str(part.role))
	var p:=w._get_local_player();p.set_physics_process(false)
	p.global_position=base+Vector2(0,34)
	w._tick_station(0.);w._hud.set_insertion_hud_alpha(1.);w._hud.command_surface.set_reveal(1.)
	w._update_minimap(1.);w._update_dispatch_prompt(p)
	check(w._dispatch_prompt.visible and w._dispatch_prompt.text.begins_with("[E]"),"actual journal reachable and readable")
	if "--capture" in OS.get_cmdline_user_args():
		w.camera.global_position=base+Vector2(0,-35);w.camera.zoom=Vector2(1.0,1.0);w.camera.reset_smoothing();w.camera.force_update_scroll()
		w._markers.queue_redraw()
		for i in 12:await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("/tmp/bl-sites/capture.png")
	check(w._perform_dispatch_action(p,task.index*4),"real original journal interaction")
	for i in 3:
		p.global_position=task.state.dispatch_points[i]
		check(w._perform_dispatch_action(p,task.index*4+i+1),"real receipt %d"%i)
	check(task.state.dispatch_count==3 and task.field_terminal_offer().get("key","")=="dispatch_registry","same original final receipt")
	print("MISSION_SITE_RESULT seed=",actual_seed," level=",actual_level," failures=",failures)
	w.queue_free();await get_tree().process_frame
	get_tree().quit(0 if failures==0 else 1)
