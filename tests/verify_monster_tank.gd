extends Node

var _failures: int = 0


class MockAttacker extends Node:
	var armor_piercing: int = 0
	var is_explosive: bool = false
	var is_fire: bool = false


class MockPlayer extends Node2D:
	var hp: float = 200.0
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
	_test_tank_stats()
	_test_wave_pool_gating()
	_test_spawn_monster()
	_test_armor_reduction_and_piercing()
	_test_charge_mechanic()
	if _failures == 0:
		print("PASS: verify_monster_tank")
	else:
		printerr("FAILED verify_monster_tank with %d errors" % _failures)
	get_tree().quit(0 if _failures == 0 else 1)


func _test_tank_stats() -> void:
	var scene := preload("res://entities/tank.tscn")
	var t := scene.instantiate() as TankEntity
	_assert(t != null, "tank scene should instantiate TankEntity")
	if t == null:
		return
	add_child(t)
	_assert(t.monster_id == "tank", "monster_id should be 'tank'")
	_assert(t.is_in_group("tanks"), "tank should be in group 'tanks'")
	_assert(t.armor_level == 3, "tank armor_level should be 3")
	var diff9 := MissionTypes.difficulty_by_index(8)
	t.apply_difficulty(diff9)
	_assert(t.max_health > TankEntity.BASE_HEALTH_TANK, "tank max_health should scale with difficulty 9 (got %f)" % t.max_health)
	_assert(t.attack_damage > TankEntity.BASE_DAMAGE_TANK, "tank attack_damage should scale with difficulty 9 (got %f)" % t.attack_damage)
	t.queue_free()


func _test_wave_pool_gating() -> void:
	var world := MissionWorld.new()
	for idx in range(8):
		var saw_tank := false
		for _i in range(250):
			if world.pick_wave_monster_id(idx) == "tank":
				saw_tank = true
				break
		_assert(not saw_tank, "tank must NOT spawn on difficulty index %d" % idx)

	var saw_on_9 := false
	for _i in range(250):
		if world.pick_wave_monster_id(8) == "tank":
			saw_on_9 = true
			break
	_assert(saw_on_9, "tank MUST be able to spawn on difficulty index 8 (level 9)")
	world.free()


func _test_spawn_monster() -> void:
	var world := MissionWorld.new()
	world.entities = Node2D.new()
	world.add_child(world.entities)
	world.difficulty_index = 8
	var spawned := world.spawn_monster(Vector2(200.0, 200.0), "tank")
	_assert(spawned is TankEntity, "spawn_monster('tank') should return TankEntity")
	world.free()


func _test_armor_reduction_and_piercing() -> void:
	var scene := preload("res://entities/tank.tscn")
	var t := scene.instantiate() as TankEntity
	add_child(t)
	var deflected_count: Array[int] = [0]
	t.armor_deflected.connect(func(_tk, _raw, _final): deflected_count[0] += 1)

	var hp_before := t.health
	t.take_damage(20.0, null, Vector2.ZERO)
	_assert(deflected_count[0] == 1, "light damage should emit armor_deflected")
	_assert(is_equal_approx(hp_before - t.health, 5.0), "light damage 20 should reduce to 5 (got %f)" % (hp_before - t.health))

	hp_before = t.health
	t.take_damage(100.0, null, Vector2.ZERO)
	_assert(deflected_count[0] == 1, "heavy damage >= 75 should NOT emit armor_deflected")
	_assert(is_equal_approx(hp_before - t.health, 100.0), "heavy damage 100 should deal full damage (got %f)" % (hp_before - t.health))

	var ap_attacker := MockAttacker.new()
	ap_attacker.armor_piercing = 3
	add_child(ap_attacker)
	hp_before = t.health
	t.take_damage(20.0, ap_attacker, Vector2.ZERO)
	_assert(deflected_count[0] == 1, "armor_piercing >= 3 should pierce armor")
	_assert(is_equal_approx(hp_before - t.health, 20.0), "piercing damage 20 should deal full damage (got %f)" % (hp_before - t.health))

	ap_attacker.queue_free()
	t.queue_free()


func _test_charge_mechanic() -> void:
	var container := Node2D.new()
	add_child(container)

	var player := MockPlayer.new()
	player.position = Vector2(140.0, 0.0)
	player.add_to_group("players")
	container.add_child(player)

	var scene := preload("res://entities/tank.tscn")
	var t := scene.instantiate() as TankEntity
	container.add_child(t)
	t.position = Vector2.ZERO
	t.current_target = player

	var started_count: Array[int] = [0]
	var impact_count: Array[int] = [0]
	t.charge_started.connect(func(_tk, _dir): started_count[0] += 1)
	t.charge_impact.connect(func(_tk, _target, _dmg): impact_count[0] += 1)

	t.tick_charge(0.05)
	_assert(t.is_charging, "tank should start charging when player is at 140px")
	_assert(started_count[0] == 1, "charge_started should emit once")

	player.position = Vector2(20.0, 0.0)
	t.tick_charge(0.05)
	_assert(impact_count[0] == 1, "charge_impact should emit when player is inside CHARGE_HIT_RADIUS")
	_assert(not t.is_charging, "tank should stop charging after impact")
	_assert(player.hp < 200.0 and player.last_knockback.length() > 0.0, "player should take charge damage and knockback")

	container.queue_free()
