extends SceneTree

## Генерирует спрайты снарядов и изометрической гаубицы M101 (артиллерии):
##   res://assets/missions/props/prop_artillery.png
##   res://assets/sprites/weapons/bullet_projectile.png
##   res://assets/sprites/weapons/rocket_projectile.png
##   res://assets/sprites/weapons/grenade_projectile.png

const OUT_ARTILLERY: String = "res://assets/missions/props/prop_artillery.png"
const OUT_BULLET: String = "res://assets/sprites/weapons/bullet_projectile.png"
const OUT_ROCKET: String = "res://assets/sprites/weapons/rocket_projectile.png"
const OUT_GRENADE: String = "res://assets/sprites/weapons/grenade_projectile.png"
const SRC_BULLET_JPG: String = "C:/Users/Aledroc/.gemini/antigravity/brain/65bff936-28d5-4e79-951c-47063b7bdbcf/rifle_bullet_tracer_sprite_1797938368858.jpg"

const OUTLINE := Color8(20, 24, 16, 255)
const OD := Color8(86, 104, 62, 255)
const OD_DARK := Color8(52, 66, 38, 255)
const OD_MID := Color8(72, 88, 52, 255)
const OD_LIGHT := Color8(128, 148, 92, 255)
const METAL := Color8(94, 100, 92, 255)
const METAL_DARK := Color8(48, 52, 46, 255)
const METAL_LIGHT := Color8(152, 160, 150, 255)
const TIRE := Color8(36, 38, 34, 255)
const TIRE_TREAD := Color8(60, 62, 56, 255)


func _init() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://assets/missions/props"))
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://assets/sprites/weapons"))

	_make_bullet()
	_make_rocket()
	_make_grenade()
	_make_artillery()
	print("DONE: generated artillery and projectile sprites")
	quit(0)


