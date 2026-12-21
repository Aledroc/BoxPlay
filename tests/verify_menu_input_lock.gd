extends Node

const LOBBY_SCENE: PackedScene = preload("res://world/lobby_world.tscn")

func _ready() -> void:
	var lobby := LOBBY_SCENE.instantiate() as LobbyWorld
	if not lobby:
		_fail("Could not instantiate LobbyWorld")
		return
	add_child(lobby)
	await get_tree().process_frame
	await get_tree().physics_frame

	var local_p: PlayerEntity = lobby._get_local_player()
	if not is_instance_valid(local_p):
		_fail("Local player not found in LobbyWorld")
		return

	if lobby.is_any_menu_open():
		_fail("Expected no menu open initially")
		return
	if local_p.input_locked:
		_fail("Expected local_p.input_locked == false initially")
		return
	if not local_p._can_switch_weapon_with_wheel():
		_fail("Expected wheel switch enabled initially")
		return

	var base_projectiles := _count_projectiles(lobby)

	var cases: Array[Array] = [
		["operation", func(): lobby._show_operation_options([{"name": "TEST OP", "difficulty": 0, "difficulty_title": "РЯДОВОЙ", "stations": 2, "modifiers": [], "seed": 42}])],
		["difficulty", func(): lobby._open_difficulty_screen()],
		["bestiary", func(): lobby._open_bestiary_screen()],
		["pause", func(): lobby._open_pause_modal()],
		["skin", func(): lobby._open_skin_modal()],
		["join", func(): lobby._open_join_modal()],
	]

	for c in cases:
		var label: String = str(c[0])
		var open_fn: Callable = c[1]
		lobby._close_modals()
		open_fn.call()
		lobby._sync_local_player_input_lock()
		if not lobby.is_any_menu_open():
			_fail("is_any_menu_open() should be true for: " + label)
			return
		if not local_p.input_locked:
			_fail("local_p.input_locked should be true for: " + label)
			return
		if local_p.fire_active_weapon():
			_fail("fire_active_weapon() should return false for: " + label)
			return
		if local_p._can_switch_weapon_with_wheel():
			_fail("_can_switch_weapon_with_wheel() should return false for: " + label)
			return
		var after_count := _count_projectiles(lobby)
		if after_count != base_projectiles:
			_fail("Projectile spawned while menu open: " + label)
			return

	lobby._close_modals()
	lobby._sync_local_player_input_lock()
	if lobby.is_any_menu_open():
		_fail("Expected no menu open after _close_modals()")
		return
	if local_p.input_locked:
		_fail("Expected local_p.input_locked == false after _close_modals()")
		return
	if not local_p.fire_active_weapon():
		_fail("Expected fire_active_weapon() == true after closing menus")
		return

	var final_count := _count_projectiles(lobby)
	if final_count <= base_projectiles:
		_fail("Expected projectile to spawn after closing menus")
		return

	print("PASS: verify_menu_input_lock")
	get_tree().quit(0)


func _count_projectiles(lobby: LobbyWorld) -> int:
	var count := lobby.projectiles.get_child_count() if lobby.projectiles else 0
	for child in get_children():
		if child is BulletProjectile:
			count += 1
	return count


func _fail(msg: String) -> void:
	printerr("FAIL: " + msg)
	get_tree().quit(1)
