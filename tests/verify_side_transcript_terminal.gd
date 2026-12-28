extends Node
const WORLD:=preload("res://world/missions/mission_world.tscn")
func _ready()->void:_run.call_deferred()
func key(world:MissionWorld,k:int)->void:
	var e:=InputEventKey.new();e.keycode=k;e.pressed=true
	if k==KEY_E:world._input(e)
	else:world._unhandled_input(e)
func _run()->void:
	var seed_value:=-1
	for level in [2,5,8]:
		var found:=false
		for seed in range(1,81):
			if not "side_jammer" in MissionGenerator.generate_summary(seed,level).side_types:continue
			var plan:=MissionGenerator.generate(seed,level)
			for entry in plan.side_objectives:
				if entry.id!="side_jammer":continue
				var site:Dictionary=plan.mission_side_sites.get(entry.index,{})
				if site.is_empty():continue
				found=site.parts.any(func(part):return part.role=="transcript_shed" and float(part.width)>=156.) and site.parcel_points.size()==3 and site.parts.size()==3
				print("TRANSCRIPT_SITE_PLAN seed=",seed," level=",level," ok=",found)
				if found and level==2:seed_value=seed
				if found:break
			if found:break
		if not found:get_tree().quit(1);return
	if seed_value<0:get_tree().quit(1);return
	var world:=WORLD.instantiate() as MissionWorld
	world.mission_seed=seed_value;world.difficulty_index=2
	add_child(world)
	var deadline:=Time.get_ticks_msec()+30000
	while world.phase!="station" and Time.get_ticks_msec()<deadline:await get_tree().process_frame
	if world.phase!="station":get_tree().quit(1);return
	world.set_process(false);world.set_physics_process(false)
	await get_tree().create_timer(.25).timeout
	await get_tree().physics_frame;await get_tree().physics_frame
	var job:RefCounted
	for j in world.side_jobs:
		if j.id=="side_jammer":job=j;break
	if job==null:get_tree().quit(1);return
	var p:=world._get_local_player();p.set_physics_process(false)
	var attempts:=0
	while not job.ready and attempts<30:
		job.tick(.5);attempts+=1;await get_tree().physics_frame
	if not job.ready:get_tree().quit(1);return
	var entry:Dictionary={}
	for candidate in world.plan.side_objectives:
		if candidate.id=="side_jammer" and Vector2(candidate.pos).distance_to(job.zone)<100.:entry=candidate;break
	var site:Dictionary=world.plan.mission_side_sites.get(entry.get("index",-1),{})
	var nav:RID=world.current_room.nav_region.get_navigation_map()
	var route_ok:bool=not site.is_empty() and job.authored_site and site.parts.all(func(part):return not world.is_spawn_pos_walkable(part.pos,0.)) and not job.ground.visible
	for i in 3:
		var point:Vector2=job.points[i]
		var path:=NavigationServer2D.map_get_path(nav,world.landing_pos,point,true)
		route_ok=route_ok and point.distance_to(Vector2(site.parcel_points[i]))<15. and world.is_spawn_pos_walkable(point) and path.size()>1 and Vector2(path[-1]).distance_to(point)<3.
	print("TRANSCRIPT_SITE_ROUTE ok=",route_ok)
	if not route_ok:get_tree().quit(1);return
	world._hud.set_insertion_hud_alpha(1.);world._hud.command_surface.set_reveal(1.)
	p.global_position=job.zone;job.tick(3.1)
	var gate:bool=is_zero_approx(job.elapsed) and not job.markers[0].visible and job.field_terminal_offer().is_empty()
	key(world,KEY_E)
	var started:bool=bool(job.state.get("transcript_terminal_started",false)) and not p.input_locked
	p.global_position+=Vector2(120,120);job.tick(2.1)
	var a:bool=gate and started and job.stage==1 and job.note.visible and job.markers[0].visible
	if "--capture" in OS.get_cmdline_user_args():
		p.global_position=job.points[2]+Vector2(job.points[2]).direction_to(job.zone)*10.
		world._refresh_side_intel();world._update_minimap(1.);world._update_dispatch_prompt(p)
		world.camera.zoom=Vector2(1.05,1.05);world.camera.global_position=job.zone+Vector2(0,-25);world.camera.reset_smoothing();world.camera.force_update_scroll()
		world._markers.queue_redraw()
		for i in 12:await get_tree().process_frame
		await RenderingServer.frame_post_draw;get_viewport().get_texture().get_image().save_png("/tmp/bl-transcript/capture.png")
	# Take record #3 first, drop it using the actual G cargo input, then
	# retrieve it; the other two remain independently available.
	p.global_position=job.points[2];job.tick(4.)
	var passive:bool=job.ownership==[0,0,0] and not p.carrying_cargo
	key(world,KEY_E)
	var picked:bool=job.ownership[2]==p.player_index and p.carrying_cargo and p.cargo_texture==job.record_art(2) and not job.markers[2].visible and job.cursor==0
	var old_pos:Vector2=p.global_position
	key(world,KEY_G)
	var dropped:bool=job.ownership[2]==0 and not p.carrying_cargo and job.markers[2].visible and job.points[2].distance_to(old_pos)<50.
	p.global_position=job.points[2];key(world,KEY_E)
	p.global_position=job.zone;job.tick(.1)
	var delivered:bool=job.ownership[2]==job.DELIVERED and not p.carrying_cargo and job.markers[2].visible and job.cursor==1
	for i in [0,1]:
		p.global_position=job.points[i];key(world,KEY_E)
		p.global_position=job.zone;job.tick(.1)
	var b:bool=passive and picked and dropped and delivered and job.stage==2 and job.cursor==3 and world._side_bonus()==0
	if not b:print("SIDE_TRANSCRIPT physical state=",job.ownership," passive=",passive," picked=",picked," dropped=",dropped," delivered=",delivered);get_tree().quit(1);return
	p.global_position=job.zone;job.tick(3.1)
	var pending:bool=job.stage==2 and is_zero_approx(job.elapsed)
	key(world,KEY_E)
	var panel:Control=world._field_terminal
	if not is_instance_valid(panel) or not panel.visible:get_tree().quit(1);return
	var arcade:bool=panel.puzzle.kind=="arcade"
	var first:int=panel.puzzle.target[0]
	panel.puzzle.lane=(first+1)%3;panel._process(2.6)
	var rejected:bool=panel.puzzle.values[0]==-1
	while int(panel.puzzle.lane)<first:panel.command("down")
	while int(panel.puzzle.lane)>first:panel.command("up")
	panel._process(2.6)
	var automatic:bool=panel.puzzle.values[0]==first
	panel.command("left")
	for v in panel.puzzle.target.slice(1):
		while int(panel.puzzle.lane)<int(v):panel.command("down")
		while int(panel.puzzle.lane)>int(v):panel.command("up")
		panel.command("confirm")
	p.global_position+=Vector2(120,120)
	world._refresh_side_intel()
	var before_mask:=world._side_intel_mask()
	var job_index:=world.side_jobs.find(job)
	var route:=world._radio_archive_return_report(job_index)
	var revealed:int=route.index
	var route_hint:=world._radio_archive_route_hint(route.direct,route.via)
	var route_labels_ok:=world._radio_archive_route_hint(1000.,1100.)=="ПО ПУТИ К ТЕКУЩЕМУ ВЫХОДУ" and world._radio_archive_route_hint(1000.,1500.)=="УТОЧНЁН РАЙОН" and world._radio_archive_route_hint(INF,1200.)=="УТОЧНЁН РАЙОН"
	print("ARCHIVE_ROUTE direct=",route.direct," via=",route.via," hint=",route_hint," labels_ok=",route_labels_ok)
	var old_record:Dictionary={}
	world._update_minimap(1.)
	for item in world._hud.tactical_map.objective_data:
		if int(item.get("side_index",-1))==revealed:old_record=item.duplicate();break
	world._tick_side_objectives(3.1)
	world._refresh_side_intel();world._apply_side_rows();world._update_minimap(1.)
	var after_mask:=world._side_intel_mask()
	var actual_hint:bool=revealed>=0 and world._hud._messages.any(func(entry):return str(entry.node.text)=="РАДИОАРХИВ · "+route_hint+": "+str(world.side_jobs[revealed].title))
	var exact:Dictionary={}
	for item in world._hud.tactical_map.objective_data:
		if int(item.get("side_index",-1))==revealed:exact=item.duplicate();break
	world._refresh_side_intel()
	var useful:bool=actual_hint and route_labels_ok and revealed>=0 and bool(old_record.get("optional_area",false)) and after_mask==(before_mask|(1<<revealed)) and not exact.is_empty() and not exact.get("optional_area",false) and str(exact.title)==world.side_jobs[revealed].title and world._side_intel_mask()==after_mask
	print("ARCHIVE_RETURN_INTEL before=",before_mask," revealed=",revealed," after=",after_mask," ok=",useful)
	if useful and "--capture" in OS.get_cmdline_user_args():
		world._update_dispatch_prompt(p);world._hud.toggle_tactical_map()
		for i in 6:await get_tree().process_frame
		await RenderingServer.frame_post_draw;get_viewport().get_texture().get_image().save_png("/tmp/bl-transcript/return-intel.png")
	var c:bool=arcade and rejected and automatic and pending and job.done and world._side_bonus()>=job.bonus_xp and not p.input_locked and not world._finished and useful
	print("SIDE_TRANSCRIPT_TERMINAL physical_entry=",a," independent_carry_drop=",b," receipt_process=",c)
	world.queue_free();await get_tree().process_frame
	get_tree().quit(0 if a and b and c else 1)
