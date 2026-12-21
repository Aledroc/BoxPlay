extends Node2D

## Verifies B1: Poisson-disk objective spacing (>= 900px) and optional side objectives.

var _failed: bool = false


func _check(cond: bool, msg: String) -> void:
	if not cond:
		_failed = true
		push_error("ASSERTION FAILED: " + msg)


func _ready() -> void:
	print("--- VERIFYING OBJECTIVE SPACING & SIDE OBJECTIVES (B1) ---")
	call_deferred("_run")


func _run() -> void:
	var seeds: Array[int] = [1, 7, 42, 99, 123, 777, 1337, 4242, 12345, 90210]
	for s in seeds:
		var a := MissionGenerator.generate(s, 3)
		var b := MissionGenerator.generate(s, 3)

		var lp: Vector2 = a.get("landing_pos", Vector2.ZERO)
		var ep: Vector2 = a.get("extract_pos", Vector2.ZERO)
		_check(lp.distance_to(ep) >= MissionGenerator.MIN_LANDING_EXTRACT_DIST,
			"Seed %d: landing-extract dist %.1f < %.1f" % [s, lp.distance_to(ep), MissionGenerator.MIN_LANDING_EXTRACT_DIST])

		var stations: Array = a.get("stations", [])
		var stations_b: Array = b.get("stations", [])
		_check(stations.size() == stations_b.size(), "Seed %d: station count not deterministic" % s)
		for i in range(stations.size()):
			var pa: Vector2 = stations[i].get("pos", Vector2.ZERO)
			var pb: Vector2 = stations_b[i].get("pos", Vector2.ZERO)
			_check(pa.distance_to(pb) < 0.01, "Seed %d: station %d pos not deterministic" % [s, i])
			_check(pa.distance_to(lp) >= MissionGenerator.MIN_PAD_DIST,
				"Seed %d: station %d too close to landing (%.1f)" % [s, i, pa.distance_to(lp)])
			_check(pa.distance_to(ep) >= MissionGenerator.MIN_PAD_DIST,
				"Seed %d: station %d too close to extract (%.1f)" % [s, i, pa.distance_to(ep)])
			for j in range(i + 1, stations.size()):
				var pj: Vector2 = stations[j].get("pos", Vector2.ZERO)
				_check(pa.distance_to(pj) >= MissionGenerator.MIN_OBJ_DIST,
					"Seed %d: stations %d and %d too close (%.1f)" % [s, i, j, pa.distance_to(pj)])

		var sides: Array = a.get("side_objectives", [])
		var sides_b: Array = b.get("side_objectives", [])
		_check(sides.size() >= MissionGenerator.MIN_SIDE_OBJECTIVES
				and sides.size() <= MissionGenerator.MAX_SIDE_OBJECTIVES,
			"Seed %d: side objectives count %d not in %d..%d"
				% [s, sides.size(), MissionGenerator.MIN_SIDE_OBJECTIVES, MissionGenerator.MAX_SIDE_OBJECTIVES])
		_check(sides.size() == sides_b.size(), "Seed %d: side count not deterministic" % s)
		for i in range(sides.size()):
			var so: Dictionary = sides[i]
			var sp: Vector2 = so.get("pos", Vector2.ZERO)
			var sp_b: Vector2 = sides_b[i].get("pos", Vector2.ZERO)
			_check(bool(so.get("optional", false)), "Seed %d: side %d must be optional" % [s, i])
			_check(sp.distance_to(sp_b) < 0.01, "Seed %d: side %d pos not deterministic" % [s, i])
			_check(sp.x >= MissionGenerator.MAP_MARGIN and sp.x <= MissionGenerator.MAP_WIDTH - MissionGenerator.MAP_MARGIN,
				"Seed %d: side %d X out of margin: %.1f" % [s, i, sp.x])
			_check(sp.y >= MissionGenerator.MAP_MARGIN and sp.y <= MissionGenerator.MAP_HEIGHT - MissionGenerator.MAP_MARGIN,
				"Seed %d: side %d Y out of margin: %.1f" % [s, i, sp.y])
			_check(sp.distance_to(lp) >= MissionGenerator.MIN_OBJ_DIST,
				"Seed %d: side %d too close to landing (%.1f)" % [s, i, sp.distance_to(lp)])
			_check(sp.distance_to(ep) >= MissionGenerator.MIN_OBJ_DIST,
				"Seed %d: side %d too close to extract (%.1f)" % [s, i, sp.distance_to(ep)])
			for st in stations:
				var stp: Vector2 = st.get("pos", Vector2.ZERO)
				_check(sp.distance_to(stp) >= MissionGenerator.MIN_OBJ_DIST,
					"Seed %d: side %d too close to main station (%.1f)" % [s, i, sp.distance_to(stp)])
			for j in range(i + 1, sides.size()):
				var spj: Vector2 = sides[j].get("pos", Vector2.ZERO)
				_check(sp.distance_to(spj) >= MissionGenerator.MIN_OBJ_DIST,
					"Seed %d: sides %d and %d too close (%.1f)" % [s, i, j, sp.distance_to(spj)])

	if _failed:
		printerr(">>> OBJECTIVE SPACING TESTS FAILED! <<<")
		get_tree().quit(1)
		return
	print("--- ALL OBJECTIVE SPACING TESTS PASSED (10 seeds) ---")
	get_tree().quit(0)
