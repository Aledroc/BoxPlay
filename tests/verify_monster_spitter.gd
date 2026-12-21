extends Node

var _failures: int = 0


func _assert(cond: bool, msg: String) -> void:
	if not cond:
		_failures += 1
		printerr("FAIL: " + msg)


func _ready() -> void:
	_test_spitter_stats()
	_test_wave_pool_gating()
	_test_spawn_monster()
	_test_spit_attack_and_cancel()
	if _failures == 0:
		print("PASS: verify_monster_spitter")
	else:
		printerr("FAILED verify_monster_spitter with %d errors" % _failures)
	get_tree().quit(0 if _failures == 0 else 1)


func _test_spitter_stats() -> void:
	var scene := preload("res://entities/spitter.tscn")
	var s := scene.instantiate() as SpitterEntity
	_assert(s != null, "spitter scene should instantiate SpitterEntity")
	if s == null:
		return
	add_child(s)
	_assert(s.monster_id == "spitter", "monster_id should be 'spitter'")
	_assert(s.is_in_group("spitters"), "spitter should be in group 'spitters'")
	var diff5 := MissionTypes.difficulty_by_index(4)
	s.apply_difficulty(diff5)
	_assert(s.max_health > 90.0, "spitter max_health should scale with difficulty 5 (got %f)" % s.max_health)
	_assert(s.speed > 20.0, "spitter speed should scale with difficulty 5 (got %f)" % s.speed)
	s.queue_free()


func _test_wave_pool_gating() -> void:
	var world := MissionWorld.new()
	for idx in range(4):
		var saw_spitter := false
		for _i in range(200):
			if world.pick_wave_monster_id(idx) == "spitter":
				saw_spitter = true
				break
		_assert(not saw_spitter, "spitter must NOT spawn on difficulty index %d" % idx)

	var saw_on_5 := false
	for _i in range(200):
		if world.pick_wave_monster_id(4) == "spitter":
			saw_on_5 = true
			break
	_assert(saw_on_5, "spitter MUST be able to spawn on difficulty index 4 (level 5)")
	world.free()


func _test_spawn_monster() -> void:
	var world := MissionWorld.new()
	world.entities = Node2D.new()
	world.add_child(world.entities)
	world.difficulty_index = 4
	var spawned := world.spawn_monster(Vector2(200.0, 200.0), "spitter")
	_assert(spawned is SpitterEntity, "spawn_monster('spitter') should return SpitterEntity")
	world.free()


func _test_spit_attack_and_cancel() -> void:
	var container := Node2D.new()
	add_child(container)

	var player := Node2D.new()
	player.position = Vector2(220.0, 0.0)
	player.add_to_group("players")
	container.add_child(player)

	var scene := preload("res://entities/spitter.tscn")
	var s := scene.instantiate() as SpitterEntity
	container.add_child(s)
	s.position = Vector2.ZERO
	s.current_target = player

	var fired_proj: Array = []
	s.acid_spat.connect(func(_sp, proj, _dir): fired_proj.append(proj))

	s.tick_spit(0.05)
	_assert(s.spit_state == "windup", "spitter should enter windup when player is within spit_range (got %s)" % s.spit_state)

	s.tick_spit(s.spit_windup + 0.05)
	_assert(s.spit_state == "cooldown", "spitter should enter cooldown after spitting (got %s)" % s.spit_state)
	_assert(s.spits_fired == 1, "spits_fired should be 1 (got %d)" % s.spits_fired)
	_assert(fired_proj.size() == 1 and fired_proj[0] is AcidProjectile, "acid_spat should emit an AcidProjectile")

	# Test cancellation on die() during windup
	var s2 := scene.instantiate() as SpitterEntity
	container.add_child(s2)
	s2.position = Vector2.ZERO
	s2.current_target = player
	var fired2: Array = []
	s2.acid_spat.connect(func(_sp, proj, _dir): fired2.append(proj))

	s2.tick_spit(0.05)
	_assert(s2.spit_state == "windup", "s2 should enter windup")
	s2.die()
	_assert(s2.spit_state == "cancelled", "spitter die() during windup should cancel spit (got %s)" % s2.spit_state)
	_assert(fired2.is_empty(), "cancelled spitter must not fire acid projectile")

	container.queue_free()
