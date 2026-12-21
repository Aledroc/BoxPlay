extends SceneTree

const SRC_PATH := "C:/Users/Aledroc/.gemini/antigravity/brain/65bff936-28d5-4e79-951c-47063b7bdbcf/.user_uploaded/media_1797859303004_da2a29cf.png"
const OUT_DIR := "res://assets/missions/props/"


func _initialize() -> void:
	var src := Image.load_from_file(SRC_PATH)
	if src == null or src.is_empty():
		push_error("Failed to load source palm image: " + SRC_PATH)
		quit(1)
		return

	src.convert(Image.FORMAT_RGBA8)
	var w := src.get_width()
	var h := src.get_height()
	var bg := src.get_pixel(w - 2, 2)

	# Cover the small camera icon in the bottom-left corner with bg color
	for y in range(maxi(0, h - 52), h):
		for x in range(0, mini(52, w)):
			src.set_pixel(x, y, bg)

	var slice_w := w / 3
	for i in range(3):
		var x0 := i * slice_w
		var sw := (w - x0) if i == 2 else slice_w
		var crop := src.get_region(Rect2i(x0, 0, sw, h))
		_remove_bg_floodfill(crop, bg)
		var used := crop.get_used_rect()
		if used.size.x > 4 and used.size.y > 4:
			used = used.grow(4).intersection(Rect2i(0, 0, crop.get_width(), crop.get_height()))
			crop = crop.get_region(used)
		var out_path := OUT_DIR + "vn_palm_%d.png" % (i + 1)
		crop.save_png(out_path)
		print("SAVED %s (%dx%d)" % [out_path, crop.get_width(), crop.get_height()])

	quit(0)


func _color_dist(a: Color, b: Color) -> float:
	var dr := a.r - b.r
	var dg := a.g - b.g
	var db := a.b - b.b
	return sqrt(dr * dr + dg * dg + db * db)


func _remove_bg_floodfill(img: Image, bg: Color) -> void:
	var w := img.get_width()
	var h := img.get_height()
	var visited := PackedByteArray()
	visited.resize(w * h)

	var queue := PackedInt32Array()
	# Seed from all 4 borders
	for x in range(w):
		queue.append(x)
		queue.append((h - 1) * w + x)
	for y in range(1, h - 1):
		queue.append(y * w)
		queue.append(y * w + (w - 1))

	var head := 0
	var hard_thresh := 0.085
	var soft_thresh := 0.135

	while head < queue.size():
		var idx := queue[head]
		head += 1
		if visited[idx] != 0:
			continue
		visited[idx] = 1
		var x := idx % w
		var y := idx / w
		var c := img.get_pixel(x, y)
		var d := _color_dist(c, bg)
		if d < hard_thresh:
			img.set_pixel(x, y, Color(0.0, 0.0, 0.0, 0.0))
			if x > 0 and visited[idx - 1] == 0:
				queue.append(idx - 1)
			if x + 1 < w and visited[idx + 1] == 0:
				queue.append(idx + 1)
			if y > 0 and visited[idx - w] == 0:
				queue.append(idx - w)
			if y + 1 < h and visited[idx + w] == 0:
				queue.append(idx + w)
		elif d < soft_thresh:
			var a := (d - hard_thresh) / (soft_thresh - hard_thresh)
			img.set_pixel(x, y, Color(c.r, c.g, c.b, clampf(a, 0.0, 1.0)))
