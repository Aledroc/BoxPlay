extends Node2D

const WORLD_SCENE = preload("res://world/world.tscn")
const ROOM_PATHS: Array[String] = [
	"res://world/rooms/room_0001.tscn",
	"res://world/rooms/room_0002.tscn",
	"res://world/rooms/room_0003.tscn"
]

var _failed: bool = false


func _check(cond: bool, msg: String) -> void:
	if not cond:
		_failed = true
		push_error("ASSERTION FAILED: " + msg)


func _ready() -> void:
	print("--- VERIFYING PLAYER SPAWN & RESPAWN SAFETY ---")
	call_deferred("_run_tests")


func _run_tests() -> void:
	await _test_four_player_initial_spawns()
	await _test_wave_resurrection_near_wall()
	await _test_deathmatch_respawn_blocked_spawn()

	for child in get_children():
		if is_instance_valid(child):
			child.free()
	await get_tree().process_frame

	if _failed:
		printerr("\n>>> PLAYER SPAWN SAFETY TESTS FAILED! <<<")
		get_tree().quit(1)
		return

	print("\n--- ALL PLAYER SPAWN SAFETY TESTS PASSED ---")
	get_tree().quit(0)


func _assert_all_players_safe(world: WorldScene, room_label: String, min_dist: float = 28.0) -> void:
	var room := world.current_room
	_check(room != null, "%s: current_room is null" % room_label)
	var bounds := room.get_playable_bounds()
	_check(world.players.size() == 4, "%s: expected 4 players, got %d" % [room_label, world.players.size()])

	for i in range(world.players.size()):
		var p := world.players[i]
		_check(is_instance_valid(p) and not p.is_dead, "%s: P%d invalid or dead" % [room_label, i + 1])
		_check(bounds.has_point(p.global_position), "%s: P%d out of playable bounds at %s (bounds=%s)" % [room_label, p.player_index, str(p.global_position), str(bounds)])
		_check(room.is_point_clear_of_walls(p.global_position, 12.5), "%s: P%d overlaps wall at %s" % [room_label, p.player_index, str(p.global_position)])

		for j in range(i + 1, world.players.size()):
			var q := world.players[j]
			var dist := p.global_position.distance_to(q.global_position)
			_check(dist >= min_dist, "%s: P%d & P%d too close (%.2f < %.2f) at %s / %s" % [room_label, p.player_index, q.player_index, dist, min_dist, str(p.global_position), str(q.global_position)])


func _test_four_player_initial_spawns() -> void:
	for r_path in ROOM_PATHS:
		var room_scene := load(r_path) as PackedScene
		_check(room_scene != null, "Failed to load room: " + r_path)
		if has_node("/root/GameManager"):
			var gm = get_node("/root/GameManager")
			gm.game_mode = GameManager.GameMode.COOP
			gm.player_count = 4

		var world := WORLD_SCENE.instantiate() as WorldScene
		_check(world != null, "Failed to instantiate WorldScene for " + r_path)
		if not world:
			return
		add_child(world)
		world.setup_world(room_scene, 4)
		await get_tree().process_frame

		_assert_all_players_safe(world, "Initial 4P (%s)" % r_path.get_file())

		world.free()
		await get_tree().process_frame

	print("[PASS] 4-player initial spawns across rooms are inside bounds, clear of walls, and separated")


func _test_wave_resurrection_near_wall() -> void:
	var room_scene := load(ROOM_PATHS[0]) as PackedScene
	if has_node("/root/GameManager"):
		var gm = get_node("/root/GameManager")
		gm.game_mode = GameManager.GameMode.COOP
		gm.player_count = 4

	var world := WORLD_SCENE.instantiate() as WorldScene
	_check(world != null, "Failed to instantiate WorldScene for resurrection test")
	if not world:
		return
	add_child(world)
	world.setup_world(room_scene, 4)
	await get_tree().process_frame

	# Move P1 right against the left wall / corner, and mark P2..P4 dead
	var p1 := world.players[0]
	p1.global_position = Vector2(46.0, 112.0)
	for i in range(1, 4):
		var dead_p := world.players[i]
		dead_p.is_dead = true
		dead_p.health = 0.0

	world._resurrect_downed_players()
	await get_tree().process_frame

	_assert_all_players_safe(world, "Wave Resurrection near wall")

	world.free()
	await get_tree().process_frame
	print("[PASS] Wave resurrection of 3 downed players near wall keeps all 4 safe and separated")


func _test_deathmatch_respawn_blocked_spawn() -> void:
	var room_scene := load(ROOM_PATHS[0]) as PackedScene
	if has_node("/root/GameManager"):
		var gm = get_node("/root/GameManager")
		gm.game_mode = GameManager.GameMode.DEATHMATCH
		gm.player_count = 4

	var world := WORLD_SCENE.instantiate() as WorldScene
	_check(world != null, "Failed to instantiate WorldScene for DeathMatch test")
	if not world:
		return
	world.kill_limit = 10
	add_child(world)
	world.setup_world(room_scene, 4)
	await get_tree().process_frame

	# Place P2 directly on P1's preferred room spawn point
	var p1 := world.players[0]
	var p2 := world.players[1]
	var p1_spawn := world.current_room.get_player_spawn_position(1)
	p2.global_position = p1_spawn
	p1.is_dead = true
	p1.health = 0.0

	world._respawn_player(p1)
	await get_tree().process_frame

	_assert_all_players_safe(world, "DeathMatch Respawn on blocked spot")

	world.free()
	await get_tree().process_frame
	print("[PASS] DeathMatch respawn avoids player blocking spawn point and walls")
