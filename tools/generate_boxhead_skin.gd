extends SceneTree

## Процедурный генератор скина «BOXHEAD» — классический герой с картонной
## коробкой на голове.
##
## Раскладку кадров берёт из gijoe_frames.tres: у каждой анимации свой
## прямоугольник в общей картинке. В эти же прямоугольники рисуется новый
## персонаж, поэтому набор анимаций (пистолет, дробовик, ПП, ракетница,
## рельсогон, падение и смерть) совпадает один в один.
##
## Запуск:
##   godot --headless --path . --script res://tools/generate_boxhead_skin.gd
##   godot --headless --path . --import

const SRC_SHEET := "res://assets/characters/gijoe_sheet.png"
const SRC_TRES := "res://assets/characters/gijoe_frames.tres"
const OUT_SHEET := "res://assets/characters/boxhead_sheet.png"
const OUT_TRES := "res://assets/characters/boxhead_frames.tres"
const PREVIEW := "res://scratch/boxhead_preview.png"

const OUTLINE := Color("0E110B")
const BOX := Color("C9A46A")
const BOX_DARK := Color("A5824C")
const BOX_LINE := Color("7A5F34")
const UNIFORM := Color("5A6842")
const UNIFORM_DARK := Color("3C472C")
const SKIN := Color("D8A97C")
const BOOT := Color("26241F")
const METAL := Color("33363A")
const METAL_LIGHT := Color("5C6167")
const WOOD := Color("6B4A2A")
const CYAN := Color("7FE3E8")
const RED := Color("B33A2B")

const DEAD_DIRS := [0, 2, 4, 6]


func _init() -> void:
	var src_img := Image.load_from_file(ProjectSettings.globalize_path(SRC_SHEET))
	if src_img == null or src_img.is_empty():
		push_error("BOXHEAD SKIN: нет исходного листа")
		quit(1)
		return
	var frames: SpriteFrames = load(SRC_TRES)
	if frames == null:
		push_error("BOXHEAD SKIN: не читается " + SRC_TRES)
		quit(1)
		return

	var out := Image.create(src_img.get_width(), src_img.get_height(), false, Image.FORMAT_RGBA8)
	out.fill(Color(0, 0, 0, 0))

	var drawn := 0
	var preview_cells: Array[Image] = []
	for anim_name: String in frames.get_animation_names():
		var count := frames.get_frame_count(anim_name)
		for i in range(count):
			var tex := frames.get_frame_texture(anim_name, i)
			var atlas := tex as AtlasTexture
			if atlas == null:
				continue
			var region := atlas.region
			var src_rect := Rect2i(int(region.position.x), int(region.position.y), int(region.size.x), int(region.size.y))
			var src_cell := src_img.get_region(src_rect)
			var dst_box := _bbox(src_cell)
			if dst_box.size.x <= 0 or dst_box.size.y <= 0:
				continue

			var cell := Image.create(src_rect.size.x, src_rect.size.y, false, Image.FORMAT_RGBA8)
			cell.fill(Color(0, 0, 0, 0))
			_draw_pose(cell, anim_name, i, count)

			var my_box := _bbox(cell)
			if my_box.size.x <= 0 or my_box.size.y <= 0:
				continue

			# Новый персонаж вписывается в тот же прямоугольник, что и исходный:
			# так тень и наложенное оружие встают на свои места.
			var scale := float(dst_box.size.y) / float(my_box.size.y)
			scale = clampf(scale, 0.2, 2.0)
			var new_size := Vector2i(
				maxi(1, int(round(float(my_box.size.x) * scale))),
				maxi(1, int(round(float(my_box.size.y) * scale)))
			)
			var body := cell.get_region(my_box)
			body.resize(new_size.x, new_size.y, Image.INTERPOLATE_BILINEAR)
			# Смещение считается внутри ячейки, поэтому к нему добавляется начало ячейки в листе.
			var pos := Vector2i(
				src_rect.position.x + int(round(float(dst_box.position.x) + (float(dst_box.size.x) - float(new_size.x)) * 0.5)),
				src_rect.position.y + int(round(float(dst_box.position.y) + float(dst_box.size.y) - float(new_size.y)))
			)
			out.blit_rect(body, Rect2i(0, 0, new_size.x, new_size.y), pos)
			drawn += 1

			if i == 0 and anim_name in ["handgun_stand_0", "handgun_stand_2", "handgun_stand_4", "handgun_stand_6", "shotgun_walk_1", "dying_2"]:
				preview_cells.append(body.duplicate())

	var abs_out := ProjectSettings.globalize_path(OUT_SHEET)
	var err := out.save_png(abs_out)
	if err != OK:
		push_error("BOXHEAD SKIN: не сохранён лист")
		quit(1)
		return

	var tres_text := FileAccess.get_file_as_string(SRC_TRES)
	var file := FileAccess.open(OUT_TRES, FileAccess.WRITE)
	if file != null:
		file.store_string(tres_text.replace("gijoe_sheet.png", "boxhead_sheet.png"))
		file.close()

	_save_preview(preview_cells)
	print("BOXHEAD SKIN: %d кадров -> %s" % [drawn, OUT_SHEET])
	quit(0)


