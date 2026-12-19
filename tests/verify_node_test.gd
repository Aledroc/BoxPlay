extends Node

func _ready() -> void:
	print("--- ROOM BASE AND ROOM 0001 VERIFICATION ---")
	
	# 1. Load room_base.tscn
	var room_base_scene = load("res://world/rooms/room_base.tscn")
	assert(room_base_scene != null, "Failed to load room_base.tscn")
	var room_base_inst = room_base_scene.instantiate()
	assert(room_base_inst != null, "Failed to instantiate room_base.tscn")
	assert(room_base_inst is RoomBase, "room_base_inst must be RoomBase")
	assert(room_base_inst.y_sort_enabled == true, "room_base must have y_sort_enabled = true")
	assert(room_base_inst.has_node("Background"), "Background missing in room_base")
	assert(room_base_inst.has_node("Walls"), "Walls missing in room_base")
	assert(room_base_inst.has_node("NavigationRegion2D"), "NavigationRegion2D missing in room_base")
	assert(room_base_inst.has_node("Spawners"), "Spawners missing in room_base")
	assert(room_base_inst.has_node("Spawners/SpawnP1"), "SpawnP1 missing in room_base")
	assert(room_base_inst.has_node("Spawners/SpawnP2"), "SpawnP2 missing in room_base")
	assert(room_base_inst.has_node("Spawners/ZombieSpawns"), "ZombieSpawns missing in room_base")
	assert(room_base_inst.has_node("Spawners/DevilSpawns"), "DevilSpawns missing in room_base")
	assert(room_base_inst.has_node("Spawners/BarrelSpawns"), "BarrelSpawns missing in room_base")
	assert(room_base_inst.has_node("Spawners/PickupSpawns"), "PickupSpawns missing in room_base")
	print("[PASS] room_base.tscn structure verified.")
	room_base_inst.queue_free()
	
	# 2. Load room_0001.tscn
	var room_0001_scene = load("res://world/rooms/room_0001.tscn")
	assert(room_0001_scene != null, "Failed to load room_0001.tscn")
	var room_0001_inst = room_0001_scene.instantiate()
	assert(room_0001_inst != null, "Failed to instantiate room_0001.tscn")
	assert(room_0001_inst is RoomBase, "room_0001_inst must inherit RoomBase")
	assert(room_0001_inst.y_sort_enabled == true, "room_0001 must have y_sort_enabled = true")
	
	# Check Background texture
	var bg = room_0001_inst.get_node("Background") as Sprite2D
	assert(bg != null, "Background node missing")
	assert(bg.texture != null, "Background texture missing")
	print("[PASS] Background texture loaded: ", bg.texture.resource_path, " size: ", bg.texture.get_size())
	assert(bg.texture.get_size() == Vector2(704, 544), "Background texture size mismatch (expected 704x544, 32px grid)")
	
	# Check NavigationRegion2D & NavigationPolygon
	var nav = room_0001_inst.get_node("NavigationRegion2D") as NavigationRegion2D
	assert(nav != null, "NavigationRegion2D node missing")
	assert(nav.navigation_polygon != null, "navigation_polygon property not assigned on NavigationRegion2D")
	var nav_poly = nav.navigation_polygon
	assert(nav_poly.vertices.size() > 0, "navigation_polygon vertices empty")
	assert(nav_poly.get_polygon_count() > 0, "navigation_polygon has no polygons")
	print("[PASS] NavigationRegion2D has navigation_polygon assigned: verts=%d, polys=%d" % [nav_poly.vertices.size(), nav_poly.get_polygon_count()])
	
	# Check Walls
	var walls = room_0001_inst.get_node("Walls") as StaticBody2D
	assert(walls != null, "Walls node missing")
	assert(walls.get_child_count() >= 6, "Walls collision shapes missing")
	print("[PASS] Walls node verified with %d collision shapes." % walls.get_child_count())
	
	# Check Spawners
	var p1_pos = room_0001_inst.get_p1_spawn_position()
	var p2_pos = room_0001_inst.get_p2_spawn_position()
	print("[PASS] P1 spawn: ", p1_pos, " P2 spawn: ", p2_pos)
	assert(p1_pos != Vector2.ZERO and p2_pos != Vector2.ZERO, "Player spawn positions invalid")
	
	var zombie_spawns = room_0001_inst.get_zombie_spawn_positions()
	print("[PASS] Zombie spawn points count: ", zombie_spawns.size(), " positions: ", zombie_spawns)
	assert(zombie_spawns.size() >= 4, "Expected at least 4 zombie spawn points")
	
	var barrel_spawns = room_0001_inst.get_barrel_spawn_positions()
	print("[PASS] Barrel spawn points count: ", barrel_spawns.size())
	assert(barrel_spawns.size() >= 4, "Expected barrel spawn points")
	
	var pickup_spawns = room_0001_inst.get_pickup_spawn_positions()
	print("[PASS] Pickup spawn points count: ", pickup_spawns.size())
	assert(pickup_spawns.size() >= 1, "Expected pickup spawn points")
	
	room_0001_inst.queue_free()
	print("--- ALL ROOM 0001 CHECKS PASSED SUCCESSFULLY ---")
	get_tree().quit(0)
