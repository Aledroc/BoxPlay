class_name PondGenerator
extends RefCounted

## Deterministic procedural pond and swamp generator driven by MapNoise masks.
## Extracts low, moist connected basins away from clearings and river corridors,
## then paints soft silt/mud halos into the terrain splat map.

const RiverGenerator = preload("res://world/missions/river_generator.gd")

const GRID_RES: int = 48
const MAP_MARGIN: float = 360.0
const MAX_PONDS: int = 6


static func generate(
	seed_value: int,
	noise_data: Dictionary,
	clearing_centers: Array[Vector2],
	rivers: Array,
	map_width: float = 4800.0
) -> Array[Dictionary]:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value + 505

	var target_count := rng.randi_range(4, MAX_PONDS)
	var ponds: Array[Dictionary] = []

	# Pass 1: strict swamp/pond basins
	_collect_components(
		noise_data, clearing_centers, rivers, map_width,
		0.62, 0.50, rng, ponds, target_count
	)

	# Pass 2: relaxed threshold if fewer than 2 basins survived filtering
	if ponds.size() < 2:
		_collect_components(
			noise_data, clearing_centers, rivers, map_width,
			0.56, 0.55, rng, ponds, target_count
		)

	# Pass 3: fallback to highest moisture-height spots far from clearings/rivers
	if ponds.size() < 2:
		var candidates: Array[Dictionary] = []
		var cell_size := map_width / float(GRID_RES)
		for gy in range(4, GRID_RES - 4, 2):
			for gx in range(4, GRID_RES - 4, 2):
				var wp := Vector2((float(gx) + 0.5) * cell_size, (float(gy) + 0.5) * cell_size)
				var h := MapNoise.sample_height(noise_data, wp, map_width)
				var m := MapNoise.sample_moisture(noise_data, wp, map_width)
				candidates.append({"pos": wp, "score": m - h, "h": h})
		candidates.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
			return float(a["score"]) > float(b["score"])
		)
		for c in candidates:
			if ponds.size() >= 3:
				break
			var wp: Vector2 = c["pos"]
			var radius := rng.randf_range(125.0, 175.0)
			if not _is_valid_spot(wp, radius, clearing_centers, rivers, ponds, map_width):
				continue
			ponds.append(_build_pond(wp, radius, float(c["h"]), rng))

	return ponds


static func _collect_components(
	noise_data: Dictionary,
	clearing_centers: Array[Vector2],
	rivers: Array,
	map_width: float,
	min_moisture: float,
	max_height: float,
	rng: RandomNumberGenerator,
	ponds: Array[Dictionary],
	target_count: int
) -> void:
	if ponds.size() >= target_count:
		return

	var cell_size := map_width / float(GRID_RES)
	var wet := PackedByteArray()
	wet.resize(GRID_RES * GRID_RES)
	var heights := PackedFloat32Array()
	heights.resize(GRID_RES * GRID_RES)

	for gy in range(GRID_RES):
		for gx in range(GRID_RES):
			var idx := gy * GRID_RES + gx
			var wp := Vector2((float(gx) + 0.5) * cell_size, (float(gy) + 0.5) * cell_size)
			var h := MapNoise.sample_height(noise_data, wp, map_width)
			var m := MapNoise.sample_moisture(noise_data, wp, map_width)
			heights[idx] = h
			wet[idx] = 1 if (m > min_moisture and h < max_height) else 0

	var visited := PackedByteArray()
	visited.resize(GRID_RES * GRID_RES)
	var dirs: Array[Vector2i] = [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]

	for gy in range(GRID_RES):
		for gx in range(GRID_RES):
			if ponds.size() >= target_count:
				return
			var start_idx := gy * GRID_RES + gx
			if wet[start_idx] == 0 or visited[start_idx] == 1:
				continue

			var queue: Array[Vector2i] = [Vector2i(gx, gy)]
			visited[start_idx] = 1
			var cells: Array[Vector2i] = []
			var sum_pos := Vector2.ZERO
			var sum_h := 0.0

			while not queue.is_empty():
				var cur: Vector2i = queue.pop_back()
				cells.append(cur)
				sum_pos += Vector2((float(cur.x) + 0.5) * cell_size, (float(cur.y) + 0.5) * cell_size)
				sum_h += heights[cur.y * GRID_RES + cur.x]
				for d in dirs:
					var nx := cur.x + d.x
					var ny := cur.y + d.y
					if nx < 0 or ny < 0 or nx >= GRID_RES or ny >= GRID_RES:
						continue
					var nidx := ny * GRID_RES + nx
					if wet[nidx] == 1 and visited[nidx] == 0:
						visited[nidx] = 1
						queue.append(Vector2i(nx, ny))

			if cells.size() < 2:
				continue

			var centroid := sum_pos / float(cells.size())
			centroid.x = clampf(centroid.x, MAP_MARGIN + 80.0, map_width - MAP_MARGIN - 80.0)
			centroid.y = clampf(centroid.y, MAP_MARGIN + 80.0, map_width - MAP_MARGIN - 80.0)
			var avg_h := sum_h / float(cells.size())
			var radius := clampf(sqrt(float(cells.size())) * 58.0, 110.0, 230.0)

			if not _is_valid_spot(centroid, radius, clearing_centers, rivers, ponds, map_width):
				continue
			ponds.append(_build_pond(centroid, radius, avg_h, rng))


