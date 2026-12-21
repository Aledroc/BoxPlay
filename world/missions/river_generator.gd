class_name RiverGenerator
extends RefCounted

## Deterministic river generator for Vietnam HD1-style procedural maps.
## Traces 1-2 rivers along heightmap lowlands using A*, smooths them with
## Chaikin passes, places 1-3 fords/bridges per river, and paints bank silt
## into the terrain splat alpha channel.

const GRID_SIZE: int = 48


static func generate(
	seed_val: int,
	noise_data: Dictionary,
	clearing_centers: Array[Vector2],
	world_size: float = 4800.0
) -> Array[Dictionary]:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_val + 404

	var river_count := rng.randi_range(1, 2)
	var rivers: Array[Dictionary] = []
	var horizontal := rng.randf() < 0.5
	var height_img: Image = noise_data.get("height", null)
	var used_cells: Array[Vector2i] = []

	for ri in range(river_count):
		var start_cell := Vector2i.ZERO
		var end_cell := Vector2i.ZERO
		var band_min := 7 if ri == 0 else 29
		var band_max := 18 if ri == 0 else 40

		if horizontal:
			var sy := rng.randi_range(band_min, band_max)
			var ey := rng.randi_range(band_min, band_max)
			start_cell = Vector2i(0, sy)
			end_cell = Vector2i(GRID_SIZE - 1, ey)
		else:
			var sx := rng.randi_range(band_min, band_max)
			var ex := rng.randi_range(band_min, band_max)
			start_cell = Vector2i(sx, 0)
			end_cell = Vector2i(ex, GRID_SIZE - 1)

		var raw_pts := _trace_astar_path(start_cell, end_cell, height_img, clearing_centers, world_size, used_cells)
		if raw_pts.size() < 4:
			continue

		var cell_size := world_size / float(GRID_SIZE)
		for rp in raw_pts:
			used_cells.append(Vector2i(clampi(int(rp.x / cell_size), 0, GRID_SIZE - 1), clampi(int(rp.y / cell_size), 0, GRID_SIZE - 1)))

		# Apply organic meander bends while keeping the river inside its own lane
		var meander_freq := rng.randf_range(3.2, 5.0)
		var meander_phase := rng.randf_range(0.0, TAU)
		var meander_amp := rng.randf_range(150.0, 230.0)
		var band_lo_world := float(band_min - 3) * cell_size
		var band_hi_world := float(band_max + 3) * cell_size
		for pi in range(1, raw_pts.size() - 1):
			var t := float(pi) / float(raw_pts.size() - 1)
			var env := sin(t * PI)
			var offset := sin(t * PI * meander_freq + meander_phase) * meander_amp * env
			if horizontal:
				raw_pts[pi].y = clampf(raw_pts[pi].y + offset, band_lo_world, band_hi_world)
			else:
				raw_pts[pi].x = clampf(raw_pts[pi].x + offset, band_lo_world, band_hi_world)

		var smooth_pts := _chaikin_smooth(raw_pts, 2)
		var width := rng.randf_range(76.0, 118.0)
		var fords := _place_fords(smooth_pts, width, rng, world_size)

		rivers.append({
			"points": smooth_pts,
			"width": width,
			"fords": fords,
			"horizontal": horizontal,
		})

	return rivers


