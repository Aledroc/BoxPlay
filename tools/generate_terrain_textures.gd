extends SceneTree

const OUT_DIR := "res://assets/missions/terrain/"
const TILE_SIZE := 512


func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT_DIR))

	var jungle_img := _load_image("res://assets/missions/vn_lobby_style/lobby_jungle_ground.jpg")
	var ph_mud := _load_image(OUT_DIR + "src_ph_mud.jpg")
	var gh_sand := _load_image(OUT_DIR + "src_gh_sand.png")
	var pond_img := _load_image("res://assets/missions/vn_lobby_style/lobby_prop_pond.png")

	if jungle_img == null or pond_img == null:
		push_error("Failed to load required source images")
		quit(1)
		return

	# 1. Vietnam lobby-style ground tiles (512x512 seamless, no helipad artifacts)
	var grass := _make_seamless_crop(jungle_img, 0.08, 0.08, TILE_SIZE, Color(0.98, 1.00, 0.90, 1.0))
	var moss := _make_seamless_crop(jungle_img, 0.35, 0.35, TILE_SIZE, Color(0.66, 0.74, 0.58, 1.0))
	var mud_src := ph_mud if ph_mud != null else jungle_img
	var mud := _make_seamless_crop(mud_src, 0.12, 0.12, TILE_SIZE, Color(0.96, 0.86, 0.68, 1.0))
	var silt := _make_seamless_crop(mud_src, 0.38, 0.38, TILE_SIZE, Color(0.58, 0.52, 0.40, 1.0))

	grass.save_png(OUT_DIR + "grass.png")
	moss.save_png(OUT_DIR + "moss.png")
	mud.save_png(OUT_DIR + "mud.png")
	silt.save_png(OUT_DIR + "silt.png")

	# 2. River water strip (512x256, horizontally seamless, clean water without hard edge stripes)
	var water := _make_clean_river_strip(pond_img, 512, 256)
	water.save_png(OUT_DIR + "river_water.png")

	# 3. Dirt road strip (512x256, horizontally seamless, CC0 sand base with tire ruts & soft edges)
	var road_src := gh_sand if gh_sand != null else mud_src
	var road := _make_road_strip(road_src, 512, 256)
	road.save_png(OUT_DIR + "dirt_road.png")

	print("GENERATED_LOBBY_TEXTURES_OK")
	quit(0)


func _load_image(res_path: String) -> Image:
	var tex := load(res_path) as Texture2D
	if tex != null:
		var img := tex.get_image()
		if img != null and not img.is_empty():
			img = img.duplicate()
			if img.is_compressed():
				img.decompress()
			img.convert(Image.FORMAT_RGBA8)
			return img
	var abs_path := ProjectSettings.globalize_path(res_path)
	var loaded := Image.load_from_file(abs_path)
	if loaded != null and not loaded.is_empty():
		loaded.convert(Image.FORMAT_RGBA8)
		return loaded
	return null


func _make_seamless_crop(src: Image, u_off: float, v_off: float, size: int, tint: Color) -> Image:
	var sw := src.get_width()
	var sh := src.get_height()
	var crop_sz := mini(mini(sw, sh), size)
	var sx := clampi(int(round(u_off * float(sw))), 0, maxi(0, sw - crop_sz))
	var sy := clampi(int(round(v_off * float(sh))), 0, maxi(0, sh - crop_sz))
	var base := src.get_region(Rect2i(sx, sy, crop_sz, crop_sz))
	if crop_sz != size:
		base.resize(size, size, Image.INTERPOLATE_BILINEAR)

	# Wrap-blend borders so the tile repeats seamlessly
	var out := Image.create(size, size, false, Image.FORMAT_RGBA8)
	var half := size / 2
	for y in range(size):
		var wy := _edge_weight(y, size, 64)
		for x in range(size):
			var wx := _edge_weight(x, size, 64)
			var c_main := base.get_pixel(x, y)
			var c_shift := base.get_pixel((x + half) % size, (y + half) % size)
			var t := clampf(maxf(wx, wy), 0.0, 1.0)
			var c := c_main.lerp(c_shift, t * 0.5)
			out.set_pixel(x, y, Color(
				clampf(c.r * tint.r, 0.0, 1.0),
				clampf(c.g * tint.g, 0.0, 1.0),
				clampf(c.b * tint.b, 0.0, 1.0),
				1.0
			))
	return out


func _edge_weight(coord: int, total: int, margin: int) -> float:
	var d := mini(coord, total - 1 - coord)
	if d >= margin:
		return 0.0
	return 1.0 - float(d) / float(margin)


