extends SceneTree

## Процедурный генератор иконок стратагем, турелей и трофеев (DESIGN_HD1_VIETNAM.md §14 E13).
## Единая палитра лобби (VietnamTheme): тёмно-оливковый фон жетона #1B2416,
## рамка хаки/золото, акцентный цвет категории и узнаваемые геометрические силуэты.
## Запуск: godot --headless --path . --script res://tools/generate_stratagem_icons.gd

const SIZE := 128
const OUT_DIR := "res://assets/stratagems"

const BG_COLOR := Color("1B2416")
const BG_INNER := Color("232E1C")
const BORDER_KHAKI := Color("9C8C5A")
const BORDER_GOLD := Color("D9B24C")
const SHADOW_COLOR := Color(0.04, 0.06, 0.03, 0.65)

const ACCENT_GENERAL := Color("5CC2E8")
const ACCENT_RESUPPLY := Color("63D977")
const ACCENT_EXTRACT := Color("F2C94C")
const ACCENT_TURRET := Color("C9B057")
const ACCENT_STRIKE := Color("F27330")
const ACCENT_EQUIPMENT := Color("5EB8A6")
const ACCENT_TROPHY := Color("E8B84B")


func _init() -> void:
	var abs_dir := ProjectSettings.globalize_path(OUT_DIR)
	DirAccess.make_dir_recursive_absolute(abs_dir)

	var specs: Array[Dictionary] = [
		# general
		{"id": "reinforce", "accent": ACCENT_GENERAL, "shape": "chevron_up"},
		{"id": "resupply", "accent": ACCENT_RESUPPLY, "shape": "crate"},
		{"id": "extraction", "accent": ACCENT_EXTRACT, "shape": "helipad"},
		# turret
		{"id": "turret_m60", "accent": ACCENT_TURRET, "shape": "turret_single"},
		{"id": "turret_m2", "accent": ACCENT_TURRET, "shape": "turret_heavy"},
		{"id": "turret_flamer", "accent": ACCENT_STRIKE, "shape": "flame"},
		{"id": "turret_mortar", "accent": ACCENT_TURRET, "shape": "mortar"},
		{"id": "turret_rocket", "accent": ACCENT_STRIKE, "shape": "rocket"},
		{"id": "barricade_sandbags", "accent": ACCENT_TURRET, "shape": "sandbags"},
		# strike
		{"id": "napalm_f4", "accent": ACCENT_STRIKE, "shape": "napalm"},
		{"id": "b52", "accent": ACCENT_STRIKE, "shape": "bombs"},
		{"id": "ac47_spooky", "accent": ACCENT_EXTRACT, "shape": "crosshair"},
		{"id": "artillery_105", "accent": ACCENT_STRIKE, "shape": "shell"},
		{"id": "flare", "accent": ACCENT_EXTRACT, "shape": "flare"},
		{"id": "bird_dog", "accent": ACCENT_GENERAL, "shape": "radar"},
		{"id": "agent_orange", "accent": Color("F28C28"), "shape": "biohazard"},
		# equipment
		{"id": "m60", "accent": ACCENT_EQUIPMENT, "shape": "mg"},
		{"id": "flamethrower_m2a1", "accent": ACCENT_STRIKE, "shape": "tank_flame"},
		{"id": "m79", "accent": ACCENT_EQUIPMENT, "shape": "launcher"},
		{"id": "m67", "accent": ACCENT_EQUIPMENT, "shape": "grenade"},
		{"id": "prc25", "accent": ACCENT_EQUIPMENT, "shape": "radio"},
		{"id": "flak_m69", "accent": ACCENT_EQUIPMENT, "shape": "vest"},
		{"id": "jeep_m151", "accent": ACCENT_TURRET, "shape": "jeep"},
		{"id": "furry_mech", "accent": Color("F5A3BF"), "shape": "mech"},
		# trophies
		{"id": "trophy_dog_tag", "accent": ACCENT_TROPHY, "shape": "dog_tag"},
		{"id": "trophy_secret_map", "accent": ACCENT_TROPHY, "shape": "map"},
		{"id": "trophy_radio_part", "accent": ACCENT_TROPHY, "shape": "chip"},
	]

	var ok_count := 0
	for spec in specs:
		var id: String = spec["id"]
		var accent: Color = spec["accent"]
		var shape: String = spec["shape"]
		var img := _render_icon(accent, shape, id.begins_with("trophy_"))
		var path := abs_dir.path_join(id + ".png")
		var err := img.save_png(path)
		if err != OK:
			push_error("Failed to save icon: %s (err=%d)" % [path, err])
		else:
			ok_count += 1

	print("Generated %d/%d stratagem/trophy icons in %s" % [ok_count, specs.size(), OUT_DIR])
	quit(0 if ok_count == specs.size() else 1)


