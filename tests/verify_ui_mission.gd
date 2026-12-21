extends Node2D

## Checks only what the operations UI adds: the mission HUD and the
## operation screen with its two phases.

const HUD_SCENE = preload("res://world/missions/mission_hud.tscn")
const SCREEN_SCENE = preload("res://screens/screen_operation.tscn")

var _failed: bool = false
var _picked_index: int = -1
var _difficulty_index: int = -1
var _start_index: int = -1
var _loadout: Array = []
var _ready_flag: bool = false
var _closed: bool = false


func _check(cond: bool, msg: String) -> void:
	if not cond:
		_failed = true
		push_error("ASSERTION FAILED: " + msg)


func _ready() -> void:
	print("--- VERIFYING MISSION UI (HUD + OPERATION SCREEN) ---")
	call_deferred("_run_tests")


func _run_tests() -> void:
	await _verify_hud()
	await _verify_screen()

	if _failed:
		printerr("\n>>> MISSION UI TESTS FAILED! <<<")
		get_tree().quit(1)
		return

	print("\n--- ALL MISSION UI TESTS PASSED ---")
	get_tree().quit(0)


func _verify_hud() -> void:
	var hud := HUD_SCENE.instantiate()
	_check(hud is MissionHud, "mission_hud.tscn must instantiate a MissionHud")
	add_child(hud)
	await get_tree().process_frame

	_check(hud.get_child(0).mouse_filter == Control.MOUSE_FILTER_IGNORE,
		"The mission HUD must ignore the mouse")

	hud.set_operation("ДЛИННЫЙ БАМБУК", "КАПИТАН")
	_check(hud.operation_label.text.contains("ДЛИННЫЙ БАМБУК"),
		"The operation name must be shown in the header")
	_check(hud.difficulty_label.text.contains("КАПИТАН"),
		"The difficulty title must be shown in the header")

	# The stations carry random callsigns, the name of the task stays hidden.
	hud.set_stations([
		{"index": 0, "title": "АЛЬФА-3", "desc": ""},
		{"index": 1, "title": "БРАВО-7", "desc": ""},
		{"index": 2, "title": "ОМЕГА-2", "desc": ""}
	])
	_check(hud.station_rows.size() == 3,
		"Three station rows expected, got %d" % hud.station_rows.size())
	_check(hud.station_count_label.text.contains("3"),
		"The station counter must show how many stations the run has")

	hud.set_station_state(0, "done", "1/1")
	hud.set_station_state(1, "active", "2/5")
	hud.set_station_state(2, "pending", "")
	_check(hud.station_count_label.text.contains("2/3"),
		"The station counter must show the current station of the total")
	_check(hud.progress_label.text == "40%",
		"The progress of the active station must be shown in percent, got %s" % hud.progress_label.text)
	_check(hud.active_task_label.text == "БРАВО-7",
		"The active task must show the callsign of the current station, got %s" % hud.active_task_label.text)
	_check(hud.active_desc_label.text == "",
		"The description of the task must stay hidden before the squad arrives")
	hud.set_active_desc("Выбить всех")
	_check(hud.active_desc_label.text == "Выбить всех",
		"The description must appear when the squad reached the station, got %s" % hud.active_desc_label.text)
	hud.set_station_state(1, "active", "3/5")
	_check(hud.active_desc_label.text == "Выбить всех",
		"The refresh of the station must not wipe the description, got %s" % hud.active_desc_label.text)

	var active_row: Dictionary = hud.station_rows[1]
	_check((active_row["bar"] as ProgressBar).visible,
		"The active station must show a progress bar")
	var done_row: Dictionary = hud.station_rows[0]
	_check(not (done_row["bar"] as ProgressBar).visible,
		"A finished station must not show a progress bar")
	var done_mark = done_row["mark"]
	_check(bool(done_mark.get("show_tick")),
		"A finished station must be marked with a tick")

	# The names of the modifiers are never shown, only their effect is.
	hud.set_modifiers(["НОЧЬ"])
	_check(hud.modifier_box.get_child_count() == 0,
		"The names of the modifiers must not be shown, got %d chips" % hud.modifier_box.get_child_count())
	_check(not hud.modifier_box.visible, "The modifier box must stay hidden")

	hud.set_timer(95.0)
	_check(hud.timer_label.visible, "The timer must be visible for a positive time")
	_check(hud.timer_label.text.contains("01:35"),
		"The timer must show minutes and seconds, got %s" % hud.timer_label.text)
	hud.set_timer(0.0)
	_check(not hud.timer_label.visible, "The timer must hide for a non positive time")

	hud.add_message("СТАНЦИЯ ВЫПОЛНЕНА")
	_check(hud.message_box.get_child_count() == 1,
		"A message must appear at the bottom")
	hud.clear_messages()
	_check(hud.message_box.get_child_count() == 0,
		"clear_messages() must remove every message")

	# The weapon slots of the combat HUD live in the bottom left corner.
	_check(hud.station_panel.offset_bottom <= 330.0,
		"The station panel must stay above the weapon slots of the combat HUD")
	var view_size := get_viewport().get_visible_rect().size
	_check(hud.station_panel.offset_bottom < view_size.y - 62.0,
		"The station panel must not reach the weapon slots of the combat HUD")

	print("[PASS] Mission HUD verified (stations, progress, modifiers, timer, messages, tick)")
	hud.queue_free()
	await get_tree().process_frame


