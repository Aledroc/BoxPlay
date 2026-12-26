extends Control
## Крупная 21:9 сцена армрестлинга «Голубой устрицы» в стиле ETG / Black Lotus.

signal tap
signal closed
signal started

var shared := false
var seat := 0
var skin := Color("c9a24b")
var rival_skin := Color("b56d57")
var active := false
var finished := false
var balance := 0.0
var elapsed := -3.0
var result_text := ""
var _shake := 0.0
var _flash := 0.0
var _tap_pulse := 0.0
var _sweat: Array[Dictionary] = []

var _title_lbl: Label
var _hint_lbl: Label
var _ready_btn: Button
var _close_btn: Button

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_build_hud()

func _build_hud() -> void:
	_title_lbl = Label.new()
	_title_lbl.anchor_left = 0.0
	_title_lbl.anchor_right = 1.0
	_title_lbl.anchor_top = 0.03
	_title_lbl.offset_bottom = 42
	_title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title_lbl.text = "АРМРЕСТЛИНГ · СТОЛ СИЛЫ"
	VietnamTheme.apply_label(_title_lbl, true)
	_title_lbl.add_theme_font_size_override("font_size", 24)
	add_child(_title_lbl)

	_hint_lbl = Label.new()
	_hint_lbl.anchor_left = 0.0
	_hint_lbl.anchor_right = 1.0
	_hint_lbl.anchor_top = 0.87
	_hint_lbl.offset_bottom = 36
	_hint_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hint_lbl.text = "ЖМИ ПРОБЕЛ / КЛИКАЙ — ДАВИ СОПЕРНИКА"
	VietnamTheme.apply_label(_hint_lbl, false)
	_hint_lbl.add_theme_font_size_override("font_size", 15)
	add_child(_hint_lbl)

	_ready_btn = Button.new()
	_ready_btn.text = "ГОТОВ К СХВАТКЕ"
	_ready_btn.anchor_left = 0.5
	_ready_btn.anchor_right = 0.5
	_ready_btn.anchor_top = 0.78
	_ready_btn.offset_left = -120
	_ready_btn.offset_right = 120
	_ready_btn.offset_bottom = 42
	VietnamTheme.apply_button(_ready_btn, 16)
	_ready_btn.pressed.connect(func():
		_ready_btn.visible = false
		started.emit()
		if not shared:
			start_round()
	)
	add_child(_ready_btn)

	_close_btn = Button.new()
	_close_btn.text = "ВЫЙТИ [ESC]"
	_close_btn.anchor_left = 1.0
	_close_btn.anchor_right = 1.0
	_close_btn.offset_left = -156
	_close_btn.offset_top = 18
	_close_btn.offset_right = -24
	_close_btn.offset_bottom = 52
	VietnamTheme.apply_button(_close_btn, 14)
	_close_btn.pressed.connect(func():
		closed.emit()
		queue_free()
	)
	add_child(_close_btn)

func start_round() -> void:
	active = true
	finished = false
	elapsed = -3.0
	balance = 0.0
	result_text = ""
	_flash = 0.0
	_ready_btn.visible = false
	queue_redraw()

func sync(data: Dictionary) -> void:
	elapsed = float(data.get("time", elapsed))
	var next_bal := float(data.get("balance", balance))
	if absf(next_bal - balance) > 0.02:
		_shake = minf(1.0, _shake + 0.16)
	balance = next_bal
	queue_redraw()

func finish(text: String) -> void:
	active = false
	finished = true
	result_text = text
	_flash = 1.0
	_hint_lbl.text = text + " · ESC — выйти"
	queue_redraw()

