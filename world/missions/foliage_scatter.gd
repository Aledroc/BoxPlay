class_name FoliageScatter
extends RefCounted

## Deterministic dense foliage scatter generator for the 4800x4800 Vietnam sector.
## Uses a jittered grid for fast O(N) placement (~2000–2500 shared instances with the current 96 px grid) while avoiding
## clearings, trails, rivers, and ponds.

const FOLIAGE_TYPES: Array[String] = ["grass_tuft", "fern", "small_bush", "bamboo_clump"]
const GRID_STEP: float = 150.0
const MAP_EDGE_MARGIN: float = 64.0
const CLEARING_AVOID_RADIUS: float = 240.0
const TRAIL_AVOID_DIST: float = 112.0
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

	# Sparse, seeded groves instead of one tiny plant on every grid cell.
	# One coherent cluster has a big anchor bush/bamboo, understory ferns,
	# and a few small leaves at its margin. Open gaps remain navigable.
	var groves:=FastNoiseLite.new()
	groves.seed=seed_value+113
	groves.frequency=.0038
	groves.fractal_octaves=2
	var total_count:=0
	var cell:=GRID_STEP
	var y:=MAP_EDGE_MARGIN+40.0
	while y<=map_h-MAP_EDGE_MARGIN:
		var x:=MAP_EDGE_MARGIN+40.0
		while x<=map_w-MAP_EDGE_MARGIN:
			var center:=Vector2(x,y)+Vector2(rng.randf_range(-53,53),rng.randf_range(-53,53))
			var cover:=groves.get_noise_2dv(center)
			var biome:=MapNoise.sample_biome(noise_data,center) if noise_data.has("biome_grid") else MapNoise.Biome.JUNGLE
			var threshold:=-.43 if biome==MapNoise.Biome.JUNGLE else -.20 if biome==MapNoise.Biome.SWAMP else .19
			if cover>threshold and not _is_blocked(center,clearings,trails,rivers,ponds):
				var anchor:="bamboo_clump" if biome==MapNoise.Biome.SWAMP or biome==MapNoise.Biome.RICE_PADDY else "small_bush"
				if rng.randf()<.23:anchor="fern"
				_append_plant(types,anchor,center,rng.randf_range(.92,1.27),rng)
				total_count+=1
				var count:=rng.randi_range(2,4) if biome==MapNoise.Biome.JUNGLE else rng.randi_range(1,3)
				var angle:=rng.randf_range(0,TAU)
				for i in range(count):
					var p:=center+Vector2.from_angle(angle+TAU*float(i)/count+rng.randf_range(-.32,.32))*rng.randf_range(31,67)
					if p.x<MAP_EDGE_MARGIN or p.y<MAP_EDGE_MARGIN or p.x>map_w-MAP_EDGE_MARGIN or p.y>map_h-MAP_EDGE_MARGIN or _is_blocked(p,clearings,trails,rivers,ponds):continue
					var kind:="fern" if rng.randf()<.67 else "grass_tuft"
					if biome==MapNoise.Biome.SWAMP and rng.randf()<.30:kind="bamboo_clump"
					_append_plant(types,kind,p,rng.randf_range(.66,1.04),rng)
					total_count+=1
			elif cover>threshold-.12 and rng.randf()<.35 and not _is_blocked(center,clearings,trails,rivers,ponds):
				_append_plant(types,"grass_tuft",center,rng.randf_range(.75,1.0),rng)
				total_count+=1
			x+=cell
		y+=cell

	return {
		"types": types,
		"total_count": total_count,
	}


static func _append_plant(types:Dictionary,kind:String,pos:Vector2,sc:float,rng:RandomNumberGenerator)->void:
	var bucket:Dictionary=types[kind]
	var t_list:Array[Transform2D]=bucket["transforms"]
	var flip:float=-1.0 if rng.randf()<.43 else 1.0
	var xf:=Transform2D(rng.randf_range(-.045,.045),pos).scaled_local(Vector2(sc*flip,sc))
	t_list.append(xf)
	var color:=rng.randf_range(.83,1.02)
	var cols:PackedColorArray=bucket["colors"]
	cols.append(Color(color,color*1.01,color*.98,1.0))
	bucket["colors"]=cols


static func _is_blocked(pos: Vector2, clearings: Array, trails: Array, rivers: Array, ponds: Array) -> bool:
	for c in clearings:
		if c is Vector2 and pos.distance_squared_to(c) < CLEARING_AVOID_RADIUS * CLEARING_AVOID_RADIUS:
			return true

	for pond in ponds:
		if pond is Dictionary:
			var ppos = pond.get("pos", null)
			if ppos is Vector2:
				var rad: float = float(pond.get("radius", 180.0)) * POND_RADIUS_MULT + 22.0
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
			var pts = river.get("points", [])
			if pts.size() < 2:
				continue
			var margin: float = float(river.get("width", 110.0)) * 0.65 + RIVER_EXTRA_MARGIN + 24.0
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