func _render_icon(accent: Color, shape: String, is_trophy: bool) -> Image:
	var img := Image.create(SIZE, SIZE, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))

	var border_col := BORDER_GOLD if is_trophy else BORDER_KHAKI
	_fill_rounded_rect(img, 4, 4, SIZE - 8, SIZE - 8, 14, border_col)
	_fill_rounded_rect(img, 8, 8, SIZE - 16, SIZE - 16, 11, BG_COLOR)
	_fill_rounded_rect(img, 14, 14, SIZE - 28, SIZE - 28, 8, BG_INNER)

	# Угловые заклёпки в стиле армейского жетона
	for p in [Vector2i(14, 14), Vector2i(SIZE - 15, 14), Vector2i(14, SIZE - 15), Vector2i(SIZE - 15, SIZE - 15)]:
		_fill_circle(img, p.x, p.y, 2, border_col)

	# Тень и основной силуэт; мех использует ту же текстуру, что и игровой объект.
	if shape == "mech":
		var mech_image := Image.load_from_file(ProjectSettings.globalize_path("res://assets/vehicles/boykisser_mech.png"))
		if mech_image != null and not mech_image.is_empty():
			mech_image.resize(96, 60, Image.INTERPOLATE_LANCZOS)
			img.blend_rect(mech_image, Rect2i(0, 0, 96, 60), Vector2i(16, 33))
		else:
			_draw_shape(img, shape, accent, Vector2i(0, 0))
	else:
		_draw_shape(img, shape, SHADOW_COLOR, Vector2i(2, 3))
		_draw_shape(img, shape, accent, Vector2i(0, 0))

	# Верхняя тонкая акцентная полоска
	_fill_rect(img, 24, 11, SIZE - 48, 3, accent.lightened(0.15))
	return img


