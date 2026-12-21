extends Node

const SCREEN_SCENE: PackedScene = preload("res://screens/screen_operation.tscn")

var _failed: bool = false
var _last_loadout: Array = []
var _loadout_signal_count: int = 0
var _last_ready: bool = false
var _ready_signal_count: int = 0


func _check(cond: bool, msg: String) -> void:
	if not cond:
		_failed = true
		push_error("ASSERTION FAILED: " + msg)


func _ready() -> void:
	call_deferred("_run")


func _run() -> void:
	var screen := SCREEN_SCENE.instantiate() as ScreenOperation
	_check(screen != null, "Failed to instantiate screen_operation.tscn")
	if screen == null:
		get_tree().quit(1)
		return
	add_child(screen)
	await get_tree().process_frame

	screen.loadout_changed.connect(func(lo: Array) -> void:
		_last_loadout = lo.duplicate()
		_loadout_signal_count += 1
	)
	screen.ready_changed.connect(func(r: bool) -> void:
		_last_ready = r
		_ready_signal_count += 1
	)

	screen.open_loadout({1: {"name": "HOST", "ready": false}})
	await get_tree().process_frame

	# 1. All 4 slots and icons exist, primary is active.
	for cat_id in ["primary", "secondary", "heavy", "grenade"]:
		_check(screen.loadout_rows.has(cat_id), "Missing slot button for " + cat_id)
		_check(screen.loadout_icons.has(cat_id), "Missing slot icon for " + cat_id)
		_check(screen.loadout_icons[cat_id] is TextureRect, "Slot icon must be TextureRect for " + cat_id)
	_check(screen._active_slot_id == "primary", "Primary slot must be active by default")

	# 2. Switch primary weapon from shotgun -> uzi.
	var prev_icon_tex: Texture2D = screen.loadout_icons["primary"].texture
	screen.select_weapon("primary", "uzi")
	await get_tree().process_frame

	_check(str(screen.current_loadout[0]) == "uzi", "current_loadout[0] must be 'uzi'")
	_check(_loadout_signal_count == 1 and str(_last_loadout[0]) == "uzi", "loadout_changed must emit with 'uzi'")
	_check(screen._preview_name.text == "ПП", "Preview title must update to 'ПП'")
	_check(screen._stat_bars["fire_rate"].value == 95.0, "fire_rate bar must update for 'uzi'")
	var uzi_icon_tex: Texture2D = screen.loadout_icons["primary"].texture
	_check(screen._preview_icon.texture == uzi_icon_tex, "Preview icon must match slot icon")
	if prev_icon_tex != null and uzi_icon_tex != null:
		_check(prev_icon_tex != uzi_icon_tex, "Primary slot icon texture must change when switching weapon")

	# 3. Switch active slot to heavy and pick rocket.
	screen.select_loadout_slot("heavy")
	await get_tree().process_frame
	_check(screen._active_slot_id == "heavy", "Active slot must be 'heavy'")
	screen.select_weapon("heavy", "rocket")
	await get_tree().process_frame
	_check(str(screen.current_loadout[2]) == "rocket", "current_loadout[2] must be 'rocket'")
	_check(screen._preview_name.text == "РАКЕТА", "Preview title must update to 'РАКЕТА'")
	_check(screen.loadout_icons["heavy"].texture == screen._preview_icon.texture, "Heavy slot icon must match preview icon")

	# 4. Roster & ready button.
	screen.set_roster({1: {"name": "HOST", "ready": true}, 2: {"name": "ALLY", "ready": false}})
	_check(screen.roster_box.get_child_count() == 2, "Roster must show 2 players")
	screen._ready_button.button_pressed = true
	await get_tree().process_frame
	_check(_ready_signal_count == 1 and _last_ready, "ready_changed(true) must emit when pressing ready")

	# 5. D3: All 8 weapon icons exist in res://assets/weapons/icons/ at 512x256.
	for wid in ["pistol", "shotgun", "uzi", "railgun", "mine", "barrel", "rocket", "grenade"]:
		var expected_path := "res://assets/weapons/icons/%s.png" % wid
		_check(ResourceLoader.exists(expected_path), "Missing weapon icon: " + expected_path)
		var tex: Texture2D = screen._weapon_icon(wid)
		_check(tex != null, "screen._weapon_icon('%s') returned null" % wid)
		if tex != null:
			_check(tex.resource_path == expected_path, "Icon for '%s' must load from %s (got %s)" % [wid, expected_path, tex.resource_path])
			_check(tex.get_size() == Vector2(512, 256), "Icon for '%s' must be 512x256 (got %s)" % [wid, str(tex.get_size())])

	if _failed:
		print("FAIL: verify_loadout_screen")
		get_tree().quit(1)
		return
	print("PASS: verify_loadout_screen")
	get_tree().quit(0)
