extends Node2D

var _failed: bool = false


func _check(cond: bool, msg: String) -> void:
	if not cond:
		_failed = true
		push_error("ASSERTION FAILED: " + msg)


func _ready() -> void:
	print("--- VERIFYING DIFFICULTY TABLE (C1) ---")
	call_deferred("_run_tests")


func _run_tests() -> void:
	_verify_structure()
	_verify_monotonicity()
	_verify_monster_pools()
	_verify_generator_integration()

	if _failed:
		printerr("\n>>> DIFFICULTY TABLE TESTS FAILED! <<<")
		get_tree().quit(1)
		return

	print("\n--- ALL DIFFICULTY TABLE TESTS PASSED ---")
	get_tree().quit(0)


func _verify_structure() -> void:
	_check(MissionTypes.DIFFICULTIES.size() == 10,
		"Expected 10 difficulty levels, got %d" % MissionTypes.DIFFICULTIES.size())
	var titles: Array[String] = []
	for i in range(MissionTypes.DIFFICULTIES.size()):
		var d: Dictionary = MissionTypes.DIFFICULTIES[i]
		_check(int(d.get("level", -1)) == i + 1,
			"Level at index %d should be %d, got %s" % [i, i + 1, str(d.get("level", -1))])
		var t := str(d.get("title", ""))
		_check(not t.is_empty(), "Difficulty %d has empty title" % (i + 1))
		_check(not titles.has(t), "Duplicate difficulty title: " + t)
		titles.append(t)
	print("[PASS] Structure verified (10 levels, unique titles)")


func _verify_monotonicity() -> void:
	var inc_keys := [
		"hp_mult", "speed_mult", "damage_mult", "enemy_mult",
		"max_alive", "patrol_count", "alarm_wave_size",
		"xp_mult", "night_chance", "min_objective_dist"
	]
	var dec_keys := ["spawn_interval", "time_mult"]
	for i in range(1, MissionTypes.DIFFICULTIES.size()):
		var prev: Dictionary = MissionTypes.DIFFICULTIES[i - 1]
		var curr: Dictionary = MissionTypes.DIFFICULTIES[i]
		for k in inc_keys:
			_check(float(curr.get(k, -1.0)) >= float(prev.get(k, -1.0)),
				"Key '%s' decreased from lvl %d (%s) to lvl %d (%s)" % [
					k, i, str(prev.get(k)), i + 1, str(curr.get(k))
				])
		for k in dec_keys:
			_check(float(curr.get(k, 999.0)) <= float(prev.get(k, 999.0)),
				"Key '%s' increased from lvl %d (%s) to lvl %d (%s)" % [
					k, i, str(prev.get(k)), i + 1, str(curr.get(k))
				])
	print("[PASS] Monotonicity verified")


func _verify_monster_pools() -> void:
	_check(MissionTypes.is_monster_unlocked("zombie", 0), "zombie must be unlocked at lvl 1")
	_check(MissionTypes.is_monster_unlocked("devil", 0), "devil must be unlocked at lvl 1")
	_check(not MissionTypes.is_monster_unlocked("runner", 1), "runner must NOT be unlocked at lvl 2")
	_check(MissionTypes.is_monster_unlocked("runner", 2), "runner must be unlocked at lvl 3")
	_check(not MissionTypes.is_monster_unlocked("screamer", 3), "screamer must NOT be unlocked at lvl 4")
	_check(MissionTypes.is_monster_unlocked("screamer", 4), "screamer must be unlocked at lvl 5")
	_check(MissionTypes.is_monster_unlocked("spitter", 4), "spitter must be unlocked at lvl 5")
	_check(not MissionTypes.is_monster_unlocked("swamper", 5), "swamper must NOT be unlocked at lvl 6")
	_check(MissionTypes.is_monster_unlocked("swamper", 6), "swamper must be unlocked at lvl 7")
	_check(MissionTypes.is_monster_unlocked("bomber", 6), "bomber must be unlocked at lvl 7")
	_check(not MissionTypes.is_monster_unlocked("tank", 7), "tank must NOT be unlocked at lvl 8")
	_check(MissionTypes.is_monster_unlocked("tank", 8), "tank must be unlocked at lvl 9")
	_check(MissionTypes.is_monster_unlocked("queen", 8), "queen must be unlocked at lvl 9")

	var pool10 := MissionTypes.enemy_pool_for_difficulty(9)
	_check(pool10.size() == 9, "Expected 9 monsters at lvl 10, got %d" % pool10.size())
	for mid in pool10:
		var title := MissionTypes.monster_title(str(mid))
		_check(not title.is_empty() and title != str(mid),
			"Monster '%s' missing Russian title" % str(mid))
	print("[PASS] Monster pools and titles verified")


func _verify_generator_integration() -> void:
	var plan1 := MissionGenerator.generate(42, 0)
	var d1 := MissionTypes.difficulty_by_index(0)
	var c1 := int(plan1.get("station_count", -1))
	_check(c1 >= int(d1["objectives_min"]) and c1 <= int(d1["objectives_max"]),
		"Lvl 1 station_count %d out of [%d..%d]" % [c1, int(d1["objectives_min"]), int(d1["objectives_max"])])
	_check(plan1.has("enemy_pool") and plan1.has("xp_mult") and plan1.has("is_night"),
		"Lvl 1 plan missing enemy_pool / xp_mult / is_night")
	_check((plan1.get("enemy_pool", []) as Array).size() == 2, "Lvl 1 enemy_pool should have 2 entries")

	var plan10 := MissionGenerator.generate(42, 9)
	var d10 := MissionTypes.difficulty_by_index(9)
	var c10 := int(plan10.get("station_count", -1))
	_check(c10 >= int(d10["objectives_min"]) and c10 <= int(d10["objectives_max"]),
		"Lvl 10 station_count %d out of [%d..%d]" % [c10, int(d10["objectives_min"]), int(d10["objectives_max"])])
	_check((plan10.get("enemy_pool", []) as Array).size() == 9, "Lvl 10 enemy_pool should have 9 entries")
	_check(float(plan10.get("xp_mult", 0.0)) > float(plan1.get("xp_mult", 0.0)),
		"Lvl 10 xp_mult should exceed lvl 1 xp_mult")
	print("[PASS] Generator integration verified")