func _verify_screen() -> void:
	var screen := SCREEN_SCENE.instantiate()
	_check(screen is ScreenOperation, "screen_operation.tscn must instantiate a ScreenOperation")
	# The lobby puts the screen into a canvas layer, the screen takes the size
	# of the viewport from there.
	var layer := CanvasLayer.new()
	add_child(layer)
	layer.add_child(screen)
	await get_tree().process_frame

	for sig in ["mission_picked", "difficulty_picked", "start_requested",
			"loadout_changed", "ready_changed", "closed"]:
		_check(screen.has_signal(sig), "ScreenOperation must have the signal " + sig)

	screen.mission_picked.connect(_on_mission_picked)
	screen.difficulty_picked.connect(_on_difficulty_picked)
	screen.start_requested.connect(_on_start_requested)
	screen.loadout_changed.connect(_on_loadout_changed)
	screen.ready_changed.connect(_on_ready_changed)
	screen.closed.connect(_on_closed)

	# --- phase one: the operations are pins on the island map ---------------
	screen.open_operation([
		{"name": "ДЛИННЫЙ БАМБУК", "difficulty": 5, "difficulty_title": "КАПИТАН",
			"stations": 7, "modifiers": ["НОЧЬ"], "seed": 11},
		{"name": "ТИХИЙ РУЧЕЙ", "difficulty": 2, "difficulty_title": "СТАРШИНА",
			"stations": 6, "modifiers": [], "seed": 12},
		{"name": "СТАРЫЙ МОСТ", "difficulty": 9, "difficulty_title": "КОМАНДИР",
			"stations": 8, "modifiers": ["ТУМАН", "МИННОЕ ПОЛЕ"], "seed": 13}
	], true)
	await get_tree().process_frame

	_check(screen.visible, "The screen must be visible after open_operation()")
	_check(screen.operation_rows.size() == 3,
		"Three operation pins expected, got %d" % screen.operation_rows.size())
	_check(screen.selected_index == 0, "The first operation must be preselected")

	# Every pin shows the name of the operation and the number of stations.
	var first_pin: Button = screen.operation_rows[0]
	_check(_text_of(first_pin).contains("ДЛИННЫЙ БАМБУК"),
		"The pin must show the name of its operation")
	_check(_text_of(first_pin).contains("7"),
		"The pin must show the number of stations of its operation")
	_check(first_pin.position != Vector2.ZERO,
		"The pin must stand on the map and not at the corner of the screen")
	var view_rect := Rect2(Vector2.ZERO, get_viewport().get_visible_rect().size)
	_check(view_rect.has_point(first_pin.position),
		"The pin must stand inside the screen")

	# Clicking a pin selects the operation.
	var second_pin: Button = screen.operation_rows[1]
	second_pin.emit_signal("pressed")
	_check(screen.selected_index == 1, "Clicking a pin must select that operation")
	_check(_picked_index == 1, "Clicking a pin must emit mission_picked")

	# The card of the picked operation shows its stations and its modifiers.
	var info_text := _text_of(screen.get_node("OperationInfo"))
	_check(info_text.contains("ТИХИЙ РУЧЕЙ"),
		"The card must show the name of the picked operation")
	_check(info_text.contains("СТАНЦИЙ: 6"),
		"The picked operation must show its number of stations")
	_check(info_text.contains("МОДИФИКАТОРЫ: НЕТ"),
		"The picked operation must show that it has no modifiers")
	screen.set_selected_mission(0)
	_check(_text_of(screen.get_node("OperationInfo")).contains("НОЧЬ"),
		"The picked operation must show its modifiers")

	# --- the difficulty ladder lies on the map ------------------------------
	_check(screen.difficulty_buttons.size() == MissionTypes.difficulty_count(),
		"The ladder must have one button per difficulty, got %d"
			% screen.difficulty_buttons.size())
	var level_button: Button = screen.difficulty_buttons[5]
	_check(level_button.text.contains("6"),
		"The ladder button must show the number of the level, got %s" % level_button.text)
	_check(level_button.text.contains("МАЙОР"),
		"The ladder button must show the title of the level, got %s" % level_button.text)

	level_button.emit_signal("pressed")
	_check(_difficulty_index == 5, "Clicking a level must emit difficulty_picked")
	_check(screen.difficulty_index == 5, "Clicking a level must highlight it")

	# set_difficulty only moves the highlight, it never answers with a signal.
	_difficulty_index = -1
	screen.set_difficulty(1)
	_check(_difficulty_index == -1, "set_difficulty() must not emit difficulty_picked")
	_check(screen.difficulty_index == 1, "set_difficulty() must move the highlight")
	_check((screen.difficulty_buttons[1] as Button).get_theme_color("font_color")
			== VietnamTheme.COL_GOLD,
		"The picked level of the ladder must be highlighted")

	# The start button of the host starts the run of the picked operation.
	screen.set_selected_mission(2)
	var start_button := _find_button(screen, "СТАРТ ОПЕРАЦИИ")
	_check(start_button != null, "The host must get the start button")
	if start_button:
		start_button.emit_signal("pressed")
	_check(_start_index == 2, "The start button must start the picked operation, got %d"
			% _start_index)

	# --- phase two: the loadout with the weapon icons -----------------------
	screen.open_loadout({
		"1": {"name": "ИГРОК 1", "ready": true},
		"2": {"name": "ИГРОК 2", "ready": false}
	})
	await get_tree().process_frame

	_check(screen.roster_box.get_child_count() == 2,
		"The roster must list both players")
	_check(_text_of(screen.roster_box).contains("ГОТОВ"),
		"The roster must show who is ready")
	_check(_text_of(screen.roster_box).contains("ЖДЁТ"),
		"The roster must show who is still waiting")

	_check(screen.loadout_rows.size() == 4,
		"Four loadout rows expected, got %d" % screen.loadout_rows.size())
	var primary_row: OptionButton = screen.loadout_rows["primary"]
	var primary_box := primary_row.get_parent().get_parent()
	_check(_text_of(primary_box).contains("ОСНОВНОЕ"),
		"The row must show the name of its category")
	var primary_icon: TextureRect = screen.loadout_icons["primary"]
	_check(primary_icon.texture != null, "The row must show the icon of the picked weapon")

	_check(primary_row.item_count == 3,
		"The primary dropdown must offer three weapons, got %d" % primary_row.item_count)
	_check(primary_row.get_item_text(2) == "ПП",
		"The dropdown must name every weapon, got %s" % primary_row.get_item_text(2))
	_check(primary_row.get_item_icon(2) == null,
		"The dropdown must stay small: no big picture inside the list")
	_check(primary_row.text == "ДРОБОВИК",
		"The dropdown must show the picked weapon, got %s" % primary_row.text)
	_check(_text_of(primary_box).contains("дробин по 51 урона"),
		"The row must show the description of the picked weapon")

	# Picking a weapon in the dropdown changes the loadout.
	primary_row.select(2)
	primary_row.emit_signal("item_selected", 2)

	_check(_loadout.size() == 4,
		"loadout_changed must carry one weapon per category, got %d" % _loadout.size())
	_check(_loadout[0] == "uzi",
		"The picked primary weapon must be first in the loadout, got %s" % str(_loadout[0]))
	_check(primary_row.text == "ПП",
		"The dropdown must show the weapon that was just picked, got %s" % primary_row.text)
	_check(_text_of(primary_box).contains("Автомат"),
		"The row must show the description of the weapon that was just picked")

	# The character model of the local player stands on the right.
	_check(screen.character_sprite != null, "The loadout phase needs a character model")
	if screen.character_sprite:
		_check(screen.character_sprite.sprite_frames != null,
			"The character model needs the frames of the skin")
		_check(screen.character_sprite.is_playing(),
			"The character model must play its animation")
	screen.set_character("bond")
	_check(screen.character_sprite.sprite_frames != null,
		"set_character() must load the frames of the skin")

	var ready_btn := _find_button(screen, "ГОТОВ")
	_check(ready_btn != null, "The ready button must exist")
	if ready_btn:
		ready_btn.emit_signal("toggled", true)
	_check(_ready_flag, "The ready toggle must report ready_changed")

	screen.set_all_ready(true)
	_check(screen.all_ready, "all_ready must be set")
	_check(_start_index == 2,
		"The host must get start_requested with the selected index, got %d" % _start_index)

	screen.close()
	_check(_closed, "close() must emit closed")

	print("[PASS] Operation screen verified (map pins, difficulty ladder, weapon icons, roster)")
	screen.queue_free()
	await get_tree().process_frame

	# A client only looks at the map, it never picks anything.
	_picked_index = -1
	_difficulty_index = -1
	_start_index = -1
	var client := SCREEN_SCENE.instantiate() as ScreenOperation
	var client_layer := CanvasLayer.new()
	add_child(client_layer)
	client_layer.add_child(client)
	await get_tree().process_frame
	client.mission_picked.connect(_on_mission_picked)
	client.difficulty_picked.connect(_on_difficulty_picked)
	client.start_requested.connect(_on_start_requested)
	client.open_operation([
		{"name": "СТАРЫЙ МОСТ", "difficulty": 0, "difficulty_title": "РЕКРУТ",
			"stations": 6, "modifiers": [], "seed": 13}
	], false)
	await get_tree().process_frame
	(client.operation_rows[0] as Button).emit_signal("pressed")
	_check(_picked_index == -1, "A client must not pick an operation")
	_check(client.selected_index != 0 or not client.is_host,
		"A client must not select an operation")
	(client.difficulty_buttons[3] as Button).emit_signal("pressed")
	_check(_difficulty_index == -1, "A client must not pick a difficulty")
	client.set_all_ready(true)
	_check(_start_index == -1, "A client must not emit start_requested")
	print("[PASS] Client screen watches the map instead of controlling it")
	client.queue_free()
	await get_tree().process_frame


## All the texts of a subtree, so the test can look for a caption.
func _text_of(node: Node) -> String:
	var out := ""
	if node is Label:
		out += (node as Label).text + "|"
	for child in node.get_children():
		out += _text_of(child)
	return out


func _find_button(node: Node, text: String) -> Button:
	if node is Button and (node as Button).text == text:
		return node as Button
	for child in node.get_children():
		var found := _find_button(child, text)
		if found:
			return found
	return null



func _on_mission_picked(index: int) -> void:
	_picked_index = index


func _on_difficulty_picked(index: int) -> void:
	_difficulty_index = index


func _on_start_requested(index: int) -> void:
	_start_index = index


func _on_loadout_changed(loadout: Array) -> void:
	_loadout = loadout


func _on_ready_changed(ready: bool) -> void:
	_ready_flag = ready


func _on_closed() -> void:
	_closed = true
