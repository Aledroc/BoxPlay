extends Node

const MISSION_WORLD_SCENE := preload("res://world/missions/mission_world.tscn")

var _failed: Array[String] = []


func _ready() -> void:
	_run_tests()
	if _failed.is_empty():
		print("ALL STRATAGEM TESTS PASSED")
		get_tree().quit(0)
	else:
		for msg in _failed:
			push_error("FAIL: " + msg)
		get_tree().quit(1)


func _check(cond: bool, msg: String) -> void:
	if not cond:
		_failed.append(msg)


func _run_tests() -> void:
	var mw := MISSION_WORLD_SCENE.instantiate() as MissionWorld
	mw.mission_seed = 424242
	mw.difficulty_index = 2
	add_child(mw)

	var sc := mw.stratagem_controller
	_check(sc != null, "MissionWorld must create StratagemController")
	if sc == null:
		return

	# 1. Wrong combo resets buffer and emits combo_failed
	var failed_count := [0]
	sc.combo_failed.connect(func(): failed_count[0] += 1)
	sc.set_menu_open(true, mw)
	var res := sc.push_direction("L", mw)
	_check(res == "mismatch", "Wrong first direction should return mismatch")
	_check(sc.input_buffer.is_empty(), "Buffer must be cleared on mismatch")
	_check(failed_count[0] == 1, "combo_failed must be emitted once")

	# 2. Valid resupply combo arms beacon (D D U R)
	sc.set_menu_open(true, mw)
	sc.push_direction("D", mw)
	sc.push_direction("D", mw)
	sc.push_direction("U", mw)
	res = sc.push_direction("R", mw)
	_check(res == "armed", "Resupply combo should arm")
	_check(sc.armed_stratagem_id == "resupply", "armed_stratagem_id should be resupply")

	# 3. Throw resupply beacon -> cooldown 150s, after delay spawns 4 pickups & deals drop damage
	var player := mw.players[0] as Node2D if mw.players.size() > 0 else null
	var target_pos := Vector2(800.0, 800.0)
	if is_instance_valid(player):
		player.global_position = target_pos
		if "spawn_invulnerability_timer" in player:
			player.spawn_invulnerability_timer = 0.0
		if "health" in player:
			player.health = 200.0
	var hp_before: float = float(player.health) if is_instance_valid(player) and "health" in player else 200.0
	var pickups_before := _count_pickups(mw)
	var thrown := sc.throw_beacon(target_pos, player, mw)
	_check(thrown, "throw_beacon should succeed for armed resupply")
	_check(is_equal_approx(float(sc.cooldowns.get("resupply", 0.0)), 150.0), "resupply cooldown should be 150s")
	sc.tick(3.6, mw)
	var pickups_after := _count_pickups(mw)
	_check(pickups_after - pickups_before == 4, "resupply must spawn 4 SupplyPickup crates (got %d)" % (pickups_after - pickups_before))
	if is_instance_valid(player) and "health" in player:
		_check(float(player.health) < hp_before, "resupply drop must damage player standing at beacon (friendly fire)")

	# 4. Modifier blocks: jammer blocks all; no_air_support blocks air but allows extraction
	mw.phase = "extraction"
	mw.extraction_state = "idle"
	mw._active_modifier_ids = ["jammer"]
	_check(not bool(sc.is_stratagem_available("reinforce", mw).get("ok", true)), "jammer must block reinforce")
	_check(not bool(sc.is_stratagem_available("extraction", mw).get("ok", true)), "jammer must block extraction")

	mw._active_modifier_ids = ["no_air_support"]
	_check(not bool(sc.is_stratagem_available("reinforce", mw).get("ok", true)), "no_air_support must block reinforce")
	_check(bool(sc.is_stratagem_available("extraction", mw).get("ok", false)), "no_air_support must allow extraction")
	mw._active_modifier_ids = []

	# 5. Prefix collision: reinforce (U D R L U) vs extraction (U D R L U U)
	mw.phase = "station"
	mw.reinforcements_left = maxi(1, int(mw.reinforcements_left))
	if is_instance_valid(player):
		player.is_dead = true
		player.health = 0.0
		player.visible = false
	sc.cooldowns["reinforce"] = 0.0
	sc.set_menu_open(true, mw)
	sc.push_direction("U", mw)
	sc.push_direction("D", mw)
	sc.push_direction("R", mw)
	sc.push_direction("L", mw)
	res = sc.push_direction("U", mw)
	_check(res == "armed" and sc.armed_stratagem_id == "reinforce", "Outside extraction, UDRLU must immediately arm reinforce")

	# 6. Reinforce revives dead player at beacon pos
	var revive_pos := Vector2(950.0, 900.0)
	_check(sc.throw_beacon(revive_pos, player, mw), "throw_beacon should succeed for reinforce")
	sc.tick(4.1, mw)
	var flight_steps := 0
	while mw.reinforcement_in_flight() and flight_steps < 60:
		mw._tick_reinforcement_flight(0.25)
		flight_steps += 1
	if is_instance_valid(player):
		_check(not player.is_dead, "reinforce must revive dead player")
		_check(player.global_position.distance_to(revive_pos) < 5.0, "revived player must spawn at beacon")

	# Extraction combo in extraction phase
	mw.phase = "extraction"
	mw.extraction_state = "idle"
	sc.cooldowns["reinforce"] = 0.0
	sc.set_menu_open(true, mw)
	sc.push_direction("U", mw)
	sc.push_direction("D", mw)
	sc.push_direction("R", mw)
	sc.push_direction("L", mw)
	res = sc.push_direction("U", mw)
	_check(res == "prefix", "In extraction phase, UDRLU should wait for longer combo (prefix)")
	res = sc.push_direction("U", mw)
	_check(res == "armed" and sc.armed_stratagem_id == "extraction", "UDRLUU should arm extraction")
	_check(sc.throw_beacon(mw.extract_pos, player, mw), "throw_beacon should succeed for extraction")
	sc.tick(2.1, mw)
	_check(mw.extraction_state == "holding", "extraction stratagem must set extraction_state to holding")

	mw.queue_free()


func _count_pickups(root: Node) -> int:
	var n := 0
	for c in root.get_children():
		if c is SupplyPickup:
			n += 1
		n += _count_pickups(c)
	return n
