extends Node2D

func _ready()->void:
	_run.call_deferred()

func _run()->void:
	var failures:=0
	for row in [[777,0,1,1,3,4],[22,4,1,2,4,5],[431,9,2,3,6,8]]:
		var seed_value:int=row[0];var difficulty:int=row[1]
		var summary:=MissionGenerator.generate_summary(seed_value,difficulty)
		var plan:=MissionGenerator.generate(seed_value,difficulty)
		var main_count:int=plan.stations.size();var side_count:int=plan.side_objectives.size()
		var same:bool=summary.station_count==main_count and summary.side_objective_count==side_count and summary.sector_id==plan.sector_id
		for i in main_count:
			same=same and summary.stations[i].objective.id==plan.stations[i].objective.id and summary.stations[i].codename==plan.stations[i].codename
		var budget:bool=main_count>=row[2] and main_count<=row[3] and side_count>=row[4] and side_count<=row[5]
		var all_positions:Array[Vector2]=[plan.landing_pos,plan.extract_pos]
		var distinct_titles:Dictionary={}
		for entry in plan.stations+plan.side_objectives:
			all_positions.append(entry.pos)
			if entry.get("optional",false):distinct_titles[entry.title]=true
		var spacing:=true
		for i in all_positions.size():
			for j in range(i+1,all_positions.size()):
				spacing=spacing and all_positions[i].distance_to(all_positions[j])>=MissionGenerator.MIN_OBJ_DIST*.78-1.
		var room:=load("res://world/missions/mission_strip_room.tscn").instantiate() as MissionStripRoom
		room.configure_from_plan(plan);add_child(room)
		for i in 14:await get_tree().physics_frame
		var nav:=room.nav_region.get_navigation_map();var reached:=0
		# The first terrain bake can be registered asynchronously on startup.
		for i in 90:
			if NavigationServer2D.map_get_closest_point_owner(nav,plan.landing_pos).is_valid():break
			await get_tree().physics_frame
			await get_tree().process_frame
		print("BUDGET_NAV seed=",seed_value," iteration=",NavigationServer2D.map_get_iteration_id(nav)," polygons=",room.nav_region.navigation_polygon.get_polygon_count()," landing=",plan.landing_pos," closest=",NavigationServer2D.map_get_closest_point(nav,plan.landing_pos))
		for i in range(1,all_positions.size()):
			var target:=all_positions[i];var path:=NavigationServer2D.map_get_path(nav,plan.landing_pos,target,true)
			if not path.is_empty() and path[-1].distance_to(target)<80.:reached+=1
		var ok:=same and budget and spacing and distinct_titles.size()==side_count and reached==all_positions.size()-1
		print("OPERATION_BUDGET seed=",seed_value," difficulty=",difficulty+1," main=",main_count," optional=",side_count," same=",same," spacing=",spacing," reachable=",reached,"/",all_positions.size()-1," ok=",ok)
		if not ok:failures+=1
		room.queue_free();await get_tree().process_frame
	print("OPERATION_BUDGET_RESULT failures=",failures)
	get_tree().quit(1 if failures>0 else 0)