func _save_preview(cells: Array[Image]) -> void:
	if cells.is_empty():
		return
	var cell_w := 160
	var cell_h := 160
	var zoom := 3
	var cols := cells.size()
	var preview := Image.create(cell_w * zoom * cols, cell_h * zoom, false, Image.FORMAT_RGBA8)
	preview.fill(Color(0.16, 0.18, 0.14, 1.0))
	for i in range(cells.size()):
		var c := cells[i]
		c.resize(cell_w * zoom, cell_h * zoom, Image.INTERPOLATE_NEAREST)
		preview.blit_rect(c, Rect2i(0, 0, c.get_width(), c.get_height()), Vector2i(i * cell_w * zoom, 0))
	preview.save_png(ProjectSettings.globalize_path(PREVIEW))


## Имя анимации: [weapon_]state_dir | dead_dir | dying_dir
func _draw_pose(cell: Image, anim_name: String, frame_idx: int, frame_count: int) -> void:
	var parts := anim_name.split("_")
	var pose := "alive"
	var prefix := ""
	var state := "stand"
	var dir_idx := 0
	if parts[0] == "dead" or parts[0] == "dying":
		pose = parts[0]
		dir_idx = int(parts[1])
	else:
		if parts.size() >= 3:
			prefix = parts[0]
			state = parts[1]
			dir_idx = int(parts[2])
		else:
			prefix = ""
			state = parts[0]
			dir_idx = int(parts[1])

	var phase := 0
	if state == "walk" and frame_count > 1:
		phase = int(floor(float(frame_idx) * 4.0 / float(frame_count))) % 4

	var d8 := dir_idx
	if pose != "alive":
		d8 = int(DEAD_DIRS[clampi(dir_idx, 0, 3)])

	var tmp := Image.create(cell.get_width(), cell.get_height(), false, Image.FORMAT_RGBA8)
	tmp.fill(Color(0, 0, 0, 0))
	_draw_character(tmp, prefix, state, d8, phase)
	if pose == "dying":
		tmp = _rotate(tmp, 58.0)
	elif pose == "dead":
		tmp = _rotate(tmp, 90.0)
	cell.blit_rect(tmp, Rect2i(0, 0, tmp.get_width(), tmp.get_height()), Vector2i(0, 0))


