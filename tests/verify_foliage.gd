extends Node2D

const FoliageScatter = preload("res://world/missions/foliage_scatter.gd")


func _ready() -> void:
	var plan: Dictionary = MissionGenerator.generate(777, 1)
	var room:=load("res://world/missions/mission_strip_room.tscn").instantiate() as MissionStripRoom
	room.configure_from_plan(plan)
	add_child(room)

	var count := room.get_foliage_count()
	# The optimized seed grid contains at most one instance per cell. The
	# former 3000 minimum predates GRID_STEP=96 and exceeds the grid itself.
	# Require substantial coverage while preserving trail/clearing exclusions.
	var cols:=int((MissionGenerator.MAP_WIDTH-2.0*FoliageScatter.MAP_EDGE_MARGIN)/FoliageScatter.GRID_STEP)+1
	var rows:=int((MissionGenerator.MAP_HEIGHT-2.0*FoliageScatter.MAP_EDGE_MARGIN)/FoliageScatter.GRID_STEP)+1
	var slots:=cols*rows
	if count<int(slots*.60) or count>slots:
		push_error("Expected 60–100%% of valid scatter grid (%d slots), got %d" % [slots,count])
		get_tree().quit(1)
		return

	var clearings: Array = [plan.get("landing_pos", Vector2.ZERO), plan.get("extract_pos", Vector2.ZERO)]
	for st in plan.get("stations", []):
		if st is Dictionary and st.get("pos", null) is Vector2:
			clearings.append(st.get("pos"))

	var noise_data: Dictionary = plan.get("noise_data", MapNoise.generate(777, 256))
	var d1: Dictionary = FoliageScatter.generate(
		777, noise_data, plan.get("trails", []), plan.get("rivers", []), plan.get("ponds", []), clearings
	)
	var d2: Dictionary = FoliageScatter.generate(
		777, noise_data, plan.get("trails", []), plan.get("rivers", []), plan.get("ponds", []), clearings
	)

	if count!=int(d1.get("total_count",-1)):
		push_error("Rendered instance count differs from deterministic procedural generator")
		get_tree().quit(1)
		return
	if int(d1.get("total_count", -1)) != int(d2.get("total_count", -2)):
		push_error("FoliageScatter is not deterministic (count mismatch)")
		get_tree().quit(1)
		return

	var t1: Array = d1.get("types", {}).get("grass_tuft", {}).get("transforms", [])
	var t2: Array = d2.get("types", {}).get("grass_tuft", {}).get("transforms", [])
	if t1.is_empty() or t1[0] != t2[0]:
		push_error("FoliageScatter is not deterministic (transform mismatch)")
		get_tree().quit(1)
		return

	var landing: Vector2 = plan.get("landing_pos", Vector2.ZERO)
	for ftype in FoliageScatter.FOLIAGE_TYPES:
		var tlist: Array = d1.get("types", {}).get(ftype, {}).get("transforms", [])
		for xf in tlist:
			if xf.origin.distance_to(landing) < 180.0:
				push_error("Foliage %s too close to landing_pos: %s" % [ftype, str(xf.origin)])
				get_tree().quit(1)
				return

	print("VERIFY_FOLIAGE: PASS (count=%d)" % count)
	get_tree().quit(0)