static func _trace_astar_path(
	start_cell: Vector2i,
	end_cell: Vector2i,
	height_img: Image,
	clearing_centers: Array[Vector2],
	world_size: float,
	used_cells: Array[Vector2i] = []
) -> PackedVector2Array:
	var cell_size := world_size / float(GRID_SIZE)
	var astar := AStarGrid2D.new()
	astar.region = Rect2i(0, 0, GRID_SIZE, GRID_SIZE)
	astar.cell_size = Vector2(cell_size, cell_size)
	astar.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	astar.update()

	var mask_w := height_img.get_width() if height_img != null else 0
	var mask_h := height_img.get_height() if height_img != null else 0

	for gy in range(GRID_SIZE):
		for gx in range(GRID_SIZE):
			var cell := Vector2i(gx, gy)
			var world_pos := Vector2((float(gx) + 0.5) * cell_size, (float(gy) + 0.5) * cell_size)
			var h_val := 0.5
			if height_img != null and mask_w > 0 and mask_h > 0:
				var mx := clampi(int(floor(float(gx) / float(GRID_SIZE) * float(mask_w))), 0, mask_w - 1)
				var my := clampi(int(floor(float(gy) / float(GRID_SIZE) * float(mask_h))), 0, mask_h - 1)
				h_val = height_img.get_pixel(mx, my).r

			var weight := 1.0 + h_val * 6.0
			for c in clearing_centers:
				if world_pos.distance_to(c) < 260.0:
					weight += 25.0
					break
			if not used_cells.is_empty():
				var blocked := false
				for uc in used_cells:
					if absi(gx - uc.x) <= 5 and absi(gy - uc.y) <= 5:
						blocked = true
						break
				if blocked and cell != start_cell and cell != end_cell:
					astar.set_point_solid(cell, true)
					continue
			astar.set_point_weight_scale(cell, weight)

	var cell_path := astar.get_id_path(start_cell, end_cell)
	var out := PackedVector2Array()
	for i in range(cell_path.size()):
		var c := cell_path[i]
		var p := Vector2((float(c.x) + 0.5) * cell_size, (float(c.y) + 0.5) * cell_size)
		if i == 0:
			if start_cell.x == 0:
				p.x = 0.0
			elif start_cell.y == 0:
				p.y = 0.0
		elif i == cell_path.size() - 1:
			if end_cell.x == GRID_SIZE - 1:
				p.x = world_size
			elif end_cell.y == GRID_SIZE - 1:
				p.y = world_size
		out.append(p)
	return out


static func _chaikin_smooth(pts: PackedVector2Array, iterations: int) -> PackedVector2Array:
	var cur := pts
	for _it in range(iterations):
		if cur.size() < 3:
			return cur
		var next := PackedVector2Array()
		next.append(cur[0])
		for i in range(cur.size() - 1):
			var p0 := cur[i]
			var p1 := cur[i + 1]
			next.append(p0.lerp(p1, 0.25))
			next.append(p0.lerp(p1, 0.75))
		next.append(cur[cur.size() - 1])
		cur = next
	return cur


static func _place_fords(
	pts: PackedVector2Array,
	width: float,
	rng: RandomNumberGenerator,
	world_size: float
) -> Array[Dictionary]:
	var fords: Array[Dictionary] = []
	if pts.size() < 4:
		return fords

	var target_count := rng.randi_range(1, 3)
	var margin := 350.0
	var candidates: Array[Dictionary] = []

	for i in range(1, pts.size() - 1):
		var p := pts[i]
		if p.x < margin or p.x > world_size - margin or p.y < margin or p.y > world_size - margin:
			continue
		var dir := (pts[i + 1] - pts[i - 1]).normalized()
		if dir.length_squared() < 0.001:
			dir = Vector2.RIGHT
		candidates.append({
			"pos": p,
			"dir": dir,
		})

	if candidates.is_empty():
		var mid_i := pts.size() / 2
		var dir := (pts[mini(mid_i + 1, pts.size() - 1)] - pts[maxi(mid_i - 1, 0)]).normalized()
		if dir.length_squared() < 0.001:
			dir = Vector2.RIGHT
		fords.append({
			"pos": pts[mid_i],
			"dir": dir,
			"width": width + 28.0,
			"length": 150.0,
			"is_bridge": rng.randf() < 0.5,
		})
		return fords

	for fi in range(target_count):
		var frac := float(fi + 1) / float(target_count + 1)
		var idx := clampi(int(round(frac * float(candidates.size() - 1))), 0, candidates.size() - 1)
		var cand := candidates[idx]
		var pos: Vector2 = cand["pos"]
		var too_close := false
		for existing in fords:
			if pos.distance_to(existing["pos"]) < 600.0:
				too_close = true
				break
		if too_close:
			continue
		fords.append({
			"pos": pos,
			"dir": cand["dir"],
			"width": width + 28.0,
			"length": 150.0,
			"is_bridge": rng.randf() < 0.5,
		})

	if fords.is_empty():
		var cand := candidates[candidates.size() / 2]
		fords.append({
			"pos": cand["pos"],
			"dir": cand["dir"],
			"width": width + 28.0,
			"length": 150.0,
			"is_bridge": rng.randf() < 0.5,
		})

	return fords


