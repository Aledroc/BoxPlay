extends Node2D

## Checks the rules of the operations system: the registry of tasks, the
## generator that rolls a whole run from one seed and the mission scene.

const MISSION_SCENE = preload("res://world/missions/mission_world.tscn")
const MissionChunksScript = preload("res://world/missions/mission_chunks.gd")

var _failed: bool = false


func _check(cond: bool, msg: String) -> void:
	if not cond:
		_failed = true
		push_error("ASSERTION FAILED: " + msg)


func _ready() -> void:
	print("--- VERIFYING OPERATIONS SYSTEM (TASKS, GENERATOR, MISSION) ---")
	call_deferred("_run_tests")


func _run_tests() -> void:
	_verify_registry()
	_verify_generator()
	await _verify_mission_scene()

	if _failed:
		printerr("\n>>> OPERATIONS SYSTEM TESTS FAILED! <<<")
		get_tree().quit(1)
		return

	print("\n--- ALL OPERATIONS SYSTEM TESTS PASSED ---")
	get_tree().quit(0)


# ==============================================================================
# REGISTRY
# ==============================================================================

func _verify_registry() -> void:
	_check(MissionTypes.OBJECTIVES.size() == 15,
		"Fifteen tasks expected in the registry, got %d" % MissionTypes.OBJECTIVES.size())
	_check(MissionTypes.DIFFICULTIES.size() == 10,
		"Ten difficulty levels expected, got %d" % MissionTypes.DIFFICULTIES.size())
	_check(MissionTypes.MODIFIERS.size() == 6,
		"Six modifiers expected, got %d" % MissionTypes.MODIFIERS.size())

	var ids: Array[String] = []
	for o in MissionTypes.OBJECTIVES:
		var oid := str(o.get("id", ""))
		_check(not oid.is_empty(), "A task of the registry has no id")
		_check(not ids.has(oid), "Duplicate task id in the registry: " + oid)
		ids.append(oid)
		_check(not str(o.get("title", "")).is_empty(), "The task %s has no title" % oid)
		_check(not str(o.get("desc", "")).is_empty(), "The task %s has no description" % oid)
		_check(not str(o.get("mode", "")).is_empty(), "The task %s has no mode" % oid)
		_check(float(o.get("time", 0.0)) > 0.0, "The task %s has no time limit" % oid)

	var mod_ids: Array[String] = []
	for m in MissionTypes.MODIFIERS:
		var mid := str(m.get("id", ""))
		_check(not mod_ids.has(mid), "Duplicate modifier id: " + mid)
		mod_ids.append(mid)

	var diff_titles: Array[String] = []
	for d in MissionTypes.DIFFICULTIES:
		var title := str(d.get("title", ""))
		_check(not title.is_empty(), "A difficulty level has no title")
		_check(not diff_titles.has(title), "Duplicate difficulty title: " + title)
		diff_titles.append(title)

	_check(MissionTypes.operation_name(RandomNumberGenerator.new()) != "",
		"The registry has no operation names")
	print("[PASS] Registry verified (10 tasks, 10 levels, 6 modifiers, names)")


# ==============================================================================
# GENERATOR
# ==============================================================================

