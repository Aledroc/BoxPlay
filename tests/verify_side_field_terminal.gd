extends Node
## Full physical diary task in actual procedural terrain, no abstract terminal.
const WORLD:=preload("res://world/missions/mission_world.tscn")
var failures:=0
func _ready()->void:_run.call_deferred()
func check(ok:bool,label:String)->void:
	print("PHYSICAL_DIARY ",label," ok=",ok)
	if not ok:failures+=1
func press_e(w:MissionWorld)->void:
	var event:=InputEventKey.new()
	event.keycode=KEY_E;event.pressed=true
	w._input(event)
func _run()->void:
	var seed_value:=-1
	for level in [2,5,8]:
		var found:=false
		for seed in range(1,81):
			if not "side_sam" in MissionGenerator.generate_summary(seed,level).side_types:continue
			var plan:=MissionGenerator.generate(seed,level)
			for entry in plan.side_objectives:
				if entry.id!="side_sam":continue
				var site:Dictionary=plan.mission_side_sites.get(entry.index,{})
				if site.is_empty():continue
				found=site.parts.any(func(part):return part.role=="field_weather_shelter" and float(part.width)>=135.) and site.parts.any(func(part):return part.role=="field_receiver_hut" and float(part.width)>=153.) and site.parcel_points.size()==2 and site.parts.size()==2
				print("FIELD_SITE_PLAN seed=",seed," level=",level," ok=",found)
				if found and level==2:seed_value=seed
				if found:break
			if found:break
		if not found:get_tree().quit(1);return
	if seed_value<0:get_tree().quit(1);return
	var w:=WORLD.instantiate() as MissionWorld
	w.mission_seed=seed_value;w.difficulty_index=2
	add_child(w)
	var limit:=Time.get_ticks_msec()+30000
	while w.phase!="station" and Time.get_ticks_msec()<limit:await get_tree().process_frame
	if w.phase!="station":get_tree().quit(1);return
	w.set_process(false);w.set_physics_process(false)
	var job:RefCounted
	var index:=-1
	for j in w.side_jobs.size():
		if w.side_jobs[j].id=="side_sam":job=w.side_jobs[j];index=j;break
	if job==null:get_tree().quit(1);return
	var p:=w._get_local_player();p.set_physics_process(false)
	job.tick(.5)
	if not job.ready:get_tree().quit(1);return
	var entry:Dictionary={}
	for candidate in w.plan.side_objectives:
		if candidate.id=="side_sam" and Vector2(candidate.pos).distance_to(job.zone)<100.:entry=candidate;break
	var site:Dictionary=w.plan.mission_side_sites.get(entry.get("index",-1),{})
	var nav:RID=w.current_room.nav_region.get_navigation_map()
	var route_ok:bool=not site.is_empty() and site.parts.all(func(part):return not w.is_spawn_pos_walkable(part.pos,0.)) and not job.book.visible
	for i in 2:
		var point:Vector2=job.book_pos if i==0 else job.receiver_pos
		var path:=NavigationServer2D.map_get_path(nav,w.landing_pos,point,true)
		route_ok=route_ok and point.distance_to(Vector2(site.parcel_points[i]))<15. and w.is_spawn_pos_walkable(point) and path.size()>1 and Vector2(path[-1]).distance_to(point)<3.
	check(route_ok,"weather notebook and receiver at authored accessible locations")
	if not route_ok:get_tree().quit(1);return
	w._hud.set_insertion_hud_alpha(1.);w._hud.command_surface.set_reveal(1.)
	p.global_position=job.zone+Vector2(190,190)
	check(not w._perform_archive_action(p,index*4) and job.field_terminal_offer().is_empty(),"distant request rejected, no generic panel")
	p.global_position=job.zone;job.tick(4.1)
	check(is_zero_approx(job.elapsed) and not job.book.visible,"walk-by does not search")
	w._update_dispatch_prompt(p)
	check(w._dispatch_prompt.visible and w._dispatch_prompt.text.contains("[E] ОСМОТРЕТЬ"),"real post readable")
	press_e(w)
	check(job.state.field_terminal_started and not p.input_locked and not w._perform_archive_action(p,index*4),"explicit search begins once")
	p.global_position=job.zone+Vector2(130,130);job.tick(4.1)
	check(job.stage==1 and job.book.visible,"search finishes while away")
	p.global_position=job.book_pos;job.tick(.1)
	check(not p.carrying_cargo and job.book.visible,"no proximity pickup")
	press_e(w)
	check(job.carrier==p and p.carrying_cargo and p.cargo_texture==job.DIARY and not job.book.visible,"actual held book")
	job.put_down(p);job.tick(.1)
	check(not p.carrying_cargo and job.book.visible,"manual drop not immediately reclaimed")
	p.global_position=job.book_pos;press_e(w)
	check(job.carrier==p and p.carrying_cargo,"explicit re-pick")
	p.global_position=job.receiver_pos+Vector2(0,34);job.tick(.1)
	check(job.stage==1 and p.carrying_cargo and not w._perform_archive_action(p,index*4+1),"arrival does not auto-hand-in")
	w._refresh_side_intel();w._update_minimap(1.);w._update_dispatch_prompt(p)
	check(w._dispatch_prompt.visible and w._dispatch_prompt.text.contains("[E] ПЕРЕДАТЬ ЖУРНАЛ"),"actual handoff prompt permits carrying")
	if "--capture" in OS.get_cmdline_user_args():
		w.camera.zoom=Vector2(1.05,1.05);w.camera.global_position=job.zone.lerp(job.receiver_pos,.4)+Vector2(0,-20);w.camera.reset_smoothing();w.camera.force_update_scroll()
		w._markers.queue_redraw()
		for i in 6:await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("/tmp/bl-field-site/capture.png")
	press_e(w)
	check(job.stage==2 and not p.carrying_cargo and job.book.visible and job.background_processing() and not job.done and not w._perform_archive_action(p,index*4+2),"explicit single handoff and autonomous receipt")
	p.global_position+=Vector2(150,150);job.tick(2.1);w._apply_side_rows()
	check(job.done and job.desk.texture==job.RECEIVED and w._side_bonus()==job.bonus_xp and not w._finished,"archive accepted exactly once and retains book")
	var record:PackedByteArray=job.pack();job.unpack(record)
	check(job.done and job.book.visible and job.desk.texture==job.RECEIVED and job.rings().is_empty(),"compact art restore")
	print("PHYSICAL_DIARY_RESULT seed=",seed_value," failures=",failures)
	w.queue_free();await get_tree().process_frame
	get_tree().quit(0 if failures==0 else 1)
