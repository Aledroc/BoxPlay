extends Node

var _failures: int = 0


func _ready() -> void:
	_test_armor_penetration_table()
	_test_weakspots_and_bypass()
	_test_creature_integration_and_statuses()

	if _failures > 0:
		printerr("DAMAGE SYSTEM CHECKS FAILED: %d failures" % _failures)
		get_tree().quit(1)
	else:
		print("ALL DAMAGE SYSTEM CHECKS PASSED")
		get_tree().quit(0)


func _expect(cond: bool, msg: String) -> void:
	if not cond:
		_failures += 1
		printerr("FAIL: " + msg)


func _test_armor_penetration_table() -> void:
	# pen 1 vs armor 3 -> ricochet, 0 damage
	var r1: Dictionary = DamageSystem.resolve_hit(100.0, 1, 3, DamageSystem.TYPE_BALLISTIC, DamageSystem.ZONE_BODY, false, Vector2.RIGHT, Vector2.LEFT)
	_expect(StringName(r1.outcome) == DamageSystem.OUTCOME_RICOCHET, "pen 1 vs armor 3 outcome should be ricochet")
	_expect(is_zero_approx(float(r1.final_damage)), "pen 1 vs armor 3 should deal 0 damage")
	_expect(bool(r1.ricochet), "pen 1 vs armor 3 should set ricochet=true")
	_expect((r1.ricochet_dir as Vector2).length() > 0.9, "ricochet_dir should be normalized non-zero")

	# pen 2 vs armor 3 -> glancing, 25% damage
	var r2: Dictionary = DamageSystem.resolve_hit(100.0, 2, 3)
	_expect(StringName(r2.outcome) == DamageSystem.OUTCOME_GLANCING, "pen 2 vs armor 3 outcome should be glancing")
	_expect(is_equal_approx(float(r2.final_damage), 25.0), "pen 2 vs armor 3 should deal 25 damage")
	_expect(not bool(r2.ricochet), "pen 2 vs armor 3 should not ricochet")

	# pen 3 vs armor 3 -> stop, 100% damage
	var r3: Dictionary = DamageSystem.resolve_hit(100.0, 3, 3, DamageSystem.TYPE_BALLISTIC, DamageSystem.ZONE_BODY, true)
	_expect(StringName(r3.outcome) == DamageSystem.OUTCOME_STOP, "pen 3 vs armor 3 outcome should be stop")
	_expect(is_equal_approx(float(r3.final_damage), 100.0), "pen 3 vs armor 3 should deal 100 damage")
	_expect(not bool(r3.pierced), "pen 3 vs armor 3 should stop even with pierce=true")

	# pen 4 vs armor 3 with pierce=true -> penetrate, 100% damage, pierced=true
	var r4: Dictionary = DamageSystem.resolve_hit(100.0, 4, 3, DamageSystem.TYPE_BALLISTIC, DamageSystem.ZONE_BODY, true)
	_expect(StringName(r4.outcome) == DamageSystem.OUTCOME_PENETRATE, "pen 4 vs armor 3 outcome should be penetrate")
	_expect(is_equal_approx(float(r4.final_damage), 100.0), "pen 4 vs armor 3 should deal 100 damage")
	_expect(bool(r4.pierced), "pen 4 vs armor 3 with pierce=true should set pierced=true")


func _test_weakspots_and_bypass() -> void:
	# Headshot game multiplier x1.4
	var rh: Dictionary = DamageSystem.resolve_hit(40.0, 2, 1, DamageSystem.TYPE_BALLISTIC, DamageSystem.ZONE_HEAD)
	_expect(is_equal_approx(float(rh.final_damage), 56.0), "headshot should apply x1.4 multiplier")

	# Fire and chemical bypass fortified armor (4)
	var rf: Dictionary = DamageSystem.resolve_hit(50.0, 0, 4, DamageSystem.TYPE_FIRE)
	_expect(StringName(rf.outcome) == DamageSystem.OUTCOME_BYPASS, "fire should bypass armor")
	_expect(is_equal_approx(float(rf.final_damage), 50.0), "fire should deal full damage vs armor 4")

	var rc: Dictionary = DamageSystem.resolve_hit(30.0, 0, 4, DamageSystem.TYPE_CHEMICAL)
	_expect(StringName(rc.outcome) == DamageSystem.OUTCOME_BYPASS, "chemical should bypass armor")
	_expect(is_equal_approx(float(rc.final_damage), 30.0), "chemical should deal full damage vs armor 4")


