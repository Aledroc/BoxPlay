extends Node2D

var _failed: int = 0


class MockWorld extends Node2D:
	var air_blocked: bool = false
	var strat_blocked: bool = false
	var spawned_strikes: Array[StrikeEffect] = []

	func is_air_support_blocked() -> bool:
		return air_blocked

	func is_stratagems_blocked() -> bool:
		return strat_blocked

	func spawn_strike(strike_id: String, caller_pos: Vector2, target_pos: Vector2) -> StrikeEffect:
		var fx := StrikeEffect.new()
		add_child(fx)
		fx.setup(strike_id, caller_pos, target_pos)
		spawned_strikes.append(fx)
		return fx


func _ready() -> void:
	_test_unique_combos()
	_test_no_air_support_blocks()
	_test_b52_single_use()
	_test_delay_before_damage()
	_test_napalm_damages_both_and_duration()
	_test_spooky_ignores_players()
	_test_artillery_aoe()

	if _failed > 0:
		print("AIRSTRIKE TESTS FAILED: %d" % _failed)
		get_tree().quit(1)
	else:
		print("ALL AIRSTRIKE TESTS PASSED")
		get_tree().quit(0)


func _assert(cond: bool, msg: String) -> void:
	if not cond:
		print("FAIL: %s" % msg)
		_failed += 1
	else:
		print("PASS: %s" % msg)


func _make_creature(pos: Vector2, group_name: String, max_hp: float = 200.0) -> CreatureBase:
	var c := CreatureBase.new()
	c.max_health = max_hp
	c.health = max_hp
	c.global_position = pos
	add_child(c)
	c.add_to_group(group_name)
	return c


func _cleanup_creature(c: CreatureBase, group_name: String) -> void:
	if is_instance_valid(c):
		c.remove_from_group(group_name)
		c.queue_free()


func _test_unique_combos() -> void:
	var seen: Dictionary = {}
	var dupes := 0
	for id in StratagemData.STRATAGEMS.keys():
		var def: Dictionary = StratagemData.STRATAGEMS[id]
		var combo_str := "".join(def.get("combo", []))
		if seen.has(combo_str):
			print("FAIL: Duplicate combo %s between %s and %s" % [combo_str, str(seen[combo_str]), str(id)])
			dupes += 1
		else:
			seen[combo_str] = id
	_assert(dupes == 0, "All stratagem combos are unique")


func _test_no_air_support_blocks() -> void:
	var w := MockWorld.new()
	add_child(w)
	w.air_blocked = true
	var ctrl := StratagemController.new()
	ctrl.configure(StratagemData.get_strike_ids())
	add_child(ctrl)

	var napalm_ok: bool = bool(ctrl.is_stratagem_available("napalm_f4", w).get("ok", false))
	var arty_ok: bool = bool(ctrl.is_stratagem_available("artillery_105", w).get("ok", false))
	var flare_ok: bool = bool(ctrl.is_stratagem_available("flare", w).get("ok", false))

	_assert(not napalm_ok, "no_air_support blocks napalm_f4")
	_assert(arty_ok, "no_air_support does NOT block artillery_105")
	_assert(flare_ok, "no_air_support does NOT block flare")

	ctrl.queue_free()
	w.queue_free()


func _test_b52_single_use() -> void:
	var w := MockWorld.new()
	add_child(w)
	var ctrl := StratagemController.new()
	ctrl.configure(["b52"])
	add_child(ctrl)

	ctrl.armed_stratagem_id = "b52"
	var first_throw: bool = ctrl.throw_beacon(Vector2(200, 0), null, w)
	var avail_after: bool = bool(ctrl.is_stratagem_available("b52", w).get("ok", false))
	ctrl.armed_stratagem_id = "b52"
	var second_throw: bool = ctrl.throw_beacon(Vector2(200, 0), null, w)

	_assert(first_throw, "B-52 first throw succeeds")
	_assert(not avail_after, "B-52 unavailable after 1 use")
	_assert(not second_throw, "B-52 second throw blocked")

	ctrl.queue_free()
	w.queue_free()


