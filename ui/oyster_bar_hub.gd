class_name OysterBarHub
extends Control

## Удобный хаб шатра «Голубая устрица»: вкладки СТОЛ / NPC И БАР / НАПИТКИ,
## кинематографический баннер-приглашение (InviteBanner) и 21:9 сцена диалогов.

signal invite_accepted
signal invite_declined
signal action_requested(action_id: String)

var _tab := "table" # table | npc | drinks
var _selected_npc := "counter"
var _offer_active := false
var _offer_title := ""
var _offer_host := ""
var _offer_time_left := 0.0
var _offer_total := 12.0

var _panel: PanelContainer
var _tab_table_btn: Button
var _tab_npc_btn: Button
var _tab_drinks_btn: Button
var _content: VBoxContainer
var _status_lbl: Label
var _buff_lbl: Label

var _invite_banner: PanelContainer
var _invite_title_lbl: Label
var _invite_sub_lbl: Label
var _invite_bar: ProgressBar
var _tavern: OysterTavernScene

var _drink_fx_rect: ColorRect
var _drink_fx_mat: ShaderMaterial
var _fx_time := 0.0
var _cur_intensity := 0.0
var _fx_particles: Array[Dictionary] = []

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_build_drink_fx()
	_build_ui()
	_tavern = OysterTavernScene.new()
	_tavern.state_changed.connect(_rebuild_content)
	add_child(_tavern)
	_switch_tab("table")

func _build_drink_fx() -> void:
	_drink_fx_rect = ColorRect.new()
	_drink_fx_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_drink_fx_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_drink_fx_rect.z_index = 25
	_drink_fx_mat = ShaderMaterial.new()
	_drink_fx_mat.shader = preload("res://effects/oyster_drink_fx.gdshader")
	_drink_fx_rect.material = _drink_fx_mat
	_drink_fx_rect.visible = false
	add_child(_drink_fx_rect)

func set_offer(title: String, host_name: String, timeout_sec: float = 12.0) -> void:
	_offer_active = title.strip_edges() != ""
	_offer_title = title
	_offer_host = host_name if host_name.strip_edges() != "" else "Союзник"
	_offer_total = maxf(1.0, timeout_sec)
	_offer_time_left = _offer_total
	_invite_banner.visible = _offer_active
	if _offer_active:
		_invite_title_lbl.text = "ПРИГЛАШЕНИЕ В ИГРУ · %s" % _offer_title.to_upper()
		_invite_sub_lbl.text = "%s зовёт тебя за стол «Голубой устрицы»" % _offer_host
		_invite_bar.max_value = _offer_total
		_invite_bar.value = _offer_time_left

func clear_offer() -> void:
	_offer_active = false
	if is_instance_valid(_invite_banner):
		_invite_banner.visible = false

func open_npc_talk(npc_id: String) -> void:
	_selected_npc = npc_id
	_tavern.open_talk(npc_id, _player_callsign())

func open_npc_drinks(npc_id: String) -> void:
	_selected_npc = npc_id
	_tavern.open_drinks(npc_id, _player_callsign())

func _player_callsign() -> String:
	if is_instance_valid(SaveData) and SaveData.username.strip_edges() != "":
		return SaveData.username.strip_edges()
	return "Боец"

func _process(delta: float) -> void:
	if _offer_active and is_instance_valid(_invite_banner):
		_offer_time_left = maxf(0.0, _offer_time_left - delta)
		_invite_bar.value = _offer_time_left
		if _offer_time_left <= 0.0:
			clear_offer()
	_update_drink_fx(delta)