func _test_creature_integration_and_statuses() -> void:
	var c := CreatureBase.new()
	c.max_health = 200.0
	c.armor_class = 3
	c.head_armor_class = 1
	c.has_weak_back = true
	c.has_glowing_blisters = true
	c.facing_direction = Vector2.RIGHT
	add_child(c)

	var ricochet_count := [0]
	var glance_count := [0]
	var blister_count := [0]
	c.armor_ricocheted.connect(func(_a, _p, _ea, _dir): ricochet_count[0] += 1)
	c.armor_glanced.connect(func(_a, _raw, _fin, _ea): glance_count[0] += 1)
	c.blister_exploded.connect(func(_a, _pos): blister_count[0] += 1)

	# pen 1 vs armor 3 -> ricochet, 0 dmg
	var hit_ric: Dictionary = DamageSystem.make_hit(40.0, 1, DamageSystem.TYPE_BALLISTIC, null, DamageSystem.ZONE_BODY, Vector2.LEFT)
	var res_ric: Dictionary = c.take_damage_info(hit_ric)
	_expect(bool(res_ric.ricochet), "creature pen 1 vs armor 3 should ricochet")
	_expect(is_equal_approx(c.health, 200.0), "creature HP should stay 200 after ricochet")
	_expect(ricochet_count[0] == 1, "armor_ricocheted signal should emit once")

	# pen 2 vs armor 3 -> glancing, 25% dmg (10)
	var hit_gl: Dictionary = DamageSystem.make_hit(40.0, 2, DamageSystem.TYPE_BALLISTIC, null, DamageSystem.ZONE_BODY, Vector2.LEFT)
	c.take_damage_info(hit_gl)
	_expect(is_equal_approx(c.health, 190.0), "creature HP should drop by 10 on glancing hit")
	_expect(glance_count[0] == 1, "armor_glanced signal should emit once")

	# head hit: head_armor_class = 1, pen 1 -> 100% * 1.4 = 56
	var hit_head: Dictionary = DamageSystem.make_hit(40.0, 1, DamageSystem.TYPE_BALLISTIC, null, DamageSystem.ZONE_HEAD)
	c.take_damage_info(hit_head)
	_expect(is_equal_approx(c.health, 134.0), "head hit should bypass body armor and apply x1.4 (56 dmg)")

	# auto back hit: hit_direction matches facing_direction (Vector2.RIGHT) -> armor 3-2=1
	var hit_back: Dictionary = DamageSystem.make_hit(20.0, 1, DamageSystem.TYPE_BALLISTIC, null, &"", Vector2.RIGHT)
	c.take_damage_info(hit_back)
	_expect(is_equal_approx(c.health, 114.0), "back hit should use armor 3-2=1 and deal full 20 dmg")

	# blister hit -> armor 0 + blister_exploded signal
	var hit_blister: Dictionary = DamageSystem.make_hit(10.0, 0, DamageSystem.TYPE_BALLISTIC, null, DamageSystem.ZONE_BLISTER)
	var res_blister: Dictionary = c.take_damage_info(hit_blister)
	_expect(bool(res_blister.blister_triggered), "blister hit should trigger blister_triggered")
	_expect(blister_count[0] == 1, "blister_exploded signal should emit once")
	_expect(is_equal_approx(c.health, 104.0), "blister hit should deal full 10 dmg")

	# statuses: slow, stun, burn, poison + heal block
	c.apply_status(DamageSystem.STATUS_SLOW)
	_expect(is_equal_approx(c.get_status_speed_mult(), 0.5), "slow status should return 0.5 speed mult")

	c.apply_status(DamageSystem.STATUS_STUN)
	_expect(c.is_stunned(), "stun status should set is_stunned()")

	c.apply_status(DamageSystem.STATUS_POISON)
	_expect(c.is_poisoned(), "poison status should set is_poisoned()")
	var hp_before_heal: float = c.health
	c.heal(50.0)
	_expect(is_equal_approx(c.health, hp_before_heal), "poison should block heal()")

	c.apply_status(DamageSystem.STATUS_BURN)
	_expect(c.is_burning(), "burn status should set is_burning()")
	# tick 1.0s: burn (8) + poison (4) = 12 dmg
	c._update_statuses(1.0)
	_expect(is_equal_approx(c.health, hp_before_heal - 12.0), "burn+poison should deal 12 dmg per second")

	c.queue_free()