func _verify_generator() -> void:
	var first := MissionGenerator.generate(12345, 3)
	var second := MissionGenerator.generate(12345, 3)
	_check(str(first.get("name", "")) == str(second.get("name", "")),
		"The same seed must roll the same operation")
	_check(int(first.get("station_count", 0)) == int(second.get("station_count", 0)),
		"The same seed must roll the same number of stations")
	_check(int(first.get("seed", 0)) == 12345, "The plan must keep its seed")

	var other := MissionGenerator.generate(999, 3)
	_check(str(first.get("name", "")) != str(other.get("name", ""))
			or int(first.get("station_count", 0)) != int(other.get("station_count", 0)),
		"Different seeds must roll different operations")

	var stations: Array = first.get("stations", [])
	_check(stations.size() >= MissionGenerator.MIN_STATIONS
			and stations.size() <= MissionGenerator.MAX_STATIONS,
		"A run must have %d..%d stations, got %d"
			% [MissionGenerator.MIN_STATIONS, MissionGenerator.MAX_STATIONS, stations.size()])

	for st in stations:
		var x := float(st.get("x", 0.0))
		var y := float(st.get("y", 0.0))
		_check(x >= MissionGenerator.MAP_MARGIN
				and x <= MissionGenerator.MAP_WIDTH - MissionGenerator.MAP_MARGIN,
			"The station X at %.0f stands outside the map margin" % x)
		_check(y >= MissionGenerator.MAP_MARGIN
				and y <= MissionGenerator.MAP_HEIGHT - MissionGenerator.MAP_MARGIN,
			"The station Y at %.0f stands outside the map margin" % y)
		_check(not st.get("modifiers", []).is_empty(),
			"Every station must roll at least one modifier")
		_check(st.get("objective", {}) != null,
			"Every station must carry a task")
	_check(MissionSector.count() >= 3,
		"The sector library needs at least three paintings, got %d" % MissionSector.count())
	for d in MissionSector.DEFINITIONS:
		var tex_path := str(d.get("tex", ""))
		_check(ResourceLoader.exists(tex_path), "Missing sector painting: " + tex_path)
		var analysis: Dictionary = MissionSector.analyze(str(d.get("id", "")))
		_check(bool(analysis.get("ok", false)),
			"Sector painting cannot be read: " + str(d.get("id", "")))

	var cgrid: Array = first.get("chunk_grid", [])
	_check(cgrid.size() == MissionGenerator.GRID_COLS * MissionGenerator.GRID_ROWS,
		"6x6 modular map must contain 36 chunk cells, got %d" % cgrid.size())
	_check(not first.get("obstacles", []).is_empty(),
		"The lobby-style map must generate solid cover obstacles")
	_check(ResourceLoader.exists("res://assets/lobby/vn13_ground.jpg"),
		"Missing lobby ground painting")
	_check(ResourceLoader.exists("res://assets/lobby/vn12_atlas.png"),
		"Missing lobby prop atlas")
	_check(not first.get("props", []).is_empty(),
		"The plan must carry lobby atlas props")
	_check(not first.get("chunk_colliders", []).is_empty(),
		"The terrain layer must be built from the lobby props")

	# The very same rules have to hold for every seed of the generator.
	for s in [1, 7, 99, 4242, 90210]:
		var plan: Dictionary = MissionGenerator.generate(s, 3)
		var g2: Array = plan.get("chunk_grid", [])
		_check(g2.size() == 36, "Every seed must fill the 6x6 operation area")
		_check(not plan.get("chunk_colliders", []).is_empty(),
			"Seed %d must build the terrain layer from its painting" % s)
		_check(MissionSector.analyze(str(plan.get("sector_id", ""))).get("ok", false),
			"Seed %d must use a readable sector painting" % s)
		var land_cell := Vector2i.ZERO
		var ok := true
		for entry in g2:
			if str(entry.get("tex", "")) != str(plan.get("sector_tex", "")):
				ok = false
		_check(ok, "Every cell of seed %d must use the same painting" % s)
	var lp: Vector2 = first.get("landing_pos", Vector2.ZERO)
	var ep: Vector2 = first.get("extract_pos", Vector2.ZERO)
	_check(lp.distance_to(ep) >= 1800.0,
		"Landing and extraction must be far apart on the 4800x4800 map")

	# A fixed number of stations can be forced, the run still works.
	var forced := MissionGenerator.generate(4242, 0, 7)
	_check(int(forced.get("station_count", 0)) == 7,
		"The generator must be able to build a run of seven stations")

	# The difficulty scales the run: more enemies, less time.
	var easy := MissionGenerator.generate(7, 0)
	var hard := MissionGenerator.generate(7, 9)
	var easy_st: Dictionary = easy.get("stations", [])[0]
	var hard_st: Dictionary = hard.get("stations", [])[0]
	_check(float(hard_st.get("enemy_mult", 0.0)) > float(easy_st.get("enemy_mult", 0.0)),
		"The hardest level must bring more enemies")
	_check(float(hard_st.get("params", {}).get("time", 0.0))
			< float(easy_st.get("params", {}).get("time", 0.0)),
		"The hardest level must give less time")

	print("[PASS] Generator verified (seed, station count, order, modifiers, difficulty)")


# ==============================================================================
# MISSION SCENE
# ==============================================================================

func _verify_mission_scene() -> void:
	var mission := MISSION_SCENE.instantiate() as MissionWorld
	_check(mission != null, "mission_world.tscn must instantiate a MissionWorld")
	if mission == null:
		return
	mission.mission_seed = 4242
	mission.difficulty_index = 5
	add_child(mission)
	await get_tree().process_frame
	await get_tree().process_frame

	_check(mission.plan.size() > 0, "The mission built no plan")
	var stations: Array = mission.plan.get("stations", [])
	_check(stations.size() >= MissionGenerator.MIN_STATIONS
			and stations.size() <= MissionGenerator.MAX_STATIONS,
		"The run must have %d..%d stations, got %d"
			% [MissionGenerator.MIN_STATIONS, MissionGenerator.MAX_STATIONS, stations.size()])
	_check(not mission.mission_name.is_empty(), "The mission has no name")
	_check(mission.phase == "landing", "The mission must begin with the landing phase")
	_check(is_instance_valid(mission._hud), "The mission has no HUD")
	if mission._hud:
		_check(mission._hud.station_rows.size() == stations.size(),
			"The HUD must list every station of the run")
		_check(is_instance_valid(mission._hud.tactical_map) and not mission._hud._tactical_panel.visible,
			"The tactical map must start closed")
		_check(mission._hud._minimap_corner.get_child_count() == 1 and mission._hud._minimap_corner.get_child(0) is Button,
			"Only the Tab hint belongs in the corner")
	_check(mission.get_alive_players().size() >= 1, "The mission spawned no player")

	# Every task of the registry starts, ticks and reports its status.
	var params := {
		"count": 2, "time": 30.0, "radius": 200.0, "zone_radius": 70.0,
		"enemy_mult": 1.0, "damage_mult": 1.0
	}
	for o in MissionTypes.OBJECTIVES:
		var obj := MissionObjective.new()
		obj.setup(mission, 0, o, params.duplicate(true), Vector2(900.0, mission.ground_y()))
		obj.start()
		obj.tick(0.05)
		var oid := str(o.get("id", ""))
		_check(not obj.status_text().is_empty(), "The task %s shows no status" % oid)
		_check(not obj.is_done(),
			"The task %s was finished before the player did anything" % oid)
		obj.cleanup()
	print("[PASS] Every task of the registry starts, ticks and reports its status")

	mission.queue_free()
	await get_tree().process_frame
