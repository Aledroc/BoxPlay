extends Node2D

const MISSION_SCENE = preload("res://world/missions/mission_world.tscn")

var _failed: bool = false


func _check(cond: bool, msg: String) -> void:
	if not cond:
		_failed = true
		push_error("ASSERTION FAILED: " + msg)


func _ready() -> void:
	print("--- VERIFYING OPERATION TIMER & COMMAND RECALL (E1) ---")
	call_deferred("_run_tests")


func _run_tests() -> void:
	# Test 1: Expiration -> Command Recall -> Landed -> Departed (failed)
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

	_check(is_equal_approx(mission.operation_time_remaining, 2400.0),
		"Initial operation_time_remaining must be 2400.0, got %.2f" % mission.operation_time_remaining)
	_check(not mission.command_recall_triggered,
		"Initial command_recall_triggered must be false")

	mission.phase = "station"
	mission._tick_operation_timer(1.5)
	_check(is_equal_approx(mission.operation_time_remaining, 2398.5),
		"After 1.5s tick, operation_time_remaining must be 2398.5, got %.2f" % mission.operation_time_remaining)

	mission._status_timer = 0.0
	mission._update_hud(1.0)
	_check(mission._hud != null and mission._hud.timer_label.visible,
		"HUD timer_label must be visible during operation")
	_check(mission._hud != null and mission._hud.timer_label.text.contains("39:59"),
		"HUD timer_label must show 39:59, got %s" % (mission._hud.timer_label.text if mission._hud else "null"))

	mission._tick_operation_timer(2400.0)
	_check(mission.command_recall_triggered, "Command Recall must trigger at 0:00")
	_check(mission.phase == "extraction", "Command Recall must set phase='extraction', got %s" % mission.phase)
	_check(mission.extraction_state == "holding", "Command Recall must set extraction_state='holding', got %s" % mission.extraction_state)
	_check(is_equal_approx(mission.extraction_timer, 120.0),
		"Command Recall must set extraction_timer=120.0, got %.2f" % mission.extraction_timer)

	mission._tick_extraction(121.0)
	_check(mission.extraction_state == "landed", "After 121s hold, extraction_state must be 'landed', got %s" % mission.extraction_state)
	_check(is_equal_approx(mission.extraction_timer, 30.0),
		"After landing, extraction_timer must be 30.0, got %.2f" % mission.extraction_timer)

	for p in mission.get_alive_players():
		p.global_position = mission.extract_pos + Vector2(900.0, 900.0)
	# Keep the fixture alive instead of changing scenes to the debrief.
	mission.is_game_over = true
	mission._tick_extraction(31.0)
	_check(mission.extraction_state == "departed", "After 31s landed without players, extraction_state must be 'departed', got %s" % mission.extraction_state)
	_check(mission._finished, "Mission must be finished after helicopter departs")

	get_tree().paused = false
	mission.queue_free()
	await get_tree().process_frame

	# Test 2: Player reaches extraction before departure -> extracted
	var mission2 := MISSION_SCENE.instantiate() as MissionWorld
	mission2.mission_seed = 42
	mission2.difficulty_index = 0
	add_child(mission2)
	await get_tree().process_frame
	await get_tree().process_frame

	mission2.phase = "station"
	mission2.trigger_command_recall()
	mission2._tick_extraction(121.0)
	for p in mission2.get_alive_players():
		p.global_position = mission2.extract_pos
	mission2.is_game_over = true
	mission2._tick_extraction(0.1)
	_check(mission2._finished, "Mission must finish when player boards landed recall helicopter")
	_check(mission2.extraction_state == "landed", "Extraction state must stay 'landed' on successful extraction, got %s" % mission2.extraction_state)

	mission2.queue_free()
	await get_tree().process_frame

	if _failed:
		printerr("\n>>> OPERATION TIMER TESTS FAILED! <<<")
		get_tree().quit(1)
		return

	print("PASS: verify_operation_timer")
	get_tree().quit(0)