func _process(delta: float) -> void:
	_shake = maxf(0.0, _shake - delta * 2.8)
	_flash = maxf(0.0, _flash - delta * 1.9)
	_tap_pulse = maxf(0.0, _tap_pulse - delta * 4.5)
	if active and not shared:
		elapsed += delta
		if elapsed >= 0.0:
			var rival := 0.52 + 0.12 * sin(elapsed * 2.7)
			balance = clampf(balance + (_tap_pulse * 0.9 - rival * 0.35) * delta, -1.0, 1.0)
	if absf(balance) > 0.25 and randf() < delta * 7.0:
		_sweat.append({
			"pos": size * Vector2(0.5 + randf_range(-0.18, 0.18), 0.36 + randf_range(-0.08, 0.04)),
			"vel": Vector2(randf_range(-40, 40), randf_range(-65, -20)),
			"life": 0.55
		})
	for i in range(_sweat.size() - 1, -1, -1):
		var p: Dictionary = _sweat[i]
		p["pos"] = (p["pos"] as Vector2) + (p["vel"] as Vector2) * delta
		p["vel"] = (p["vel"] as Vector2) + Vector2(0, 180) * delta
		p["life"] = float(p["life"]) - delta
		if float(p["life"]) <= 0.0:
			_sweat.remove_at(i)
	queue_redraw()

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		closed.emit()
		queue_free()
		get_viewport().set_input_as_handled()
		return
	if active and (event.is_action_pressed("ui_accept") or (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT)):
		_tap_pulse = 1.0
		_shake = minf(1.0, _shake + 0.28)
		tap.emit()
		get_viewport().set_input_as_handled()

func _draw() -> void:
	var w := size.x
	var h := size.y
	var cx := w * 0.5
	var cy := h * 0.52
	var jitter := Vector2(randf_range(-1, 1), randf_range(-1, 1)) * (_shake * 7.0)

	# Кинематографический фон 21:9
	draw_rect(Rect2(0, 0, w, h), Color(0.05, 0.042, 0.032, 0.94), true)
	draw_rect(Rect2(0, 0, w, h * 0.11), Color(0.02, 0.016, 0.012, 1.0), true)
	draw_rect(Rect2(0, h * 0.89, w, h * 0.11), Color(0.02, 0.016, 0.012, 1.0), true)
	# Тёплый прожектор над столом
	draw_circle(Vector2(cx, cy - 30) + jitter, h * 0.36, Color(0.92, 0.72, 0.36, 0.10))

	# Деревянный стол
	var table_y := cy + 78
	draw_rect(Rect2(cx - 320, table_y, 640, 26), Color("5d3e24"), true)
	draw_rect(Rect2(cx - 320, table_y, 640, 26), Color("18120c"), false, 3.0)
	draw_rect(Rect2(cx - 290, table_y + 26, 580, 140), Color("3c2817"), true)
	draw_rect(Rect2(cx - 290, table_y + 26, 580, 140), Color("18120c"), false, 3.0)

	# Бойцы (слева игрок, справа соперник)
	_draw_fighter(Vector2(cx - 190, cy - 8) + jitter, skin, 1.0, balance)
	_draw_fighter(Vector2(cx + 190, cy - 8) + jitter, rival_skin, -1.0, -balance)

	# Центральные сцепленные кисти и мощные предплечья
	var angle := clampf(balance, -1.0, 1.0) * 0.95
	var hand_pos := Vector2(cx, table_y - 10) + Vector2(sin(angle) * 128.0, -cos(angle) * 128.0) + jitter
	var left_elbow := Vector2(cx - 72, table_y - 4) + jitter
	var right_elbow := Vector2(cx + 72, table_y - 4) + jitter
	_draw_arm(left_elbow, hand_pos, Color("d4a37f"), Color("18120c"), 26.0, 1.0)
	_draw_arm(right_elbow, hand_pos, Color("c48f6c"), Color("18120c"), 26.0, -1.0)
	# Замок кулаков
	draw_circle(hand_pos, 24.0, Color("d6a47e"))
	draw_circle(hand_pos, 24.0, Color("18120c"), false, 3.5)
	for k in range(-2, 3):
		draw_line(hand_pos + Vector2(k * 5.0, -12), hand_pos + Vector2(k * 5.0, 12), Color("18120c"), 2.0)

	# Капли пота
	for p in _sweat:
		draw_circle(p["pos"], 3.0, Color(0.85, 0.94, 1.0, clampf(float(p["life"]) * 1.6, 0.0, 1.0)))

	# Шкала усилия (VietnamTheme)
	var bar_w := 440.0
	var bar_x := cx - bar_w * 0.5
	var bar_y := h * 0.14
	draw_rect(Rect2(bar_x, bar_y, bar_w, 16), Color("#18231c"), true)
	var fill_t := clampf((balance + 1.0) * 0.5, 0.0, 1.0)
	draw_rect(Rect2(bar_x, bar_y, bar_w * fill_t, 16), VietnamTheme.COL_GOLD, true)
	draw_rect(Rect2(bar_x + bar_w * fill_t - 3, bar_y - 4, 6, 24), VietnamTheme.COL_CREAM, true)
	draw_rect(Rect2(bar_x, bar_y, bar_w, 16), Color("#8c9168"), false, 2.0)

	# Отсчёт 3·2·1
	if active and elapsed < 0.0:
		var num := str(int(ceil(-elapsed)))
		draw_string(VietnamTheme.FONT_DISPLAY, Vector2(cx - 24, cy - 110), num, HORIZONTAL_ALIGNMENT_CENTER, 48, 56, VietnamTheme.COL_GOLD)

	# Вспышка победы
	if _flash > 0.01:
		draw_rect(Rect2(0, 0, w, h), Color(1.0, 0.92, 0.68, _flash * 0.42), true)

