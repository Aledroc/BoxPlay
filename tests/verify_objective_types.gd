extends Node2D

## Verifies all 6 B7 objective & extraction mechanics:
##   1. demolition (deliver 2 charges -> armed -> step back -> detonate)
##   2. rescue (open cage -> 2 prisoners spawn -> escort to extract -> done)
##   3. nests (spawn 3..5 nests -> destroy all -> done)
##   4. blackbox_hack (hold zone -> fog on -> archive recovered -> relay delivery)
##   5. artillery_battery (load one gun repeatedly -> done)
##   6. extraction (call heli -> hold -> land -> board & depart-fail)

const MISSION_SCENE = preload("res://world/missions/mission_world.tscn")

var _failed: bool = false


func _check(cond: bool, msg: String) -> void:
	if not cond:
		_failed = true
		push_error("ASSERTION FAILED: " + msg)


func _ready() -> void:
	print("--- VERIFYING B7 OBJECTIVE TYPES & EXTRACTION ---")
	call_deferred("_run_tests")


func _make_obj(mission: MissionWorld, id: String, zone: Vector2) -> MissionObjective:
	var def := MissionTypes.objective_by_id(id)
	var obj := MissionObjective.new()
	obj.setup(mission, 0, def, {
		"time": float(def.get("time", 120.0)),
		"count": int(def.get("count", 1)),
		"radius": float(def.get("radius", 0.0)),
		"zone_radius": float(def.get("zone_radius", 80.0)),
		"enemy_mult": 1.0,
		"damage_mult": 1.0,
	}, zone)
	obj.state["spawn_enemies_on_start"] = false
	return obj


func _run_tests() -> void:
	var mission := MISSION_SCENE.instantiate() as MissionWorld
	_check(mission != null, "Failed to instantiate mission_world.tscn")
	if mission == null:
		get_tree().quit(1)
		return
	mission.mission_seed = 777
	mission.difficulty_index = 2
	add_child(mission)
	await get_tree().process_frame
	await get_tree().process_frame

	var players: Array[PlayerEntity] = mission.get_alive_players()
	_check(not players.is_empty(), "Mission must have at least one alive player")
	if players.is_empty():
		get_tree().quit(1)
		return
	var pl := players[0]

	# 1. Demolition
	var demo_zone := Vector2(1800.0, 1800.0)
	var demo := _make_obj(mission, "demolition", demo_zone)
	demo._start_main()
	_check(is_instance_valid(demo.state.get("target_node")), "demolition must spawn target_node")
	for i in 2:
		pl.global_position = demo.cargo[0].box.global_position
		demo.tick(0.1)
		_check(pl.carrying_cargo, "charge picked up")
		pl.global_position = demo_zone
		demo.tick(0.1)
	_check(bool(demo.state.get("armed", false)), "demolition must arm after 2 charges planted")
	pl.global_position = demo_zone + Vector2(300.0, 0.0)
	demo.tick(4.5)
	_check(demo.is_done(), "demolition must complete after countdown with player clear")
	demo.cleanup()
	print("[PASS] demolition")

	# 2. Rescue
	var rescue_zone := Vector2(2200.0, 2200.0)
	var rescue := _make_obj(mission, "rescue", rescue_zone)
	rescue._start_main()
	pl.global_position = rescue_zone
	rescue.tick(2.2)
	_check(bool(rescue.state.get("cage_opened", false)), "rescue cage must open after standing near")
	var prisoners: Array = rescue.state.get("prisoners", [])
	_check(prisoners.size() == 2, "rescue must spawn 2 prisoners, got %d" % prisoners.size())
	for p in prisoners:
		var pn: Node2D = p.get("node")
		if is_instance_valid(pn):
			pn.global_position = mission.extract_pos
	rescue.tick(0.1)
	_check(rescue.is_done(), "rescue must complete when prisoners reach extract_pos")
	rescue.cleanup()
	print("[PASS] rescue")

	# 3. Nests
	var nests_zone := Vector2(1600.0, 2400.0)
	var nests := _make_obj(mission, "nests", nests_zone)
	nests._start_main()
	var nest_arr: Array = nests.state.get("nests", [])
	_check(nest_arr.size() >= 3 and nest_arr.size() <= 5, "nests must spawn 3..5 nests, got %d" % nest_arr.size())
	for i in nest_arr.size():
		nests.damage_nest(i, 500.0)
	nests.tick(0.1)
	_check(nests.is_done(), "nests must complete when all nests are destroyed")
	nests.cleanup()
	print("[PASS] nests")

	# 4. Blackbox hack
	var hack_zone := Vector2(2600.0, 1600.0)
	var hack := _make_obj(mission, "blackbox_hack", hack_zone)
	hack._start_main()
	pl.global_position = hack_zone
	hack.tick(5.0)
	_check(bool(hack.state.get("fog_active", false)), "blackbox_hack must enable fog during hack")
	_check(mission._target_tint.a > 0.1, "blackbox_hack must tint mission overlay fog")
	hack.tick(45.0)
	_check(not hack.is_done() and hack.cargo.size()==1, "blackbox_hack creates recovered archive after 45s")
	_check(mission._target_tint.a == 0.0, "blackbox_hack must clear fog after reading")
	pl.global_position=hack.cargo[0].box.global_position
	hack.tick(.1)
	pl.global_position=hack.dropoff
	hack.tick(.1)
	_check(hack.is_done(), "blackbox_hack must complete after archive delivery")
	hack.cleanup()
	print("[PASS] blackbox_hack")

	# 5. Artillery battery
	var bat_zone := Vector2(2000.0, 2600.0)
	var bat := _make_obj(mission, "artillery_battery", bat_zone)
	bat._start_main()
	var gun := bat.station_prop
	for i in int(bat.params.count):
		pl.global_position = bat.cargo[0].box.global_position
		bat.tick(0.1)
		_check(pl.carrying_shell and pl.cargo_speed_factor() < 0.5, "heavy shell pickup")
		pl.global_position = bat_zone
		bat.tick(1.0)
		_check(bat.state.delivered == i, "loading takes time")
		bat.tick(2.1)
		_check(not pl.carrying_shell and bat.station_prop == gun, "same gun after firing")
	_check(bat.is_done(), "all shells fired")
	bat.cleanup()
	print("[PASS] artillery_battery")

	# 6. Extraction lifecycle
	mission.phase = "extraction"
	mission._finished = false
	mission._open_extraction()
	_check(mission.extraction_state == "idle", "extraction must start idle")
	pl.global_position = mission.extract_pos + Vector2(200.0, 0.0)
	mission.mission_state["force_call_extraction"] = true
	pl.global_position = mission.extract_pos
	mission._tick_extraction(0.1)
	_check(mission.extraction_state == "holding", "extraction must enter holding after call")
	mission._tick_extraction(121.0)
	_check(mission.extraction_state == "landed", "extraction must land after hold duration")
	pl.global_position = mission.extract_pos + Vector2(400.0, 0.0)
	mission._tick_extraction(2.1)
	mission._tick_extraction(31.0)
	_check(mission.extraction_state == "departed", "extraction must depart after 30s if not boarded")
	_check(mission._finished, "mission must finish (fail) when heli departs")
	print("[PASS] extraction")

	if _failed:
		printerr("\n>>> B7 OBJECTIVE TESTS FAILED! <<<")
		get_tree().quit(1)
		return
	print("\n--- ALL B7 OBJECTIVE TESTS PASSED ---")
	get_tree().quit(0)
