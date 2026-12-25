extends Node2D

const LOBBY_SCENE = preload("res://world/lobby_world.tscn")

var _failed: bool = false


func _check(cond: bool, msg: String) -> void:
	if not cond:
		_failed = true
		push_error("ASSERTION FAILED: " + msg)


func _ready() -> void:
	print("--- VERIFYING PLAYABLE LOBBY WORLD ---")
	call_deferred("_run_tests")


func _run_tests() -> void:
	var lobby: Node2D = LOBBY_SCENE.instantiate() as Node2D
	_check(lobby != null, "Failed to instantiate res://world/lobby_world.tscn")
	if not lobby:
		get_tree().quit(1)
		return

	add_child(lobby)
	await get_tree().process_frame

	# 1. Room & local player spawn
	_check(lobby.current_room != null, "LobbyWorld.current_room is null")
	var local_p: PlayerEntity = lobby._get_local_player()
	_check(is_instance_valid(local_p), "Local player missing in LobbyWorld")
	if lobby.current_room and is_instance_valid(local_p):
		var bounds: Rect2 = lobby.current_room.get_playable_bounds()
		_check(bounds.has_point(local_p.global_position), "Local player out of playable bounds: %s" % str(local_p.global_position))
		_check(lobby.current_room.is_point_clear_of_walls(local_p.global_position, 12.5), "Local player overlaps wall: %s" % str(local_p.global_position))
		_check(local_p.weapons.size() >= 8, "Lobby player should have shooting range arsenal (>= 8), got %d" % local_p.weapons.size())
	print("[PASS] Lobby room and invulnerable local player spawn verified")

	# 2. All four CURRENT interaction stations. Difficulty is chosen on the
	# island screen; the fourth camp station is now the armory, not the board.
	# Check actual collision-free access, highlight and source prop for every
	# one from the spawn clearing, not just the names in the station list.
	var zone_ids: Array[String] = []
	for z in lobby._zones:
		zone_ids.append(str(z["id"]))
	for expected_id in ["start", "operations", "skin", "armory"]:
		_check(zone_ids.has(expected_id), "Missing lobby zone: " + expected_id)

	if is_instance_valid(local_p) and lobby.current_room:
		var room:LobbyVietnamRoom=lobby.current_room as LobbyVietnamRoom
		_check(room!=null,"Actual Vietnam room is missing")
		if room:
			var ground:=room.get_node_or_null("CampGround/GroundIllustration") as Sprite2D
			_check(ground!=null and ground.texture.resource_path.ends_with("vn14_laterite_camp_wide.jpg"),"New independent camp drawing loaded")
			for edge in room.JUNGLE_EDGE:
				_check(not room.is_point_clear_of_walls(edge.pos,12.5),"Visible jungle perimeter must block walking: "+str(edge.name))
			var start:Vector2=local_p.global_position
			var reachable:=_reachable_station_points(lobby,room,start)
			for id in zone_ids:
				_check(reachable.has(id),"No collision-free access from spawn to station "+id)
				if reachable.has(id):
					local_p.global_position=reachable[id];local_p.reset_physics_interpolation()
					lobby._update_active_zone()
					_check(lobby._active_zone_id==id,"Station highlight mismatch at reachable point "+id)
					for zone in lobby._zones:
						if zone.id==id:_check(float(zone.material.get_shader_parameter("enabled"))==1.,"Station outline is inactive "+id)
			local_p.global_position=start;local_p.reset_physics_interpolation();lobby._update_active_zone()
			for spec in room.PROPS:
				var prop:=room.pieces.get_node_or_null("Prop_"+str(spec.id)) as Sprite2D
				_check(prop!=null,"Missing independently drawn prop "+str(spec.id))
				if prop:
					_check(prop.texture.resource_path.ends_with("vn12_reference_props.png"),"Old atlas used by "+str(spec.id))
					_check(Rect2(Vector2.ZERO,prop.texture.get_size()).encloses(prop.region_rect),"Atlas crop out of bounds "+str(spec.id))
					_check(prop.position==spec.pos,"Station or prop moved unexpectedly "+str(spec.id))
			var boundary:=room.pieces.get_node_or_null("BoundaryVegetation") as Node2D
			_check(boundary!=null,"World-space border vegetation missing")
			if boundary:
				var boundary_casts:=0;var boundary_occluders:=0
				for i in room.BORDER_PLANTS.size():
					var plant:=boundary.get_node_or_null("Plant_%02d"%i) as Sprite2D
					_check(plant!=null and plant.texture.resource_path.contains("/foliage/approved_"),"Missing actual reference plant %d"%i)
					_check(room.walls.has_node("BorderPlant_%02d"%i),"Missing vegetation collider %d"%i)
				for child in boundary.get_children():
					if child is Polygon2D and child.is_in_group(GameGroundShadow.GROUP):boundary_casts+=1
					elif child is LightOccluder2D and child.has_meta("ground_kind"):boundary_occluders+=1
				_check(boundary_casts==room.BORDER_PLANTS.size() and boundary_occluders==boundary_casts,"Border vegetation must have real cast and light footprint")
			var mast:=room.pieces.get_node_or_null("Decor_signal_mast") as Sprite2D
			_check(mast!=null and mast.texture.resource_path.ends_with("radio_mast_v2.svg"),"New decorative faceted mast is missing")
			var casts:Array[Polygon2D]=[]
			var occluders:=0
			for child in room.pieces.get_children():
				if child is Polygon2D and child.is_in_group(GameGroundShadow.GROUP):
					casts.append(child)
					_check(bool(child.get_meta("compact_lobby_projection",false)) and float(child.get_meta("cast_profile",1.0))<.30,"Camp cast must stay compact instead of thin extended projections")
				elif child is LightOccluder2D and child.has_meta("ground_kind"):
					occluders+=1
					_check(child.occluder!=null and child.occluder.polygon.size()>=3,"Empty camp light footprint")
			_check(casts.size()==room.PROPS.size()+room.SMALL_DECOR.size(),"Missing individual prop shadow")
			_check(occluders==casts.size(),"Missing native light occluder for camp prop")
			if not casts.is_empty():
				GameGroundShadow.apply_phase(get_tree(),45.,true)
				var morning:Transform2D=casts[0].transform
				GameGroundShadow.apply_phase(get_tree(),245.,true)
				_check(casts[0].transform!=morning,"Camp prop cast does not respond to phase")
				GameGroundShadow.apply_phase(get_tree(),150.,true)
			print("[PASS] All stations reachable; independent reference props, cropped art, ground casts and native light footprints verified")
	var diff_count: int = MissionTypes.difficulty_count()
	_check(diff_count == 10, "The operations system must have ten difficulty levels, got %d" % diff_count)

	var init_diff: int = lobby.selected_difficulty
	lobby._cycle_difficulty()
	_check(lobby.selected_difficulty == (init_diff + 1) % diff_count,
		"Difficulty did not advance on _cycle_difficulty()")
	for i in range(diff_count - 1):
		lobby._cycle_difficulty()
	_check(lobby.selected_difficulty == init_diff,
		"Difficulty did not wrap back after a full cycle of %d levels" % diff_count)
	print("[PASS] Interactive zones (start/operations/skin/armory) and difficulty cycling verified")

	# 2b. The island map with the rolled operations
	_check(lobby._operation_screen != null, "The lobby has no operation screen")
	if lobby._operation_screen:
		lobby._open_operation_list()
		await get_tree().process_frame
		_check(lobby._operation_options.size() == LobbyWorld.OPERATION_OPTION_COUNT,
			"Expected %d rolled operations, got %d"
				% [LobbyWorld.OPERATION_OPTION_COUNT, lobby._operation_options.size()])
		var opt: Dictionary = lobby._operation_options[0]
		_check(not str(opt.get("name", "")).is_empty(), "A rolled operation has no name")
		var selected_diff:=MissionTypes.difficulty_by_index(lobby.selected_difficulty)
		var min_stations:=int(selected_diff.get("objectives_min",MissionGenerator.MIN_STATIONS))
		var max_stations:=int(selected_diff.get("objectives_max",MissionGenerator.MAX_STATIONS))
		_check(int(opt.get("stations",0))>=min_stations and int(opt.get("stations",0))<=max_stations,
			"Rolled operation station count must match selected difficulty range %d..%d"%[min_stations,max_stations])
		_check(int(opt.get("seed", 0)) != 0, "A rolled operation has no seed")
		print("[PASS] Operation list rolled on the island map verified")

	# 3. Shooting range barrels & target dummy
	_check(lobby._range_barrels.size() == 2, "Expected 2 shooting range barrels")
	for i in range(lobby._range_barrels.size()):
		_check(is_instance_valid(lobby._range_barrels[i]), "Shooting range barrel %d is invalid" % i)
	_check(is_instance_valid(lobby._range_dummy), "Shooting range target dummy is invalid")
	if is_instance_valid(lobby._range_dummy):
		_check(is_equal_approx(lobby._range_dummy.speed, 0.0), "Target dummy speed should be 0.0")
		_check(is_equal_approx(lobby._range_dummy.attack_damage, 0.0), "Target dummy attack_damage should be 0.0")
		_check(is_equal_approx(lobby._range_dummy.max_health, 300.0), "Target dummy max_health should be 300.0")
	print("[PASS] Shooting range barrels and stationary target dummy verified")

	# Teardown cleanly
	lobby.free()
	if has_node("/root/NetworkManager"):
		get_node("/root/NetworkManager").disconnect_network()
	await get_tree().process_frame

	if _failed:
		printerr("\n>>> LOBBY WORLD TESTS FAILED! <<<")
		get_tree().quit(1)
		return

	print("\n--- ALL LOBBY WORLD TESTS PASSED ---")
	get_tree().quit(0)


