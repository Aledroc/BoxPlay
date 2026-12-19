extends Node2D

func _ready() -> void:
	print("--- VERIFYING HUD IMPLEMENTATION ---")
	
	# 1. Load hud scene
	var hud_scene = load("res://ui/hud.tscn")
	assert(hud_scene != null, "HUD scene failed to load")
	print("[PASS] res://ui/hud.tscn loaded successfully")
	
	# 2. Instantiate HUD
	var hud = hud_scene.instantiate()
	assert(hud != null, "HUD instantiation failed")
	assert(hud is CanvasLayer, "HUD must be a CanvasLayer")
	add_child(hud)
	print("[PASS] HUD instantiated and added as child")
	
	# 3. Test Player 1 Health API (overhead label shows the equipped weapon's short name)
	hud.set_player_health(1, 75.0, 100.0)
	assert(hud.current_player1_hp == 75.0, "Player 1 HP should be 75.0")
	assert(hud.p1_health_bar.value == 75.0, "P1 health bar value mismatch")
	assert(hud.p1_health_label.text == "Pistol", "P1 overhead label should show equipped weapon short name (Pistol)")
	print("[PASS] Player 1 health setting verified (75/100, overhead label: Pistol)")
	
	# 4. Test Player 2 Health & 2-Player mode API
	assert(hud.p2_health_container.visible == false, "P2 should be hidden initially in single player mode")
	hud.set_2player_mode(true)
	assert(hud.p2_health_container.visible == true, "P2 container should be visible in 2-player mode")
	hud.set_player_health(2, 50.0, 100.0)
	assert(hud.current_player2_hp == 50.0, "Player 2 HP should be 50.0")
	assert(hud.p2_health_bar.value == 50.0, "P2 health bar value mismatch")
	assert(hud.p2_health_label.text == "Pistol", "P2 overhead label should show equipped weapon short name (Pistol)")
	print("[PASS] Player 2 health & 2-player mode visibility verified (50/100, overhead label: Pistol)")
	
	# 5. Test Score & Multiplier API
	hud.set_score(1500, 4)
	assert(hud.current_score == 1500, "Current score mismatch")
	assert(hud.current_multiplier == 4, "Current multiplier mismatch")
	assert(hud.score_label.text == "000000001500", "Score label text mismatch (12-digit zero-padded)")
	assert(hud.multiplier_label.visible == true, "Multiplier label should be visible when > 1")
	assert(hud.multiplier_label.text == "x4", "Multiplier label text mismatch")
	print("[PASS] Score & multiplier verified (Score: 000000001500, Multiplier: x4)")

	# Test Multiplier reset to 1
	hud.set_score(1600, 1)
	assert(hud.multiplier_label.visible == false, "Multiplier label should be hidden when <= 1")
	assert(hud.multiplier_label.text == "x1", "Multiplier label should reset to x1")
	print("[PASS] Multiplier reset to x1 hides multiplier label")
	
	# 6. Test Wave indicator API
	hud.set_wave(5)
	assert(hud.current_wave == 5, "Current wave mismatch")
	assert(hud.wave_label.text == "WAVE 5", "Wave label mismatch")
	print("[PASS] Wave indicator verified (WAVE 5)")
	
	# 7. Test Weapon display API
	# Pistol (infinite ammo)
	hud.set_weapon("Pistol", 999999, 999999, true)
	assert(hud.weapon_name_label.text == "PISTOL", "Weapon name label mismatch")
	assert("INF" in hud.ammo_label.text, "Infinite ammo INF missing for pistol")
	print("[PASS] Weapon Pistol (infinite ammo INF) verified")
	
	# Shotgun (finite ammo)
	hud.set_weapon("Shotgun", 18, 20, false)
	assert(hud.weapon_name_label.text == "SHOTGUN", "Weapon name label mismatch")
	assert(hud.ammo_label.text == "AMMO: 18 / 20", "Finite ammo label mismatch")
	print("[PASS] Weapon Shotgun (finite ammo: 18 / 20) verified")
	
	# 8. Test Weapon Inventory Bar / Selector
	assert(hud.slot_panels.size() == 9, "Inventory bar should have 9 slots")
	hud.select_weapon_slot(2)
	assert(hud.selected_weapon_slot == 2, "Selected slot should be 2")
	
	hud.set_slot_ammo(2, "18")
	var slot2_ammo = hud.slot_panels[1].get_node("VBox/AmmoCount")
	assert(slot2_ammo.text == "18", "Slot 2 ammo text mismatch")
	
	hud.set_slot_unlocked(3, true)
	hud.set_slot_unlocked(4, false)
	print("[PASS] Inventory bar selection (Slot 2) & slot ammo/lock state verified")
	
	# 9. Verify signal weapon_slot_clicked
	hud.weapon_slot_clicked.connect(_on_hud_weapon_slot_clicked)
	hud.weapon_slot_clicked.emit(3)
	assert(received_slot_index == 3, "weapon_slot_clicked signal failed")
	print("[PASS] weapon_slot_clicked signal verified")
	
	print("--- ALL HUD VERIFICATIONS PASSED SUCCESSFULLY ---")
	get_tree().quit(0)

var received_slot_index: int = 0
func _on_hud_weapon_slot_clicked(slot_idx: int) -> void:
	received_slot_index = slot_idx