## Классический Boxhead: картонная коробка на голове, оливковая форма.
func _draw_character(img: Image, prefix: String, state: String, d8: int, phase: int) -> void:
	var cx := 80.0
	var ground := 138.0
	var stride := 0.0
	var bob := 0.0
	if state == "walk":
		match phase % 4:
			1:
				stride = 5.0
				bob = -2.0
			3:
				stride = -5.0
				bob = -2.0
			_:
				stride = 0.0
				bob = 1.0

	var ang := float(d8) * PI / 4.0
	var fwd := Vector2(cos(ang), sin(ang))
	var sx := 0.0
	if fwd.x > 0.01:
		sx = 1.0
	elif fwd.x < -0.01:
		sx = -1.0
	var facing_away := fwd.y < -0.01 and absf(fwd.x) < 0.01

	# Ширина корпуса зависит от ракурса: в профиль он уже, анфас — шире.
	var body_w := 32.0
	if absf(fwd.x) > 0.9:
		body_w = 25.0
	elif absf(fwd.x) > 0.2:
		body_w = 29.0

	# Ноги и ботинки
	_box(img, cx - 12.0 + stride * 0.5, ground - 26.0, 10.0, 19.0, UNIFORM_DARK)
	_box(img, cx + 2.0 - stride * 0.5, ground - 26.0, 10.0, 19.0, UNIFORM_DARK)
	_box(img, cx - 13.0 + stride * 0.5, ground - 9.0, 12.0, 9.0, BOOT)
	_box(img, cx + 1.0 - stride * 0.5, ground - 9.0, 12.0, 9.0, BOOT)

	var torso_y := ground - 60.0 + bob
	var torso_h := 34.0
	var shoulder_y := torso_y + 7.0
	var hands := Vector2(cx + fwd.x * 21.0, shoulder_y + fwd.y * 15.0)
	var sh_a := Vector2(cx - body_w * 0.5 + 4.0 + sx * 2.0, shoulder_y)
	var sh_b := Vector2(cx + body_w * 0.5 - 4.0 + sx * 2.0, shoulder_y)

	# Дальняя рука — за корпусом
	_draw_bar(img, sh_a, hands, 8.0, UNIFORM_DARK)

	# Корпус
	_box(img, cx - body_w * 0.5 + sx * 2.0, torso_y, body_w, torso_h, UNIFORM)
	_box(img, cx - body_w * 0.5 + sx * 2.0, torso_y + torso_h - 7.0, body_w, 7.0, UNIFORM_DARK, false)
	_box(img, cx - 4.0 + sx * 2.0, torso_y + 5.0, 8.0, 16.0, UNIFORM_DARK, false)

	# Шея и картонная коробка на голове
	var head_w := body_w - 4.0
	var head_x := cx + sx * 2.0 + fwd.x * 2.0
	var head_y := torso_y - 27.0
	_box(img, cx - 5.0 + sx * 2.0, torso_y - 6.0, 10.0, 8.0, SKIN)
	_box(img, head_x - head_w * 0.5, head_y, head_w, 24.0, BOX)
	_box(img, head_x - head_w * 0.5, head_y, head_w, 4.0, BOX_DARK, false)
	_box(img, head_x - 1.0, head_y + 4.0, 2.0, 20.0, BOX_LINE, false)
	if not facing_away:
		if absf(sx) > 0.01:
			_box(img, head_x + (head_w * 0.5 - 9.0) * sx, head_y + 11.0, 5.0, 5.0, OUTLINE, false)
		else:
			_box(img, head_x - 8.0, head_y + 11.0, 5.0, 5.0, OUTLINE, false)
			_box(img, head_x + 3.0, head_y + 11.0, 5.0, 5.0, OUTLINE, false)

	# Оружие в руках
	if prefix != "":
		_draw_gun(img, prefix, hands, fwd)

	# Ближняя рука — поверх оружия
	_draw_bar(img, sh_b, hands, 8.0, UNIFORM)
	_box(img, hands.x - 3.0, hands.y - 3.0, 6.0, 6.0, SKIN)


func _draw_gun(img: Image, prefix: String, origin: Vector2, fwd: Vector2) -> void:
	var f := fwd.normalized()
	if f.length_squared() < 0.01:
		f = Vector2.RIGHT
	match prefix:
		"handgun":
			_draw_bar(img, origin, origin + f * 17.0, 8.0, METAL)
			_draw_bar(img, origin - f * 6.0, origin + f * 2.0, 11.0, WOOD)
		"shotgun":
			_draw_bar(img, origin - f * 3.0, origin + f * 34.0, 7.0, METAL)
			_draw_bar(img, origin - f * 15.0, origin + f * 2.0, 11.0, WOOD)
		"uzi":
			_draw_bar(img, origin, origin + f * 15.0, 8.0, METAL)
			_draw_bar(img, origin - f * 7.0, origin, 10.0, METAL_LIGHT)
		"rocket":
			_draw_bar(img, origin - f * 4.0, origin + f * 30.0, 11.0, UNIFORM_DARK)
			_draw_bar(img, origin + f * 27.0, origin + f * 37.0, 11.0, RED)
		"railgun":
			_draw_bar(img, origin, origin + f * 32.0, 8.0, METAL)
			_draw_bar(img, origin + f * 5.0, origin + f * 29.0, 4.0, CYAN)
		_:
			pass


# ==============================================================================
# РАСТРОВКА
# ==============================================================================