func _reachable_station_points(lobby:LobbyWorld,room:LobbyVietnamRoom,start:Vector2)->Dictionary:
	# Four-neighbour flood fill on the real room collision map, using player
	# clearance. No paths through the tower, tent, boxes or jungle walls.
	var spacing:=8.
	var begin:=Vector2i((start/spacing).round())
	var todo:Array[Vector2i]=[begin]
	var visited:Dictionary={begin:true}
	var points:Dictionary={}
	var i:=0
	while i<todo.size():
		var cell:=todo[i];i+=1
		var pos:=Vector2(cell)*spacing
		if not room.is_point_clear_of_walls(pos,12.5):continue
		var best:float=LobbyWorld.ZONE_RADIUS*LobbyWorld.ZONE_RADIUS
		var closest:=""
		for zone in lobby._zones:
			var d:=pos.distance_squared_to(zone.trigger)
			if d<=best:best=d;closest=str(zone.id)
		if not closest.is_empty() and not points.has(closest):points[closest]=pos
		if points.size()==lobby._zones.size():return points
		for step in [Vector2i.LEFT,Vector2i.RIGHT,Vector2i.UP,Vector2i.DOWN]:
			var nxt:Vector2i=cell+step
			if not visited.has(nxt):visited[nxt]=true;todo.append(nxt)
	return points
