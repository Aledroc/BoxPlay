extends Node
const AUDIT:=preload("res://tests/audit_puzzle_driver.gd")
## Real procedural weather notebook: ordinary cargo and archive receipt.
const WORLD:=preload("res://world/missions/mission_world.tscn")
func _ready()->void:_run.call_deferred()
func dry_near(w:MissionWorld,origin:Vector2,avoid:Vector2)->Vector2:
	for radius in [65.,85.,110.,145.,180.,250.]:
		for i in 16:
			var p:Vector2=origin+Vector2.from_angle(float(i)*TAU/16.)*float(radius)
			if p.distance_to(avoid)>60. and w.mission_cargo_ground_valid(p):return p
	return Vector2.INF
func shoreline(w:MissionWorld,anchor:Vector2)->Dictionary:
	# Find a real blocked water point where a nearby connected bank exists
	# but the old last known position is far away.
	var candidates:Array[Vector2]=[]
	for pond in w.plan.get("water_bodies",[]):
		var center:Vector2=pond.pos
		var radius:=float(pond.get("radius",90.))
		if radius<30.:continue
		for i in 16:candidates.append(center+Vector2.from_angle(float(i)*TAU/16.)*(radius-12.))
	for river in w.plan.get("rivers",[]):
		var pts:PackedVector2Array=river.points
		for i in range(2,pts.size()-2,3):candidates.append(pts[i])
	for wet in candidates:
		if wet.distance_to(anchor)<350. or not w.is_pos_in_water(wet,0.) or w.mission_cargo_ground_valid(wet):continue
		var drop:=w.mission_cargo_drop_position(wet,anchor)
		if drop.distance_to(wet)<=180. and drop.distance_to(anchor)>200. and w.mission_cargo_ground_valid(drop):return {"wet":wet,"bank":drop}
	return {}
func _run()->void:
	var seed_value:=-1
	var level:=4
	for seed in [23,13,22,777,7,9,1,2,3,431]:
		if "side_sam" in MissionGenerator.generate_summary(seed,level).side_types:
			var plan:=MissionGenerator.generate(seed,level)
			if not plan.get("rivers",[]).is_empty() or not plan.get("water_bodies",[]).is_empty():seed_value=seed;break
	if seed_value<0:get_tree().quit(1);return
	var w:=WORLD.instantiate() as MissionWorld
	w.mission_seed=seed_value;w.difficulty_index=level;add_child(w)
	await get_tree().process_frame;await get_tree().physics_frame;await get_tree().physics_frame
	w.set_process(false);w.set_physics_process(false);w._end_intro();w.phase="station"
	await get_tree().create_timer(.3).timeout
	await get_tree().physics_frame;await get_tree().physics_frame
	var job:RefCounted
	for j in w.side_jobs:
		if j.id=="side_sam":job=j;break
	if job==null:get_tree().quit(1);return
	var p:=w._get_local_player();p.set_physics_process(false)
	job.tick(.5)
	if not job.ready:get_tree().quit(1);return
	p.global_position=job.zone
	if not w._open_field_terminal(p):get_tree().quit(1);return
	var panel:Control=w._field_terminal
	var target:Array=panel.puzzle.target
	var values:Array=panel.puzzle.values
	for i in values.size():
		var j:=values.find(target[i])
		panel._choose_sort_tile(i);panel._choose_sort_tile(j)
	panel.command("confirm");job.tick(job.HOLD+.1)
	if job.stage!=1:get_tree().quit(1);return
	var source:Vector2=job.book_pos
	var dry:=dry_near(w,source,job.receiver_pos)
	if not dry.is_finite():get_tree().quit(1);return
	p.global_position=source;job.tick(.1)
	p.global_position=dry;job.tick(.1)
	job.put_down(p);job.tick(.1)
	var released:bool=not p.carrying_cargo and job.book.visible and job.carrier_slot==0 and job.book_pos.distance_to(dry)<1.
	p.global_position=dry+Vector2(45,0);job.tick(.1)
	p.global_position=job.book_pos;job.tick(.1)
	var a:bool=released and job.carrier==p and p.carrying_cargo
	var shore:=shoreline(w,dry)
	if shore.is_empty():
		print("DIARY_FIXTURE seed=",seed_value," anchor=",dry," no accessible wet candidate");get_tree().quit(1);return
	var wet:Vector2=shore.wet
	# Instant position displacement before manual G, without a tick.
	p.global_position=wet;job.put_down(p)
	var point:Vector2=job.book_pos
	var b:bool=not p.carrying_cargo and job.book.visible and job.carrier_slot==0 and w.mission_cargo_ground_valid(point) and point.distance_to(wet)<=180. and point.distance_to(dry)>200.
	print("DIARY_WATER seed=",seed_value," previous=",dry," wet=",wet," drop=",point," wet_distance=",point.distance_to(wet)," expected=",shore.bank," ok=",b)
	var peer:=w._spawn_player_for_slot(2);peer.set_physics_process(false)
	p.global_position=w.landing_pos
	peer.global_position=point;job.tick(.1)
	var moved:=dry_near(w,point,job.receiver_pos)
	if not moved.is_finite():get_tree().quit(1);return
	peer.global_position=moved;job.tick(.1)
	var carried:bool=job.carrier==peer
	# A second carrier vanishes after being observed at the wet edge.
	# The same last accessible anchor and latest observed point must survive.
	peer.global_position=wet;job.tick(.1)
	var expected:Vector2=w.mission_cargo_drop_position(wet,moved)
	w.players.erase(peer);peer.queue_free();await get_tree().process_frame
	job.tick(.1)
	var after:Vector2=job.book_pos
	var recovered:bool=carried and job.carrier_slot==0 and job.book.visible and after.distance_to(expected)<1. and after.distance_to(wet)<=180. and w.mission_cargo_ground_valid(after)
	print("DIARY_LOST_CARRIER previous=",moved," observed=",wet," drop=",after," expected=",expected," ok=",recovered)
	p.global_position=after;job.tick(.1)
	var picked:bool=job.carrier==p and p.carrying_cargo
	p.global_position=job.receiver_pos;job.tick(.1)
	var delivered:bool=job.stage==2 and not p.carrying_cargo and job.book.visible
	if delivered and w._open_field_terminal(p):
		if not AUDIT.solve(panel):get_tree().quit(1);return
		job.tick(job.CLOSE_HOLD+.1)
	w._evacuated_slots.clear()
	var no_evac:=w.build_mission_summary(true,false)
	w._evacuated_slots.append(p.player_index)
	var fail:=w.build_mission_summary(false,false)
	var success:=w.build_mission_summary(true,false)
	var c:bool=recovered and picked and delivered and job.done and int(no_evac.xp_breakdown.side_bonus)==0 and int(fail.xp_breakdown.side_bonus)==0 and int(success.xp_breakdown.side_bonus)==job.bonus_xp
	print("DIARY_RESULT normal=",a," bank=",b," recovery_and_reward=",c," recovered=",recovered," delivered=",delivered," done=",job.done)
	get_tree().quit(0 if a and b and c else 1)
