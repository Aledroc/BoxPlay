extends Node

var _failures: int = 0


class MockTarget extends Node2D:
	var hp: float = 100.0
	var is_dead: bool = false
	var last_knockback: Vector2 = Vector2.ZERO
	var hits: int = 0

	func take_damage(amount: float, _attacker: Node = null, knockback: Vector2 = Vector2.ZERO) -> void:
		hp -= amount
		last_knockback = knockback
		hits += 1
		if hp <= 0.0:
			is_dead = true


func _assert(cond: bool, msg: String) -> void:
	if not cond:
		_failures += 1
		printerr("FAIL: " + msg)


func _ready() -> void:
	_test_bomber_stats()
	_test_wave_pool_gating()
	_test_spawn_monster()
	_test_proximity_detonation()
	_test_death_detonation()
	if _failures == 0:
		print("PASS: verify_monster_bomber")
	else:
		printerr("FAILED verify_monster_bomber with %d errors" % _failures)
	get_tree().quit(0 if _failures == 0 else 1)


func _test_bomber_stats() -> void:
	var scene := preload("res://entities/bomber.tscn")
	var b := scene.instantiate() as BomberEntity
	_assert(b != null, "bomber scene should instantiate BomberEntity")
	if b == null:
		return
	add_child(b)
	_assert(b.monster_id == "bomber", "monster_id should be 'bomber'")
	_assert(b.is_in_group("bombers"), "bomber should be in group 'bombers'")
	var diff7 := MissionTypes.difficulty_by_index(6)
	b.apply_difficulty(diff7)
	_assert(b.max_health > BomberEntity.BASE_HEALTH_BOMBER, "bomber max_health should scale with difficulty 7 (got %f)" % b.max_health)
	_assert(b.speed > BomberEntity.BASE_SPEED_BOMBER, "bomber speed should scale with difficulty 7 (got %f)" % b.speed)
	_assert(b.explosion_damage > BomberEntity.BASE_EXPLOSION_DAMAGE, "bomber explosion_damage should scale with difficulty 7 (got %f)" % b.explosion_damage)
	b.queue_free()


func _test_wave_pool_gating() -> void:
	var world := MissionWorld.new()
	for idx in range(6):
		var saw_bomber := false
		for _i in range(250):
			if world.pick_wave_monster_id(idx) == "bomber":
				saw_bomber = true
				break
		_assert(not saw_bomber, "bomber must NOT spawn on difficulty index %d" % idx)

	var saw_on_7 := false
	for _i in range(250):
		if world.pick_wave_monster_id(6) == "bomber":
			saw_on_7 = true
			break
	_assert(saw_on_7, "bomber MUST be able to spawn on difficulty index 6 (level 7)")
	world.free()


func _test_spawn_monster() -> void:
	var world := MissionWorld.new()
	world.entities = Node2D.new()
	world.add_child(world.entities)
	world.difficulty_index = 6
	var spawned := world.spawn_monster(Vector2(200.0, 200.0), "bomber")
	_assert(spawned is BomberEntity, "spawn_monster('bomber') should return BomberEntity")
	world.free()


func _test_proximity_detonation() -> void:
	var container := Node2D.new()
	add_child(container)

	var player := MockTarget.new()
	player.position = Vector2(36.0, 0.0)
	player.add_to_group("players")
	container.add_child(player)

	var enemy := MockTarget.new()
	enemy.position = Vector2(-60.0, 0.0)
	enemy.add_to_group("enemies")
	container.add_child(enemy)

	var scene := preload("res://entities/bomber.tscn")
	var b := scene.instantiate() as BomberEntity
	container.add_child(b)
	b.position = Vector2.ZERO
	b.current_target = player

	var fuse_count: Array[int] = [0]
	var det_count: Array[int] = [0]
	b.fuse_started.connect(func(_bm): fuse_count[0] += 1)
	b.detonated.connect(func(_bm, _pos, _hits): det_count[0] += 1)

	b.tick_fuse(0.05)
	_assert(b.fuse_active, "bomber should activate fuse when player is inside DETONATE_TRIGGER_RADIUS")
	_assert(fuse_count[0] == 1, "fuse_started should emit once")

	b.tick_fuse(BomberEntity.FUSE_DURATION + 0.05)
	_assert(b.has_detonated, "bomber should detonate after fuse expires")
	_assert(det_count[0] == 1, "detonated signal should emit once")
	_assert(b.is_dead, "bomber should die after detonating")
	_assert(player.hp < 100.0, "player in blast radius should take damage")
	_assert(enemy.hp < 100.0, "enemy in blast radius should take damage")

	container.queue_free()


func _test_death_detonation() -> void:
	var container := Node2D.new()
	add_child(container)

	var enemy := MockTarget.new()
	enemy.position = Vector2(50.0, 0.0)
	enemy.add_to_group("zombies")
	container.add_child(enemy)

	var scene := preload("res://entities/bomber.tscn")
	var b := scene.instantiate() as BomberEntity
	container.add_child(b)
	b.position = Vector2.ZERO

	var det_count: Array[int] = [0]
	b.detonated.connect(func(_bm, _pos, _hits): det_count[0] += 1)

	b.take_damage(9999.0)
	_assert(b.has_detonated, "bomber should detonate on death")
	_assert(det_count[0] == 1, "detonated should fire once on death")
	var hits_after_death := enemy.hits
	_assert(hits_after_death >= 1 and enemy.hp < 100.0, "death blast should damage nearby enemy (hits=%d hp=%f)" % [hits_after_death, enemy.hp])

	b.detonate()
	_assert(det_count[0] == 1 and enemy.hits == hits_after_death, "second detonate() call must be a no-op (det=%d hits=%d)" % [det_count[0], enemy.hits])

	container.queue_free()
