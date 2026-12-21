extends Node

const FAIL_PREFIX := "FAIL: "
var _failures: int = 0


func _assert(cond: bool, msg: String) -> void:
	if not cond:
		_failures += 1
		push_error(FAIL_PREFIX + msg)
		print(FAIL_PREFIX + msg)


func _ready() -> void:
	_test_modifier_definitions()
	_test_roll_determinism_and_rules()
	_test_reward_bonus()
	_test_hud_banner_and_minimap()
	if _failures == 0:
		print("ALL MISSION MODIFIER TESTS PASSED")
		get_tree().quit(0)
	else:
		print("MISSION MODIFIER TESTS FAILED: %d" % _failures)
		get_tree().quit(1)


func _test_modifier_definitions() -> void:
	_assert(MissionModifiers.MODIFIERS.size() == 14, "Expected 14 modifiers, got %d" % MissionModifiers.MODIFIERS.size())
	var seen_ids := {}
	for m in MissionModifiers.MODIFIERS:
		var id := str(m.get("id", ""))
		_assert(not id.is_empty(), "Modifier has empty id")
		_assert(not seen_ids.has(id), "Duplicate modifier id: " + id)
		seen_ids[id] = true
		_assert(not str(m.get("badge", "")).is_empty(), "Missing badge for " + id)
		_assert(not str(m.get("title", "")).is_empty(), "Missing title for " + id)
		_assert(not str(m.get("desc", "")).is_empty(), "Missing desc for " + id)
		_assert(int(m.get("min_difficulty", 0)) >= 1 and int(m.get("min_difficulty", 0)) <= 10, "Bad min_difficulty for " + id)
	_assert(not MissionModifiers.are_compatible("monsoon", "dry_season"), "monsoon and dry_season must be incompatible")
	_assert(not MissionModifiers.are_compatible("rice_fog", "night_op"), "rice_fog and night_op must be incompatible")
	_assert(not MissionModifiers.are_compatible("jammer", "no_air_support"), "jammer and no_air_support must be incompatible")
	_assert(MissionModifiers.are_compatible("monsoon", "rice_fog"), "monsoon and rice_fog should be compatible")


func _test_roll_determinism_and_rules() -> void:
	for diff in range(1, 11):
		for seed_val in range(100):
			var rng_a := RandomNumberGenerator.new()
			rng_a.seed = seed_val * 97 + diff
			var res_a := MissionModifiers.roll_for_station(diff, rng_a)

			var rng_b := RandomNumberGenerator.new()
			rng_b.seed = seed_val * 97 + diff
			var res_b := MissionModifiers.roll_for_station(diff, rng_b)

			_assert(res_a.size() == res_b.size(), "Non-deterministic modifier count")
			_assert(res_a.size() >= 0 and res_a.size() <= 2, "Modifier count out of 0..2 range")
			for i in res_a.size():
				_assert(str(res_a[i]["id"]) == str(res_b[i]["id"]), "Non-deterministic modifier id")
				_assert(int(res_a[i]["min_difficulty"]) <= diff, "Modifier %s rolled below min_difficulty on diff %d" % [res_a[i]["id"], diff])
				for j in range(i + 1, res_a.size()):
					_assert(MissionModifiers.are_compatible(str(res_a[i]["id"]), str(res_a[j]["id"])),
						"Incompatible pair rolled: %s + %s" % [res_a[i]["id"], res_a[j]["id"]])


func _test_reward_bonus() -> void:
	var b0 := MissionModifiers.compute_reward_bonus([])
	_assert(is_equal_approx(float(b0["xp_mult"]), 1.0) and int(b0["bonus_samples"]) == 0, "0 mods bonus mismatch")
	var b1 := MissionModifiers.compute_reward_bonus([MissionModifiers.get_by_id("monsoon")])
	_assert(is_equal_approx(float(b1["xp_mult"]), 1.15) and int(b1["bonus_samples"]) == 1, "1 mod bonus mismatch")
	var b2 := MissionModifiers.compute_reward_bonus([MissionModifiers.get_by_id("monsoon"), MissionModifiers.get_by_id("rice_fog")])
	_assert(is_equal_approx(float(b2["xp_mult"]), 1.30) and int(b2["bonus_samples"]) == 2, "2 mods bonus mismatch")


func _test_hud_banner_and_minimap() -> void:
	var hud := MissionHud.new()
	add_child(hud)
	var sample_mods: Array = [MissionModifiers.get_by_id("monsoon")]
	hud.show_modifier_banner(sample_mods)
	_assert(hud._modifier_banner != null and hud._modifier_banner.visible, "Modifier banner should be visible after show_modifier_banner")
	hud._process(3.1)
	_assert(not hud._modifier_banner.visible, "Modifier banner should hide after 3s")

	# Verify minimap accepts mod_revealed / mod_badges without error
	var objs: Array[Dictionary] = [{
		"pos": Vector2(400, 400),
		"codename": "АЛЬФА",
		"done": false,
		"active": true,
		"mod_revealed": true,
		"mod_badges": ["МУС", "ТУМ"],
	}]
	var p_pos: Array[Vector2] = [Vector2(400, 400)]
	var e_pos: Array[Vector2] = []
	hud.update_minimap(Vector2(4800, 4800), p_pos, objs, Vector2(100, 100), false, e_pos)
	hud.queue_free()
