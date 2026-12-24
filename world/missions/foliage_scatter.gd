class_name FoliageScatter
extends RefCounted

## Deterministic dense foliage scatter generator for the 4800x4800 Vietnam sector.
## Uses a jittered grid for fast O(N) placement (~2000–2500 shared instances with the current 96 px grid) while avoiding
## clearings, trails, rivers, and ponds.

const FOLIAGE_TYPES: Array[String] = ["grass_tuft", "fern", "small_bush", "bamboo_clump"]
const GRID_STEP: float = 96.0
const MAP_EDGE_MARGIN: float = 64.0
const CLEARING_AVOID_RADIUS: float = 220.0
const TRAIL_AVOID_DIST: float = 72.0
const RIVER_EXTRA_MARGIN: float = 24.0
const POND_RADIUS_MULT: float = 1.15


static func generate(
	seed_value: int,
	noise_data: Dictionary,
	trails: Array,
	rivers: Array,
	ponds: Array,
	clearings: Array,
	map_w: float = 4800.0,
	map_h: float = 4800.0
) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value ^ 0x5F3759DF

	var types: Dictionary = {}
	for t in FOLIAGE_TYPES:
		var t_arr: Array[Transform2D] = []
		types[t] = {
			"transforms": t_arr,
			"colors": PackedColorArray(),
		}

	var splat_img: Image = noise_data.get("splat", null) as Image
	var splat_w: int = splat_img.get_width() if splat_img != null else 0
	var splat_h: int = splat_img.get_height() if splat_img != null else 0

	var total_count: int = 0
	var half_jitter: float = GRID_STEP * 0.42
	var y: float = MAP_EDGE_MARGIN
	while y <= map_h - MAP_EDGE_MARGIN:
		var x: float = MAP_EDGE_MARGIN
		while x <= map_w - MAP_EDGE_MARGIN:
			var pos := Vector2(
				clampf(x + rng.randf_range(-half_jitter, half_jitter), MAP_EDGE_MARGIN, map_w - MAP_EDGE_MARGIN),
				clampf(y + rng.randf_range(-half_jitter, half_jitter), MAP_EDGE_MARGIN, map_h - MAP_EDGE_MARGIN)
			)

			if not _is_blocked(pos, clearings, trails, rivers, ponds):
				var ftype := _pick_type(pos, map_w, map_h, splat_img, splat_w, splat_h, rng)
				var rot: float = rng.randf_range(-0.16, 0.16) if (ftype == "fern" or ftype == "small_bush") else rng.randf_range(-0.09, 0.09)
				var sc: float = rng.randf_range(0.65, 1.25)
				var xform := Transform2D(rot, pos).scaled_local(Vector2(sc, sc))
				var col := Color(
					rng.randf_range(0.88, 1.06),
					rng.randf_range(0.90, 1.08),
					rng.randf_range(0.86, 1.04),
					rng.randf_range(0.92, 1.0)
				)
				var bucket: Dictionary = types[ftype]
				var t_list: Array[Transform2D] = bucket["transforms"]
				t_list.append(xform)
				var c_list: PackedColorArray = bucket["colors"]
				c_list.append(col)
				bucket["colors"] = c_list
				total_count += 1
			else:
				# Advance RNG consistently even if skipped
				rng.randf()

			x += GRID_STEP
		y += GRID_STEP

	return {
		"types": types,
		"total_count": total_count,
	}


static func _is_blocked(pos: Vector2, clearings: Array, trails: Array, rivers: Array, ponds: Array) -> bool:
	for c in clearings:
		if c is Vector2 and pos.distance_squared_to(c) < CLEARING_AVOID_RADIUS * CLEARING_AVOID_RADIUS:
			return true

	for pond in ponds:
		if pond is Dictionary:
			var ppos = pond.get("pos", null)
			if ppos is Vector2:
				var rad: float = float(pond.get("radius", 180.0)) * POND_RADIUS_MULT
				if pos.distance_squared_to(ppos) < rad * rad:
					return true

	var trail_sq := TRAIL_AVOID_DIST * TRAIL_AVOID_DIST
	for pts in trails:
		if pts.size() < 2:
			continue
		for i in range(pts.size() - 1):
			var closest := Geometry2D.get_closest_point_to_segment(pos, pts[i], pts[i + 1])
			if pos.distance_squared_to(closest) < trail_sq:
				return true

	for river in rivers:
		if river is Dictionary:
			var pts = river.get("pts", [])
			if pts.size() < 2:
				continue
			var margin: float = float(river.get("width", 110.0)) * 0.65 + RIVER_EXTRA_MARGIN
			var margin_sq := margin * margin
			for i in range(pts.size() - 1):
				var closest := Geometry2D.get_closest_point_to_segment(pos, pts[i], pts[i + 1])
				if pos.distance_squared_to(closest) < margin_sq:
					return true

	return false


static func _pick_type(
	pos: Vector2,
	map_w: float,
	map_h: float,
	splat_img: Image,
	splat_w: int,
	splat_h: int,
	rng: RandomNumberGenerator
) -> String:
	var roll := rng.randf()
	if splat_img != null and splat_w > 0 and splat_h > 0:
		var sx := clampi(int((pos.x / map_w) * float(splat_w - 1)), 0, splat_w - 1)
		var sy := clampi(int((pos.y / map_h) * float(splat_h - 1)), 0, splat_h - 1)
		var sp := splat_img.get_pixel(sx, sy)
		if sp.a > 0.35:
			if roll < 0.55:
				return "bamboo_clump"
			elif roll < 0.85:
				return "grass_tuft"
			return "fern"
		elif sp.b > 0.45:
			if roll < 0.40:
				return "fern"
			elif roll < 0.75:
				return "small_bush"
			return "grass_tuft"

	if roll < 0.45:
		return "grass_tuft"
	elif roll < 0.75:
		return "fern"
	elif roll < 0.90:
		return "small_bush"
	return "bamboo_clump"
