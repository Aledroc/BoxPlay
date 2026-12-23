extends Node

## The game saves the progress on every killed monster, and every save
## re-registers the input actions. Re-creating an action releases every key
## that is held at that moment, so the player stops in the middle of a walk
## and only moves again after the key is pressed anew.

func _ready() -> void:
	var im := get_node("/root/InputManager")
	var sd := get_node("/root/SaveData")

	# A held movement key.
	_key(KEY_W, true)
	await get_tree().process_frame
	if not Input.is_action_pressed("p1_move_up"):
		_fail("The key W must be pressed")
		return
	if im.get_p1_move_vector() != Vector2(0.0, -1.0):
		_fail("The movement vector is wrong: " + str(im.get_p1_move_vector()))
		return

	# The save of the game re-registers the actions.
	sd.settings_changed.emit()
	await get_tree().process_frame
	if not Input.is_action_pressed("p1_move_up"):
		_fail("The held key was released by the save of the settings")
		return
	if im.get_p1_move_vector() != Vector2(0.0, -1.0):
		_fail("The movement vector is wrong after the save: " + str(im.get_p1_move_vector()))
		return

	# A key whose binding changes is released: the old key does not belong to
	# the action any more and it must not stay pressed forever.
	var old_up: int = sd.p1_key_move_up
	sd.p1_key_move_up = KEY_UP
	im.register_input_actions()
	await get_tree().process_frame
	if Input.is_action_pressed("p1_move_up"):
		_fail("The key with the changed binding must not stay pressed")
		return
	sd.p1_key_move_up = old_up
	im.register_input_actions()
	await get_tree().process_frame

	_key(KEY_W, false)
	await get_tree().process_frame
	if Input.is_action_pressed("p1_move_up"):
		_fail("The key W must be released")
		return

	print("PASS: verify_input_rebind")
	get_tree().quit(0)


func _key(code: Key, pressed: bool) -> void:
	var ev := InputEventKey.new()
	ev.keycode = code
	ev.physical_keycode = code
	ev.pressed = pressed
	ev.echo = false
	Input.parse_input_event(ev)


func _fail(msg: String) -> void:
	printerr("FAIL: " + msg)
	get_tree().quit(1)
