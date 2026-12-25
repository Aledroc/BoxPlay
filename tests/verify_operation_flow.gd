extends Node2D

## Checks the whole chain of one operation: the lobby rolls the operations on
## the island map, the host picks one, the squad readies up and the mission
## starts with the seed of the picked operation.

const LOBBY_SCENE = preload("res://world/lobby_world.tscn")

var _failed: bool = false


func _check(cond: bool, msg: String) -> void:
	if not cond:
		_failed = true
		push_error("ASSERTION FAILED: " + msg)


func _ready() -> void:
	print("--- VERIFYING OPERATION FLOW (LOBBY -> MISSION) ---")
	call_deferred("_run_tests")


func _run_tests() -> void:
	var lobby := LOBBY_SCENE.instantiate() as LobbyWorld
	_check(lobby != null, "Failed to instantiate res://world/lobby_world.tscn")
	if lobby == null:
		get_tree().quit(1)
		return
	add_child(lobby)
	await get_tree().process_frame
	# The mission replaces the running scene, the test scene must survive it.
	get_tree().current_scene = null

	# 1. The host rolls the operations on the island map.
	lobby._open_operation_list()
	await get_tree().process_frame
	_check(lobby._operation_options.size() == LobbyWorld.OPERATION_OPTION_COUNT,
		"The host must roll %d operations, got %d"
			% [LobbyWorld.OPERATION_OPTION_COUNT, lobby._operation_options.size()])
	_check(lobby._operation_screen.visible, "The island map must be on the screen")
	_check(lobby._operation_screen.operation_rows.size() == LobbyWorld.OPERATION_OPTION_COUNT,
		"Every rolled operation must be a row on the map")

	# 2. The host picks one of them.
	lobby._on_operation_picked(1)
	await get_tree().process_frame
	_check(lobby._selected_operation == 1, "The picked operation must be remembered")
	_check(lobby._operation_screen.selected_index == 1,
		"The island map must highlight the picked operation")

	# 3. The radio console opens the weapon pick.
	lobby._open_loadout_phase()
	await get_tree().process_frame
	_check(lobby._operation_screen.is_host, "The host owns the operation screen")
	_check(lobby._operation_screen._ready_button.visible,
		"The loadout phase must show the ready button")
	_check(lobby._operation_screen.roster_box.get_child_count() >= 1,
		"The loadout phase must list the squad")

	# 4. The player picks his weapons and readies up: the run starts.
	var picked: Dictionary = lobby._operation_options[1]
	var picked_seed := int(picked.get("seed", 0))
	var picked_diff := int(picked.get("difficulty", 0))
	lobby._on_operation_loadout_changed(["shotgun", "pistol", "grenade"])
	lobby._on_operation_ready_changed(true)
	await get_tree().process_frame
	await get_tree().process_frame

	_check(lobby._local_ready, "The local player must be ready")
	var nm := get_node("/root/NetworkManager")
	_check(bool(nm.operation_ready.get(1, false)),
		"The readiness must reach the network manager")
	lobby._on_operation_start_requested(1)
	await get_tree().process_frame
	await get_tree().process_frame

	# 5. The mission is running with the seed of the picked operation.
	var mission := get_tree().current_scene as MissionWorld
	_check(mission != null, "The mission must be the running scene after everybody is ready")
	if mission:
		_check(mission.mission_seed == picked_seed,
			"The mission must run the picked operation (seed %d != %d)"
				% [mission.mission_seed, picked_seed])
		_check(mission.difficulty_index == picked_diff,
			"The mission must use the picked difficulty")
		_check(mission.local_loadout.size() == 3,
			"The mission must equip the loadout of the player, got %d" % mission.local_loadout.size())
		_check(mission.plan.get("stations", []).size() >= int(MissionTypes.difficulty_by_index(picked_diff).get("objectives_min", MissionGenerator.MIN_STATIONS)),
			"The mission must build its stations")
		print("[PASS] The operation chain verified (map -> pick -> loadout -> ready -> mission)")

	if _failed:
		printerr("\n>>> OPERATION FLOW TESTS FAILED! <<<")
		get_tree().quit(1)
		return

	print("\n--- ALL OPERATION FLOW TESTS PASSED ---")
	get_tree().quit(0)