func _make_bullet() -> void:
	if FileAccess.file_exists(SRC_BULLET_JPG):
		var src := Image.load_from_file(SRC_BULLET_JPG)
		if src != null and not src.is_empty():
			var cut := _remove_white_bg(src)
			var w := cut.get_width()
			var h := cut.get_height()
			var scale := minf(64.0 / float(w), 32.0 / float(h))
			var nw := maxi(1, int(round(w * scale)))
			var nh := maxi(1, int(round(h * scale)))
			cut.resize(nw, nh, Image.INTERPOLATE_LANCZOS)
			var canvas := Image.create(64, 32, false, Image.FORMAT_RGBA8)
			canvas.fill(Color(0, 0, 0, 0))
			canvas.blit_rect(cut, Rect2i(0, 0, nw, nh), Vector2i((64 - nw) / 2, (32 - nh) / 2))
			canvas.save_png(ProjectSettings.globalize_path(OUT_BULLET))
			print("BULLET from generated JPG -> ", nw, "x", nh)
			return

	# Fallback procedural bullet with golden tracer
	var img := Image.create(128, 64, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	_fill_poly(img, PackedVector2Array([Vector2(14, 32), Vector2(56, 18), Vector2(56, 46)]), Color8(255, 160, 28, 220))
	_fill_poly(img, PackedVector2Array([Vector2(28, 32), Vector2(58, 24), Vector2(58, 40)]), Color8(255, 232, 110, 245))
	_fill_rect(img, 54, 22, 38, 20, Color8(216, 170, 62, 255))
	_fill_rect(img, 54, 22, 38, 6, Color8(248, 214, 112, 255))
	_fill_poly(img, PackedVector2Array([Vector2(92, 22), Vector2(118, 32), Vector2(92, 42)]), Color8(202, 112, 52, 255))
	img.resize(64, 32, Image.INTERPOLATE_LANCZOS)
	img.save_png(ProjectSettings.globalize_path(OUT_BULLET))
	print("BULLET procedural")


func _make_rocket() -> void:
	var s := 2
	var img := Image.create(72 * s, 36 * s, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var cy := 18 * s

	# Exhaust flame
	_fill_poly(img, PackedVector2Array([Vector2(2 * s, cy), Vector2(19 * s, cy - 6 * s), Vector2(15 * s, cy), Vector2(19 * s, cy + 6 * s)]), Color8(255, 128, 24, 215))
	_fill_poly(img, PackedVector2Array([Vector2(8 * s, cy), Vector2(18 * s, cy - 3 * s), Vector2(18 * s, cy + 3 * s)]), Color8(255, 230, 96, 245))

	# Tail fins
	_fill_poly_outlined(img, PackedVector2Array([Vector2(14 * s, cy - 4 * s), Vector2(28 * s, cy - 4 * s), Vector2(21 * s, cy - 13 * s), Vector2(15 * s, cy - 13 * s)]), METAL, OUTLINE, 2)
	_fill_poly_outlined(img, PackedVector2Array([Vector2(14 * s, cy + 4 * s), Vector2(28 * s, cy + 4 * s), Vector2(21 * s, cy + 13 * s), Vector2(15 * s, cy + 13 * s)]), METAL_DARK, OUTLINE, 2)

	# Nozzle
	_fill_rect_outlined(img, 16 * s, cy - 5 * s, 8 * s, 10 * s, METAL_DARK, OUTLINE, 2)
	# Body tube
	_fill_rect_outlined(img, 22 * s, cy - 6 * s, 26 * s, 12 * s, OD, OUTLINE, 2)
	_fill_rect(img, 24 * s, cy - 4 * s, 22 * s, 3 * s, OD_LIGHT)
	_fill_rect(img, 24 * s, cy + 2 * s, 22 * s, 3 * s, OD_DARK)
	# Red warning band
	_fill_rect(img, 42 * s, cy - 5 * s, 4 * s, 10 * s, Color8(204, 54, 42, 255))

	# Warhead cone
	_fill_poly_outlined(img, PackedVector2Array([Vector2(48 * s, cy - 7 * s), Vector2(64 * s, cy - 2 * s), Vector2(64 * s, cy + 2 * s), Vector2(48 * s, cy + 7 * s)]), OD, OUTLINE, 2)
	_fill_poly(img, PackedVector2Array([Vector2(49 * s, cy - 5 * s), Vector2(62 * s, cy - 1 * s), Vector2(62 * s, cy), Vector2(49 * s, cy - 1 * s)]), OD_LIGHT)
	# Fuse tip
	_fill_poly_outlined(img, PackedVector2Array([Vector2(62 * s, cy - 2 * s), Vector2(70 * s, cy), Vector2(62 * s, cy + 2 * s)]), METAL_LIGHT, OUTLINE, 2)

	img.resize(72, 36, Image.INTERPOLATE_LANCZOS)
	img.save_png(ProjectSettings.globalize_path(OUT_ROCKET))
	print("ROCKET saved")


func _make_grenade() -> void:
	var s := 2
	var img := Image.create(48 * s, 48 * s, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var cx := 24 * s
	var cy := 27 * s

	# Lever (spoon)
	_fill_poly_outlined(img, PackedVector2Array([
		Vector2(25 * s, 10 * s), Vector2(33 * s, 12 * s), Vector2(38 * s, 22 * s),
		Vector2(36 * s, 31 * s), Vector2(33 * s, 30 * s), Vector2(34 * s, 22 * s),
		Vector2(29 * s, 15 * s), Vector2(24 * s, 14 * s),
	]), METAL_LIGHT, OUTLINE, 2)

	# Body
	_fill_ellipse(img, cx, cy, 14 * s, 14 * s, OUTLINE)
	_fill_ellipse(img, cx, cy, 12.5 * s, 12.5 * s, OD_DARK)
	_fill_ellipse(img, cx - 1 * s, cy - 1 * s, 11 * s, 11 * s, OD)
	_fill_ellipse(img, cx - 4 * s, cy - 5 * s, 5 * s, 4 * s, OD_LIGHT)
	# Yellow HE band
	_fill_rect(img, cx - 12 * s, cy - 1 * s, 24 * s, 3 * s, Color8(226, 198, 60, 255))

	# Fuse neck
	_fill_rect_outlined(img, cx - 4 * s, 7 * s, 8 * s, 8 * s, METAL_DARK, OUTLINE, 2)
	_fill_rect_outlined(img, cx - 3 * s, 5 * s, 6 * s, 4 * s, METAL_LIGHT, OUTLINE, 2)
	# Pull ring
	_stroke_ellipse(img, 14 * s, 13 * s, 5 * s, 5 * s, 3.0, OUTLINE)
	_stroke_ellipse(img, 14 * s, 13 * s, 5 * s, 5 * s, 1.5, Color8(216, 224, 228, 255))

	img.resize(48, 48, Image.INTERPOLATE_LANCZOS)
	img.save_png(ProjectSettings.globalize_path(OUT_GRENADE))
	print("GRENADE saved")


func _make_artillery() -> void:
	var s := 2
	var img := Image.create(256 * s, 256 * s, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))

	# 1) Far split trail leg + spade
	_fill_poly_outlined(img, PackedVector2Array([
		Vector2(106 * s, 126 * s), Vector2(120 * s, 118 * s),
		Vector2(56 * s, 168 * s), Vector2(40 * s, 172 * s),
		Vector2(32 * s, 164 * s), Vector2(48 * s, 156 * s),
	]), OD_DARK, OUTLINE, 3)
	_fill_poly_outlined(img, PackedVector2Array([
		Vector2(32 * s, 160 * s), Vector2(46 * s, 168 * s),
		Vector2(38 * s, 184 * s), Vector2(22 * s, 176 * s),
	]), METAL_DARK, OUTLINE, 3)

	# 2) Near split trail leg + spade
	_fill_poly_outlined(img, PackedVector2Array([
		Vector2(114 * s, 146 * s), Vector2(132 * s, 142 * s),
		Vector2(96 * s, 206 * s), Vector2(78 * s, 212 * s),
		Vector2(68 * s, 202 * s), Vector2(86 * s, 192 * s),
	]), OD, OUTLINE, 3)
	_fill_poly_outlined(img, PackedVector2Array([
		Vector2(68 * s, 198 * s), Vector2(86 * s, 206 * s),
		Vector2(76 * s, 224 * s), Vector2(58 * s, 214 * s),
	]), METAL, OUTLINE, 3)

	# 3) Far wheel
	_fill_ellipse(img, 104 * s, 108 * s, 23 * s, 31 * s, OUTLINE)
	_fill_ellipse(img, 104 * s, 108 * s, 20 * s, 28 * s, TIRE)
	_fill_ellipse(img, 104 * s, 108 * s, 11 * s, 16 * s, OD_DARK)

	# 4) Carriage & breech
	_fill_poly_outlined(img, PackedVector2Array([
		Vector2(96 * s, 128 * s), Vector2(144 * s, 106 * s),
		Vector2(156 * s, 132 * s), Vector2(108 * s, 154 * s),
	]), OD_MID, OUTLINE, 3)
	_fill_poly_outlined(img, PackedVector2Array([
		Vector2(82 * s, 120 * s), Vector2(132 * s, 96 * s),
		Vector2(140 * s, 114 * s), Vector2(90 * s, 138 * s),
	]), METAL_DARK, OUTLINE, 3)

	# 5) Angled gun shield
	var shield := PackedVector2Array([
		Vector2(124 * s, 82 * s), Vector2(176 * s, 96 * s),
		Vector2(166 * s, 148 * s), Vector2(118 * s, 136 * s),
	])
	_fill_poly_outlined(img, shield, OD, OUTLINE, 3)
	_fill_poly(img, PackedVector2Array([
		Vector2(126 * s, 86 * s), Vector2(172 * s, 99 * s),
		Vector2(169 * s, 112 * s), Vector2(123 * s, 100 * s),
	]), OD_LIGHT)
	_fill_poly(img, PackedVector2Array([
		Vector2(120 * s, 124 * s), Vector2(166 * s, 136 * s),
		Vector2(164 * s, 145 * s), Vector2(119 * s, 134 * s),
	]), OD_DARK)
	# Rivets
	for pt in [Vector2(130, 92), Vector2(146, 96), Vector2(164, 101), Vector2(126, 130), Vector2(143, 134), Vector2(160, 139)]:
		_fill_ellipse(img, pt.x * s, pt.y * s, 2.5 * s, 2.5 * s, METAL_LIGHT)

	# 6) Long 105mm Barrel pointing up-right (isometric)
	_fill_poly_outlined(img, PackedVector2Array([
		Vector2(126 * s, 106 * s), Vector2(222 * s, 54 * s),
		Vector2(230 * s, 68 * s), Vector2(134 * s, 120 * s),
	]), OD, OUTLINE, 3)
	_fill_poly(img, PackedVector2Array([
		Vector2(128 * s, 108 * s), Vector2(222 * s, 57 * s),
		Vector2(225 * s, 62 * s), Vector2(130 * s, 113 * s),
	]), OD_LIGHT)
	_fill_poly(img, PackedVector2Array([
		Vector2(132 * s, 115 * s), Vector2(228 * s, 63 * s),
		Vector2(230 * s, 68 * s), Vector2(134 * s, 120 * s),
	]), OD_DARK)
	# Recoil sleeve & muzzle brake
	_fill_poly_outlined(img, PackedVector2Array([
		Vector2(140 * s, 96 * s), Vector2(166 * s, 82 * s),
		Vector2(174 * s, 98 * s), Vector2(148 * s, 112 * s),
	]), METAL, OUTLINE, 3)
	_fill_poly_outlined(img, PackedVector2Array([
		Vector2(216 * s, 53 * s), Vector2(234 * s, 44 * s),
		Vector2(242 * s, 60 * s), Vector2(224 * s, 69 * s),
	]), METAL_DARK, OUTLINE, 3)
	_fill_ellipse(img, 237 * s, 53 * s, 6 * s, 7 * s, Color8(12, 14, 10, 255))

	# 7) Foreground wheel
	var wx := 152 * s
	var wy := 164 * s
	_fill_ellipse(img, wx, wy, 30 * s, 38 * s, OUTLINE)
	_fill_ellipse(img, wx, wy, 27 * s, 35 * s, TIRE)
	_stroke_ellipse(img, wx, wy, 21 * s, 28 * s, 4.0, TIRE_TREAD)
	_fill_ellipse(img, wx, wy, 15 * s, 20 * s, OUTLINE)
	_fill_ellipse(img, wx, wy, 13 * s, 18 * s, OD_MID)
	_fill_ellipse(img, wx, wy, 9 * s, 12 * s, OD)
	_fill_ellipse(img, wx, wy, 4.5 * s, 6 * s, METAL_LIGHT)
	for i in range(6):
		var ang := i * TAU / 6.0
		_fill_ellipse(img, wx + cos(ang) * 9.5 * s, wy + sin(ang) * 12.5 * s, 1.8 * s, 1.8 * s, OUTLINE)

	# Elevation handwheel
	_stroke_ellipse(img, 124 * s, 152 * s, 7.5 * s, 7.5 * s, 3.5, OUTLINE)
	_stroke_ellipse(img, 124 * s, 152 * s, 7.5 * s, 7.5 * s, 1.6, METAL_LIGHT)

	img.resize(256, 256, Image.INTERPOLATE_LANCZOS)
	img.save_png(ProjectSettings.globalize_path(OUT_ARTILLERY))
	print("ARTILLERY saved")


func _remove_white_bg(src: Image) -> Image:
	var img := src.duplicate() as Image
	img.convert(Image.FORMAT_RGBA8)
	var w := img.get_width()
	var h := img.get_height()
	var visited := PackedByteArray()
	visited.resize(w * h)
	var queue: Array[Vector2i] = []

	var push_if_bg := func(x: int, y: int) -> void:
		var idx := y * w + x
		if visited[idx] != 0:
			return
		var c := img.get_pixel(x, y)
		var mx := maxf(c.r, maxf(c.g, c.b))
		var mn := minf(c.r, minf(c.g, c.b))
		if c.r > 0.88 and c.g > 0.88 and c.b > 0.88 and (mx - mn) < 0.14:
			visited[idx] = 1
			queue.append(Vector2i(x, y))

	for x in range(w):
		push_if_bg.call(x, 0)
		push_if_bg.call(x, h - 1)
	for y in range(h):
		push_if_bg.call(0, y)
		push_if_bg.call(w - 1, y)

	var head := 0
	while head < queue.size():
		var p := queue[head]
		head += 1
		img.set_pixel(p.x, p.y, Color(0, 0, 0, 0))
		if p.x + 1 < w:
			push_if_bg.call(p.x + 1, p.y)
		if p.x - 1 >= 0:
			push_if_bg.call(p.x - 1, p.y)
		if p.y + 1 < h:
			push_if_bg.call(p.x, p.y + 1)
		if p.y - 1 >= 0:
			push_if_bg.call(p.x, p.y - 1)

	var min_x := w
	var min_y := h
	var max_x := 0
	var max_y := 0
	var found := false
	for y in range(h):
		for x in range(w):
			if img.get_pixel(x, y).a > 0.1:
				found = true
				min_x = mini(min_x, x)
				min_y = mini(min_y, y)
				max_x = maxi(max_x, x)
				max_y = maxi(max_y, y)
	if found:
		var pad := 6
		min_x = maxi(0, min_x - pad)
		min_y = maxi(0, min_y - pad)
		max_x = mini(w - 1, max_x + pad)
		max_y = mini(h - 1, max_y + pad)
		return img.get_region(Rect2i(min_x, min_y, max_x - min_x + 1, max_y - min_y + 1))
	return img


func _fill_rect(img: Image, x: int, y: int, rw: int, rh: int, col: Color) -> void:
	var w := img.get_width()
	var h := img.get_height()
	for py in range(maxi(0, y), mini(h, y + rh)):
		for px in range(maxi(0, x), mini(w, x + rw)):
			img.set_pixel(px, py, col)


func _fill_rect_outlined(img: Image, x: int, y: int, rw: int, rh: int, fill_c: Color, out_c: Color, t: int) -> void:
	_fill_rect(img, x - t, y - t, rw + t * 2, rh + t * 2, out_c)
	_fill_rect(img, x, y, rw, rh, fill_c)


func _fill_ellipse(img: Image, cx: float, cy: float, rx: float, ry: float, col: Color) -> void:
	var w := img.get_width()
	var h := img.get_height()
	var x0 := maxi(0, int(floor(cx - rx - 1.0)))
	var x1 := mini(w - 1, int(ceil(cx + rx + 1.0)))
	var y0 := maxi(0, int(floor(cy - ry - 1.0)))
	var y1 := mini(h - 1, int(ceil(cy + ry + 1.0)))
	for py in range(y0, y1 + 1):
		var dy := (float(py) - cy) / ry
		for px in range(x0, x1 + 1):
			var dx := (float(px) - cx) / rx
			if dx * dx + dy * dy <= 1.0:
				img.set_pixel(px, py, col)


func _stroke_ellipse(img: Image, cx: float, cy: float, rx: float, ry: float, thick: float, col: Color) -> void:
	var w := img.get_width()
	var h := img.get_height()
	var x0 := maxi(0, int(floor(cx - rx - thick - 1.0)))
	var x1 := mini(w - 1, int(ceil(cx + rx + thick + 1.0)))
	var y0 := maxi(0, int(floor(cy - ry - thick - 1.0)))
	var y1 := mini(h - 1, int(ceil(cy + ry + thick + 1.0)))
	for py in range(y0, y1 + 1):
		for px in range(x0, x1 + 1):
			var dx := (float(px) - cx) / rx
			var dy := (float(py) - cy) / ry
			var d := sqrt(dx * dx + dy * dy)
			var err := absf(d - 1.0) * ((rx + ry) * 0.5)
			if err <= thick * 0.5:
				img.set_pixel(px, py, col)


func _fill_poly(img: Image, pts: PackedVector2Array, col: Color) -> void:
	var w := img.get_width()
	var h := img.get_height()
	var min_x := w
	var min_y := h
	var max_x := 0
	var max_y := 0
	for p in pts:
		min_x = mini(min_x, int(floor(p.x)))
		min_y = mini(min_y, int(floor(p.y)))
		max_x = maxi(max_x, int(ceil(p.x)))
		max_y = maxi(max_y, int(ceil(p.y)))
	min_x = maxi(0, min_x)
	min_y = maxi(0, min_y)
	max_x = mini(w - 1, max_x)
	max_y = mini(h - 1, max_y)
	for py in range(min_y, max_y + 1):
		for px in range(min_x, max_x + 1):
			if Geometry2D.is_point_in_polygon(Vector2(px + 0.5, py + 0.5), pts):
				img.set_pixel(px, py, col)


func _fill_poly_outlined(img: Image, pts: PackedVector2Array, fill_c: Color, out_c: Color, thick: int) -> void:
	for i in range(pts.size()):
		var a := pts[i]
		var b := pts[(i + 1) % pts.size()]
		var dist := a.distance_to(b)
		var steps := maxi(1, int(ceil(dist)))
		for k in range(steps + 1):
			var p := a.lerp(b, float(k) / float(steps))
			_fill_ellipse(img, p.x, p.y, float(thick), float(thick), out_c)
	_fill_poly(img, pts, fill_c)
