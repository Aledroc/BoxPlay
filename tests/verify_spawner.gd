extends Node

const MISSION_WORLD_SCENE := preload("res://world/missions/mission_world.tscn")

var _failures: Array[String] = []


func _check(cond: bool, msg: String) -> void:
	if not cond:
		_failures.append(msg)
		push_error("VERIFY_SPAWNER FAIL: " + msg)


func _ready() -> void:
	# 1. Verify difficulty table spawn fields
	var d0 := MissionTypes.difficulty_by_index(0)
	_check(is_equal_approx(float(d0.get("spawn_interval", -1.0)), 6.0), "d0 spawn_interval expected 6.0")
	_check(int(d0.get("max_alive", -1)) == 40, "d0 max_alive expected 40")
	var d9 := MissionTypes.difficulty_by_index(9)
	_check(is_equal_approx(float(d9.get("spawn_interval", -1.0)), 1.5), "d9 spawn_interval expected 1.5")
	_check(int(d9.get("max_alive", -1)) == 120, "d9 max_alive expected 120")

	# 2. Instantiate MissionWorld
	var mw := MISSION_WORLD_SCENE.instantiate() as MissionWorld
	mw.mission_seed = 19683
	mw.difficulty_index = 0
	add_child(mw)

	await get_tree().process_frame
	await get_tree().process_frame

	var cam := mw.get_node_or_null("Camera2D") as Camera2D
	_check(cam != null, "MissionWorld should have Camera2D")

	# 3. Test get_edge_spawn_pos across 4 camera positions
	var test_centers: Array[Vector2] = [
		Vector2(MissionGenerator.MAP_WIDTH * 0.5, MissionGenerator.MAP_HEIGHT * 0.5),
		Vector2(400.0, 400.0),
		Vector2(MissionGenerator.MAP_WIDTH - 400.0, MissionGenerator.MAP_HEIGHT - 400.0),
	]
	var rivers: Array = mw.plan.get("rivers", [])
	if not rivers.is_empty():
		var pts: PackedVector2Array = rivers[0].get("points", PackedVector2Array())
		if pts.size() >= 2:
			test_centers.append(pts[pts.size() / 2])
	else:
		test_centers.append(Vector2(1800.0, 1800.0))

	var min_b := 60.0
	var max_x := MissionGenerator.MAP_WIDTH - 60.0
	var max_y := MissionGenerator.MAP_HEIGHT - 60.0
	for c in test_centers:
		if cam != null:
			cam.global_position = c
		var cam_rect := mw.get_camera_world_rect(c.x)
		for i in range(10):
			var p := mw.get_edge_spawn_pos(c.x)
			_check(not cam_rect.has_point(p), "spawn pos %s inside camera rect %s" % [str(p), str(cam_rect)])
			_check(not mw.is_pos_in_water(p, 0.0), "spawn pos %s is in water" % str(p))
			_check(p.x >= min_b and p.x <= max_x and p.y >= min_b and p.y <= max_y, "spawn pos %s out of bounds" % str(p))

	# 4. Trigger ambient spawner group spawn
	if cam != null:
		cam.global_position = Vector2(MissionGenerator.MAP_WIDTH * 0.5, MissionGenerator.MAP_HEIGHT * 0.5)
	var before_enemies := mw.enemies()
	var before_count := before_enemies.size()
	mw.phase = "station"
	mw._ambient_spawn_timer = 0.0
	mw._tick_ambient_spawner(6.5)
	var after_enemies := mw.enemies()
	var spawned_delta := after_enemies.size() - before_count
	_check(spawned_delta >= 2 and spawned_delta <= 3, "expected group of 2-3 enemies spawned, got %d" % spawned_delta)
	var final_cam_rect := mw.get_camera_world_rect(MissionGenerator.MAP_WIDTH * 0.5)
	for e in after_enemies:
		if before_enemies.has(e):
			continue
		var ep := e.global_position
		_check(not final_cam_rect.has_point(ep), "ambient enemy %s spawned inside camera rect %s" % [str(ep), str(final_cam_rect)])
		_check(not mw.is_pos_in_water(ep, 0.0), "ambient enemy %s spawned in water" % str(ep))

	mw.queue_free()
	await get_tree().process_frame

	if _failures.is_empty():
		print("VERIFY_SPAWNER PASS")
		get_tree().quit(0)
	else:
		print("VERIFY_SPAWNER FAILURES: %d" % _failures.size())
		get_tree().quit(1)
