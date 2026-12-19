extends Node2D


func _ready() -> void:
	print("--- BEGIN DEATH / SPECTATOR / MOUSE WHEEL VERIFICATION ---")
	_run_tests()


func _make_wheel_event(btn_index: MouseButton) -> InputEventMouseButton:
	var ev := InputEventMouseButton.new()
	ev.button_index = btn_index
	ev.pressed = true
	return ev


func _make_key_event(key: Key) -> InputEventKey:
	var ev := InputEventKey.new()
	ev.keycode = key
	ev.physical_keycode = key
	ev.pressed = true
	return ev


func _make_lmb_event() -> InputEventMouseButton:
	var ev := InputEventMouseButton.new()
	ev.button_index = MOUSE_BUTTON_LEFT
	ev.pressed = true
	return ev


func _run_tests() -> void:
	assert(has_node("/root/GameManager"), "GameManager autoload missing")
	var gm := get_node("/root/GameManager")
	var room_scene := load("res://world/rooms/room_0001.tscn") as PackedScene
	var world_scene := load("res://world/world.tscn") as PackedScene
	assert(room_scene != null and world_scene != null, "Failed to load room or world scene")

	# ------------------------------------------------------------------
	# 1. Mouse wheel weapon switching (Single Player)
	# ------------------------------------------------------------------
	gm.set_game_mode(GameManager.GameMode.SINGLE)
	var world_single := world_scene.instantiate() as WorldScene
	add_child(world_single)
	world_single.setup_world(room_scene, 1)

	var p_single := world_single.players[0]
	# Equip out-of-order to verify WEAPON_SLOT_ORDER sequential sorting (pistol -> shotgun -> uzi -> rocket)
	p_single.equip_weapon(WeaponRocket.new())
	p_single.equip_weapon(WeaponUZI.new())
	p_single.equip_weapon(WeaponShotgun.new())
	assert(p_single.weapons.size() == 4, "Expected 4 equipped weapons")
	assert(p_single.active_weapon.weapon_id == "pistol", "Initial active weapon should be pistol")
	assert(
		p_single.weapons[0].weapon_id == "pistol"
		and p_single.weapons[1].weapon_id == "shotgun"
		and p_single.weapons[2].weapon_id == "uzi"
		and p_single.weapons[3].weapon_id == "rocket",
		"Weapons must be sorted sequentially by HUD slot order"
	)

	# Wheel down -> next_weapon() (pistol -> shotgun -> uzi -> rocket -> pistol)
	p_single._unhandled_input(_make_wheel_event(MOUSE_BUTTON_WHEEL_DOWN))
	assert(p_single.active_weapon.weapon_id == "shotgun", "Wheel down should switch to shotgun, got %s" % p_single.active_weapon.weapon_id)
	p_single._unhandled_input(_make_wheel_event(MOUSE_BUTTON_WHEEL_DOWN))
	assert(p_single.active_weapon.weapon_id == "uzi", "Wheel down should switch to uzi, got %s" % p_single.active_weapon.weapon_id)
	p_single._unhandled_input(_make_wheel_event(MOUSE_BUTTON_WHEEL_DOWN))
	assert(p_single.active_weapon.weapon_id == "rocket", "Wheel down should switch to rocket, got %s" % p_single.active_weapon.weapon_id)
	p_single._unhandled_input(_make_wheel_event(MOUSE_BUTTON_WHEEL_DOWN))
	assert(p_single.active_weapon.weapon_id == "pistol", "Wheel down should wrap to pistol, got %s" % p_single.active_weapon.weapon_id)

	# Wheel up -> prev_weapon() (pistol -> rocket -> uzi -> shotgun -> pistol)
	p_single._unhandled_input(_make_wheel_event(MOUSE_BUTTON_WHEEL_UP))
	assert(p_single.active_weapon.weapon_id == "rocket", "Wheel up should wrap back to rocket, got %s" % p_single.active_weapon.weapon_id)
	p_single._unhandled_input(_make_wheel_event(MOUSE_BUTTON_WHEEL_UP))
	assert(p_single.active_weapon.weapon_id == "uzi", "Wheel up should switch to uzi, got %s" % p_single.active_weapon.weapon_id)
	p_single._unhandled_input(_make_wheel_event(MOUSE_BUTTON_WHEEL_UP))
	assert(p_single.active_weapon.weapon_id == "shotgun", "Wheel up should switch to shotgun, got %s" % p_single.active_weapon.weapon_id)

	# Wheel must be blocked when paused or when puppet/dead
	world_single.hud.set_paused(true)
	p_single._unhandled_input(_make_wheel_event(MOUSE_BUTTON_WHEEL_UP))
	assert(p_single.active_weapon.weapon_id == "shotgun", "Wheel must NOT switch weapon while paused")
	world_single.hud.set_paused(false)

	p_single.is_network_puppet = true
	p_single._unhandled_input(_make_wheel_event(MOUSE_BUTTON_WHEEL_UP))
	assert(p_single.active_weapon.weapon_id == "shotgun", "Puppet must NOT switch weapon locally")
	p_single.is_network_puppet = false

	p_single.take_damage(9999.0)
	assert(p_single.is_dead, "Single player should be dead")
	assert(world_single.is_game_over, "Single player death must trigger game over")
	assert(world_single.hud.game_over_overlay.visible, "GAME OVER overlay must show in Single mode on death")
	p_single._unhandled_input(_make_wheel_event(MOUSE_BUTTON_WHEEL_UP))
	assert(p_single.active_weapon.weapon_id == "shotgun", "Dead player must NOT switch weapon")

	world_single.dispose()
	world_single.queue_free()
	print("[PASS] Mouse wheel weapon switching & pause/dead/puppet guards verified")

	# ------------------------------------------------------------------
	# 2. 3-player Spectator Mode (Q / E / LMB) & Wave-End Respawn
	# ------------------------------------------------------------------
	gm.set_game_mode(GameManager.GameMode.COOP)
	var world := world_scene.instantiate() as WorldScene
	add_child(world)
	world.setup_world(room_scene, 3)
	assert(world.players.size() == 3, "Expected 3 players in test world")

	var p1 := world.players[0]
	var p2 := world.players[1]
	var p3 := world.players[2]
	p1.player_name = "Alpha"
	p2.player_name = "Bravo"
	p3.player_name = "Charlie"

	# Verify HUD 3rd player overhead bar support
	var p3_widgets := world.hud._get_or_create_overhead_widgets(3)
	assert(p3_widgets.has("bar") and p3_widgets["bar"] != null, "HUD must create overhead health bar for P3")

	# Kill P1 -> Game must NOT end, spectator mode turns on targeting P2
	p1.take_damage(9999.0)
	assert(p1.is_dead == true, "P1 must be dead")
	assert(world.is_game_over == false, "Match must NOT end when P2 & P3 are alive")
	assert(world.hud.game_over_overlay.visible == false, "GAME OVER overlay must remain hidden while teammates live")
	assert(world.is_spectating() == true, "Spectator mode must activate when local player dies and teammates live")
	assert(world.spectated_player == p2, "Initial spectated player should be P2")
	assert(world.hud.is_spectating_visible() == true, "HUD SpectatorBanner must be visible")
	assert(world.hud.spectator_label.text == "SPECTATING Bravo", "Expected 'SPECTATING Bravo', got '%s'" % world.hud.spectator_label.text)

	# Switch spectator target with E -> P3 ("Charlie")
	world._unhandled_input(_make_key_event(KEY_E))
	assert(world.spectated_player == p3, "E should cycle spectator to P3")
	assert(world.hud.spectator_label.text == "SPECTATING Charlie", "Expected 'SPECTATING Charlie', got '%s'" % world.hud.spectator_label.text)

	# Switch spectator target with LMB -> P2 ("Bravo")
	world._unhandled_input(_make_lmb_event())
	assert(world.spectated_player == p2, "LMB should cycle spectator back to P2")
	assert(world.hud.spectator_label.text == "SPECTATING Bravo", "Expected 'SPECTATING Bravo' after LMB")

	# Switch spectator target with Q -> P3 ("Charlie")
	world._unhandled_input(_make_key_event(KEY_Q))
	assert(world.spectated_player == p3, "Q should cycle spectator backwards to P3")
	assert(world.hud.spectator_label.text == "SPECTATING Charlie", "Expected 'SPECTATING Charlie' after Q")
	print("[PASS] 3-player spectator mode & Q/E/LMB switching verified")

	# Wave completion must immediately resurrect P1 and turn off spectator mode
	world.spawner.wave_completed.emit(1)
	assert(p1.is_dead == false, "P1 must resurrect immediately upon wave_completed")
	assert(p1.health > 0.0, "Resurrected P1 must have positive HP")
	assert(is_equal_approx(world.hud.current_player1_hp, p1.health), "HUD P1 HP must update after wave_completed respawn")
	assert(world.is_spectating() == false, "Spectator mode must deactivate after respawn")
	assert(world.hud.is_spectating_visible() == false, "HUD SpectatorBanner must hide after respawn")
	print("[PASS] Wave-end (wave_completed) respawn & spectator exit verified")

	# ------------------------------------------------------------------
	# 3. All players dead -> GAME OVER overlay + Retry + Main Menu -> LobbyWorld
	# ------------------------------------------------------------------
	p1.take_damage(9999.0)
	assert(world.is_game_over == false and world.hud.game_over_overlay.visible == false, "Not game over with 2 alive")
	p2.take_damage(9999.0)
	assert(world.is_game_over == false and world.hud.game_over_overlay.visible == false, "Not game over with 1 alive")
	assert(world.spectated_player == p3, "Spectator should auto-fallback to last alive player P3")

	p3.take_damage(9999.0)
	assert(world.is_game_over == true, "All players dead must set world.is_game_over = true")
	assert(world.hud.game_over_overlay.visible == true, "GAME OVER overlay must become visible when all players die")
	assert(world.hud.is_spectating_visible() == false, "Spectator banner must hide on GAME OVER")
	assert(world.hud.game_over_title_label.text == "GAME  OVER", "Title must be GAME  OVER")
	assert(gm.current_state == GameManager.State.DEBRIEF, "GameManager state must be DEBRIEF")
	print("[PASS] All-players-dead GAME OVER overlay verified")

	# Retry button resets the world cleanly
	world.hud.game_over_retry_button.pressed.emit()
	assert(world.is_game_over == false, "Retry must clear is_game_over")
	assert(world.hud.game_over_overlay.visible == false, "Retry must hide GAME OVER overlay")
	assert(world.players.size() == 2 or world.players.size() == 3, "Retry must respawn players")
	for pl in world.players:
		assert(not pl.is_dead, "All players must be alive after Retry")
	print("[PASS] GAME OVER Retry button verified")

	# Trigger GAME OVER again and test real scene transition to lobby_world.tscn
	for pl in world.players:
		pl.take_damage(9999.0)
	assert(world.hud.game_over_overlay.visible == true, "GAME OVER overlay visible before Main Menu click")

	# Make world the active current_scene and attach a /root watcher to verify clean transition
	var watcher_src := """extends Node
var ticks: int = 0
func _process(_delta: float) -> void:
	ticks += 1
	if ticks > 120:
		push_error("Timeout waiting for lobby_world.tscn transition!")
		get_tree().quit(1)
		return
	var cs := get_tree().current_scene
	if cs is LobbyWorld:
		assert(not get_tree().paused, "Tree must not be paused on LobbyWorld")
		assert(is_instance_valid(cs) and cs.is_inside_tree(), "LobbyWorld must be alive in the tree")
		assert(cs.visible, "LobbyWorld must be visible (no black screen)")
		var gm := get_node("/root/GameManager")
		assert(gm.current_state == GameManager.State.MAIN, "GameManager state must be MAIN on LobbyWorld")
		print("[PASS] Clean transition from GAME OVER -> lobby_world.tscn verified (alive, unpaused, state MAIN)")
		print("--- ALL DEATH / SPECTATOR / MOUSE WHEEL VERIFICATIONS PASSED ---")
		get_tree().quit(0)
"""
	var watcher_script := GDScript.new()
	watcher_script.source_code = watcher_src
	watcher_script.reload()
	var watcher := Node.new()
	watcher.name = "LobbyTransitionWatcher"
	watcher.set_script(watcher_script)
	get_tree().root.call_deferred("add_child", watcher)

	remove_child(world)
	get_tree().root.call_deferred("add_child", world)
	call_deferred("_finish_lobby_transition_test", world)


func _finish_lobby_transition_test(world: WorldScene) -> void:
	get_tree().current_scene = world
	get_node("/root/GameManager").current_world = world
	world.hud.game_over_menu_button.pressed.emit()
	queue_free()
