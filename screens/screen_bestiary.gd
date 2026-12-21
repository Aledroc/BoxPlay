class_name ScreenBestiary
extends Control

## Full-screen enemy dossier (bestiary) styled with VietnamTheme.
## Unlocks each monster entry after its first kill recorded in SaveData.

signal closed

var selected_id: String = "zombie"

var header_label: Label = null
var monster_buttons: Dictionary = {}
var portrait_rect: ColorRect = null
var portrait_code_label: Label = null
var name_label: Label = null
var status_label: Label = null
var kills_label: Label = null
var stats_label: Label = null
var weakness_label: Label = null
var lore_label: Label = null
var close_button: Button = null

var _built: bool = false


func _ready() -> void:
	_build_ui()
	visible = false


func _unhandled_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("ui_cancel"):
		close_screen()
		get_viewport().set_input_as_handled()


func open_screen(initial_id: String = "") -> void:
	_build_ui()
	if initial_id != "" and Bestiary.has_entry(initial_id):
		selected_id = initial_id
	elif not Bestiary.has_entry(selected_id):
		var ids := Bestiary.entry_ids()
		if ids.size() > 0:
			selected_id = ids[0]
	refresh()
	visible = true


func close_screen() -> void:
	visible = false
	closed.emit()


func select_monster(monster_id: String) -> void:
	_build_ui()
	if not Bestiary.has_entry(monster_id):
		return
	selected_id = monster_id
	refresh()


func refresh() -> void:
	_build_ui()
	var entries := Bestiary.all_entries()
	var unlocked_total := _get_unlocked_count()
	if header_label:
		header_label.text = "ДОСЬЕ ПРОТИВНИКА (%d / %d)" % [unlocked_total, entries.size()]

	for i in range(entries.size()):
		var entry := entries[i]
		var mid := String(entry.get("id", ""))
		var btn: Button = monster_buttons.get(mid, null) as Button
		if not btn:
			continue
		var unlocked := _is_unlocked(mid)
		if unlocked:
			btn.text = "%d. %s" % [i + 1, String(entry.get("name", mid))]
		else:
			btn.text = "%d. ??? (НЕИЗВЕСТНО)" % [i + 1]
		btn.disabled = false
		if mid == selected_id:
			btn.add_theme_color_override("font_color", Color(0.91, 0.77, 0.28, 1.0))
		elif unlocked:
			btn.add_theme_color_override("font_color", Color(0.94, 0.91, 0.80, 1.0))
		else:
			btn.add_theme_color_override("font_color", Color(0.62, 0.58, 0.48, 0.85))

	var current := Bestiary.get_entry(selected_id)
	if current.is_empty():
		return

	var is_open := _is_unlocked(selected_id)
	var kills := _get_kills(selected_id)
	var min_diff := int(current.get("min_difficulty", 1))
	var diff_info := MissionTypes.difficulty_by_index(clampi(min_diff - 1, 0, MissionTypes.difficulty_count() - 1))
	var diff_name := String(diff_info.get("name", "РЯДОВОЙ"))

	if portrait_rect:
		portrait_rect.color = (current.get("accent_color", Color(0.35, 0.40, 0.25)) as Color) if is_open else Color(0.14, 0.14, 0.12, 1.0)
	if portrait_code_label:
		portrait_code_label.text = String(current.get("code", "???")) if is_open else "???"
		portrait_code_label.add_theme_color_override(
			"font_color",
			Color(0.98, 0.94, 0.80, 1.0) if is_open else Color(0.55, 0.52, 0.45, 0.85)
		)

	if kills_label:
		kills_label.text = "Уничтожено: %d" % kills

	if is_open:
		if name_label:
			name_label.text = String(current.get("name", selected_id))
		if status_label:
			status_label.text = "ОТКРЫТО • Появляется с ур. %d (%s)" % [min_diff, diff_name]
		if stats_label:
			stats_label.text = "HP: %d  |  Скорость: %d  |  Урон: %d" % [
				int(current.get("hp", 0)),
				int(current.get("speed", 0)),
				int(current.get("damage", 0))
			]
		if weakness_label:
			weakness_label.text = "Слабость: %s" % String(current.get("weakness", "—"))
		if lore_label:
			lore_label.text = "Досье:\n%s" % String(current.get("lore", ""))
	else:
		if name_label:
			name_label.text = "ЗАСЕКРЕЧЕНО"
		if status_label:
			status_label.text = "Ожидается встреча (ур. %d — %s)" % [min_diff, diff_name]
		if stats_label:
			stats_label.text = "HP: ???  |  Скорость: ???  |  Урон: ???"
		if weakness_label:
			weakness_label.text = "Слабость: данные отсутствуют"
		if lore_label:
			lore_label.text = "ЗАСЕКРЕЧЕНО\nУничтожьте хотя бы одну особь в операции, чтобы открыть досье."


