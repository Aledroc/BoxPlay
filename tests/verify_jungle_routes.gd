extends Node2D
var failures:Array[String]=[]
func frames(n:int)->void:
	for i in n:await get_tree().physics_frame
	await get_tree().process_frame
func _ready()->void:
	var paths:=0
	for seed in [777,103,431,424242,154,9931,12345,42]:
		var plan:=MissionGenerator.generate(seed,1)
		var room:=load("res://world/missions/mission_strip_room.tscn").instantiate() as MissionStripRoom
		var t:=Time.get_ticks_msec()
		room.configure_from_plan(plan);add_child(room);await frames(20)
		var nav:=room.nav_region.get_navigation_map()
		var start:Vector2=plan.landing_pos
		var targets:Array[Vector2]=[plan.extract_pos]
		for station in plan.stations:targets.append(station.pos)
		# Side objectives must be reachable too, not only extraction.
		for station in plan.get("side_objectives",[]):targets.append(station.pos)
		for target in targets:
			var route:=NavigationServer2D.map_get_path(nav,start,target,true)
			if route.is_empty() or Vector2(route[-1]).distance_to(target)>80.:
				failures.append("seed %d unreachable target %s"%[seed,str(target)])
			else:paths+=1
		print("NAV_FOREST ",seed," actual_targets=",targets.size()," polygons=",room.nav_region.navigation_polygon.get_polygon_count()," build_ms=",Time.get_ticks_msec()-t)
		room.queue_free();await frames(6)
	for msg in failures:push_error(msg)
	if failures.is_empty():print("PASS: %d actual Godot navigation paths on eight seeded dense-forest rooms, every required and side target."%paths)
	get_tree().quit(0 if failures.is_empty() else 1)
