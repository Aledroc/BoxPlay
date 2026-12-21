extends Node

const RUNNER_SCENE := preload("res://entities/runner.tscn")
const ZOMBIE_SCENE := preload("res://entities/zombie.tscn")
const MISSION_WORLD_SCRIPT := preload("res://world/missions/mission_world.gd")

var failures: Array[String] = []


func _ready() -> void:
	_test_runner_stats()
	_test_runner_difficulty_scaling()
	_test_pool_gating_and_spawn()

	if failures.is_empty():
		print("PASS: verify_monster_runner")
		get_tree().quit(0)
	else:
		for f in failures:
			push_error("FAIL: " + f)
		print("FAIL: verify_monster_runner (%d failures)" % failures.size())
		get_tree().quit(1)


func _check(cond: bool, msg: String) -> void:
	if not cond:
		failures.append(msg)


func _test_runner_stats() -> void:
	var runner := RUNNER_SCENE.instantiate() as RunnerEntity
	var zombie := ZOMBIE_SCENE.instantiate() as ZombieEntity
	_check(runner != null, "runner.tscn should instantiate as RunnerEntity")
	_check(zombie != null, "zombie.tscn should instantiate as ZombieEntity")
	if not runner or not zombie:
		return

	add_child(runner)
	add_child(zombie)

	_check(runner is CreatureBase, "RunnerEntity must extend CreatureBase")
	_check(runner.monster_id == "runner", "runner.monster_id should be 'runner'")
	_check(runner.is_in_group("runners"), "runner should be in 'runners' group")
	_check(runner.is_in_group("enemies"), "runner should be in 'enemies' group")
	_check(runner.speed > zombie.speed, "runner.speed (%.2f) should exceed zombie.speed (%.2f)" % [runner.speed, zombie.speed])
	_check(runner.max_health < zombie.max_health, "runner.max_health (%.2f) should be lower than zombie.max_health (%.2f)" % [runner.max_health, zombie.max_health])

	runner.queue_free()
	zombie.queue_free()


func _test_runner_difficulty_scaling() -> void:
	var runner := RUNNER_SCENE.instantiate() as RunnerEntity
	add_child(runner)
	var base_hp := runner.max_health
	var base_speed := runner.speed
	var diff3 := MissionTypes.difficulty_by_index(2) # СЕРЖАНТ (lvl 3)
	runner.apply_difficulty(diff3)
	_check(is_equal_approx(runner.max_health, base_hp * float(diff3["hp_mult"])), "runner hp should scale by diff3 hp_mult")
	_check(is_equal_approx(runner.speed, base_speed * float(diff3["speed_mult"])), "runner speed should scale by diff3 speed_mult")
	runner.queue_free()


func _test_pool_gating_and_spawn() -> void:
	var world := Node2D.new()
	world.set_script(MISSION_WORLD_SCRIPT)
	var ents := Node2D.new()
	ents.name = "Entities"
	world.add_child(ents)
	world.entities = ents

	# Difficulty 1 & 2: runner must NEVER be picked
	for d_idx in [0, 1]:
		var saw_runner := false
		for _i in range(100):
			if world.pick_wave_monster_id(d_idx) == "runner":
				saw_runner = true
				break
		_check(not saw_runner, "runner must not appear at difficulty_index=%d" % d_idx)

	# Difficulty 3 (СЕРЖАНТ): runner must be pickable
	var saw_runner_lvl3 := false
	for _i in range(100):
		if world.pick_wave_monster_id(2) == "runner":
			saw_runner_lvl3 = true
			break
	_check(saw_runner_lvl3, "runner should appear at difficulty_index=2 (СЕРЖАНТ)")

	# spawn_monster("runner") returns RunnerEntity
	world.difficulty_index = 2
	var spawned: Node2D = world.spawn_monster(Vector2(100, 100), "runner")
	_check(spawned is RunnerEntity, "spawn_monster('runner') should return RunnerEntity")
	if spawned:
		_check(spawned.is_in_group("runners"), "spawned runner should be in 'runners' group")
		_check(spawned.is_in_group("enemies"), "spawned runner should be in 'enemies' group")
		spawned.queue_free()

	world.free()
