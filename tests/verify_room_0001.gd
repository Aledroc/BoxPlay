extends Node2D

func _ready() -> void:
	print("--- STARTING ROOM 0001 VERIFICATION ---")
	
	var room_scene = load("res://world/rooms/room_0001.tscn")
	assert(room_scene != null, "FAIL: room_0001.tscn not found")
	print("[PASS] Room scene loaded successfully")
	
	var room = room_scene.instantiate()
	assert(room != null, "FAIL: Room instantiation failed")
	add_child(room)
	print("[PASS] Room instantiated and added as child")
	
	assert(room.has_method("get_spawn_points_player"), "FAIL: get_spawn_points_player missing")
	assert(room.has_method("get_spawn_points_zombie"), "FAIL: get_spawn_points_zombie missing")
	print("[PASS] Room API methods verified")
	
	var p_spawns = room.get_spawn_points_player()
	assert(p_spawns.size() >= 2, "FAIL: Expected at least 2 player spawn points")
	print("[PASS] Player spawn points verified (count: ", p_spawns.size(), ")")
	
	var z_spawns = room.get_spawn_points_zombie()
	assert(z_spawns.size() >= 4, "FAIL: Expected at least 4 zombie spawn points")
	print("[PASS] Zombie spawn points verified (count: ", z_spawns.size(), ")")
	
	print("--- ALL ROOM 0001 VERIFICATIONS PASSED ---")
	get_tree().quit(0)
