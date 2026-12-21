extends Node2D

const QUEEN_SCENE: PackedScene = preload("res://entities/queen.tscn")

var _failures: int = 0


func _assert(cond: bool, msg: String) -> void:
	if not cond:
		push_error("FAIL: " + msg)
		_failures += 1


func _ready() -> void:
	_test_stats_and_difficulty()
	_test_minion_spawn_and_cap()
	_test_acid_burst()
	_test_death_brood()
	_test_mission_world_integration()

	if _failures == 0:
		print("PASS: verify_monster_queen")
		get_tree().quit(0)
	else:
		print("FAIL: verify_monster_queen (", _failures, " failures)")
		get_tree().quit(1)


func _test_stats_and_difficulty() -> void:
	var q := QUEEN_SCENE.instantiate() as QueenEntity
	_assert(q != null, "Queen scene must instantiate as QueenEntity")
	if not q:
		return
	add_child(q)
	_assert(q.monster_id == "queen", "monster_id should be 'queen'")
	_assert(q.is_in_group("queens"), "Queen should be in group 'queens'")
	_assert(is_equal_approx(q.max_health, QueenEntity.BASE_HEALTH_QUEEN), "Base HP mismatch")
	_assert(is_equal_approx(q.speed, QueenEntity.BASE_SPEED_QUEEN), "Base speed mismatch")
	_assert(is_equal_approx(q.attack_damage, QueenEntity.BASE_DAMAGE_QUEEN), "Base damage mismatch")

	var diff := MissionTypes.difficulty_by_index(8) # ГЕНЕРАЛ (level 9)
	q.apply_difficulty(diff)
	_assert(is_equal_approx(q.max_health, QueenEntity.BASE_HEALTH_QUEEN * float(diff.get("hp_mult", 1.0))), "Scaled HP mismatch")
	_assert(is_equal_approx(q.speed, QueenEntity.BASE_SPEED_QUEEN * float(diff.get("speed_mult", 1.0))), "Scaled speed mismatch")
	_assert(is_equal_approx(q.attack_damage, QueenEntity.BASE_DAMAGE_QUEEN * float(diff.get("damage_mult", 1.0))), "Scaled damage mismatch")
	q.queue_free()


func _test_minion_spawn_and_cap() -> void:
	var container := Node2D.new()
	add_child(container)
	var q := QUEEN_SCENE.instantiate() as QueenEntity
	container.add_child(q)
	var spawned_count := [0]
	q.minion_spawned.connect(func(_queen: Node2D, _minion: Node2D) -> void:
		spawned_count[0] += 1
	)

	var batch := q.spawn_minions(4)
	_assert(batch.size() == 4, "First batch should spawn 4 minions")
	_assert(spawned_count[0] == 4, "minion_spawned should emit 4 times")
	for m in batch:
		_assert(m is RunnerEntity, "Spawned minion should be RunnerEntity")

	var batch2 := q.spawn_minions(5)
	_assert(batch2.size() == QueenEntity.MAX_ACTIVE_MINIONS - 4, "Cap should limit active minions to MAX_ACTIVE_MINIONS")
	_assert(q.active_minions.size() == QueenEntity.MAX_ACTIVE_MINIONS, "active_minions should be at cap")

	var batch3 := q.spawn_minions(2)
	_assert(batch3.size() == 0, "Should not spawn past cap")
	container.queue_free()


func _test_acid_burst() -> void:
	var container := Node2D.new()
	add_child(container)
	var q := QUEEN_SCENE.instantiate() as QueenEntity
	container.add_child(q)
	q.global_position = Vector2(100, 100)
	var burst_count := [0]
	q.acid_burst_fired.connect(func(_queen: Node2D, count: int) -> void:
		burst_count[0] = count
	)

	var fired := q.fire_acid_burst(Vector2(260, 100))
	_assert(fired == QueenEntity.ACID_BURST_COUNT, "fire_acid_burst should spawn ACID_BURST_COUNT projectiles")
	_assert(burst_count[0] == QueenEntity.ACID_BURST_COUNT, "acid_burst_fired signal count mismatch")

	var acid_nodes := 0
	for c in container.get_children():
		if c is AcidProjectile:
			acid_nodes += 1
	_assert(acid_nodes == QueenEntity.ACID_BURST_COUNT, "Container should contain AcidProjectile nodes")
	container.queue_free()


func _test_death_brood() -> void:
	var container := Node2D.new()
	add_child(container)
	var q := QUEEN_SCENE.instantiate() as QueenEntity
	container.add_child(q)
	var brood_count := [0]
	q.death_brood_released.connect(func(_queen: Node2D, count: int) -> void:
		brood_count[0] = count
	)

	q.die()
	_assert(brood_count[0] == QueenEntity.DEATH_BROOD_COUNT, "die() should release DEATH_BROOD_COUNT minions")
	_assert(q.is_dead, "Queen should be marked dead after die()")
	container.queue_free()


func _test_mission_world_integration() -> void:
	var world := MissionWorld.new()
	world.entities = Node2D.new()
	add_child(world.entities)

	var q1 := world.spawn_queen(Vector2(50, 50))
	_assert(q1 is QueenEntity, "spawn_queen should return QueenEntity")
	var q2 := world.spawn_monster(Vector2(80, 50), "queen")
	_assert(q2 is QueenEntity, "spawn_monster('queen') should return QueenEntity")

	for d in range(8):
		for _i in range(200):
			var picked := world.pick_wave_monster_id(d)
			if picked == "queen":
				_assert(false, "queen must not spawn at difficulty index " + str(d))
				break

	var found_8 := false
	var found_9 := false
	for _i in range(500):
		if world.pick_wave_monster_id(8) == "queen":
			found_8 = true
			break
	for _i in range(500):
		if world.pick_wave_monster_id(9) == "queen":
			found_9 = true
			break
	_assert(found_8, "queen should appear in wave pool at difficulty index 8")
	_assert(found_9, "queen should appear in wave pool at difficulty index 9")

	world.entities.queue_free()
	world.free()
