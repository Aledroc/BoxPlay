extends Node
## Controlled actual generated route with real in-game E key interaction,
## existing vehicle travel/animation and the new cargo reception stage.
const SCENE:=preload("res://world/missions/mission_world.tscn")
var checks:=0
var failures:=0
func _ready()->void:
	_run.call_deferred()
func check(ok:bool,label:String)->void:
	checks+=1
	print("ESCORT ","PASS " if ok else "FAIL ",label)
	if not ok:failures+=1
func press(value:bool)->void:
	var event:=InputEventKey.new()
	event.keycode=KEY_E
	event.physical_keycode=KEY_E
	event.pressed=value
	Input.parse_input_event(event)
	Input.flush_buffered_events()
func _run()->void:
	var world:=SCENE.instantiate() as MissionWorld
	world.mission_seed=3
	world.difficulty_index=1
	world.field_terminals_enabled=false # prior interaction path retained for deferred multiplayer
	add_child(world)
	await get_tree().process_frame
	await get_tree().process_frame
	world.set_process(false)
	world._end_intro()
	world.phase="station"
	var obj:MissionObjective
	for task in world.objectives:
		if task.mode=="escort":
			obj=task
			break
	check(obj!=null and is_instance_valid(obj.station_prop),"real escort generated seed 3")
	if obj==null:
		get_tree().quit(1)
		return
	var player:=world._get_local_player()
	for enemy in world.enemies():enemy.queue_free()
	await get_tree().process_frame
	world._update_escort_visuals()
	var art:=obj.station_prop.get_node("EscortUnloadVisual")
	player.global_position=obj.zone
	world._tick_station(0.0)
	check(obj.state.get("started",false) and obj.stage==0 and obj.cargo.size()==1,"stage 1 activates")
	var mark:Sprite2D=obj.state.escort_check_marker
	var mark_pos:Vector2=obj.state.escort_check_pos
	var duration:=float(obj.route[1][3])
	check(is_instance_valid(mark) and mark.has_node("RouteMarkerVisual") and world.is_spawn_pos_walkable(mark_pos) and mark_pos.distance_to(obj.zone)>86.0,"separate native animated receipt marker")
	var wave_visual:Node2D=mark.get_node("RouteMarkerVisual")
	var visual_phase:float=wave_visual.phase
	wave_visual._process(.4)
	check(wave_visual.phase>visual_phase,"actual marker pennant animation")
	player.global_position=mark_pos
	obj.tick(duration*.5)
	check(obj.stage==0 and obj.cargo.size()==1 and absf(float(obj.state.escort_check_time)-duration*.5)<.001,"receipt progresses before cargo")
	var receipt_ring:=false
	for ring in world._collect_objective_rings():
		if Vector2(ring.x,ring.y).distance_to(mark_pos)<.001 and absf(ring.w-.5)<.001:receipt_ring=true
	check(receipt_ring,"receipt progress shown while cargo role pending")
	player.global_position=obj.zone
	obj.tick(1.0)
	check(absf(float(obj.state.escort_check_time)-duration*.5)<.001,"departure pauses receipt")
	player.global_position=obj.cargo[0].box.global_position
	obj.tick(.1)
	check(player.carrying_cargo,"cargo picked up")
	player.global_position=obj.dropoff
	obj.tick(.1)
	check(obj.stage==1 and not player.carrying_cargo and absf(obj.stage_time-duration*.5)<.001,"cargo delivered, receipt progress retained")
	player.global_position=obj.checkpoint
	for enemy in world.enemies():enemy.queue_free()
	await get_tree().process_frame
	obj.tick(duration*.5+.1)
	check(obj.stage==2 and obj.state.escort_check_ready and obj.state.escort_cargo_ready and is_instance_valid(obj.state.get("jeep")) and obj.state.barricades.size()==2,"both roles unlock existing game route")
	check(mark.is_queued_for_deletion(),"receipt prop removed after departure")
	var jeep:Node2D=obj.state.jeep
	var initial:=jeep.global_position
	player.global_position=initial+Vector2(400,0)
	obj.tick(.5)
	check(jeep.global_position.is_equal_approx(initial) and obj.state.escort_waiting,"vehicle waits absent escort")
	var phases:Dictionary={}
	for i in 2:
		var b:Dictionary=obj.state.barricades[i]
		var bpos:Vector2=b.pos
		for k in 800:
			player.global_position=jeep.global_position
			obj.tick(.25)
			phases[str(jeep.get("heading"))+":"+str(jeep.call("visual_phase"))]=true
			if bool(obj.state.blocked_by_barricade):break
		check(bool(obj.state.blocked_by_barricade) and jeep.global_position.distance_to(bpos)<=90.1,"route reaches obstacle %d"%i)
		var before:=jeep.global_position
		player.global_position=jeep.global_position
		obj.tick(.25)
		check(jeep.global_position.is_equal_approx(before),"vehicle actually stopped at obstacle %d"%i)
		player.global_position=bpos
		world._update_escort_visuals()
		var bav:Node2D=b.node.get_node("EscortObstacleVisual")
		var piece_before:Vector2=bav.pieces[0].position
		press(true)
		await get_tree().process_frame
		check(Input.is_key_pressed(KEY_E) and world.escort_interactor_at(bpos,120.0),"actual local E belongs to nearby operative")
		obj.tick(1.5)
		world._update_escort_visuals()
		bav._process(1.0)
		check(absf(float(b.progress)-.5)<.001 and absf(bav.fraction-.5)<.001 and piece_before.distance_to(bav.pieces[0].position)>1.0,"half progress moves visible natural pieces")
		press(false)
		await get_tree().process_frame
		obj.tick(.5)
		check(absf(float(b.progress)-.5)<.001,"release pauses same obstacle")
		player.global_position=bpos+Vector2(200,0)
		press(true)
		await get_tree().process_frame
		obj.tick(.5)
		check(absf(float(b.progress)-.5)<.001,"distant press cannot advance")
		player.global_position=bpos
		obj.tick(1.5)
		press(false)
		await get_tree().process_frame
		check(bool(b.cleared),"confirmed obstacle %d removed"%i)
	for k in 1600:
		player.global_position=jeep.global_position
		obj.tick(.25)
		phases[str(jeep.get("heading"))+":"+str(jeep.call("visual_phase"))]=true
		if obj.state.get("unloading",false) or obj.failed:break
	world._update_escort_visuals()
	check(bool(obj.state.unloading) and not obj.done and not obj.failed and phases.size()>4 and jeep.global_position.distance_to(obj.state.target_pos)<20,"actual route arrives, wheel pose changed, task not prematurely done")
	print("ESCORT_ARRIVAL visual=",art.arriving," target=",art.target," instruction=",obj.instruction())
	check(art.arriving and absf(art.target)<0.001 and obj.instruction().begins_with("4/4"),"stage 4 cargo visual enters")
	player.global_position=jeep.global_position
	obj.tick(4.0)
	world._update_escort_visuals()
	art._process(1.0)
	check(is_equal_approx(float(obj.state.unload_progress),.5) and absf(art.fraction-.5)<.001 and art.crates[0].visible,"half unloading and visible cargo")
	var ring_ok:=false
	for ring in world._collect_objective_rings():
		if Vector2(ring.x,ring.y).distance_to(jeep.global_position)<.01 and is_equal_approx(ring.z,70.0) and is_equal_approx(ring.w,.5):ring_ok=true
	check(ring_ok,"receipt radius and progress match actual state")
	player.global_position=jeep.global_position+Vector2(110,0)
	obj.tick(2.0)
	check(is_equal_approx(float(obj.state.unload_progress),.5),"departing pauses the cargo receipt")
	player.global_position=jeep.global_position
	obj.tick(4.0)
	world._update_escort_visuals()
	art._process(1.0)
	check(obj.done and not obj.failed and art.target==1.0 and art.crates[1].visible,"real completion after all cargo")
	print("ESCORT_RESULT checks=",checks," failures=",failures," route_length=",obj.state.total_length," poses=",phases.size())
	world.queue_free()
	await get_tree().process_frame
	get_tree().quit(1 if failures else 0)
