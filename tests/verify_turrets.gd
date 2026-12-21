extends Node2D

## Headless verification for E7: Defensive stratagems (5 turrets + sandbag barricade).

var failures: Array[String] = []


class MockWorld extends Node2D:
	var spawned_turrets: Array[Dictionary] = []
	var phase: String = "station"
	var extraction_state: String = "idle"
	var players: Array = []

	func is_stratagems_blocked() -> bool:
		return false

	func is_air_support_blocked() -> bool:
		return false

	func spawn_turret_stratagem(turret_id: String, pos: Vector2) -> TurretBase:
		var t := TurretBase.new()
		add_child(t)
		t.global_position = pos
		t.setup(turret_id)
		spawned_turrets.append({"id": turret_id, "pos": pos, "node": t})
		return t


func _check(cond: bool, msg: String) -> void:
	if not cond:
		failures.append(msg)
		push_error("FAIL: " + msg)
	else:
		print("PASS: " + msg)


func _make_dummy_creature(pos: Vector2, hp_val: float, group_name: String) -> CreatureBase:
	var c := CreatureBase.new()
	c.max_health = hp_val
	c.health = hp_val
	c.global_position = pos
	c.add_to_group(group_name)
	add_child(c)
	return c


func _cleanup_creature(c: CreatureBase) -> void:
	if is_instance_valid(c):
		c.remove_from_group("enemies")
		c.remove_from_group("players")
		c.queue_free()


func _ready() -> void:
	_test_stratagem_data()
	_test_stratagem_spawn_and_drop_damage()
	_test_turret_m60_and_friendly_fire()
	_test_turret_flamer_cone_and_burn()
	_test_turret_mortar_aoe_friendly_fire()
	_test_turret_rocket_targets_heavy()
	_test_barricade_sandbags()

	if failures.is_empty():
		print("ALL TURRET TESTS PASSED")
		get_tree().quit(0)
	else:
		print("TURRET TESTS FAILED: %d" % failures.size())
		get_tree().quit(1)


func _test_stratagem_data() -> void:
	var ids := StratagemData.get_turret_ids()
	_check(ids.size() == 6, "get_turret_ids returns 6 entries")
	var seen_combos: Dictionary = {}
	for id in StratagemData.STRATAGEMS.keys():
		var def := StratagemData.get_stratagem(id)
		var combo_str := StratagemData.format_combo(def.get("combo", []))
		_check(not seen_combos.has(combo_str), "Unique combo for %s (%s)" % [id, combo_str])
		seen_combos[combo_str] = id
	for id in ids:
		var def := StratagemData.get_stratagem(id)
		_check(str(def.get("category", "")) == "turret", "%s has category 'turret'" % id)


func _test_stratagem_spawn_and_drop_damage() -> void:
	var w := MockWorld.new()
	add_child(w)
	var victim := _make_dummy_creature(Vector2(100, 100), 200.0, "enemies")
	var ctrl := StratagemController.new()
	add_child(ctrl)
	ctrl.configure(["turret_m60"])

	ctrl.set_menu_open(true, w)
	for d in ["D", "U", "R", "R", "U"]:
		ctrl.push_direction(d, w)
	_check(ctrl.armed_stratagem_id == "turret_m60", "turret_m60 armed by combo")
	var thrown := ctrl.throw_beacon(Vector2(100, 100), null, w)
	_check(thrown, "turret_m60 beacon thrown")
	ctrl.tick(4.0, w)
	_check(w.spawned_turrets.size() == 1 and str(w.spawned_turrets[0]["id"]) == "turret_m60", "turret_m60 spawned after delay")
	_check(victim.health < 200.0, "turret capsule drop deals damage")

	_cleanup_creature(victim)
	ctrl.queue_free()
	w.queue_free()


func _test_turret_m60_and_friendly_fire() -> void:
	var t := TurretBase.new()
	add_child(t)
	t.global_position = Vector2(0, 0)
	t.setup("turret_m60")
	t.aim_angle = 0.0

	var ally := _make_dummy_creature(Vector2(100, 0), 100.0, "players")
	var enemy := _make_dummy_creature(Vector2(220, 0), 100.0, "enemies")

	t.tick_turret(0.2)
	_check(t.ammo == 299, "M60 consumes ammo on fire (%d)" % t.ammo)
	_check(ally.health < 100.0, "M60 hits ally on line of fire (friendly fire)")
	_check(t.friendly_hits == 1, "M60 records friendly hit")

	_cleanup_creature(ally)
	# Move enemy closer and verify enemy hit
	t.tick_turret(0.2)
	_check(enemy.health < 100.0, "M60 damages enemy once line is clear")

	_cleanup_creature(enemy)
	t.queue_free()


func _test_turret_flamer_cone_and_burn() -> void:
	var t := TurretBase.new()
	add_child(t)
	t.global_position = Vector2(0, 0)
	t.setup("turret_flamer")
	t.aim_angle = 0.0

	var enemy := _make_dummy_creature(Vector2(120, 10), 100.0, "enemies")
	t.tick_turret(0.2)
	var hp_after_hit: float = enemy.health
	_check(hp_after_hit < 100.0, "Flamer damages enemy in cone")
	t._tick_burns(1.0)
	_check(enemy.health < hp_after_hit, "Flamer applies burn DoT")

	_cleanup_creature(enemy)
	t.queue_free()


func _test_turret_mortar_aoe_friendly_fire() -> void:
	var t := TurretBase.new()
	add_child(t)
	t.global_position = Vector2(0, 0)
	t.setup("turret_mortar")
	t.aim_angle = 0.0

	var enemy := _make_dummy_creature(Vector2(300, 0), 150.0, "enemies")
	var ally := _make_dummy_creature(Vector2(340, 20), 150.0, "players")

	t.tick_turret(0.2)
	_check(t._pending_shells.size() == 1, "Mortar launches pending shell")
	t.tick_turret(1.2)
	_check(enemy.health < 150.0, "Mortar AoE damages enemy")
	_check(ally.health < 150.0, "Mortar AoE damages ally in blast radius")

	_cleanup_creature(enemy)
	_cleanup_creature(ally)
	t.queue_free()


func _test_turret_rocket_targets_heavy() -> void:
	var t := TurretBase.new()
	add_child(t)
	t.global_position = Vector2(0, 0)
	t.setup("turret_rocket")

	var small := _make_dummy_creature(Vector2(120, 0), 50.0, "enemies")
	var heavy := _make_dummy_creature(Vector2(280, 0), 500.0, "enemies")

	var picked := t._find_target()
	_check(picked == heavy, "Rocket turret prioritizes heavy enemy by max_hp")

	_cleanup_creature(small)
	_cleanup_creature(heavy)
	t.queue_free()


func _test_barricade_sandbags() -> void:
	var t := TurretBase.new()
	add_child(t)
	t.global_position = Vector2(0, 0)
	t.setup("barricade_sandbags")

	_check(t.is_barricade, "barricade_sandbags is marked as barricade")
	_check(t.get_node_or_null("CollisionShape2D") != null, "barricade has CollisionShape2D")
	var destroyed_flag := [false]
	t.destroyed.connect(func(_id: String) -> void: destroyed_flag[0] = true)
	t.tick_turret(0.5)
	_check(t.shots_fired == 0, "barricade does not fire")
	t.take_damage(500.0)
	_check(destroyed_flag[0] and t.is_destroyed, "barricade is destroyed at 0 HP")
