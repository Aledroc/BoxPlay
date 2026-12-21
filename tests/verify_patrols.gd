extends Node2D

const MISSION_WORLD_SCENE: PackedScene = preload("res://world/missions/mission_world.tscn")

var _failed: int = 0


func _assert(cond: bool, msg: String) -> void:
	if not cond:
		_failed += 1
		printerr("FAIL: " + msg)
	else:
		print("PASS: " + msg)


func _ready() -> void:
	call_deferred("_run")


func _run() -> void:
	# 1. Difficulty table patrol_count & alarm_wave_size
	var prev_patrol := 0
	var prev_wave := 0
	var table_ok := MissionTypes.DIFFICULTIES.size() == 10
	for i in range(MissionTypes.DIFFICULTIES.size()):
		var d: Dictionary = MissionTypes.DIFFICULTIES[i]
		if not d.has("patrol_count") or not d.has("alarm_wave_size"):
			table_ok = false
			break
		var pc := int(d["patrol_count"])
		var ws := int(d["alarm_wave_size"])
		if pc < 10 or pc > 30 or ws < 10 or ws > 25:
			table_ok = false
			break
		if pc < prev_patrol or ws < prev_wave:
			table_ok = false
			break
		prev_patrol = pc
		prev_wave = ws
	_assert(table_ok, "DIFFICULTIES has valid patrol_count (10..30) and alarm_wave_size (10..25)")

	# 2. Instantiate MissionWorld
	var world := MISSION_WORLD_SCENE.instantiate() as MissionWorld
	world.mission_seed = 4242
	world.difficulty_index = 0
	add_child(world)
	await get_tree().physics_frame
	await get_tree().physics_frame

	_assert(world.patrol_groups_spawned == 10, "patrol_groups_spawned == 10 on diff 0 (got %d)" % world.patrol_groups_spawned)

	var patrolling_zombies: Array[ZombieEntity] = []
	var leaders: Array[ZombieEntity] = []
	for z in get_tree().get_nodes_in_group("zombies"):
		if z is ZombieEntity:
			var ze := z as ZombieEntity
			if ze.is_patrolling and ze.patrol_waypoints.size() >= 2:
				patrolling_zombies.append(ze)
				if ze.is_alarm_leader:
					leaders.append(ze)
	_assert(patrolling_zombies.size() >= 20, "spawned >= 20 patrolling zombies (got %d)" % patrolling_zombies.size())
	_assert(leaders.size() == 10, "spawned 10 patrol alarm leaders (got %d)" % leaders.size())

	if leaders.size() < 2:
		get_tree().quit(1)
		return

	# 3. Patrol movement along waypoints
	var mover: ZombieEntity = patrolling_zombies[0]
	var start_pos := mover.global_position
	mover.current_target = null
	mover.patrol_detect_radius = 10.0
	mover._physics_process(0.1)
	_assert(mover.global_position.distance_to(start_pos) > 0.1, "patrolling zombie moves along waypoints")

	# 4. Alarm cancellation when leader is killed before alarm completes
	var leader_cancel: ZombieEntity = leaders[0]
	var players := get_tree().get_nodes_in_group("players")
	var player: Node2D = players[0] if not players.is_empty() else null
	if player:
		player.global_position = leader_cancel.global_position + Vector2(50.0, 0.0)
	leader_cancel.current_target = player
	leader_cancel.patrol_detect_radius = 280.0
	leader_cancel.alert_patrol(true)
	_assert(leader_cancel.alarm_state == "calling", "leader enters calling state on alert")
	leader_cancel.die()
	_assert(leader_cancel.alarm_state == "cancelled", "killing calling leader cancels alarm")
	_assert(world._pending_alarm_waves.is_empty(), "cancelled alarm queues no pending wave")

	# 5. Alarm trigger queues reinforcement wave after delay
	var leader_trigger: ZombieEntity = leaders[1]
	leader_trigger.alarm_delay = 0.5
	leader_trigger.alert_patrol(true)
	_assert(leader_trigger.alarm_state == "calling", "second leader enters calling state")
	leader_trigger._tick_patrol_and_alarm(0.7)
	_assert(leader_trigger.alarm_state == "triggered", "alarm triggers after alarm_delay")
	_assert(world._pending_alarm_waves.size() == 1, "triggered alarm adds 1 pending wave")
	world._tick_patrol_alarms(8.1)
	_assert(world.alarm_waves_triggered == 1, "alarm_waves_triggered == 1 after 8s delay")
	_assert(world._wave_queue.size() >= 10, "alarm wave queued >= 10 enemies (got %d)" % world._wave_queue.size())

	world.queue_free()
	await get_tree().process_frame
	if _failed > 0:
		printerr("verify_patrols FAILED (%d)" % _failed)
		get_tree().quit(1)
	else:
		print("verify_patrols OK")
		get_tree().quit(0)
