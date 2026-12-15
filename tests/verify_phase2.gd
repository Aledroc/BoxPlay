extends Node2D

func _ready() -> void:
	print("--- VERIFYING PHASE 2: ROOM & NAVIGATION ---")
	
	# 1. Check room_0001 scene exists and can be loaded
	var room_scene = load("res://world/rooms/room_0001.tscn")
	assert(room_scene != null, "Failed to load room_0001.tscn")
	print("[PASS] room_0001.tscn loaded successfully")
	
	# 2. Instantiate room
	var room = room_scene.instantiate()
	assert(room != null, "Failed to instantiate room_0001")
	print("[PASS] room_0001 instantiated")
	
	# 3. Check navigation region
	var nav_region = room.get_node_or_null("NavigationRegion2D")
	assert(nav_region != null, "NavigationRegion2D node missing in room_0001")
	assert(nav_region.navigation_polygon != null, "navigation_polygon resource missing in NavigationRegion2D")
	print("[PASS] NavigationRegion2D and NavigationPolygon verified")
	
	# 4. Check Spawner positions
	var p1_pos = room.get_p1_spawn_position()
	var p2_pos = room.get_p2_spawn_position()
	assert(p1_pos != Vector2.ZERO, "P1 spawn position should be non-zero")
	assert(p2_pos != Vector2.ZERO, "P2 spawn position should be non-zero")
	assert(p1_pos != p2_pos, "P1 and P2 spawn positions must be different")
	print("[PASS] Player spawn markers: P1 at ", p1_pos, ", P2 at ", p2_pos)
	
	var zombie_spawns = room.get_zombie_spawn_positions()
	assert(zombie_spawns.size() >= 4, "Expected at least 4 zombie spawn points")
	print("[PASS] Zombie spawn points count: ", zombie_spawns.size())
	
	var barrel_spawns = room.get_barrel_spawn_positions()
	assert(barrel_spawns.size() > 0, "Barrel spawn points missing")
	print("[PASS] Barrel spawn points count: ", barrel_spawns.size())
	
	# 5. Check Walls static collision
	var walls = room.get_node_or_null("Walls")
	assert(walls != null, "StaticBody2D Walls missing")
	assert(walls.get_child_count() > 0, "Walls should have collision shapes")
	print("[PASS] Walls collision shapes verified (count: ", walls.get_child_count(), ")")
	
	# Clean up
	room.free()
	print("--- ALL PHASE 2 VERIFICATIONS PASSED ---")
	get_tree().quit(0)