func _build_ui() -> void:
	if _built:
		return
	_built = true

	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP

	var backdrop := ColorRect.new()
	backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	backdrop.color = Color(0.05, 0.06, 0.04, 0.78)
	backdrop.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(backdrop)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(780.0, 500.0)
	VietnamTheme.apply_panel(card, 16.0, 14.0)
	center.add_child(card)

	var root_vb := VBoxContainer.new()
	root_vb.add_theme_constant_override("separation", 12)
	card.add_child(root_vb)

	header_label = Label.new()
	header_label.text = "ДОСЬЕ ПРОТИВНИКА (0 / 9)"
	header_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	VietnamTheme.apply_label(header_label, true)
	header_label.add_theme_font_size_override("font_size", 22)
	root_vb.add_child(header_label)

	var split := HBoxContainer.new()
	split.size_flags_vertical = Control.SIZE_EXPAND_FILL
	split.add_theme_constant_override("separation", 12)
	root_vb.add_child(split)

	# Left column: 9 monster buttons
	var list_panel := PanelContainer.new()
	list_panel.custom_minimum_size = Vector2(260.0, 0.0)
	list_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	VietnamTheme.apply_panel(list_panel, 8.0, 8.0)
	split.add_child(list_panel)

	var scroll := ScrollContainer.new()
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	list_panel.add_child(scroll)

	var list_vb := VBoxContainer.new()
	list_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list_vb.add_theme_constant_override("separation", 4)
	scroll.add_child(list_vb)

	monster_buttons.clear()
	var entries := Bestiary.all_entries()
	for i in range(entries.size()):
		var entry := entries[i]
		var mid := String(entry.get("id", ""))
		var btn := Button.new()
		btn.text = "%d. ??? (НЕИЗВЕСТНО)" % [i + 1]
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		btn.focus_mode = Control.FOCUS_NONE
		VietnamTheme.apply_button(btn, 13)
		btn.pressed.connect(select_monster.bind(mid))
		list_vb.add_child(btn)
		monster_buttons[mid] = btn

	# Right column: Dossier card
	var detail_panel := PanelContainer.new()
	detail_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	detail_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	VietnamTheme.apply_panel(detail_panel, 12.0, 12.0)
	split.add_child(detail_panel)

	var detail_vb := VBoxContainer.new()
	detail_vb.add_theme_constant_override("separation", 10)
	detail_panel.add_child(detail_vb)

	var top_hb := HBoxContainer.new()
	top_hb.add_theme_constant_override("separation", 12)
	detail_vb.add_child(top_hb)

	var portrait_frame := PanelContainer.new()
	portrait_frame.custom_minimum_size = Vector2(96.0, 96.0)
	VietnamTheme.apply_panel(portrait_frame, 4.0, 4.0)
	top_hb.add_child(portrait_frame)

	portrait_rect = ColorRect.new()
	portrait_rect.custom_minimum_size = Vector2(84.0, 84.0)
	portrait_rect.color = Color(0.14, 0.14, 0.12, 1.0)
	portrait_frame.add_child(portrait_rect)

	var code_center := CenterContainer.new()
	code_center.set_anchors_preset(Control.PRESET_FULL_RECT)
	portrait_rect.add_child(code_center)

	portrait_code_label = Label.new()
	portrait_code_label.text = "???"
	VietnamTheme.apply_label(portrait_code_label, true)
	portrait_code_label.add_theme_font_size_override("font_size", 18)
	code_center.add_child(portrait_code_label)

	var title_vb := VBoxContainer.new()
	title_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_vb.add_theme_constant_override("separation", 4)
	top_hb.add_child(title_vb)

	name_label = Label.new()
	name_label.text = "ЗАСЕКРЕЧЕНО"
	VietnamTheme.apply_label(name_label, true)
	name_label.add_theme_font_size_override("font_size", 20)
	title_vb.add_child(name_label)

	status_label = Label.new()
	status_label.text = ""
	VietnamTheme.apply_label(status_label, false)
	status_label.add_theme_font_size_override("font_size", 13)
	title_vb.add_child(status_label)

	kills_label = Label.new()
	kills_label.text = "Уничтожено: 0"
	VietnamTheme.apply_label(kills_label, true)
	kills_label.add_theme_font_size_override("font_size", 13)
	kills_label.add_theme_color_override("font_color", Color(0.91, 0.77, 0.28, 1.0))
	title_vb.add_child(kills_label)

	var sep := ColorRect.new()
	sep.custom_minimum_size = Vector2(0.0, 2.0)
	sep.color = Color(0.45, 0.39, 0.24, 0.85)
	detail_vb.add_child(sep)

	stats_label = Label.new()
	stats_label.text = ""
	VietnamTheme.apply_label(stats_label, true)
	stats_label.add_theme_font_size_override("font_size", 14)
	detail_vb.add_child(stats_label)

	weakness_label = Label.new()
	weakness_label.text = ""
	weakness_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	VietnamTheme.apply_label(weakness_label, false)
	weakness_label.add_theme_font_size_override("font_size", 14)
	weakness_label.add_theme_color_override("font_color", Color(0.95, 0.82, 0.42, 1.0))
	detail_vb.add_child(weakness_label)

	lore_label = Label.new()
	lore_label.text = ""
	lore_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lore_label.size_flags_vertical = Control.SIZE_EXPAND_FILL
	VietnamTheme.apply_label(lore_label, false)
	lore_label.add_theme_font_size_override("font_size", 14)
	detail_vb.add_child(lore_label)

	# Bottom bar
	var bottom_hb := HBoxContainer.new()
	bottom_hb.alignment = BoxContainer.ALIGNMENT_END
	root_vb.add_child(bottom_hb)

	close_button = Button.new()
	close_button.text = "ЗАКРЫТЬ [ESC]"
	close_button.focus_mode = Control.FOCUS_NONE
	VietnamTheme.apply_button(close_button, 15)
	close_button.pressed.connect(close_screen)
	bottom_hb.add_child(close_button)


func _is_unlocked(monster_id: String) -> bool:
	if has_node("/root/SaveData"):
		return get_node("/root/SaveData").is_monster_unlocked(monster_id)
	return false


func _get_kills(monster_id: String) -> int:
	if has_node("/root/SaveData"):
		return get_node("/root/SaveData").get_monster_kills(monster_id)
	return 0


func _get_unlocked_count() -> int:
	if has_node("/root/SaveData"):
		return get_node("/root/SaveData").get_unlocked_bestiary_count()
	return 0
