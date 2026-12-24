extends Node2D

## Verifies B2: Jeep escort uses an A* route (>= 2500 px), rotates along movement,
## waits for nearby player, clears barricades, and reaches the destination.

const MISSION_SCENE := preload("res://world/missions/mission_world.tscn")

var _failed: bool = false


func _check(cond: bool, msg: String) -> void:
	if not cond:
		_failed = true
		push_error("ASSERTION FAILED: " + msg)


func _ready() -> void:
	print("--- VERIFYING JEEP ESCORT (B2) ---")
	call_deferred("_run_tests")


func _run_tests() -> void:
	var mission := MISSION_SCENE.instantiate() as MissionWorld
	_check(mission != null, "Failed to instantiate mission_world.tscn")
	if mission == null:
		get_tree().quit(1)
		return
	mission.mission_seed = 42
	mission.difficulty_index = 0
	add_child(mission)
	await get_tree().process_frame
	await get_tree().process_frame

	for e in mission.enemies():
		if is_instance_valid(e):
			e.queue_free()
	await get_tree().process_frame

	var start_zone := Vector2(600.0, 600.0)
	var route := mission.build_jeep_route(start_zone)
	var waypoints: PackedVector2Array = route.get("waypoints", PackedVector2Array())
	var target: Vector2 = route.get("target", Vector2.ZERO)
	var total_length: float = float(route.get("total_length", 0.0))

	_check(waypoints.size() >= 2, "Route must have at least 2 waypoints, got %d" % waypoints.size())
	_check(total_length >= 2500.0, "Route total_length must be >= 2500 px, got %.1f" % total_length)
	_check(start_zone.distance_to(target) >= 2500.0,
		"Route target must be >= 2500 px from start, got %.1f" % start_zone.distance_to(target))

	# Create an isolated escort objective
	var obj := MissionObjective.new()
	obj.setup(mission, 99, {"id": "escort_test", "title": "ЭСКОРТ", "mode": "escort"}, {"time": 180.0}, start_zone)
	obj.state["spawn_enemies_on_start"] = false
	obj._start_main()

	var jeep: Node2D = obj.state.get("jeep")
	var barricades: Array = obj.state.get("barricades", [])
	_check(is_instance_valid(jeep), "Jeep node must be spawned")
	_check(barricades.size() == 2, "Expected 2 barricades along route, got %d" % barricades.size())

	var players := mission.get_alive_players()
	_check(not players.is_empty(), "At least one player must exist in MissionWorld")
	var player: PlayerEntity = players[0]

	# 1. Jeep must NOT move when player is far away (> 250 px)
	var pos_before: Vector2 = jeep.global_position
	player.global_position = pos_before + Vector2(900.0, 900.0)
	obj.tick(0.5)
	_check(jeep.global_position.distance_to(pos_before) < 0.5,
		"Jeep must not move without a player within 250 px")

	# 2. Simulate escort with player staying close and clearing barricades
	obj.state["force_clear_barricade"] = true
	var saw_rotation_match := false
	for step in range(600):
		if obj.is_done() or obj.is_failed():
			break
		if is_instance_valid(jeep):
			player.global_position = jeep.global_position + Vector2(20.0, 20.0)
		obj.tick(0.2)
		if is_instance_valid(jeep) and int(obj.state.get("wp_index", 1)) < waypoints.size():
			var wp_idx: int = int(obj.state.get("wp_index", 1))
			var dir := waypoints[wp_idx] - jeep.global_position
			if dir.length() > 20.0:
				var expected := dir.angle() + PI * 0.5
				if absf(angle_difference(jeep.rotation, expected)) < 0.5:
					saw_rotation_match = true

	_check(saw_rotation_match, "Jeep rotation should align with movement direction")
	_check(obj.is_done(), "Jeep escort must complete within simulated time (ratio=%.2f, failed=%s)"
		% [obj.progress_ratio(), str(obj.is_failed())])
	_check(obj.progress_ratio() >= 0.99, "Escort progress_ratio must reach ~1.0, got %.2f" % obj.progress_ratio())

	var cleared_count := 0
	for entry in barricades:
		if bool(entry.get("cleared", false)):
			cleared_count += 1
	_check(cleared_count == 2, "Both barricades must be cleared, got %d" % cleared_count)

	if _failed:
		printerr("\n>>> JEEP ESCORT TESTS FAILED! <<<")
		get_tree().quit(1)
		return

	print("[PASS] Jeep route length=%.1f, waypoints=%d, barricades cleared=%d"
		% [total_length, waypoints.size(), cleared_count])
	print("\n--- ALL JEEP ESCORT TESTS PASSED ---")
	get_tree().quit(0)
