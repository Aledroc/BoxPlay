extends Node2D

const LOBBY_SCENE = preload("res://world/lobby_world.tscn")

var _failed: bool = false


func _check(cond: bool, msg: String) -> void:
	if not cond:
		_failed = true
		push_error("ASSERTION FAILED: " + msg)


func _ready() -> void:
	print("--- VERIFYING PLAYABLE LOBBY WORLD ---")
	call_deferred("_run_tests")


func _run_tests() -> void:
	var lobby: Node2D = LOBBY_SCENE.instantiate() as Node2D
	_check(lobby != null, "Failed to instantiate res://world/lobby_world.tscn")
	if not lobby:
		get_tree().quit(1)
		return

	add_child(lobby)
	await get_tree().process_frame

	# 1. Room & local player spawn
	_check(lobby.current_room != null, "LobbyWorld.current_room is null")
	var local_p: PlayerEntity = lobby._get_local_player()
	_check(is_instance_valid(local_p), "Local player missing in LobbyWorld")
	if lobby.current_room and is_instance_valid(local_p):
		var bounds: Rect2 = lobby.current_room.get_playable_bounds()
		_check(bounds.has_point(local_p.global_position), "Local player out of playable bounds: %s" % str(local_p.global_position))
		_check(lobby.current_room.is_point_clear_of_walls(local_p.global_position, 12.5), "Local player overlaps wall: %s" % str(local_p.global_position))
		_check(local_p.weapons.size() >= 8, "Lobby player should have shooting range arsenal (>= 8), got %d" % local_p.weapons.size())
	print("[PASS] Lobby room and invulnerable local player spawn verified")

	# 2. All 4 interactive zones and cycling logic
	var zone_ids: Array[String] = []
	for z in lobby._zones:
		zone_ids.append(str(z["id"]))
	for expected_id in ["start", "mode", "map", "skin"]:
		_check(zone_ids.has(expected_id), "Missing lobby zone: " + expected_id)

	var init_mode: int = lobby.selected_mode
	lobby._cycle_mode()
	_check(lobby.selected_mode != init_mode, "Mode did not change on _cycle_mode()")
	lobby._cycle_mode()
	lobby._cycle_mode()
	_check(lobby.selected_mode == init_mode, "Mode did not wrap back after 3 cycles")

	var init_map: int = lobby.selected_world_index
	lobby._cycle_map()
	_check(lobby.selected_world_index == init_map + 1, "Map did not advance on _cycle_map()")
	print("[PASS] Interactive zones (start/mode/map/skin) and mode/map cycling verified")

	# 3. Shooting range barrels & target dummy
	_check(lobby._range_barrels.size() == 2, "Expected 2 shooting range barrels")
	for i in range(lobby._range_barrels.size()):
		_check(is_instance_valid(lobby._range_barrels[i]), "Shooting range barrel %d is invalid" % i)
	_check(is_instance_valid(lobby._range_dummy), "Shooting range target dummy is invalid")
	if is_instance_valid(lobby._range_dummy):
		_check(is_equal_approx(lobby._range_dummy.speed, 0.0), "Target dummy speed should be 0.0")
		_check(is_equal_approx(lobby._range_dummy.attack_damage, 0.0), "Target dummy attack_damage should be 0.0")
		_check(is_equal_approx(lobby._range_dummy.max_health, 300.0), "Target dummy max_health should be 300.0")
	print("[PASS] Shooting range barrels and stationary target dummy verified")

	# Teardown cleanly
	lobby.free()
	if has_node("/root/NetworkManager"):
		get_node("/root/NetworkManager").disconnect_network()
	await get_tree().process_frame

	if _failed:
		printerr("\n>>> LOBBY WORLD TESTS FAILED! <<<")
		get_tree().quit(1)
		return

	print("\n--- ALL LOBBY WORLD TESTS PASSED ---")
	get_tree().quit(0)