func _update_drink_fx(delta: float) -> void:
	if not is_instance_valid(_drink_fx_rect) or _drink_fx_mat == null:
		return
	var mugs := SaveData.get_oyster_mugs_used() if is_instance_valid(SaveData) else 0
	var buff_id := SaveData.get_oyster_active_buff() if is_instance_valid(SaveData) else ""
	var target_intensity := 0.0
	if mugs == 1:
		target_intensity = 0.28
	elif mugs == 2:
		target_intensity = 0.58
	elif mugs >= 3:
		target_intensity = 0.88
	_cur_intensity = move_toward(_cur_intensity, target_intensity, delta * 0.9)
	_drink_fx_rect.visible = _cur_intensity > 0.01
	if not _drink_fx_rect.visible:
		if not _fx_particles.is_empty():
			_fx_particles.clear()
			queue_redraw()
		return
	_fx_time += delta
	var vis := OysterLoreData.get_drink_visual(buff_id)
	var tint: Color = vis.get("tint", Color("e0b854"))
	_drink_fx_mat.set_shader_parameter("time_sec", _fx_time)
	_drink_fx_mat.set_shader_parameter("intensity", _cur_intensity)
	_drink_fx_mat.set_shader_parameter("sway_amp", float(vis.get("sway", 0.4)))
	_drink_fx_mat.set_shader_parameter("double_vision", float(vis.get("double_vision", 0.3)))
	_drink_fx_mat.set_shader_parameter("chroma", float(vis.get("chroma", 0.25)))
	_drink_fx_mat.set_shader_parameter("tint_color", Vector3(tint.r, tint.g, tint.b))
	_drink_fx_mat.set_shader_parameter("tint_strength", 0.24)
	_drink_fx_mat.set_shader_parameter("vignette", float(vis.get("vignette", 0.4)))

	if _fx_particles.size() < 18 and randf() < delta * (4.0 + _cur_intensity * 8.0):
		_fx_particles.append({
			"pos": Vector2(randf() * maxf(1.0, size.x), maxf(1.0, size.y) * randf_range(0.65, 1.0)),
			"vel": Vector2(randf_range(-14.0, 14.0), -randf_range(18.0, 46.0)),
			"r": randf_range(2.0, 5.5),
			"life": randf_range(1.2, 2.6),
			"color": tint
		})
	for i in range(_fx_particles.size() - 1, -1, -1):
		var p: Dictionary = _fx_particles[i]
		p["pos"] = (p["pos"] as Vector2) + (p["vel"] as Vector2) * delta
		p["life"] = float(p["life"]) - delta
		if float(p["life"]) <= 0.0:
			_fx_particles.remove_at(i)
	queue_redraw()

func _draw() -> void:
	for p in _fx_particles:
		var c: Color = p["color"]
		c.a = clampf(float(p["life"]) * 0.22 * _cur_intensity, 0.0, 0.28)
		draw_circle(p["pos"], float(p["r"]), c)

func _build_ui() -> void:
	# Верхний кинематографический баннер-приглашение
	_invite_banner = PanelContainer.new()
	_invite_banner.anchor_left = 0.28
	_invite_banner.anchor_right = 0.72
	_invite_banner.anchor_top = 0.03
	_invite_banner.anchor_bottom = 0.03
	_invite_banner.offset_bottom = 94
	_invite_banner.visible = false
	_invite_banner.mouse_filter = Control.MOUSE_FILTER_STOP
	_invite_banner.add_theme_stylebox_override("panel", _box(Color(0.09, 0.07, 0.05, 0.95), Color("e0b854"), 2))
	add_child(_invite_banner)

	var im := MarginContainer.new()
	for s in ["margin_left", "margin_right", "margin_top", "margin_bottom"]:
		im.add_theme_constant_override(s, 10)
	_invite_banner.add_child(im)

	var ivb := VBoxContainer.new()
	ivb.add_theme_constant_override("separation", 6)
	im.add_child(ivb)

	_invite_title_lbl = Label.new()
	_invite_title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_invite_title_lbl.add_theme_color_override("font_color", Color("f0cf7b"))
	_invite_title_lbl.add_theme_font_size_override("font_size", 14)
	ivb.add_child(_invite_title_lbl)

	_invite_sub_lbl = Label.new()
	_invite_sub_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_invite_sub_lbl.add_theme_color_override("font_color", Color("efe6d3"))
	_invite_sub_lbl.add_theme_font_size_override("font_size", 12)
	ivb.add_child(_invite_sub_lbl)

	_invite_bar = ProgressBar.new()
	_invite_bar.show_percentage = false
	_invite_bar.custom_minimum_size = Vector2(0, 6)
	ivb.add_child(_invite_bar)

	var ihb := HBoxContainer.new()
	ihb.alignment = BoxContainer.ALIGNMENT_CENTER
	ihb.add_theme_constant_override("separation", 12)
	ivb.add_child(ihb)

	var acc := Button.new()
	acc.text = "ПРИНЯТЬ"
	acc.custom_minimum_size = Vector2(124, 28)
	acc.pressed.connect(func():
		clear_offer()
		invite_accepted.emit()
	)
	ihb.add_child(acc)

	var dec := Button.new()
	dec.text = "ОТКАЗАТЬСЯ"
	dec.custom_minimum_size = Vector2(124, 28)
	dec.pressed.connect(func():
		clear_offer()
		invite_declined.emit()
	)
	ihb.add_child(dec)

	# Левый планшет Black Lotus
	_panel = PanelContainer.new()
	_panel.position = Vector2(18, 92)
	_panel.size = Vector2(292, 340)
	_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	_panel.add_theme_stylebox_override("panel", _box(Color(0.08, 0.075, 0.055, 0.92), Color("c9a24b"), 2))
	add_child(_panel)

	var m := MarginContainer.new()
	for s in ["margin_left", "margin_right", "margin_top", "margin_bottom"]:
		m.add_theme_constant_override(s, 10)
	_panel.add_child(m)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 8)
	m.add_child(vb)

	var hdr := Label.new()
	hdr.text = "ГОЛУБАЯ УСТРИЦА"
	hdr.add_theme_color_override("font_color", Color("e4c983"))
	hdr.add_theme_font_size_override("font_size", 15)
	vb.add_child(hdr)

	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 4)
	vb.add_child(tabs)

	_tab_table_btn = _make_tab_btn("СТОЛ", "table")
	_tab_npc_btn = _make_tab_btn("NPC И БАР", "npc")
	_tab_drinks_btn = _make_tab_btn("НАПИТКИ", "drinks")
	tabs.add_child(_tab_table_btn)
	tabs.add_child(_tab_npc_btn)
	tabs.add_child(_tab_drinks_btn)

	_content = VBoxContainer.new()
	_content.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_content.add_theme_constant_override("separation", 6)
	vb.add_child(_content)

	_buff_lbl = Label.new()
	_buff_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_buff_lbl.add_theme_color_override("font_color", Color("9fd19c"))
	_buff_lbl.add_theme_font_size_override("font_size", 11)
	vb.add_child(_buff_lbl)

	_status_lbl = Label.new()
	_status_lbl.add_theme_color_override("font_color", Color(0.84, 0.78, 0.66, 0.85))
	_status_lbl.add_theme_font_size_override("font_size", 11)
	vb.add_child(_status_lbl)