func _draw_shape(img: Image, shape: String, c: Color, o: Vector2i) -> void:
	var cx := 64 + o.x
	var cy := 66 + o.y
	match shape:
		"chevron_up":
			_fill_triangle(img, cx, cy - 30, cx - 28, cy + 6, cx + 28, cy + 6, c)
			_fill_rect(img, cx - 10, cy + 2, 20, 26, c)
		"crate":
			_fill_rect(img, cx - 28, cy - 22, 56, 44, c)
			_fill_rect(img, cx - 22, cy - 16, 44, 32, BG_INNER if c != SHADOW_COLOR else c)
			_fill_rect(img, cx - 5, cy - 18, 10, 36, c)
			_fill_rect(img, cx - 18, cy - 5, 36, 10, c)
		"helipad":
			_draw_ring(img, cx, cy, 32, 6, c)
			_fill_rect(img, cx - 14, cy - 18, 7, 36, c)
			_fill_rect(img, cx + 7, cy - 18, 7, 36, c)
			_fill_rect(img, cx - 14, cy - 3, 28, 7, c)
		"turret_single":
			_fill_rect(img, cx - 24, cy + 16, 48, 8, c)
			_fill_triangle(img, cx, cy - 6, cx - 18, cy + 18, cx + 18, cy + 18, c)
			_fill_rect(img, cx - 10, cy - 18, 22, 16, c)
			_fill_rect(img, cx + 10, cy - 13, 24, 6, c)
		"turret_heavy":
			_fill_rect(img, cx - 26, cy + 18, 52, 8, c)
			_fill_rect(img, cx - 14, cy - 18, 28, 22, c)
			_fill_rect(img, cx + 12, cy - 16, 24, 6, c)
			_fill_rect(img, cx + 12, cy - 6, 24, 6, c)
			_fill_rect(img, cx - 8, cy + 4, 16, 16, c)
		"flame":
			_fill_circle(img, cx, cy + 8, 20, c)
			_fill_triangle(img, cx, cy - 30, cx - 18, cy + 6, cx + 18, cy + 6, c)
			_fill_circle(img, cx, cy + 12, 9, BG_INNER if c != SHADOW_COLOR else c)
		"mortar":
			_fill_rect(img, cx - 24, cy + 18, 48, 8, c)
			_fill_line_thick(img, cx - 12, cy + 18, cx + 16, cy - 22, 7, c)
			_fill_circle(img, cx - 10, cy + 14, 7, c)
		"rocket":
			_fill_triangle(img, cx, cy - 32, cx - 12, cy - 10, cx + 12, cy - 10, c)
			_fill_rect(img, cx - 10, cy - 12, 20, 32, c)
			_fill_triangle(img, cx - 10, cy + 8, cx - 24, cy + 24, cx - 10, cy + 20, c)
			_fill_triangle(img, cx + 10, cy + 8, cx + 24, cy + 24, cx + 10, cy + 20, c)
		"sandbags":
			for row in range(3):
				var y := cy + 14 - row * 14
				var count := 3 - (row % 2)
				var start_x := cx - (count * 12) + 2
				for k in range(count):
					_fill_rounded_rect(img, start_x + k * 22, y - 6, 20, 12, 4, c)
		"napalm":
			_fill_rect(img, cx - 30, cy + 14, 60, 8, c)
			_fill_circle(img, cx - 16, cy + 4, 13, c)
			_fill_circle(img, cx, cy - 2, 16, c)
			_fill_circle(img, cx + 16, cy + 6, 12, c)
			_fill_triangle(img, cx, cy - 32, cx - 14, cy - 4, cx + 14, cy - 4, c)
		"bombs":
			for dx in [-18, 0, 18]:
				var by := cy + (4 if dx != 0 else -8)
				_fill_rect(img, cx + dx - 6, by - 14, 12, 22, c)
				_fill_circle(img, cx + dx, by + 8, 6, c)
		"crosshair":
			_draw_ring(img, cx, cy, 26, 5, c)
			_fill_rect(img, cx - 34, cy - 2, 16, 4, c)
			_fill_rect(img, cx + 18, cy - 2, 16, 4, c)
			_fill_rect(img, cx - 2, cy - 34, 4, 16, c)
			_fill_rect(img, cx - 2, cy + 18, 4, 16, c)
			_fill_circle(img, cx, cy, 4, c)
		"shell":
			_fill_triangle(img, cx, cy - 32, cx - 11, cy - 10, cx + 11, cy - 10, c)
			_fill_rect(img, cx - 11, cy - 10, 22, 26, c)
			_fill_rect(img, cx - 14, cy + 18, 28, 7, c)
		"flare":
			_fill_circle(img, cx, cy - 8, 12, c)
			_fill_rect(img, cx - 3, cy - 32, 6, 12, c)
			_fill_rect(img, cx - 3, cy + 10, 6, 20, c)
			_fill_rect(img, cx - 26, cy - 11, 14, 6, c)
			_fill_rect(img, cx + 12, cy - 11, 14, 6, c)
		"radar":
			_draw_ring(img, cx, cy, 28, 4, c)
			_draw_ring(img, cx, cy, 15, 3, c)
			_fill_line_thick(img, cx, cy, cx + 20, cy - 20, 4, c)
			_fill_circle(img, cx, cy, 4, c)
		"biohazard":
			_draw_ring(img, cx, cy - 12, 13, 5, c)
			_draw_ring(img, cx - 12, cy + 10, 13, 5, c)
			_draw_ring(img, cx + 12, cy + 10, 13, 5, c)
			_fill_circle(img, cx, cy + 2, 7, BG_INNER if c != SHADOW_COLOR else c)
		"mg":
			_fill_rect(img, cx - 30, cy - 6, 48, 12, c)
			_fill_rect(img, cx + 16, cy - 3, 18, 6, c)
			_fill_rect(img, cx - 14, cy + 6, 10, 16, c)
			_fill_rect(img, cx - 24, cy - 14, 14, 8, c)
		"tank_flame":
			_fill_rounded_rect(img, cx - 22, cy - 18, 18, 38, 6, c)
			_fill_rect(img, cx - 4, cy - 4, 24, 6, c)
			_fill_triangle(img, cx + 28, cy - 10, cx + 16, cy - 1, cx + 28, cy + 8, c)
		"launcher":
			_fill_rect(img, cx - 28, cy - 10, 44, 14, c)
			_fill_rect(img, cx + 16, cy - 6, 16, 6, c)
			_fill_rect(img, cx - 20, cy + 4, 8, 14, c)
		"grenade":
			_fill_circle(img, cx, cy + 6, 20, c)
			_fill_rect(img, cx - 8, cy - 22, 16, 12, c)
			_draw_ring(img, cx + 12, cy - 18, 7, 2, c)
		"radio":
			_fill_rounded_rect(img, cx - 16, cy - 14, 32, 38, 4, c)
			_fill_rect(img, cx - 10, cy - 8, 20, 12, BG_INNER if c != SHADOW_COLOR else c)
			_fill_rect(img, cx + 8, cy - 34, 4, 22, c)
		"vest":
			_fill_rect(img, cx - 22, cy - 16, 44, 38, c)
			_fill_rect(img, cx - 8, cy - 20, 16, 12, BG_INNER if c != SHADOW_COLOR else c)
			_fill_rect(img, cx - 26, cy - 16, 10, 16, c)
			_fill_rect(img, cx + 16, cy - 16, 10, 16, c)
		"jeep":
			_fill_rounded_rect(img, cx - 28, cy - 4, 56, 18, 4, c)
			_fill_rect(img, cx - 16, cy - 18, 28, 14, c)
			_fill_circle(img, cx - 18, cy + 16, 9, c)
			_fill_circle(img, cx + 18, cy + 16, 9, c)
		"mech":
			_fill_rect(img, cx - 28, cy - 4, 46, 20, c)
			_fill_rect(img, cx - 30, cy + 16, 14, 8, c)
			_fill_rect(img, cx + 14, cy + 16, 14, 8, c)
			_fill_rect(img, cx + 2, cy - 24, 22, 20, c)
			_fill_triangle(img, cx + 2, cy - 24, cx + 7, cy - 40, cx + 12, cy - 24, c)
			_fill_triangle(img, cx + 14, cy - 24, cx + 19, cy - 40, cx + 24, cy - 24, c)
			_fill_rect(img, cx + 24, cy - 12, 26, 8, c)
		"dog_tag":
			_fill_rounded_rect(img, cx - 18, cy - 22, 36, 48, 10, c)
			_fill_circle(img, cx, cy - 12, 4, BG_INNER if c != SHADOW_COLOR else c)
			_fill_rect(img, cx - 10, cy + 2, 20, 4, BG_INNER if c != SHADOW_COLOR else c)
			_fill_rect(img, cx - 10, cy + 10, 16, 4, BG_INNER if c != SHADOW_COLOR else c)
		"map":
			_fill_rect(img, cx - 24, cy - 20, 48, 40, c)
			_fill_rect(img, cx - 18, cy - 14, 36, 28, BG_INNER if c != SHADOW_COLOR else c)
			_fill_line_thick(img, cx - 12, cy + 8, cx + 10, cy - 8, 3, c)
			_fill_circle(img, cx + 10, cy - 8, 5, c)
		"chip":
			_fill_rect(img, cx - 16, cy - 16, 32, 32, c)
			_fill_rect(img, cx - 8, cy - 8, 16, 16, BG_INNER if c != SHADOW_COLOR else c)
			for k in [-10, 0, 10]:
				_fill_rect(img, cx + k - 2, cy - 26, 4, 10, c)
				_fill_rect(img, cx + k - 2, cy + 16, 4, 10, c)
				_fill_rect(img, cx - 26, cy + k - 2, 10, 4, c)
				_fill_rect(img, cx + 16, cy + k - 2, 10, 4, c)
		_:
			_fill_circle(img, cx, cy, 20, c)