func _test_delay_before_damage() -> void:
	var w := MockWorld.new()
	add_child(w)
	var ctrl := StratagemController.new()
	ctrl.configure(["artillery_105"])
	add_child(ctrl)
	var enemy := _make_creature(Vector2(100, 0), "enemies", 500.0)

	ctrl.armed_stratagem_id = "artillery_105"
	ctrl.throw_beacon(Vector2(100, 0), null, w)
	ctrl.tick(2.0, w)
	_assert(w.spawned_strikes.is_empty(), "No strike spawned before delay elapses")
	_assert(is_equal_approx(enemy.health, 500.0), "No damage before delay elapses")

	ctrl.tick(2.5, w)
	_assert(w.spawned_strikes.size() == 1, "Strike spawned after delay elapses")

	_cleanup_creature(enemy, "enemies")
	ctrl.queue_free()
	w.queue_free()


func _test_napalm_damages_both_and_duration() -> void:
	var enemy := _make_creature(Vector2(100, 0), "enemies", 200.0)
	var player := _make_creature(Vector2(150, 0), "players", 200.0)
	var outsider := _make_creature(Vector2(100, 200), "enemies", 200.0)

	var fx := StrikeEffect.new()
	add_child(fx)
	fx.setup("napalm_f4", Vector2.ZERO, Vector2(200, 0))

	fx.tick_strike(1.0)
	_assert(enemy.health < 200.0, "Napalm damages enemy inside strip")
	_assert(player.health < 200.0, "Napalm damages player inside strip (friendly fire)")
	_assert(is_equal_approx(outsider.health, 200.0), "Napalm does not damage outside strip")

	_assert(enemy.is_burning() and enemy.has_node("ActorBurn"), "Napalm ignites enemy and attaches flames")
	_assert(not outsider.is_burning(), "Outside enemy stays unlit")
	enemy.position.y=130.
	var hp:=enemy.health
	enemy._update_statuses(.5)
	_assert(enemy.health<hp and enemy.is_burning(), "Burn follows enemy outside strip")
	enemy._update_statuses(DamageSystem.BURN_DURATION)
	_assert(not enemy.is_burning(), "Fire expires outside strip")
	for _i in 10:
		fx.tick_strike(1.0)
	_assert(not fx.is_finished, "Napalm still burning at 11s")
	fx.tick_strike(1.5)
	_assert(fx.is_finished, "Napalm finishes after 12s")

	_cleanup_creature(enemy, "enemies")
	_cleanup_creature(player, "players")
	_cleanup_creature(outsider, "enemies")


func _test_spooky_ignores_players() -> void:
	var enemy := _make_creature(Vector2(50, 0), "enemies", 200.0)
	var player := _make_creature(Vector2(20, 0), "players", 200.0)

	var fx := StrikeEffect.new()
	add_child(fx)
	fx.setup("ac47_spooky", Vector2.ZERO, Vector2.ZERO)

	for _i in 5:
		fx.tick_strike(0.35)

	_assert(enemy.health < 200.0, "Spooky hits enemy in radius")
	_assert(is_equal_approx(player.health, 200.0), "Spooky does not hit player")

	_cleanup_creature(enemy, "enemies")
	_cleanup_creature(player, "players")
	fx.queue_free()


func _test_artillery_aoe() -> void:
	var enemy := _make_creature(Vector2(0, 0), "enemies", 1000.0)
	var far_enemy := _make_creature(Vector2(900, 900), "enemies", 1000.0)

	var fx := StrikeEffect.new()
	add_child(fx)
	fx.setup("artillery_105", Vector2.ZERO, Vector2.ZERO)

	for _i in 20:
		fx.tick_strike(0.5)

	_assert(is_equal_approx(far_enemy.health, 1000.0), "Artillery does not damage far outside radius")
	_assert(fx._events_fired == StrikeEffect.ARTY_SHELL_COUNT, "Artillery fires all 8 shells")

	_cleanup_creature(enemy, "enemies")
	_cleanup_creature(far_enemy, "enemies")
	fx.queue_free()
