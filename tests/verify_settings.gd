extends Node2D

func _ready() -> void:
	print("--- VERIFYING SETTINGS, PAUSE & 60 TPS ---")

	assert(has_node("/root/Settings"), "Settings autoload missing!")
	assert(has_node("/root/SaveData"), "SaveData autoload missing!")
	assert(has_node("/root/SoundManager"), "SoundManager autoload missing!")
	assert(has_node("/root/InputManager"), "InputManager autoload missing!")

	var settings := get_node("/root/Settings")
	var save_data := get_node("/root/SaveData")
	var sm := get_node("/root/SoundManager")

	# 1. Verify physics TPS = 60 and game_pause includes ESC
	assert(Engine.physics_ticks_per_second == 60, "Expected physics_ticks_per_second == 60, got %d" % Engine.physics_ticks_per_second)
	var pause_events := InputMap.action_get_events("game_pause")
	var has_p := false
	var has_esc := false
	for ev in pause_events:
		if ev is InputEventKey:
			var k := (ev as InputEventKey).physical_keycode
			if k == KEY_P:
				has_p = true
			elif k == KEY_ESCAPE:
				has_esc = true
	assert(has_p and has_esc, "game_pause must include both KEY_P and KEY_ESCAPE")
	print("[PASS] 60 TPS and game_pause (P + ESC) verified")

	# 2. Verify defaults and audio application
	settings.reset_to_defaults()
	assert(is_equal_approx(settings.master_volume, 0.5), "Default master_volume should be 0.5")
	assert(is_equal_approx(settings.music_volume, 0.7), "Default music_volume should be 0.7")
	assert(is_equal_approx(settings.sfx_volume, 0.4), "Default sfx_volume should be 0.4")
	assert(settings.fps_limit == 60, "Default fps_limit should be 60")
	assert(Engine.max_fps == 60, "Engine.max_fps should be 60")
	assert(settings.vsync_enabled == true, "Default vsync_enabled should be true")
	assert(settings.get_player_name() == "Player", "Default player_name should be Player")
	assert(settings.get_player_skin() == "gijoe", "Default player_skin should be gijoe")

	var master_idx := AudioServer.get_bus_index("Master")
	assert(master_idx != -1, "Master bus missing")
	assert(is_equal_approx(AudioServer.get_bus_volume_db(master_idx), linear_to_db(0.5)), "Master bus volume mismatch")
	assert(is_equal_approx(sm.sfx_volume, 0.4), "SoundManager sfx_volume mismatch")
	assert(is_equal_approx(sm.music_volume, 0.7), "SoundManager music_volume mismatch")
	print("[PASS] Default audio (~50% master, ~40% sfx) & video settings verified")

	# 3. Verify runtime changes & profile sanitization
	settings.fps_limit = 120
	assert(Engine.max_fps == 120, "Engine.max_fps should update to 120")
	settings.fps_limit = 0
	assert(Engine.max_fps == 0, "Engine.max_fps should update to 0 (unlimited)")
	settings.fps_limit = -1
	assert(Engine.max_fps >= 30, "Monitor refresh fallback should be >= 30")

	settings.master_volume = 0.25
	assert(is_equal_approx(AudioServer.get_bus_volume_db(master_idx), linear_to_db(0.25)), "Master bus did not update")
	settings.sfx_volume = 0.8
	assert(is_equal_approx(sm.sfx_volume, 0.8), "SoundManager sfx_volume did not update")

	settings.set_player_name("  VeryLongPlayerName12345  ")
	assert(settings.get_player_name().length() <= 16, "Player name must be truncated to 16 chars")
	assert(settings.get_player_name() == "VeryLongPlayerNa", "Unexpected truncated player name: " + settings.get_player_name())
	settings.set_player_skin("bond")
	assert(settings.get_player_skin() == "bond", "Player skin should be bond")
	settings.set_player_skin("invalid_skin")
	assert(settings.get_player_skin() == "gijoe", "Invalid skin should fallback to gijoe")
	print("[PASS] Runtime FPS, volume, and profile sanitization verified")

	# 4. Verify non-destructive save/load preserving SaveData & Settings sections
	var tmp_cfg_path := "user://verify_settings_tmp.cfg"
	var seed_cfg := ConfigFile.new()
	seed_cfg.set_value("gameplay", "difficulty", 3)
	seed_cfg.set_value("selection", "level_index_single", 5)
	assert(seed_cfg.save(tmp_cfg_path) == OK, "Failed to seed temp config")

	settings.master_volume = 0.65
	settings.fps_limit = 144
	settings.set_player_name("BoxheadHero")
	settings.set_player_skin("swat")
	assert(settings.save_settings(tmp_cfg_path), "Settings.save_settings failed")

	var check_cfg := ConfigFile.new()
	assert(check_cfg.load(tmp_cfg_path) == OK, "Failed to reload temp config")
	assert(int(check_cfg.get_value("gameplay", "difficulty", -1)) == 3, "Settings.save_settings overwrote SaveData gameplay section!")
	assert(int(check_cfg.get_value("selection", "level_index_single", -1)) == 5, "Settings.save_settings overwrote SaveData selection section!")

	settings.reset_to_defaults()
	assert(settings.load_settings(tmp_cfg_path), "Settings.load_settings failed")
	assert(is_equal_approx(settings.master_volume, 0.65), "Loaded master_volume mismatch")
	assert(settings.fps_limit == 144, "Loaded fps_limit mismatch")
	assert(settings.get_player_name() == "BoxheadHero", "Loaded player_name mismatch")
	assert(settings.get_player_skin() == "swat", "Loaded player_skin mismatch")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(tmp_cfg_path))

	# Also verify SaveData.save_data() preserves [profile] in user://settings.cfg
	var had_user_cfg := FileAccess.file_exists(save_data.SAVE_PATH)
	var backup_bytes := PackedByteArray()
	if had_user_cfg:
		backup_bytes = FileAccess.get_file_as_bytes(save_data.SAVE_PATH)

	settings.reset_to_defaults()
	settings.set_player_name("PersistTest")
	settings.save_settings()
	save_data.save_data()
	settings.reset_to_defaults()
	settings.load_settings()
	assert(settings.get_player_name() == "PersistTest", "SaveData.save_data() overwrote Settings [profile]!")

	if had_user_cfg:
		var f := FileAccess.open(save_data.SAVE_PATH, FileAccess.WRITE)
		f.store_buffer(backup_bytes)
		f.close()
	else:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(save_data.SAVE_PATH))
	settings.load_settings()
	print("[PASS] Non-destructive save/load interoperability with SaveData verified")

	# 5. Verify screen_settings.tscn (standalone & overlay), screen_main.tscn, and hud.tscn pause menu
	var settings_scene := load("res://screens/screen_settings.tscn") as PackedScene
	assert(settings_scene != null, "Failed to load screen_settings.tscn")
	var s_standalone := settings_scene.instantiate() as Control
	add_child(s_standalone)
	assert(s_standalone.process_mode == Node.PROCESS_MODE_ALWAYS, "ScreenSettings must have PROCESS_MODE_ALWAYS")
	assert(s_standalone.back_button.text == "BACK", "Standalone ScreenSettings back button should say BACK")
	s_standalone.queue_free()

	var main_scene := load("res://screens/screen_main.tscn") as PackedScene
	assert(main_scene != null, "Failed to load screen_main.tscn")
	var main_ui := main_scene.instantiate() as Control
	add_child(main_ui)
	assert(main_ui.get_node_or_null("MenuContainer/SettingsButton") != null, "SettingsButton missing in screen_main")
	assert(main_ui.get_node_or_null("CheckUpdatesButton") != null, "CheckUpdatesButton missing in screen_main")
	main_ui.queue_free()

	var hud_scene := load("res://ui/hud.tscn") as PackedScene
	assert(hud_scene != null, "Failed to load ui/hud.tscn")
	var hud := hud_scene.instantiate() as InGameHUD
	add_child(hud)
	assert(hud.resume_button != null and hud.settings_button != null and hud.quit_button != null, "Pause buttons missing in HUD")
	hud.set_paused(true)
	assert(get_tree().paused == true, "Offline pause should pause SceneTree")
	assert(hud.pause_overlay.visible == true, "PauseOverlay should be visible")
	hud._on_settings_pressed()
	assert(hud._settings_overlay != null and hud._settings_overlay.is_overlay == true, "HUD should open ScreenSettings in overlay mode")
	assert(hud._settings_overlay.back_button.text == "CLOSE", "Overlay ScreenSettings button should say CLOSE")
	hud._settings_overlay._on_back_pressed()
	hud.set_paused(false)
	assert(get_tree().paused == false, "Unpause should unpause SceneTree")
	hud.queue_free()
	print("[PASS] ScreenSettings, ScreenMain, and HUD PauseOverlay verified")

	print("--- ALL SETTINGS VERIFICATIONS PASSED ---")
	get_tree().quit(0)
