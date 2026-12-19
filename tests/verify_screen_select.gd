extends Node2D

func _ready() -> void:
	print("--- BEGIN VERIFYING SCREEN SELECT & MODE INITIALIZATION ---")
	
	# 1. Autoloads check
	assert(has_node("/root/GameManager"), "GameManager Autoload must exist")
	assert(has_node("/root/SaveData"), "SaveData Autoload must exist")
	var gm = get_node("/root/GameManager")
	var sd = get_node("/root/SaveData")
	
	# 2. Load and instantiate screen_select.tscn
	var select_scene: PackedScene = load("res://screens/screen_select.tscn")
	assert(select_scene != null, "screen_select.tscn must exist and load")
	print("[PASS] screen_select.tscn loaded successfully")
	
	var select_screen = select_scene.instantiate() as ScreenSelect
	assert(select_screen != null, "Failed to instantiate ScreenSelect")
	add_child(select_screen)
	print("[PASS] ScreenSelect instantiated and added to tree")
	
	# 3. Check font and styling
	var font = load("res://assets/fonts/arial_rounded_mt_bold.ttf")
	assert(font != null, "arial_rounded_mt_bold.ttf font file must exist")
	print("[PASS] Boxhead font arial_rounded_mt_bold.ttf verified")
	
	# 4. Check Map selection lists the canonical 18 rooms (BOXY, BUTTONS, MAZEY, ...)
	assert(select_screen.map_list != null, "map_list ItemList must exist")
	assert(select_screen.map_list.item_count == 18, "map_list must list all 18 canonical rooms, got %d" % select_screen.map_list.item_count)
	var map_0 = select_screen.map_list.get_item_text(0)
	var map_1 = select_screen.map_list.get_item_text(1)
	var map_2 = select_screen.map_list.get_item_text(2)
	assert(map_0 == "BOXY (room_0001)", "First map must be BOXY (room_0001), got: " + map_0)
	assert(map_1 == "BUTTONS (room_0002)", "Second map must be BUTTONS (room_0002), got: " + map_1)
	assert(map_2 == "MAZEY (room_0003)", "Third map must be MAZEY (room_0003), got: " + map_2)
	print("[PASS] Map list contains BOXY (room_0001), BUTTONS (room_0002), and MAZEY (room_0003)")

	# Test map switching and preview updates
	select_screen._on_map_selected(0)
	assert(select_screen.selected_room_idx == 0, "Selected room index should be 0")
	assert(select_screen.room_name_label.text == "BOXY", "Room label should be BOXY")
	assert(select_screen.map_preview.texture != null, "Map preview texture should be set")
	assert("thumbs/room_0001.png" in select_screen.map_preview.texture.resource_path, "Preview texture should be thumbs/room_0001.png")

	select_screen._on_map_selected(1)
	assert(select_screen.selected_room_idx == 1, "Selected room index should be 1")
	assert(select_screen.room_name_label.text == "BUTTONS", "Room label should be BUTTONS")
	assert(select_screen.map_preview.texture != null, "Map preview texture should be set")
	assert("thumbs/room_0002.png" in select_screen.map_preview.texture.resource_path, "Preview texture should be thumbs/room_0002.png")

	select_screen._on_map_selected(2)
	assert(select_screen.selected_room_idx == 2, "Selected room index should be 2")
	assert(select_screen.room_name_label.text == "MAZEY", "Room label should be MAZEY")
	assert(select_screen.map_preview.texture != null, "Map preview texture should be set")
	assert("thumbs/room_0003.png" in select_screen.map_preview.texture.resource_path, "Preview texture should be thumbs/room_0003.png")
	print("[PASS] Map switching and previews (thumbs/room_0001.png / room_0002.png / room_0003.png) verified")
	
	# 5. Check Mode selection logic & UI updates
	# Test Single Player mode
	select_screen._set_mode(GameManager.GameMode.SINGLE)
	assert(select_screen.current_mode == GameManager.GameMode.SINGLE, "Screen mode should be SINGLE")
	assert(gm.game_mode == GameManager.GameMode.SINGLE, "GameManager mode should be SINGLE")
	assert(gm.player_count == 1, "GameManager player_count should be 1 for SINGLE")
	assert("KILL ZOMBIES" in select_screen.objective_title.text, "Objective for SINGLE should be KILL ZOMBIES")
	print("[PASS] Mode SINGLE verified (p_count = 1, Objective = KILL ZOMBIES)")
	
	# Test Coop mode
	select_screen._set_mode(GameManager.GameMode.COOP)
	assert(select_screen.current_mode == GameManager.GameMode.COOP, "Screen mode should be COOP")
	assert(gm.game_mode == GameManager.GameMode.COOP, "GameManager mode should be COOP")
	assert(gm.player_count == 2, "GameManager player_count should be 2 for COOP")
	assert("KILL ZOMBIES" in select_screen.objective_title.text, "Objective for COOP should be KILL ZOMBIES")
	print("[PASS] Mode COOP verified (p_count = 2, Objective = KILL ZOMBIES)")
	
	# Test DeathMatch mode
	select_screen._set_mode(GameManager.GameMode.DEATHMATCH)
	assert(select_screen.current_mode == GameManager.GameMode.DEATHMATCH, "Screen mode should be DEATHMATCH")
	assert(gm.game_mode == GameManager.GameMode.DEATHMATCH, "GameManager mode should be DEATHMATCH")
	assert(gm.player_count == 2, "GameManager player_count should be 2 for DEATHMATCH")
	assert("EACH OTHER" in select_screen.objective_title.text, "Objective for DEATHMATCH should be KILL EACH OTHER")
	print("[PASS] Mode DEATHMATCH verified (p_count = 2, Objective = KILL EACH OTHER)")
	
	# 6. Test Start Game in each mode
	var world_scene: PackedScene = load("res://world/world.tscn")
	var room_scene: PackedScene = load("res://world/rooms/room_0001.tscn")
	assert(world_scene != null and room_scene != null, "World and Room scenes must be loadable")
	
	# Test start SINGLE
	gm.set_game_mode(GameManager.GameMode.SINGLE)
	var world_single = world_scene.instantiate() as WorldScene
	add_child(world_single)
	world_single.setup_world(room_scene, 1)
	assert(world_single.players.size() == 1, "Single mode must spawn 1 player")
	assert(world_single.is_deathmatch == false, "Single mode must not be deathmatch")
	assert(world_single.spawner != null, "Single mode must have spawner")
	world_single.queue_free()
	print("[PASS] Single game initialization from select screen verified")
	
	# Test start COOP
	gm.set_game_mode(GameManager.GameMode.COOP)
	var world_coop = world_scene.instantiate() as WorldScene
	add_child(world_coop)
	world_coop.setup_world(room_scene, 2)
	assert(world_coop.players.size() == 2, "Coop mode must spawn 2 players")
	assert(world_coop.is_deathmatch == false, "Coop mode must not be deathmatch")
	assert(world_coop.spawner != null, "Coop mode must have spawner")
	world_coop.queue_free()
	print("[PASS] Coop game initialization from select screen verified")
	
	# Test start DEATHMATCH
	gm.set_game_mode(GameManager.GameMode.DEATHMATCH)
	var world_dm = world_scene.instantiate() as WorldScene
	add_child(world_dm)
	world_dm.setup_world(room_scene, 2)
	assert(world_dm.players.size() == 2, "DeathMatch mode must spawn 2 players")
	assert(world_dm.is_deathmatch == true, "DeathMatch mode must be deathmatch")
	assert(world_dm.spawner == null, "DeathMatch mode must NOT have spawner (no zombies)")
	assert(world_dm.players[0].weapons.size() == 9, "DeathMatch P1 must have 9 weapons")
	assert(world_dm.players[1].weapons.size() == 9, "DeathMatch P2 must have 9 weapons")
	world_dm.queue_free()
	print("[PASS] DeathMatch game initialization from select screen verified")

	# DeathMatch leaves GameManager in DEATHMATCH mode (no spawner); restore SINGLE
	# so the Room 2/3 checks below run in the normal zombie-spawning mode.
	gm.set_game_mode(GameManager.GameMode.SINGLE)
	assert(gm.game_mode == GameManager.GameMode.SINGLE, "GameManager mode should be restored to SINGLE")
	assert(gm.player_count == 1, "GameManager player_count should be restored to 1 for SINGLE")

	# 7. Test Start Game on Room 2 (Buttons) and Room 3 (Mazey)
	var room2_scene: PackedScene = load("res://world/rooms/room_0002.tscn")
	assert(room2_scene != null, "room_0002.tscn must exist and load")
	var world_r2 = world_scene.instantiate() as WorldScene
	add_child(world_r2)
	world_r2.setup_world(room2_scene, 1)
	assert(world_r2.current_room != null, "World must have current_room for Room 2")
	assert(world_r2.players.size() == 1, "Player should be spawned in Room 2")
	assert(world_r2.spawner != null, "Spawner should be active in Room 2")
	world_r2.queue_free()
	print("[PASS] Game initialization on Room 2 (Buttons) verified")

	var room3_scene: PackedScene = load("res://world/rooms/room_0003.tscn")
	assert(room3_scene != null, "room_0003.tscn must exist and load")
	var world_r3 = world_scene.instantiate() as WorldScene
	add_child(world_r3)
	world_r3.setup_world(room3_scene, 2)
	assert(world_r3.current_room != null, "World must have current_room for Room 3")
	assert(world_r3.players.size() == 2, "2 Players should be spawned in Room 3")
	world_r3.queue_free()
	print("[PASS] Game initialization on Room 3 (Mazey) verified")
	
	select_screen.queue_free()
	print("--- ALL SCREEN SELECT VERIFICATIONS PASSED SUCCESSFULLY! ---")
	get_tree().quit(0)
