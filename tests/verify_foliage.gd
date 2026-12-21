extends Node2D

const FoliageScatter = preload("res://world/missions/foliage_scatter.gd")


func _ready() -> void:
	var plan: Dictionary = MissionGenerator.generate(777, 1)
	var room := MissionStripRoom.new()
	room.configure_from_plan(plan)
	add_child(room)

	var count := room.get_foliage_count()
	if count < 3000:
		push_error("Expected >= 3000 foliage instances, got %d" % count)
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