func _box(img: Image, x: float, y: float, w: float, h: float, color: Color, outline: bool = true) -> void:
	var xi := int(round(x))
	var yi := int(round(y))
	var wi := int(round(w))
	var hi := int(round(h))
	if wi <= 0 or hi <= 0:
		return
	for yy in range(yi, yi + hi):
		for xx in range(xi, xi + wi):
			if not _inside(img, xx, yy):
				continue
			img.set_pixel(xx, yy, color)
	if not outline:
		return
	for xx in range(xi - 1, xi + wi + 1):
		if _inside(img, xx, yi - 1):
			img.set_pixel(xx, yi - 1, OUTLINE)
		if _inside(img, xx, yi + hi):
			img.set_pixel(xx, yi + hi, OUTLINE)
	for yy in range(yi, yi + hi):
		if _inside(img, xi - 1, yy):
			img.set_pixel(xi - 1, yy, OUTLINE)
		if _inside(img, xi + wi, yy):
			img.set_pixel(xi + wi, yy, OUTLINE)


func _draw_bar(img: Image, a: Vector2, b: Vector2, thickness: float, color: Color) -> void:
	var d := b - a
	if d.length_squared() < 0.01:
		return
	var n := Vector2(-d.y, d.x).normalized() * (thickness * 0.5)
	_fill_poly(img, PackedVector2Array([a + n, b + n, b - n, a - n]), OUTLINE)
	n = Vector2(-d.y, d.x).normalized() * (thickness * 0.5 - 1.2)
	_fill_poly(img, PackedVector2Array([a + n, b + n, b - n, a - n]), color)


func _fill_poly(img: Image, pts: PackedVector2Array, color: Color) -> void:
	if pts.size() < 3:
		return
	var min_y := int(floor(pts[0].y))
	var max_y := int(ceil(pts[0].y))
	for p in pts:
		min_y = mini(min_y, int(floor(p.y)))
		max_y = maxi(max_y, int(ceil(p.y)))
	for y in range(min_y, max_y + 1):
		var xs: Array[float] = []
		for i in range(pts.size()):
			var a := pts[i]
			var b := pts[(i + 1) % pts.size()]
			if (a.y <= float(y) and b.y > float(y)) or (b.y <= float(y) and a.y > float(y)):
				var t := (float(y) - a.y) / (b.y - a.y)
				xs.append(a.x + t * (b.x - a.x))
		xs.sort()
		var i := 0
		while i + 1 < xs.size():
			var x0 := int(round(xs[i]))
			var x1 := int(round(xs[i + 1]))
			for x in range(x0, x1 + 1):
				if _inside(img, x, y):
					img.set_pixel(x, y, color)
			i += 2


func _rotate(img: Image, deg: float) -> Image:
	var rad := deg_to_rad(deg)
	var c := cos(rad)
	var s := sin(rad)
	var w := img.get_width()
	var h := img.get_height()
	var out := Image.create(w, h, false, Image.FORMAT_RGBA8)
	out.fill(Color(0, 0, 0, 0))
	var cx := float(w) * 0.5
	var cy := float(h) * 0.5
	for y in range(h):
		for x in range(w):
			var dx := float(x) - cx
			var dy := float(y) - cy
			var sx := int(round(cx + dx * c + dy * s))
			var sy := int(round(cy - dx * s + dy * c))
			if sx < 0 or sy < 0 or sx >= w or sy >= h:
				continue
			var col := img.get_pixel(sx, sy)
			if col.a > 0.02:
				out.set_pixel(x, y, col)
	return out


func _bbox(img: Image) -> Rect2i:
	var min_x := img.get_width()
	var min_y := img.get_height()
	var max_x := -1
	var max_y := -1
	for y in range(img.get_height()):
		for x in range(img.get_width()):
			if img.get_pixel(x, y).a <= 0.02:
				continue
			min_x = mini(min_x, x)
			min_y = mini(min_y, y)
			max_x = maxi(max_x, x)
			max_y = maxi(max_y, y)
	if max_x < 0:
		return Rect2i(0, 0, 0, 0)
	return Rect2i(min_x, min_y, max_x - min_x + 1, max_y - min_y + 1)


func _inside(img: Image, x: int, y: int) -> bool:
	return x >= 0 and y >= 0 and x < img.get_width() and y < img.get_height()
