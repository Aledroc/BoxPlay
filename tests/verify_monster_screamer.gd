extends Node

const SCREAMER_SCENE := preload("res://entities/screamer.tscn")
const MISSION_WORLD_SCRIPT := preload("res://world/missions/mission_world.gd")

var failures: Array[String] = []


func _ready() -> void:
	_test_screamer_stats_and_scaling()
	_test_pool_gating_and_spawn()
	_test_scream_triggers_wave()
	_test_kill_cancels_scream()

	if failures.is_empty():
		print("PASS: verify_monster_screamer")
		get_tree().quit(0)
	else:
		for f in failures:
			push_error("FAIL: " + f)
		print("FAIL: verify_monster_screamer (%d failures)" % failures.size())
		get_tree().quit(1)


func _check(cond: bool, msg: String) -> void:
	if not cond:
		failures.append(msg)


func _make_mock_world() -> Node2D:
	var world := Node2D.new()
	world.set_script(MISSION_WORLD_SCRIPT)
	var ents := Node2D.new()
	ents.name = "Entities"
	world.add_child(ents)
	world.entities = ents
	add_child(world)
	return world


func _test_screamer_stats_and_scaling() -> void:
	var screamer := SCREAMER_SCENE.instantiate() as ScreamerEntity
	_check(screamer != null, "screamer.tscn should instantiate as ScreamerEntity")
	if not screamer:
		return

	add_child(screamer)
	_check(screamer is CreatureBase, "ScreamerEntity must extend CreatureBase")
	_check(screamer.monster_id == "screamer", "screamer.monster_id should be 'screamer'")
	_check(screamer.is_in_group("screamers"), "screamer should be in 'screamers' group")
	_check(screamer.is_in_group("enemies"), "screamer should be in 'enemies' group")

	var base_hp := screamer.max_health
	var base_speed := screamer.speed
	var diff5 := MissionTypes.difficulty_by_index(4) # КАПИТАН (lvl 5)
	screamer.apply_difficulty(diff5)
	_check(is_equal_approx(screamer.max_health, base_hp * float(diff5["hp_mult"])), "screamer hp should scale by diff5 hp_mult")
	_check(is_equal_approx(screamer.speed, base_speed * float(diff5["speed_mult"])), "screamer speed should scale by diff5 speed_mult")
	screamer.queue_free()


func _test_pool_gating_and_spawn() -> void:
	var world := _make_mock_world()

	# Difficulty 1..4: screamer must NEVER be picked
	for d_idx in [0, 1, 2, 3]:
		var saw_screamer := false
		for _i in range(100):
			if world.pick_wave_monster_id(d_idx) == "screamer":
				saw_screamer = true
				break
		_check(not saw_screamer, "screamer must not appear at difficulty_index=%d" % d_idx)

	# Difficulty 5 (КАПИТАН): screamer must be pickable
	var saw_screamer_lvl5 := false
	for _i in range(100):
		if world.pick_wave_monster_id(4) == "screamer":
			saw_screamer_lvl5 = true
			break
	_check(saw_screamer_lvl5, "screamer should appear at difficulty_index=4 (КАПИТАН)")

	world.difficulty_index = 4
	var spawned: Node2D = world.spawn_monster(Vector2(120, 120), "screamer")
	_check(spawned is ScreamerEntity, "spawn_monster('screamer') should return ScreamerEntity")
	if spawned:
		_check(spawned.is_in_group("screamers"), "spawned screamer should be in 'screamers' group")
		spawned.queue_free()
	world.queue_free()


func _test_scream_triggers_wave() -> void:
	var world := _make_mock_world()
	world.difficulty_index = 4
	var s: ScreamerEntity = world.spawn_screamer(Vector2(0, 0))
	var dummy_player := Node2D.new()
	dummy_player.global_position = Vector2(100, 0)
	add_child(dummy_player)
	s.current_target = dummy_player

	var started := [false]
	var completed := [false]
	s.scream_started.connect(func(_n: Node2D) -> void: started[0] = true)
	s.scream_completed.connect(func(_n: Node2D, _p: Vector2) -> void: completed[0] = true)

	var waves_before: int = world._pending_alarm_waves.size()
	s.tick_scream(0.1)
	_check(started[0], "scream_started should fire when player is within detect radius")
	_check(s.scream_state == "screaming", "screamer should enter 'screaming' state")

	s.tick_scream(s.scream_duration + 0.1)
	_check(completed[0], "scream_completed should fire after scream_duration")
	_check(world._pending_alarm_waves.size() == waves_before + 1, "completed scream should queue 1 alarm wave")

	dummy_player.queue_free()
	world.queue_free()


func _test_kill_cancels_scream() -> void:
	var world := _make_mock_world()
	world.difficulty_index = 4
	var s: ScreamerEntity = world.spawn_screamer(Vector2(0, 0))
	var dummy_player := Node2D.new()
	dummy_player.global_position = Vector2(100, 0)
	add_child(dummy_player)
	s.current_target = dummy_player

	var completed := [false]
	s.scream_completed.connect(func(_n: Node2D, _p: Vector2) -> void: completed[0] = true)

	var waves_before: int = world._pending_alarm_waves.size()
	s.tick_scream(0.1)
	_check(s.scream_state == "screaming", "screamer should start screaming before being killed")

	s.take_damage(9999.0)
	s.tick_scream(s.scream_duration + 1.0)
	_check(s.scream_state == "cancelled", "killing screamer should cancel its scream")
	_check(not completed[0], "killed screamer must not emit scream_completed")
	_check(world._pending_alarm_waves.size() == waves_before, "killed screamer must not queue any alarm wave")

	dummy_player.queue_free()
	world.queue_free()
