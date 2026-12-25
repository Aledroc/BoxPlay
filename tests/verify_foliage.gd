extends Node2D

const FoliageScatter = preload("res://world/missions/foliage_scatter.gd")


func _ready() -> void:
	var plan: Dictionary = MissionGenerator.generate(777, 1)
	var room:=load("res://world/missions/mission_strip_room.tscn").instantiate() as MissionStripRoom
	room.configure_from_plan(plan)
	add_child(room)

	var count := room.get_foliage_count()
	# The old one-instance-per-grid test no longer applies: ecological
	# groves contain several neighbouring instances and open patches.
	if count<4200 or count>7200:
		push_error("Expected a substantial but bounded population, got %d" % count)
		get_tree().quit(1)
		return

	var clearings: Array = [plan.get("landing_pos", Vector2.ZERO), plan.get("extract_pos", Vector2.ZERO)]
	for st in plan.get("stations", []):
		if st is Dictionary and st.get("pos", null) is Vector2:
			clearings.append(st.get("pos"))

	var noise_data: Dictionary = plan.get("noise_data", MapNoise.generate(777, 256))
	var d1: Dictionary = FoliageScatter.generate(
		777, noise_data, plan.get("trails", []), plan.get("rivers", []), plan.get("ponds", []), clearings,MissionGenerator.MAP_WIDTH,MissionGenerator.MAP_HEIGHT,plan.get("rice_paddies",[]),plan.get("jungle_massifs",[])
	)
	var d2: Dictionary = FoliageScatter.generate(
		777, noise_data, plan.get("trails", []), plan.get("rivers", []), plan.get("ponds", []), clearings,MissionGenerator.MAP_WIDTH,MissionGenerator.MAP_HEIGHT,plan.get("rice_paddies",[]),plan.get("jungle_massifs",[])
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
	var all_points:Array[Vector2]=[]
	for ftype in FoliageScatter.FOLIAGE_TYPES:
		var tlist: Array = d1.get("types", {}).get(ftype, {}).get("transforms", [])
		for xf in tlist:
			all_points.append(xf.origin)
			if RiverGenerator.is_in_river_corridor(plan.rivers,xf.origin,12.0):
				push_error("Plant centre in river: %s"%str(xf.origin));get_tree().quit(1);return
			if xf.origin.distance_to(landing) < 180.0:
				push_error("Foliage %s too close to landing_pos: %s" % [ftype, str(xf.origin)])
				get_tree().quit(1)
				return

	var clustered:=0
	for i in range(all_points.size()):
		for j in range(all_points.size()):
			if i!=j and all_points[i].distance_squared_to(all_points[j])<70.0*70.0:
				clustered+=1;break
	if clustered<int(all_points.size()*.45):
		push_error("Plants must be grouped rather than evenly sprinkled");get_tree().quit(1);return
	print("VERIFY_FOLIAGE: PASS (count=%d)" % count)
	get_tree().quit(0)
