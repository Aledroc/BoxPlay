extends Node
## Real physical cache actions, independent pickups and native map guidance.
const WORLD:=preload("res://world/missions/mission_world.tscn")
var failures:=0
func _ready()->void:_run.call_deferred()
func check(ok:bool,label:String)->void:
	print("PHYSICAL_CACHE ",label," ok=",ok)
	if not ok:failures+=1
func press_e(world:MissionWorld)->void:
	var event:=InputEventKey.new()
	event.keycode=KEY_E;event.pressed=true
	world._input(event)
func fill(actor:PlayerEntity)->void:
	for item in actor.weapons+actor.operation_slots.values()+[actor.operation_grenade]:
		if is_instance_valid(item):item.refill_operation_supply()
	actor.medkits=PlayerEntity.MAX_MEDKITS
func recovered(world:MissionWorld,job:RefCounted)->Array:
	return world._field_stashes.filter(func(crate):return is_instance_valid(crate) and not crate.is_queued_for_deletion() and str(crate.get_meta("field_cache_site","")).begins_with("side_cache:%d:"%job.site_index))
func physics_frames(n:int)->void:
	for i in n:await get_tree().physics_frame
	await get_tree().process_frame
func _run()->void:
	var seed_value:=-1
	for level in [2,5,8]:
		var found:=false
		for seed in range(1,81):
			if not "side_cache" in MissionGenerator.generate_summary(seed,level).side_types:continue
			var plan:=MissionGenerator.generate(seed,level)
			for entry in plan.side_objectives:
				if entry.id!="side_cache":continue
				var site:Dictionary=plan.mission_side_sites.get(entry.index,{})
				if site.is_empty():continue
				found=site.parts.any(func(part):return part.role=="cache_lean_to" and float(part.width)>=138.) and site.parcel_points.size()==2 and site.parts.size()==2
				print("CACHE_SITE_PLAN seed=",seed," level=",level," ok=",found)
				if found and level==2:seed_value=seed
				if found:break
			if found:break
		if not found:get_tree().quit(1);return
	if seed_value<0:get_tree().quit(1);return
	var world:=WORLD.instantiate() as MissionWorld
	world.mission_seed=seed_value;world.difficulty_index=2
	add_child(world)
	var limit:=Time.get_ticks_msec()+30000
	while world.phase!="station" and Time.get_ticks_msec()<limit:await get_tree().process_frame
	if world.phase!="station":get_tree().quit(1);return
	world.set_process(false);world.set_physics_process(false)
	var job:RefCounted
	var index:=-1
	for j in world.side_jobs.size():
		if world.side_jobs[j].id=="side_cache":job=world.side_jobs[j];index=j;break
	if job==null:get_tree().quit(1);return
	var p:=world._get_local_player();p.set_physics_process(false);fill(p)
	var entry:Dictionary={}
	for candidate in world.plan.side_objectives:
		if candidate.id=="side_cache" and Vector2(candidate.pos)==job.zone:entry=candidate;break
	var site:Dictionary=world.plan.mission_side_sites.get(entry.get("index",-1),{})
	var nav:RID=world.current_room.nav_region.get_navigation_map()
	var route_ok:bool=not site.is_empty() and job.points==site.parcel_points and site.parts.all(func(part):return not world.is_spawn_pos_walkable(part.pos,0.))
	for point in [job.zone]+job.points:
		var path:=NavigationServer2D.map_get_path(nav,world.landing_pos,point,true)
		route_ok=route_ok and world.is_spawn_pos_walkable(point) and path.size()>1 and Vector2(path[-1]).distance_to(point)<3.
	check(route_ok,"shelter, crates and actual parcel positions reachable")
	if not route_ok:get_tree().quit(1);return
	world._hud.set_insertion_hud_alpha(1.);world._hud.command_surface.set_reveal(1.)
	p.global_position=job.zone+Vector2(200,190);job.tick(4.1)
	check(not world._perform_archive_action(p,index*4) and job.flags==0,"distant request rejected")
	p.global_position=job.zone;job.tick(4.1)
	check(is_zero_approx(job.elapsed) and job.field_terminal_offer().is_empty(),"walking by neither opens nor shows generic puzzle")
	world._update_dispatch_prompt(p)
	check(world._dispatch_prompt.visible and world._dispatch_prompt.text.contains("[E] ОТКРЫТЬ СХРОН"),"native readable chest action")
	press_e(world)
	check(bool(job.state.get("cache_terminal_started",false)) and not p.input_locked and not world._perform_archive_action(p,index*4),"physical E starts once")
	p.global_position=job.zone+Vector2(170,170);job.tick(2.0)
	check(job.chest.texture==job.CHEST_ART[1] and job.background_processing(),"opening half art and automatic processing while away")
	job.tick(2.1)
	check(job.flags==1 and job.parcels[0].visible and job.parcels[1].visible and not job.background_processing(),"both parcels physically revealed")
	p.global_position=job.points[1];job.tick(.1)
	check(job.count()==0 and job.map_guidance(p.global_position).pos==job.points[1],"no proximity grant, nearest remaining parcel")
	world._refresh_side_intel();world._update_minimap(1.);world._update_dispatch_prompt(p)
	check(world._dispatch_prompt.visible and world._dispatch_prompt.text.contains("[E] ЗАБРАТЬ ПАКЕТ"),"native parcel action")
	if "--capture" in OS.get_cmdline_user_args():
		world.camera.zoom=Vector2(1.08,1.08);world.camera.global_position=job.zone+Vector2(0,-25);world.camera.reset_smoothing();world.camera.force_update_scroll()
		world._markers.queue_redraw()
		for i in 6:await get_tree().process_frame
		await RenderingServer.frame_post_draw
		check(world._hud.command_surface._last_layout.has("side_brief"),"nearby side brief renders without type error")
		get_viewport().get_texture().get_image().save_png("/tmp/bl-cache-site/capture.png")
	press_e(world)
	check(job.count()==1 and not job.done and not job.parcels[1].visible and job.parcels[0].visible and not world._perform_archive_action(p,index*4+2),"right first, duplicate rejected")
	await physics_frames(5)
	var first:=recovered(world,job)
	check(not p.field_supply_available() and first.size()==1 and first[0].is_available and first[0].global_position==job.points[1],"recovered parcel remains at full inventory")
	var record:PackedByteArray=job.pack()
	job.unpack(record)
	check(job.count()==1 and not job.parcels[1].visible and job.parcels[0].visible,"compact authoritative snapshot restores correct art")
	world._hud.set_tracked_side(index)
	p.global_position=job.points[0];press_e(world);world._apply_side_rows()
	check(job.done and job.count()==2 and world._side_bonus()==job.bonus_xp and not world._finished and job.rings().is_empty(),"second parcel completes exactly once")
	await physics_frames(5)
	var both:=recovered(world,job)
	check(both.size()==2 and both.all(func(c):return c.is_available and c.delete_on_pickup and c.temporary_lifetime==0.),"two finite useful packages, not consumed by a stocked player")
	if both.size()!=2:get_tree().quit(1);return
	world._update_minimap(1.)
	var guide:Dictionary=world._hud.tracked_side()
	check(guide.get("resource_available",false) and int(guide.get("resource_count",0))==2 and int(guide.get("resource_capacity",0))==2 and Vector2(guide.get("pos",Vector2.ZERO)).distance_to(job.points[0])<3.,"tracked completed cache retains two real portions and nearest point")
	var right:SupplyPickup=first[0]
	p.global_position=job.points[1]+Vector2(70,0);await physics_frames(5)
	p.medkits=PlayerEntity.MAX_MEDKITS-1
	var before:=p.medkits
	p.global_position=job.points[1];await physics_frames(10)
	world._update_minimap(1.)
	check(p.medkits==before+1 and recovered(world,job).size()==1 and (not is_instance_valid(right) or not right.is_available),"backtracking with deficit consumes just one real satchel")
	check(not world._perform_archive_action(p,index*4+2) and world._side_bonus()==job.bonus_xp and recovered(world,job).size()==1,"old parcel press cannot recreate supply or bonus")
	guide=world._hud.tracked_side()
	check(int(guide.get("resource_count",0))==1 and Vector2(guide.get("pos",Vector2.ZERO)).distance_to(job.points[0])<3.,"selected route follows only the unspent portion")
	var left:SupplyPickup=recovered(world,job)[0]
	p.global_position=left.global_position+Vector2(55,0);world._update_minimap(1.);world._update_dispatch_prompt(p)
	check(world._hud.tactical_map.trophies.any(func(t):return str(t.type)=="field_cache" and Vector2(t.pos)==left.global_position),"remaining useful stash is marked on tablet")
	if "--capture" in OS.get_cmdline_user_args():
		world.camera.global_position=left.global_position+Vector2(20,-15);world.camera.reset_smoothing();world.camera.force_update_scroll()
		for i in 8:await get_tree().process_frame
		await RenderingServer.frame_post_draw;get_viewport().get_texture().get_image().save_png("/tmp/bl-cache-site/recovered.png")
	p.global_position=left.global_position
	p.medkits=PlayerEntity.MAX_MEDKITS-1
	await physics_frames(10)
	world._update_minimap(1.)
	check(recovered(world,job).is_empty() and world._hud.tracked_side().is_empty() and world._hud.tracked_side_index==-1 and world._side_bonus()==job.bonus_xp,"last consumed portion clears guidance, not XP")
	world.queue_free();await get_tree().process_frame
	print("PHYSICAL_CACHE_RESULT failures=",failures)
	get_tree().quit(0 if failures==0 else 1)