func _set_px(img: Image, x: int, y: int, c: Color) -> void:
	if x < 0 or y < 0 or x >= SIZE or y >= SIZE:
		return
	if c.a >= 0.99:
		img.set_pixel(x, y, c)
	else:
		var dst := img.get_pixel(x, y)
		img.set_pixel(x, y, dst.blend(c))


func _fill_rect(img: Image, x: int, y: int, w: int, h: int, c: Color) -> void:
	for py in range(y, y + h):
		for px in range(x, x + w):
			_set_px(img, px, py, c)


func _fill_rounded_rect(img: Image, x: int, y: int, w: int, h: int, r: int, c: Color) -> void:
	for py in range(y, y + h):
		for px in range(x, x + w):
			var dx := 0
			var dy := 0
			if px < x + r:
				dx = x + r - px
			elif px > x + w - 1 - r:
				dx = px - (x + w - 1 - r)
			if py < y + r:
				dy = y + r - py
			elif py > y + h - 1 - r:
				dy = py - (y + h - 1 - r)
			if dx * dx + dy * dy <= r * r:
				_set_px(img, px, py, c)


func _fill_circle(img: Image, cx: int, cy: int, r: int, c: Color) -> void:
	var r2 := r * r
	for py in range(cy - r, cy + r + 1):
		for px in range(cx - r, cx + r + 1):
			var dx := px - cx
			var dy := py - cy
			if dx * dx + dy * dy <= r2:
				_set_px(img, px, py, c)