static func paint_rivers_to_splat(rivers: Array, splat_img: Image, world_size: float = 4800.0) -> void:
	if splat_img == null or rivers.is_empty():
		return
	var mw := splat_img.get_width()
	var mh := splat_img.get_height()
	if mw <= 0 or mh <= 0:
		return

	var scale_x := float(mw) / maxf(world_size, 1.0)
	var scale_y := float(mh) / maxf(world_size, 1.0)

	for r in rivers:
		var pts: PackedVector2Array = r.get("points", PackedVector2Array())
		var width := float(r.get("width", 90.0))
		var bank_r_world := width * 0.5 + 48.0
		var bank_r_px := maxi(2, int(ceil(bank_r_world * scale_x)))
		var step_dist := maxf(24.0, bank_r_world * 0.35)

		for i in range(pts.size() - 1):
			var a := pts[i]
			var b := pts[i + 1]
			var seg_len := a.distance_to(b)
			var steps := maxi(1, int(ceil(seg_len / step_dist)))
			for si in range(steps + 1):
				var p := a.lerp(b, float(si) / float(steps))
				var cx := int(round(p.x * scale_x))
				var cy := int(round(p.y * scale_y))
				var min_x := maxi(0, cx - bank_r_px)
				var max_x := mini(mw - 1, cx + bank_r_px)
				var min_y := maxi(0, cy - bank_r_px)
				var max_y := mini(mh - 1, cy + bank_r_px)
				for py in range(min_y, max_y + 1):
					for px in range(min_x, max_x + 1):
						var dist := Vector2(float(px - cx), float(py - cy)).length()
						if dist > float(bank_r_px):
							continue
						var falloff := clampf(1.0 - dist / float(bank_r_px), 0.0, 1.0)
						var c := splat_img.get_pixel(px, py)
						c.a = maxf(c.a, falloff * 0.92)
						splat_img.set_pixel(px, py, c)


static func is_in_ford(rivers: Array, pos: Vector2) -> bool:
	for r in rivers:
		var fords: Array = r.get("fords", [])
		for f in fords:
			var fpos: Vector2 = f.get("pos", Vector2.ZERO)
			var fdir: Vector2 = f.get("dir", Vector2.RIGHT).normalized()
			var perp := fdir.rotated(PI * 0.5)
			var rel := pos - fpos
			var along := absf(rel.dot(fdir))
			var across := absf(rel.dot(perp))
			var half_len := float(f.get("length", 150.0)) * 0.55
			var half_wid := float(f.get("width", 120.0)) * 0.65
			if along <= half_len and across <= half_wid:
				return true
	return false


static func is_in_river_corridor(rivers: Array, pos: Vector2, margin: float = 0.0) -> bool:
	for r in rivers:
		var pts: PackedVector2Array = r.get("points", PackedVector2Array())
		var half_w := float(r.get("width", 90.0)) * 0.5 + margin
		for i in range(pts.size() - 1):
			var closest := Geometry2D.get_closest_point_to_segment(pos, pts[i], pts[i + 1])
			if pos.distance_to(closest) < half_w:
				return true
	return false


static func is_in_deep_water(rivers: Array, pos: Vector2, margin: float = 0.0) -> bool:
	if is_in_ford(rivers, pos):
		return false
	return is_in_river_corridor(rivers, pos, margin)