func _draw_fighter(origin: Vector2, accent: Color, dir: float, lean: float) -> void:
	var dark := Color("18120c")
	var skin_col := Color("d4a37f")
	var shift := Vector2(lean * 18.0 * dir, absf(lean) * 6.0)
	var p := origin + shift
	# Мощный торс и плечи (ETG / Black Lotus)
	var torso := PackedVector2Array([
		p + Vector2(-92, 92),
		p + Vector2(-84, -18),
		p + Vector2(-42, -46),
		p + Vector2(42, -46),
		p + Vector2(84, -18),
		p + Vector2(92, 92)
	])
	draw_colored_polygon(torso, accent.darkened(0.32))
	draw_polyline(torso, dark, 3.5)
	# Мышечный рельеф майки
	draw_line(p + Vector2(-32, -8), p + Vector2(0, 14), dark, 2.5)
	draw_line(p + Vector2(32, -8), p + Vector2(0, 14), dark, 2.5)
	# Голова
	draw_circle(p + Vector2(0, -86), 34.0, skin_col)
	draw_circle(p + Vector2(0, -86), 34.0, dark, false, 3.5)
	# Повязка / берет
	draw_rect(Rect2(p.x - 36, p.y - 108, 72, 16), accent, true)
	draw_rect(Rect2(p.x - 36, p.y - 108, 72, 16), dark, false, 2.5)
	# Брови и напряжённый взгляд
	draw_line(p + Vector2(-18, -90), p + Vector2(-4, -84), dark, 3.2)
	draw_line(p + Vector2(18, -90), p + Vector2(4, -84), dark, 3.2)
	# Накачанный бицепс сбоку
	draw_circle(p + Vector2(56 * dir, -6), 28.0, skin_col)
	draw_circle(p + Vector2(56 * dir, -6), 28.0, dark, false, 3.0)

func _draw_arm(elbow: Vector2, hand: Vector2, col: Color, dark: Color, width: float, dir: float) -> void:
	draw_line(elbow, hand, dark, width + 6.0)
	draw_line(elbow, hand, col, width)
	# Линия вены напряжения
	var mid := (elbow + hand) * 0.5 + Vector2(dir * 4.0, -3.0)
	draw_line(elbow.lerp(mid, 0.3), mid.lerp(hand, 0.7), Color(0.55, 0.28, 0.22, 0.75), 2.0)