func _draw_ring(img: Image, cx: int, cy: int, r: int, thickness: int, c: Color) -> void:
	var outer := r
	var inner := maxi(0, r - thickness)
	var o2 := outer * outer
	var i2 := inner * inner
	for py in range(cy - outer, cy + outer + 1):
		for px in range(cx - outer, cx + outer + 1):
			var d2 := (px - cx) * (px - cx) + (py - cy) * (py - cy)
			if d2 <= o2 and d2 >= i2:
				_set_px(img, px, py, c)


func _fill_triangle(img: Image, x1: int, y1: int, x2: int, y2: int, x3: int, y3: int, c: Color) -> void:
	var min_x := mini(x1, mini(x2, x3))
	var max_x := maxi(x1, maxi(x2, x3))
	var min_y := mini(y1, mini(y2, y3))
	var max_y := maxi(y1, maxi(y2, y3))
	for py in range(min_y, max_y + 1):
		for px in range(min_x, max_x + 1):
			var d1 := (px - x2) * (y1 - y2) - (x1 - x2) * (py - y2)
			var d2 := (px - x3) * (y2 - y3) - (x2 - x3) * (py - y3)
			var d3 := (px - x1) * (y3 - y1) - (x3 - x1) * (py - y1)
			var has_neg := (d1 < 0) or (d2 < 0) or (d3 < 0)
			var has_pos := (d1 > 0) or (d2 > 0) or (d3 > 0)
			if not (has_neg and has_pos):
				_set_px(img, px, py, c)


func _fill_line_thick(img: Image, x1: int, y1: int, x2: int, y2: int, radius: int, c: Color) -> void:
	var steps := maxi(absi(x2 - x1), absi(y2 - y1))
	if steps == 0:
		_fill_circle(img, x1, y1, radius, c)
		return
	for i in range(steps + 1):
		var t := float(i) / float(steps)
		var px := int(round(lerp(float(x1), float(x2), t)))
		var py := int(round(lerp(float(y1), float(y2), t)))
		_fill_circle(img, px, py, radius, c)
