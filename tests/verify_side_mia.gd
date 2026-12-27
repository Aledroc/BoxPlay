extends Node
const WORLD:=preload("res://world/missions/mission_world.tscn")
var checks:=0
var failures:=0
func _ready()->void:_run.call_deferred()
func check(ok:bool,label:String)->void:
	checks+=1;print("SIDE_MIA ","PASS " if ok else "FAIL ",label)
	if not ok:failures+=1
func _run()->void:
	var seed_value:=-1
	for seed in [3,13,22,777,7,9,1,2]:
		var data:=MissionGenerator.generate(seed,2)
		for entry in data.side_objectives:
			if entry.id=="side_mia":seed_value=seed;break
		if seed_value>=0:break
	check(seed_value>=0,"actual procedural missing patrol")
	if seed_value<0:get_tree().quit(1);return
	var world:=WORLD.instantiate() as MissionWorld
	world.mission_seed=seed_value;world.difficulty_index=2;world.field_terminals_enabled=false
	add_child(world);await get_tree().process_frame;await get_tree().process_frame
	world.set_process(false);world._end_intro();world.phase="station"
	await get_tree().create_timer(.25).timeout
	await get_tree().physics_frame;await get_tree().physics_frame
	var job:RefCounted
	var index:=-1
	for i in world.side_jobs.size():
		if world.side_jobs[i].id=="side_mia":job=world.side_jobs[i];index=i;break
	check(job!=null and world._hud.optional_rows.has(index),"separate optional row")
	if job==null:get_tree().quit(1);return
	var p:=world._get_local_player();p.global_position=job.zone+Vector2(200,200)
	world._tick_side_objectives(.5)
	if not job.ready:
		var nav:RID=world.current_room.nav_region.get_navigation_map()
		print("MIA_DIAG nav_iter ",NavigationServer2D.map_get_iteration_id(nav)," landing ",world.landing_pos)
		for point in [job.trace,job.found_at,job.meeting,job.zone,world.landing_pos]:
			var n:=NavigationServer2D.map_get_closest_point(nav,point)
			var route:=NavigationServer2D.map_get_path(nav,world.landing_pos,n,true)
			print("MIA_DIAG p ",point," closest ",n," dist ",n.distance_to(point)," walk ",world.rescue_point_walkable(n)," water ",world.is_pos_in_water(n,0.)," route ",route.size()," end ",route[-1] if not route.is_empty() else Vector2.ZERO)

	check(job.ready and job.clue.visible and job.sign.visible and not job.scout.visible,"actual layout, hidden scout before clue")
	check(world.archive_relay_reachable(world.landing_pos,job.trace) and world.archive_relay_reachable(job.trace,job.found_at) and world.archive_relay_reachable(job.found_at,job.meeting),"all actual points on a connected route")
	check(job.trace.distance_to(job.found_at)>65 and job.found_at.distance_to(job.meeting)>80,"separate travel waypoints")
	print("SIDE_MIA_POSITIONS ",job.trace," ",job.found_at," ",job.meeting)
	p.global_position=job.trace;world._tick_side_objectives(1.5)
	p.global_position=job.trace+Vector2(220,0);world._tick_side_objectives(4.)
	check(is_equal_approx(job.elapsed,1.5) and job.stage==0 and not job.scout.visible,"trace pauses")
	p.global_position=job.trace;world._tick_side_objectives(1.5)
	check(job.stage==1 and job.scout.visible and job.pin()==job.found_at,"trace reveals full survivor, pin changes")
	var walker:Node=job.scout.get_node("RescueWalkerVisual")
	var portrait:=job.scout.get_node("Portrait") as Sprite2D
	check(portrait.texture.resource_path.ends_with("rescue_walk_atlas.svg") and portrait.region_rect.size==Vector2(144,192),"actual full-body animated atlas")
	p.global_position=job.scout.global_position;world._tick_side_objectives(1.2)
	p.global_position+=Vector2(170,170);world._tick_side_objectives(3.)
	check(job.stage==1 and not job.done,"contact does not auto-claim")
	p.global_position=job.scout.global_position;check(world._claim_nearest_rescue(p),"explicit E accepts survivor")
	check(job.stage==2 and not job.done and job.follow_owner==p.player_index and job.rings().size()==2,"distinct owned accompaniment step")
	var before:Vector2=job.scout.global_position
	p.input_locked=true;world._tick_side_objectives(2.);p.input_locked=false
	check(job.scout.global_position==before,"no travel while responsible player unavailable")
	var frames:Dictionary={}
	var walkable:=true
	var nav:RID=world.current_room.nav_region.get_navigation_map()
	var path:=NavigationServer2D.map_get_path(nav,p.global_position,job.meeting,true)
	for point in path:
		for k in 100:
			if p.global_position.distance_to(point)<3. or job.done:break
			p.global_position=p.global_position.move_toward(point,12.)
			world._tick_side_objectives(.12);walker._process(.12);frames[int(walker.frame)]=true
			walkable=walkable and world.rescue_point_walkable(job.scout.global_position)
	for i in 150:
		p.global_position=job.meeting
		world._tick_side_objectives(.12);walker._process(.12);frames[int(walker.frame)]=true
		walkable=walkable and world.rescue_point_walkable(job.scout.global_position)
		if job.done:break
	check(walkable and frames.size()>1,"actual walkable movement with animated footsteps")
	check(job.done and job.scout.global_position.distance_to(job.meeting)<6. and job.sign.texture==job.DONE_SIGN,"reached safe marker and changed art")
	world._apply_side_rows()
	check(job.rings().is_empty() and world._hud.optional_rows[index].done and world._completed_side_ids().has(job.id),"independent completion in HUD")
	check(world._hud._total==world.objectives.size() and not world._finished,"no mandatory or finish gate")
	world._evacuated_slots.clear()
	var no_evac:=world.build_mission_summary(true,false)
	check(int(no_evac.xp_breakdown.side_bonus)==0,"no XP without evacuation")
	world._evacuated_slots.append(p.player_index)
	var fail:=world.build_mission_summary(false,false)
	check(int(fail.xp_breakdown.side_bonus)==0,"no XP on failed mission")
	var success:=world.build_mission_summary(true,false)
	check(int(success.xp_breakdown.side_bonus)==150 and int(success.side_bonus_total)==150,"150 XP for evacuated success")
	for name in ["side_mia_rendezvous_idle","side_mia_rendezvous_checked"]:
		var art:=load("res://assets/missions/"+name+".svg") as Texture2D;var img:=art.get_image()
		check(img.get_used_rect().position.x>0 and img.get_used_rect().position.y>0 and img.get_used_rect().end.x<img.get_width() and img.get_used_rect().end.y<img.get_height(),"native alpha margins "+name)
		img.save_png("../side02/"+name+"-native.png")
	portrait.texture.get_image().save_png("../side02/survivor-native-atlas.png")
	var kit:Image=job.clue.texture.get_image()
	kit.save_png("../side02/clue-native.png")
	print("SIDE_MIA_RESULT checks=",checks," failures=",failures," seed=",seed_value," frames=",frames.size())
	world.queue_free();await get_tree().process_frame;await get_tree().process_frame
	get_tree().quit(1 if failures else 0)
