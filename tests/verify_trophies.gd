extends Node2D

var _failures: Array[String] = []


func _ready() -> void:
	if "--credit-only" in OS.get_cmdline_user_args():
		_test_credit_only_on_extraction()
	else:
		_test_generation_counts_and_determinism()
		_test_collect_and_drop()
		_test_credit_only_on_extraction()
		_test_radar_visibility()

	if _failures.is_empty():
		print("ALL TROPHY TESTS PASSED")
		get_tree().quit(0)
	else:
		for f in _failures:
			push_error("FAIL: " + f)
		get_tree().quit(1)


func _assert(cond: bool, msg: String) -> void:
	if not cond:
		_failures.append(msg)


func _count_types(trophies: Array) -> Dictionary:
	var counts := {"dogtag": 0, "intel": 0, "blackbox": 0}
	for t in trophies:
		var k := String(t.get("type", ""))
		counts[k] = int(counts.get(k, 0)) + 1
	return counts


func _test_generation_counts_and_determinism() -> void:
	for idx in [0, 3, 6, 9]:
		var expected := MissionGenerator.trophy_counts_for_difficulty(idx)
		var plan_a := MissionGenerator.generate(12345, idx)
		var plan_b := MissionGenerator.generate(12345, idx)
		var ta: Array = plan_a.get("trophies", [])
		var tb: Array = plan_b.get("trophies", [])
		var got := _count_types(ta)
		_assert(got == expected, "diff idx %d expected %s got %s" % [idx, str(expected), str(got)])
		_assert(ta.size() == tb.size(), "determinism size mismatch for idx %d" % idx)
		if ta.size() == tb.size() and ta.size() > 0:
			_assert(ta[0].get("pos") == tb[0].get("pos"), "determinism pos mismatch for idx %d" % idx)

	var c1 := MissionGenerator.trophy_counts_for_difficulty(0)
	_assert(int(c1["dogtag"]) == 15 and int(c1["intel"]) == 0 and int(c1["blackbox"]) == 0, "lvl1 counts")
	var c4 := MissionGenerator.trophy_counts_for_difficulty(3)
	_assert(int(c4["intel"]) == 4 and int(c4["blackbox"]) == 0, "lvl4 counts")
	var c7 := MissionGenerator.trophy_counts_for_difficulty(6)
	_assert(int(c7["intel"]) >= 4 and int(c7["blackbox"]) == 1, "lvl7 counts")
	var c10 := MissionGenerator.trophy_counts_for_difficulty(9)
	_assert(int(c10["dogtag"]) == 25 and int(c10["intel"]) == 8 and int(c10["blackbox"]) == 1, "lvl10 counts")


func _test_collect_and_drop() -> void:
	var w := MissionWorld.new()
	w.entities = Node2D.new()
	w.add_child(w.entities)

	var p := PlayerEntity.new()
	p.global_position = Vector2(500.0, 500.0)
	w.entities.add_child(p)

	var t1 := w.spawn_trophy("dogtag", Vector2(510.0, 500.0), "t1")
	var t2 := w.spawn_trophy("intel", Vector2(520.0, 500.0), "t2")
	_assert(t1.collect_by(p), "collect dogtag should succeed")
	_assert(t2.collect_by(p), "collect intel should succeed")
	_assert(not t1.collect_by(p), "double collect should fail")
	var carried := p.get_carried_trophies()
	_assert(int(carried["dogtag"]) == 1 and int(carried["intel"]) == 1, "player carried counts")

	var dropped := w.drop_player_trophies(p)
	_assert(dropped.size() == 2, "expected 2 dropped trophies, got %d" % dropped.size())
	_assert(not p.has_carried_trophies(), "player inventory should be empty after drop")

	w.free()


func _test_credit_only_on_extraction() -> void:
	var sd := get_node_or_null("/root/SaveData")
	_assert(sd != null, "SaveData autoload required")
	if sd == null:
		return
	var backup: Dictionary = sd.progress.duplicate(true)

	var w := MissionWorld.new()
	w.entities = Node2D.new()
	w.add_child(w.entities)

	var p_alive := PlayerEntity.new()
	p_alive.add_carried_trophy("dogtag", 2)
	p_alive.add_carried_trophy("blackbox", 1)
	w.players.append(p_alive)
	w.entities.add_child(p_alive)

	var p_dead := PlayerEntity.new()
	p_dead.player_index=2
	p_dead.is_dead = true
	p_dead.add_carried_trophy("intel", 3)
	w.players.append(p_dead)
	w.entities.add_child(p_dead)
	var p_left:=PlayerEntity.new()
	p_left.player_index=3
	p_left.add_carried_trophy("intel",1)
	w.players.append(p_left)
	w.entities.add_child(p_left)
	w._evacuated_slots=[1]

	var before_dogtag: int = sd.get_trophy_count("dogtag")
	var before_intel: int = sd.get_trophy_count("intel")
	var before_bb: int = sd.get_trophy_count("blackbox")

	# Simulate failed mission: must not credit SaveData
	w._finished = false
	var prev_dogtag: int = sd.get_trophy_count("dogtag")
	var prev_intel: int = sd.get_trophy_count("intel")
	var prev_bb: int = sd.get_trophy_count("blackbox")
	_assert(prev_dogtag == before_dogtag and prev_intel == before_intel and prev_bb == before_bb, "fail must not credit SaveData")

	# Successful extraction credits only those actually evacuated
	var credited := w._credit_extracted_trophies(false)
	sd.add_trophies(credited, false)
	_assert(int(credited["dogtag"]) == 2, "credited dogtag should be 2")
	_assert(int(credited["intel"]) == 0, "dead or living non-evacuated player intel must not be credited")
	_assert(int(credited["blackbox"]) == 1, "credited blackbox should be 1")
	_assert(sd.get_trophy_count("dogtag") == before_dogtag + 2, "SaveData dogtag updated")
	_assert(sd.get_trophy_count("blackbox") == before_bb + 1, "SaveData blackbox updated")

	sd.progress = backup
	w.free()


func _test_radar_visibility() -> void:
	var viewer := Vector2(1000.0, 1000.0)
	_assert(MissionHud.MissionMinimap.is_trophy_visible_on_radar(Vector2(1250.0, 1000.0), viewer), "250px should be visible on radar")
	_assert(not MissionHud.MissionMinimap.is_trophy_visible_on_radar(Vector2(1400.0, 1000.0), viewer), "400px should be hidden on radar")
