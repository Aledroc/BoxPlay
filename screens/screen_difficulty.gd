class_name ScreenDifficulty
extends Control

## Full-screen difficulty selector (1-10) styled with VietnamTheme.
## Shows level description, scaling parameters, monster pool and new enemies.

signal difficulty_picked(index: int)
signal closed

var selected_index: int = 0
var is_host: bool = true

var level_buttons: Array[Button] = []
var title_label: Label = null
var desc_label: Label = null
var stats_label: Label = null
var monsters_label: Label = null
var new_monsters_label: Label = null
var confirm_button: Button = null
var close_button: Button = null

var _built: bool = false


func _ready() -> void:
	_build_ui()
	visible = false


func _unhandled_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("ui_cancel"):
		close_screen()
		get_viewport().set_input_as_handled()


func open_screen(current_index: int, host_can_edit: bool) -> void:
	_build_ui()
	is_host = host_can_edit
	selected_index = clampi(current_index, 0, maxi(0, MissionTypes.difficulty_count() - 1))
	_update_confirm_state()
	_refresh_view()
	visible = true


func close_screen() -> void:
	visible = false
	closed.emit()


func set_difficulty(index: int) -> void:
	_build_ui()
	selected_index = clampi(index, 0, maxi(0, MissionTypes.difficulty_count() - 1))
	_refresh_view()


func get_selected_index() -> int:
	return selected_index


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
	card.custom_minimum_size = Vector2(760.0, 480.0)
	VietnamTheme.apply_panel(card, 16.0, 14.0)
	center.add_child(card)

	var root_vb := VBoxContainer.new()
	root_vb.add_theme_constant_override("separation", 12)
	card.add_child(root_vb)

	var header := Label.new()
	header.text = "ВЫБОР СЛОЖНОСТИ (1–10)"
	header.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	VietnamTheme.apply_label(header, true)
	header.add_theme_font_size_override("font_size", 22)
	root_vb.add_child(header)

	var split := HBoxContainer.new()
	split.size_flags_vertical = Control.SIZE_EXPAND_FILL
	split.add_theme_constant_override("separation", 12)
	root_vb.add_child(split)

	# Left column: 10 difficulty buttons
	var list_panel := PanelContainer.new()
	list_panel.custom_minimum_size = Vector2(250.0, 0.0)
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

	level_buttons.clear()
	var count := MissionTypes.difficulty_count()
	for i in range(count):
		var diff := MissionTypes.difficulty_by_index(i)
		var lvl := int(diff.get("level", i + 1))
		var t := str(diff.get("title", "-"))
		var btn := Button.new()
		btn.text = "%d. %s" % [lvl, t]
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		btn.custom_minimum_size = Vector2(0.0, 32.0)
		btn.pressed.connect(_select_level.bind(i))
		VietnamTheme.apply_button(btn, 14)
		list_vb.add_child(btn)
		level_buttons.append(btn)

	# Right column: details for selected level
	var info_panel := PanelContainer.new()
	info_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	VietnamTheme.apply_panel(info_panel, 12.0, 12.0)
	split.add_child(info_panel)

	var info_vb := VBoxContainer.new()
	info_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info_vb.size_flags_vertical = Control.SIZE_EXPAND_FILL
	info_vb.add_theme_constant_override("separation", 10)
	info_panel.add_child(info_vb)

	title_label = Label.new()
	VietnamTheme.apply_label(title_label, true)
	title_label.add_theme_font_size_override("font_size", 20)
	info_vb.add_child(title_label)

	desc_label = Label.new()
	desc_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	VietnamTheme.apply_label(desc_label)
	desc_label.add_theme_font_size_override("font_size", 14)
	info_vb.add_child(desc_label)

	stats_label = Label.new()
	stats_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	VietnamTheme.apply_label(stats_label)
	stats_label.add_theme_font_size_override("font_size", 14)
	info_vb.add_child(stats_label)

	monsters_label = Label.new()
	monsters_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	VietnamTheme.apply_label(monsters_label)
	monsters_label.add_theme_font_size_override("font_size", 14)
	info_vb.add_child(monsters_label)

	new_monsters_label = Label.new()
	new_monsters_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	VietnamTheme.apply_label(new_monsters_label, true)
	new_monsters_label.add_theme_font_size_override("font_size", 14)
	info_vb.add_child(new_monsters_label)

	# Bottom buttons
	var btn_row := HBoxContainer.new()
	btn_row.alignment = BoxContainer.ALIGNMENT_CENTER
	btn_row.add_theme_constant_override("separation", 16)
	root_vb.add_child(btn_row)

	confirm_button = Button.new()
	confirm_button.custom_minimum_size = Vector2(180.0, 38.0)
	confirm_button.pressed.connect(_on_confirm_pressed)
	VietnamTheme.apply_button(confirm_button, 15)
	btn_row.add_child(confirm_button)

	close_button = Button.new()
	close_button.text = "ЗАКРЫТЬ"
	close_button.custom_minimum_size = Vector2(150.0, 38.0)
	close_button.pressed.connect(close_screen)
	VietnamTheme.apply_button(close_button, 15)
	btn_row.add_child(close_button)