func _make_tab_btn(title: String, id: String) -> Button:
	var b := Button.new()
	b.text = title
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.custom_minimum_size = Vector2(0, 28)
	b.pressed.connect(func(): _switch_tab(id))
	return b

func _switch_tab(id: String) -> void:
	_tab = id
	_rebuild_content()

func _rebuild_content() -> void:
	if not is_instance_valid(_content):
		return
	for c in _content.get_children():
		c.queue_free()
	var used := SaveData.get_oyster_mugs_used() if is_instance_valid(SaveData) else 0
	var active_buff_id := SaveData.get_oyster_active_buff() if is_instance_valid(SaveData) else ""
	var buff := OysterLoreData.get_buff(active_buff_id)
	_buff_lbl.text = ("Бонус: %s" % String(buff.get("name", ""))) if not buff.is_empty() else "Бонус отдыха: не активен"
	_status_lbl.text = "Кружки за лобби: %d / %d" % [used, OysterLoreData.MAX_MUGS_PER_LOBBY]

	_tab_table_btn.modulate = Color("ffe6a3") if _tab == "table" else Color(0.8, 0.8, 0.8)
	_tab_npc_btn.modulate = Color("ffe6a3") if _tab == "npc" else Color(0.8, 0.8, 0.8)
	_tab_drinks_btn.modulate = Color("ffe6a3") if _tab == "drinks" else Color(0.8, 0.8, 0.8)

	if _tab == "table":
		_add_action_btn("Армрестлинг · стол силы", "arm")
		_add_action_btn("Дельта-9 (UNO) · карточный стол", "delta")
		_add_action_btn("Пенная дуэль · пивной стол", "foam")
		_add_action_btn("Рулетка судьбы", "fate")
		_add_action_btn("Стойка бара · присесть", "bar")
	elif _tab == "npc":
		for npc in OysterLoreData.NPCS:
			var nid := String(npc.get("id", ""))
			var row := HBoxContainer.new()
			row.add_theme_constant_override("separation", 6)
			_content.add_child(row)
			var talk := Button.new()
			talk.text = String(npc.get("name", ""))
			talk.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			talk.custom_minimum_size = Vector2(0, 32)
			talk.pressed.connect(func(): open_npc_talk(nid))
			row.add_child(talk)
			var mug := Button.new()
			mug.text = "Выпить"
			mug.custom_minimum_size = Vector2(76, 32)
			mug.pressed.connect(func(): open_npc_drinks(nid))
			row.add_child(mug)
	else:
		var lbl := Label.new()
		lbl.text = "Бар «Голубая устрица» · %d из %d кружек" % [used, OysterLoreData.MAX_MUGS_PER_LOBBY]
		lbl.add_theme_color_override("font_color", Color("e4c983"))
		lbl.add_theme_font_size_override("font_size", 12)
		_content.add_child(lbl)
		var open_menu := Button.new()
		open_menu.text = "Открыть меню из 10 напитков"
		open_menu.custom_minimum_size = Vector2(0, 36)
		open_menu.pressed.connect(func(): open_npc_drinks(_selected_npc))
		_content.add_child(open_menu)

func _add_action_btn(title: String, id: String) -> void:
	var b := Button.new()
	b.text = title
	b.custom_minimum_size = Vector2(0, 36)
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.pressed.connect(func(): action_requested.emit(id))
	_content.add_child(b)

static func _box(bg: Color, border: Color, bw: int) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(bw)
	sb.set_corner_radius_all(6)
	return sb