func _make_tiled_crop(src: Image, size: int, tint: Color) -> Image:
	var tile := src.duplicate()
	tile.resize(256, 256, Image.INTERPOLATE_BILINEAR)
	var out := Image.create(size, size, false, Image.FORMAT_RGBA8)
	for y in range(size):
		for x in range(size):
			var c: Color = tile.get_pixel(x % 256, y % 256)
			out.set_pixel(x, y, Color(
				clampf(c.r * tint.r, 0.0, 1.0),
				clampf(c.g * tint.g, 0.0, 1.0),
				clampf(c.b * tint.b, 0.0, 1.0),
				1.0
			))
	return out


func _make_clean_river_strip(pond_src: Image, w: int, h: int) -> Image:
	# Sample pure flat water color from the pond center (avoiding lily pads/banks)
	var pw := pond_src.get_width()
	var ph := pond_src.get_height()
	var base_water := Color(0.16, 0.34, 0.30, 1.0)
	if pw > 0 and ph > 0:
		var c := pond_src.get_pixel(int(pw * 0.45), int(ph * 0.55))
		base_water = Color(clampf(c.r * 0.85, 0.08, 0.30), clampf(c.g * 0.92, 0.18, 0.46), clampf(c.b * 0.90, 0.16, 0.42), 1.0)

	var noise := FastNoiseLite.new()
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX
	noise.frequency = 0.035
	noise.fractal_octaves = 3
	noise.seed = 909

	var out := Image.create(w, h, false, Image.FORMAT_RGBA8)
	for y in range(h):
		for x in range(w):
			var n := (noise.get_noise_2d(float(x) * 0.5, float(y) * 1.4) + 1.0) * 0.5
			var col := base_water.lerp(base_water.lightened(0.18), smoothstep(0.60, 0.88, n) * 0.5)
			out.set_pixel(x, y, col)
	return out


func _make_river_strip(pond_src: Image, w: int, h: int) -> Image:
	var pw := pond_src.get_width()
	var ph := pond_src.get_height()
	var rw := maxi(32, int(float(pw) * 0.42))
	var rh := maxi(32, int(float(ph) * 0.42))
	var sx := (pw - rw) / 2
	var sy := (ph - rh) / 2
	var base := pond_src.get_region(Rect2i(sx, sy, rw, rh))
	base.resize(w, h, Image.INTERPOLATE_BILINEAR)

	var out := Image.create(w, h, false, Image.FORMAT_RGBA8)
	var half_w := w / 2
	for y in range(h):
		var v := float(y) / float(h - 1)
		var edge := minf(v, 1.0 - v)
		for x in range(w):
			var wx := _edge_weight(x, w, 64)
			var c1 := base.get_pixel(x, y)
			var c2 := base.get_pixel((x + half_w) % w, y)
			var c := c1.lerp(c2, wx * 0.5)
			# Keep water in warm olive-teal range
			var r := c.r * 0.75 + 0.04
			var g := c.g * 0.88 + 0.06
			var b := c.b * 0.82 + 0.04
			var col := Color(clampf(r, 0.0, 1.0), clampf(g, 0.0, 1.0), clampf(b, 0.0, 1.0), 1.0)
			if edge < 0.08:
				col = col.lerp(Color(0.11, 0.12, 0.09, 1.0), 0.75)
			elif edge < 0.18:
				col = col.lerp(Color(0.28, 0.23, 0.15, 1.0), 0.45 * (1.0 - (edge - 0.08) / 0.10))
			out.set_pixel(x, y, col)
	return out


func _make_road_strip(lobby_src: Image, w: int, h: int) -> Image:
	var base := _make_seamless_crop(lobby_src, 0.22, 0.22, w, Color(1.04, 0.94, 0.78, 1.0))
	base.resize(w, h, Image.INTERPOLATE_BILINEAR)

	var out := Image.create(w, h, false, Image.FORMAT_RGBA8)
	for y in range(h):
		var v := float(y) / float(h - 1)
		var edge := minf(v, 1.0 - v)
		# Soft organic fade on top/bottom edges so road blends into grass
		var alpha := smoothstep(0.02, 0.20, edge)
		# Subtle jeep tire ruts at v=0.33 and v=0.67
		var rut_l := exp(-pow((v - 0.33) / 0.055, 2.0))
		var rut_r := exp(-pow((v - 0.67) / 0.055, 2.0))
		var rut := clampf(rut_l + rut_r, 0.0, 1.0)
		for x in range(w):
			var c := base.get_pixel(x, y)
			var wobble := sin(float(x) / float(w) * TAU * 3.0) * 0.03
			var a := smoothstep(0.02 + wobble, 0.20 + wobble, edge)
			var col := c.darkened(rut * 0.22)
			if edge < 0.22 and edge > 0.06:
				col = col.lerp(Color(0.24, 0.19, 0.12, 1.0), 0.25)
			out.set_pixel(x, y, Color(col.r, col.g, col.b, clampf(a, 0.0, 1.0)))
	return out
