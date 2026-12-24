extends Node

const PLAYER_SCENE: PackedScene = preload("res://entities/player.tscn")
const HUD_SCENE: PackedScene = preload("res://ui/hud.tscn")

var _failed: bool = false


func _ready() -> void:
	await get_tree().process_frame
	_test_magazines_and_discard()
	_test_infinite_secondary_mag()
	_test_crouch_and_dive_and_stamina()
	_test_hud_tactical_api()
	if _failed:
		push_error("F3 TACTICS VERIFICATION FAILED")
		get_tree().quit(1)
		return
	print("ALL F3 TACTICS CHECKS PASSED")
	get_tree().quit(0)


func _check(cond: bool, msg: String) -> void:
	if not cond:
		_failed = true
		push_error("FAIL: " + msg)
	else:
		print("OK: " + msg)


func _test_magazines_and_discard() -> void:
	var p: PlayerEntity = PLAYER_SCENE.instantiate()
	add_child(p)
	var m16: WeaponBase = p.equip_weapon_by_id("m16a1")
	p.select_weapon_index(p.weapons.find(m16))
	_check(m16 != null, "m16a1 equipped")
	_check(m16.mag_ammo == m16.mag_size and m16.magazines_left == m16.mag_count-1, "primary starts full with configured increased reserve")

	for _i in range(5):
		m16.reset_cooldown()
		var fired: bool = p.fire_active_weapon()
		_check(fired, "m16a1 shot fired")
	_check(m16.mag_ammo == 15, "m16a1 mag_ammo is 15 after 5 shots")

	var reloading: bool = p.try_reload()
	_check(reloading, "m16a1 reload started")
	_check(m16.is_reloading, "m16a1 is_reloading true")
	_check(m16.mag_ammo == 0, "partial mag remainder discarded")
	_check(m16.magazines_left == m16.mag_count-2, "one spare magazine consumed")
	_check(not p.fire_active_weapon(), "cannot fire while reloading")

	m16._physics_process(m16.reload_time + 0.1)
	_check(not m16.is_reloading, "m16a1 reload finished")
	_check(m16.mag_ammo == 20, "m16a1 mag refilled to 20")
	p.queue_free()


func _test_infinite_secondary_mag() -> void:
	var p: PlayerEntity = PLAYER_SCENE.instantiate()
	add_child(p)
	var pistol: WeaponBase = p.equip_weapon_by_id("m1911")
	p.select_weapon_index(p.weapons.find(pistol))
	_check(pistol.mag_ammo == 7 and pistol.magazines_left == -1, "m1911 infinite mags")
	pistol.reset_cooldown()
	p.fire_active_weapon()
	_check(pistol.mag_ammo == 6, "m1911 fired 1 round")
	_check(p.try_reload(), "m1911 reload started")
	pistol._physics_process(pistol.reload_time + 0.1)
	_check(pistol.mag_ammo == 7 and pistol.magazines_left == -1, "m1911 refilled without consuming mags")
	p.queue_free()


func _test_crouch_and_dive_and_stamina() -> void:
	var p: PlayerEntity = PLAYER_SCENE.instantiate()
	add_child(p)
	p.toggle_crouch()
	_check(p.is_crouching, "player is crouching")
	_check(is_equal_approx(p.get_spread_multiplier(), 0.6), "crouch spread mult is 0.6")
	p.toggle_crouch()
	_check(not p.is_crouching, "player stood up")

	var dove: bool = p.try_dive(Vector2.RIGHT)
	_check(dove, "dive started")
	_check(p.is_diving, "is_diving true")
	_check(is_equal_approx(p.stamina, 75.0), "dive costs 25 stamina")
	_check(not p.fire_active_weapon(), "cannot fire during dive")

	p._update_stamina_and_dive(1.1)
	_check(not p.is_diving, "dive ends after 1s")

	# Wait out regen delay (1.5s) then verify stamina regenerates
	p._update_stamina_and_dive(1.6)
	p._update_stamina_and_dive(0.5)
	_check(p.stamina > 75.0, "stamina regenerates after delay")
	p.queue_free()


func _test_hud_tactical_api() -> void:
	var hud: InGameHUD = HUD_SCENE.instantiate()
	add_child(hud)
	hud.set_magazine_status(15, 20, 6, false)
	_check(hud.mag_status_label != null and hud.mag_status_label.text == "MAG: 15/20  [6]", "HUD mag label updated")
	hud.set_magazine_status(0, 20, 5, true)
	_check(hud.mag_status_label.text == "RELOADING...", "HUD shows RELOADING...")
	hud.set_stamina(42.0, 100.0)
	_check(is_equal_approx(hud.stamina_bar.value, 42.0), "HUD stamina bar updated")
	hud.set_posture(true, false, false)
	_check(hud.posture_label.text == "CROUCH", "HUD posture CROUCH")
	hud.set_posture(false, true, false)
	_check(hud.posture_label.text == "DIVE", "HUD posture DIVE")
	hud.queue_free()