func _select_level(index: int) -> void:
	selected_index = clampi(index, 0, maxi(0, MissionTypes.difficulty_count() - 1))
	_refresh_view()


func _on_confirm_pressed() -> void:
	if not is_host:
		return
	difficulty_picked.emit(selected_index)
	close_screen()


func _update_confirm_state() -> void:
	if not confirm_button:
		return
	confirm_button.disabled = not is_host
	confirm_button.text = "ПРИМЕНИТЬ" if is_host else "ТОЛЬКО ХОСТ"


func _refresh_view() -> void:
	for i in range(level_buttons.size()):
		var btn := level_buttons[i]
		var is_sel := (i == selected_index)
		btn.modulate = Color(1.18, 1.12, 0.80, 1.0) if is_sel else Color.WHITE

	var diff := MissionTypes.difficulty_by_index(selected_index)
	var lvl := int(diff.get("level", selected_index + 1))
	var title := str(diff.get("title", "-"))
	var desc := str(diff.get("desc", ""))
	var obj_min := int(diff.get("objectives_min", 3))
	var obj_max := int(diff.get("objectives_max", 4))
	var hp_mult := float(diff.get("hp_mult", 1.0))
	var speed_mult := float(diff.get("speed_mult", 1.0))
	var dmg_mult := float(diff.get("damage_mult", 1.0))
	var xp_mult := float(diff.get("xp_mult", 1.0))
	var mod_count := int(diff.get("modifier_count", 1))
	var night_pct := int(round(float(diff.get("night_chance", 0.0)) * 100.0))

	if title_label:
		title_label.text = "УРОВЕНЬ %d — %s" % [lvl, title]
	if desc_label:
		desc_label.text = desc
	if stats_label:
		var obj_txt := str(obj_min) if obj_min == obj_max else "%d–%d" % [obj_min, obj_max]
		stats_label.text = (
			"Цели: %s  |  Модификаторы: %d  |  Ночь: %d%%\n" % [obj_txt, mod_count, night_pct]
			+ "HP: x%.2f  |  Скорость: x%.2f  |  Урон: x%.2f  |  Опыт: x%.2f" % [hp_mult, speed_mult, dmg_mult, xp_mult]
		)

	var pool := MissionTypes.enemy_pool_for_difficulty(selected_index)
	var pool_names: Array[String] = []
	for mid in pool:
		pool_names.append(MissionTypes.monster_title(str(mid)))
	if monsters_label:
		monsters_label.text = "ВРАГИ: " + ", ".join(pool_names)

	var new_ids: Array = diff.get("new_monsters", [])
	if new_monsters_label:
		if new_ids.is_empty():
			new_monsters_label.text = "Новых видов на этом уровне нет"
		else:
			var new_names: Array[String] = []
			for nid in new_ids:
				new_names.append(MissionTypes.monster_title(str(nid)))
			new_monsters_label.text = "НОВЫЕ ВРАГИ: " + ", ".join(new_names)