static func _is_valid_spot(
	pos: Vector2,
	radius: float,
	clearing_centers: Array[Vector2],
	rivers: Array,
	ponds: Array[Dictionary],
	map_width: float
) -> bool:
	var min_edge := MAP_MARGIN + 80.0
	if pos.x < min_edge or pos.y < min_edge or pos.x > map_width - min_edge or pos.y > map_width - min_edge:
		return false
	for cc in clearing_centers:
		if pos.distance_to(cc) < radius + 230.0:
			return false
	if RiverGenerator.is_in_river_corridor(rivers, pos, radius + 75.0):
		return false
	for existing in ponds:
		var ep: Vector2 = existing.get("pos", Vector2.ZERO)
		var er: float = float(existing.get("radius", 120.0))
		if pos.distance_to(ep) < radius + er + 150.0:
			return false
	return true


static func _build_pond(pos: Vector2, radius: float, avg_height: float, rng: RandomNumberGenerator) -> Dictionary:
	var is_deep := (avg_height < 0.43) or (rng.randf() < 0.55)
	var p1 := rng.randf_range(0.0, TAU)
	var p2 := rng.randf_range(0.0, TAU)
	var p3 := rng.randf_range(0.0, TAU)
	var aspect_x := rng.randf_range(0.92, 1.18)
	var aspect_y := rng.randf_range(0.84, 1.08)

	var pts := PackedVector2Array()
	var vert_count := 36
	for i in range(vert_count):
		var a := TAU * float(i) / float(vert_count)
		var harmonic := (
			1.0
			+ 0.11 * sin(a * 2.0 + p1)
			+ 0.08 * cos(a * 3.0 + p2)
			+ 0.05 * sin(a * 5.0 + p3)
		)
		harmonic = clampf(harmonic, 0.78, 1.18)
		var rx := radius * aspect_x * harmonic
		var ry := radius * aspect_y * harmonic
		pts.append(Vector2(cos(a) * rx, sin(a) * ry))

	# Shoreline reed tufts
	var reeds: Array[Dictionary] = []
	var reed_count := rng.randi_range(12, 18)
	for ri in range(reed_count):
		var vi := (ri * vert_count / reed_count + rng.randi_range(-1, 1) + vert_count) % vert_count
		var edge := pts[vi]
		var dist_mult := rng.randf_range(0.94, 1.08)
		reeds.append({
			"pos": edge * dist_mult,
			"scale": rng.randf_range(0.85, 1.25),
			"rot": rng.randf_range(-0.35, 0.35),
			"blades": rng.randi_range(4, 6),
		})

	# Floating lily pads inside the water
	var lilies: Array[Dictionary] = []
	var lily_count := rng.randi_range(3, 6)
	for _li in range(lily_count):
		var vi := rng.randi_range(0, vert_count - 1)
		var edge := pts[vi]
		var dist_mult := rng.randf_range(0.25, 0.68)
		lilies.append({
			"pos": edge * dist_mult,
			"radius": rng.randf_range(9.0, 15.0),
			"rot": rng.randf_range(0.0, TAU),
			"has_flower": rng.randf() < 0.35,
		})

	return {
		"pos": pos,
		"radius": radius,
		"is_deep": is_deep,
		"pts": pts,
		"reeds": reeds,
		"lilies": lilies,
	}


static func paint_ponds_to_splat(ponds: Array, splat_img: Image, map_width: float = 4800.0) -> void:
	if splat_img == null or ponds.is_empty():
		return
	var w := splat_img.get_width()
	var h := splat_img.get_height()
	if w <= 0 or h <= 0:
		return

	var scale_x := float(w) / maxf(map_width, 1.0)
	var scale_y := float(h) / maxf(map_width, 1.0)

	for pond in ponds:
		var ppos: Vector2 = pond.get("pos", Vector2.ZERO)
		var halo_r := float(pond.get("radius", 120.0)) * 1.45
		var cx := int(ppos.x * scale_x)
		var cy := int(ppos.y * scale_y)
		var rad_px := int(ceil(halo_r * maxf(scale_x, scale_y)))

		var x0 := clampi(cx - rad_px, 0, w - 1)
		var x1 := clampi(cx + rad_px, 0, w - 1)
		var y0 := clampi(cy - rad_px, 0, h - 1)
		var y1 := clampi(cy + rad_px, 0, h - 1)

		for py in range(y0, y1 + 1):
			for px in range(x0, x1 + 1):
				var wx := (float(px) + 0.5) / scale_x
				var wy := (float(py) + 0.5) / scale_y
				var d := Vector2(wx, wy).distance_to(ppos)
				if d >= halo_r:
					continue
				var t := clampf(1.0 - d / halo_r, 0.0, 1.0)
				var s := t * t * (3.0 - 2.0 * t)
				var col := splat_img.get_pixel(px, py)
				col.a = maxf(col.a, s * 0.85)
				col.g = maxf(col.g, s * 0.45)
				splat_img.set_pixel(px, py, col)
