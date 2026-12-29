extends Node
## A controlled run of the actual generated Commander objective. Tests the
## archive interaction and visual state without exercising weapon/AI balance.
const SCENE := preload("res://world/missions/mission_world.tscn")
var checks := 0
var failures := 0

func _ready() -> void:
	_run.call_deferred()

func check(ok: bool, label: String) -> void:
	checks += 1
	print("COMMANDER ", "PASS " if ok else "FAIL ", label)
	if not ok:
		failures += 1

func _run() -> void:
	var seed_value := -1
	for seed in [777, 3, 4242, 1, 5, 42, 17, 103, 99]:
		var plan := MissionGenerator.generate(seed, 2)
		for st in plan.get("stations", []):
			if str(st.get("objective", {}).get("mode", "")) == "boss":
				seed_value = seed
				break
		if seed_value >= 0:
			break
	check(seed_value >= 0, "commander generated")
	if seed_value < 0:
		get_tree().quit(1)
		return
	print("COMMANDER_SEED ", seed_value)
	var world := SCENE.instantiate() as MissionWorld
	world.mission_seed = seed_value
	world.difficulty_index = 2
	world.field_terminals_enabled=false # prior interaction path retained for deferred multiplayer
	add_child(world)
	await get_tree().process_frame
	await get_tree().process_frame
	world.set_process(false)
	world.set_physics_process(false)
	world._end_intro()
	for i in 5:await get_tree().physics_frame
	world.phase = "station"
	var obj: MissionObjective = null
	for task in world.objectives:
		if task.mode == "boss":
			obj = task
			break
	check(obj != null and is_instance_valid(obj.station_prop), "real archive station")
	if obj == null:
		get_tree().quit(1)
		return
	var player := world._get_local_player()
	player.set_physics_process(false)
	for enemy in world.enemies():
		enemy.queue_free()
	await get_tree().process_frame
	world._update_commander_visuals()
	var art := obj.station_prop.get_node("CommanderArchiveVisual")
	check(art.table.texture.resource_path.ends_with("commander_archive.png") and art.archive_progress == 0.0, "approved archive artwork")
	player.global_position = obj.zone
	world._tick_station(0.0)
	check(bool(obj.state.get("started")) and obj.stage == 0 and obj.instruction().begins_with("1/4"), "stage 1 activates through mission world")
	player.global_position = obj.checkpoint
	obj.tick(float(obj.route[0][3])+0.1)
	check(obj.stage == 1 and obj.cargo.size() == 1 and obj.instruction().begins_with("2/4"), "stage 2 spawns real journal")
	if obj.cargo.is_empty():
		get_tree().quit(1)
		return
	var journal: Sprite2D = obj.cargo[0].box
	player.global_position = journal.global_position
	obj.tick(0.1)
	check(player.carrying_cargo and player.cargo_texture == journal.texture, "real journal pickup")
	player.global_position = obj.dropoff
	obj.tick(0.1)
	check(obj.stage == 2 and not player.carrying_cargo and obj.instruction().contains("Архив 0/3"), "stage 3 real journal delivery")
	var points: Array = obj.state.archive_points
	var duration := float(obj.route[2][3])/3.0
	check(points.size() == 3 and points[0].distance_to(points[1]) > 70.0 and points[0].distance_to(points[2]) > 70.0 and points[1].distance_to(points[2]) > 70.0, "three distinct archive positions")
	var accessible := true
	for point in points:
		accessible = accessible and world.is_spawn_pos_walkable(point)
	check(accessible, "all archive positions are walkable")
	player.global_position = obj.zone + Vector2(0,200)
	obj.tick(duration)
	check(obj.stage_time == 0.0 and obj.state.archive_step == 0, "position outside all records never advances")
	for i in 3:
		player.global_position = points[i]
		obj.tick(duration * 0.5)
		world._update_commander_visuals()
		var rings := world._collect_objective_rings()
		var precise := false
		for ring in rings:
			if Vector2(ring.x,ring.y).distance_to(points[i]) < 0.001 and is_equal_approx(ring.z,35.0) and is_equal_approx(ring.w,0.5):
				precise=true
		check(precise and int(obj.state.archive_step)==i and absf(art.archive_progress-(i+0.5)/3.0)<0.001, "entry %d half-progress & actual marker" % (i+1))
		player.global_position = obj.zone + Vector2(0,200)
		obj.tick(1.0)
		check(is_equal_approx(float(obj.state.archive_hold),duration*0.5), "entry %d pause outside" % (i+1))
		player.global_position = points[i]
		obj.tick(duration * 0.5)
		world._update_commander_visuals()
		check(int(obj.state.archive_step)==i+1, "entry %d confirmed" % (i+1))
	check(obj.stage == 3 and is_instance_valid(obj.state.get("boss")) and is_instance_valid(obj.station_prop), "stage 4 actual fictional boss arrives, archive remains")
	var boss: Devil = obj.state.get("boss")
	if not is_instance_valid(boss):
		get_tree().quit(1)
		return
	check(world.is_spawn_pos_walkable(boss.global_position,24.) and boss.global_position.distance_to(obj.zone)>=75., "commander born away from obstructed archive center")
	# Keep the real commander and remove the unrelated summoned wave.
	for enemy in world.enemies():
		if enemy!=boss:enemy.queue_free()
	var start:=boss.global_position
	var distant:=Vector2.INF
	for radius in [230.,205.,180.]:
		for i in 24:
			var candidate:=start+Vector2.from_angle(TAU*float(i)/24.)*float(radius)
			if world.is_spawn_pos_walkable(candidate,20.) and boss._has_line_of_sight(candidate):
				distant=candidate;break
		if distant.is_finite():break
	check(distant.is_finite(),"walkable approach point")
	if distant.is_finite():
		player.global_position=distant
		for i in 160:await get_tree().physics_frame
		check(not boss.is_emerging and boss.global_position.distance_to(start)>9. and boss.target_player==player,"actual commander emerges and pursues")
		var near:=Vector2.INF
		for i in 24:
			var candidate:=boss.global_position+Vector2.from_angle(TAU*float(i)/24.)*90.
			if world.is_spawn_pos_walkable(candidate,20.) and boss._has_line_of_sight(candidate):
				near=candidate;break
		var emitted:=[0]
		boss.fireball_shot.connect(func(_shot):emitted[0]+=1)
		check(near.is_finite(),"walkable close point")
		if near.is_finite():
			player.global_position=near
			for i in 180:
				if emitted[0]>0:break
				await get_tree().physics_frame
			check(emitted[0]>0,"actual attack windup completes with attack event")
	player.global_position = boss.global_position
	world._update_commander_visuals()
	check(art.presence.active and art.presence.hit_fraction == 1.0 and art.archive_progress == 1.0, "arrival cue and full health readout")
	boss.health = boss.max_health * 0.5
	world._update_commander_visuals()
	check(absf(obj.progress_ratio()-0.875)<0.001 and absf(art.presence.hit_fraction-0.5)<0.001, "actual fictional boss health ties to objective progress")
	var pin: Dictionary = world._objective_map_data(obj.index,obj)
	check(Vector2(pin.pos).distance_to(boss.global_position)<0.001, "authoritative game marker follows boss")
	# Controlled completion event; not a combat effectiveness test.
	boss.died.emit(boss)
	world._update_commander_visuals()
	check(obj.done and not obj.failed and obj.progress_ratio()==1.0 and not art.presence.active, "completion event closes task and indicator")
	print("COMMANDER_RESULT checks=", checks, " failures=", failures, " seed=", seed_value)
	world.queue_free()
	await get_tree().process_frame
	get_tree().quit(1 if failures else 0)
