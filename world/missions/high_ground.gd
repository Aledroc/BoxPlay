extends Node2D
## A traversable ridge with two open ends. One contour drives rendering,
## physics, navigation and the local camera's continuous ramp fraction.
const SLAB := preload("res://assets/missions/foliage/rocky_slab.png")
const STONE := preload("res://assets/missions/foliage/approved_stone.png")
const SCRUB := preload("res://assets/missions/foliage/rocky_scrub.png")
const CRAG := preload("res://assets/missions/foliage/rocky_crag.png")
const FERN := preload("res://assets/missions/foliage/approved_fern.png")
var _soil: ShaderMaterial
const LIP := 12.0
const RAMP := 65.0


static func generate(plan: Dictionary) -> Array[Dictionary]:
	var hills: Array[Dictionary] = []
	var rng := RandomNumberGenerator.new()
	rng.seed = int(plan.seed) ^ 0x4A837
	var paths := JungleMassifs.corridors(plan)
	var keepouts := JungleMassifs._keepouts(plan)
	var station_positions := PackedVector2Array()
	for station in plan.stations:
		station_positions.append(station.pos)
	var candidates: Array[Dictionary] = []
	for y in range(330, int(plan.map_height)-300, 112):
		for x in range(330, int(plan.map_width)-300, 112):
			var p := Vector2(x,y)
			var nearest_sq := INF
			for spos in station_positions:
				nearest_sq = minf(nearest_sq, p.distance_squared_to(spos))
			if nearest_sq < 465.0 * 465.0:
				continue
			var nearest := sqrt(nearest_sq)
			var score := MapNoise.sample_height(plan.noise_data,p) + rng.randf()*0.22 - absf(nearest-610.0)/1300.0
			candidates.append({"pos":p, "score":score})
	candidates.sort_custom(func(a,b): return a.score > b.score)
	var col_pos := PackedVector2Array()
	var col_rad := PackedFloat32Array()
	for col in plan.chunk_colliders:
		var r := float(col.get("radius", 0))
		if col.has("size"):
			r = Vector2(col.size).length()*0.5
		col_pos.append(col.pos)
		col_rad.append(r)
	var obstacle_districts: Array = []
	obstacle_districts.append_array(plan.jungle_massifs)
	obstacle_districts.append_array(plan.marsh_districts)
	for scale_factor: float in [1.0, 0.78]:
		for item in candidates:
			var p: Vector2 = item.pos
			var crowded := false
			for other in hills:
				if p.distance_squared_to(other.pos) < 680.0 * 680.0:
					crowded = true
					break
			if crowded:
				continue
			var tilt := rng.randf_range(-0.65,0.65)
			for angle in [tilt, tilt+PI/2, 0.0, PI/2.0]:
				var half := Vector2(rng.randf_range(148,185),rng.randf_range(110,140))*scale_factor
				var reserve := half + Vector2(95,65)
				var outline := PackedVector2Array()
				for corner in [Vector2(-1,-1),Vector2(1,-1),Vector2.ONE,Vector2(-1,1)]:
					outline.append(p + (reserve * corner).rotated(angle))
				if not _fits_fast(plan, outline, paths, keepouts, col_pos, col_rad, obstacle_districts):
					continue
				var hill := _ridge(p, angle, half, rng)
				hills.append(hill)
				break
			if hills.size() == 6:
				break
		if hills.size() == 6:
			break
	# Sink the lowest sites in the same noise field that shapes the biome.
	hills.sort_custom(func(a,b): return MapNoise.sample_height(plan.noise_data,a.pos) > MapNoise.sample_height(plan.noise_data,b.pos))
	for i in range(ceili(hills.size()*0.5), hills.size()):
		hills[i].basin = true
	return hills


static func _fits_fast(plan: Dictionary, outline: PackedVector2Array, paths: Array[Dictionary], keepouts: Array[Dictionary], col_pos: PackedVector2Array, col_rad: PackedFloat32Array, obstacle_districts: Array) -> bool:
	var bounds := JungleMassifs.bounds(outline)
	var bpos := bounds.position
	var bend := bounds.end
	for i in col_pos.size():
		var r := col_rad[i]
		var cp := col_pos[i]
		if cp.x >= bpos.x - r and cp.x <= bend.x + r and cp.y >= bpos.y - r and cp.y <= bend.y + r:
			return false
	for d in obstacle_districts:
		if bounds.intersects(d.bounds) and not Geometry2D.intersect_polygons(outline, d.poly).is_empty():
			return false
	return JungleMassifs._border_fit(plan, outline, paths, keepouts)


static func _fits(plan: Dictionary, outline: PackedVector2Array, paths: Array[Dictionary], keepouts: Array[Dictionary]) -> bool:
	var bounds := JungleMassifs.bounds(outline)
	for col in plan.chunk_colliders:
		var r := float(col.get("radius", 0))
		if col.has("size"):
			r = Vector2(col.size).length()*0.5
		if bounds.grow(r).has_point(col.pos):
			return false
	for group in [plan.jungle_massifs, plan.marsh_districts]:
		for d in group:
			if bounds.intersects(d.bounds) and not Geometry2D.intersect_polygons(outline,d.poly).is_empty():
				return false
	return JungleMassifs._border_fit(plan,outline,paths,keepouts)


static func _ridge(center: Vector2, angle: float, half: Vector2, rng: RandomNumberGenerator) -> Dictionary:
	var poly := PackedVector2Array()
	var walls: Array[Dictionary] = []
	var gaps := Vector2(rng.randf_range(44,55),rng.randf_range(57,66))
	if rng.randf() < 0.5:
		gaps = Vector2(gaps.y,gaps.x)
	var segments := rng.randi_range(9,13)
	var bend := rng.randf_range(-0.23,0.23)
	var phase := rng.randf_range(0,TAU)
	for side: int in [-1,1]:
		var edge := PackedVector2Array()
		var lobes := rng.randi_range(2,4)
		var offset := rng.randf_range(0,TAU)
		for i in segments+1:
			var t := float(i)/segments
			if i > 0 and i < segments:
				t += rng.randf_range(-0.27,0.27)/segments
			var arch := pow(sin(PI*t),0.66)
			var width := 0.86 + 0.17*sin(lobes*TAU*t+offset) + rng.randf_range(-0.08,0.08)
			var curve := bend*sin(TAU*t+phase)
			var y := lerpf(lerpf(gaps.x,gaps.y,t),half.y*(width+side*curve),arch)
			var point := Vector2(half.x*(2*t-1),side*clampf(y,42,half.y))
			edge.append((center + point.rotated(angle)).round())
		if side > 0:
			edge.reverse()
		poly.append_array(edge)
		for i in edge.size()-1:
			var a := edge[i]
			var b := edge[i+1]
			var length := a.distance_to(b)
			walls.append({"type":"box","kind":"cliff","pos":(a+b)*0.5,"rot":(b-a).angle(),
				"size":Vector2(length+7,LIP*2),"radius":length*0.5,"a":a,"b":b})
	return {"basin":false,"pos":center,"angle":angle,"half":half,"poly":poly,"walls":walls,"gaps":gaps,"seed":rng.randi()}


static func height_at(hills: Array, point: Vector2) -> float:
	for h in hills:
		var local := (point-Vector2(h.pos)).rotated(-float(h.angle))
		var x := absf(local.x)
		var half: Vector2 = h.half
		if x > half.x + RAMP or absf(local.y) > half.y + 8:
			continue
		var gap: float = h.gaps.x if local.x < 0 else h.gaps.y
		if (x > half.x and absf(local.y) > gap) or (x <= half.x and not Geometry2D.is_point_in_polygon(point,h.poly) and absf(local.y) > 40):
			continue
		var rise := 1.0 - smoothstep(half.x - 42, half.x + RAMP, x)
		return -rise if h.basin else rise
	return 0.0


var _face_batches: Dictionary = {}

func build(hills: Array) -> void:
	_face_batches.clear()
	_soil = ShaderMaterial.new()
	_soil.shader = RockyDistricts.SOIL_SHADER;preload("res://world/missions/surface_relief.gd").bind_ground(_soil)
	_soil.set_shader_parameter("silt_tex", RockyDistricts.SILT_TEX)
	_soil.set_shader_parameter("mud_tex", RockyDistricts.MUD_TEX)
	for h in hills:
		var rng := RandomNumberGenerator.new()
		rng.seed = h.seed
		var tint := Color(0.19,0.26,0.16,0.64) if h.basin else Color(0.78,0.72,0.40,0.31)
		RockyDistricts.feather_ground(self,h.poly,tint,_soil,-8)
		var count: int = h.walls.size() >> 1
		for start in [0,count]:
			var edge := PackedVector2Array()
			for i in range(start,start+count):
				edge.append(h.walls[i].a)
			edge.append(h.walls[start+count-1].b)
			if h.basin:
				edge.reverse()
			_ledge(edge,rng)
		for side: int in [-1,1]:
			_ramp(h,side,rng)
	_flush_faces()


func _face(points: PackedVector2Array, color: Color, depth: int, textured := false) -> void:
	var n := points.size()
	if n < 3:
		return
	var key := (depth << 1) | (1 if textured else 0)
	var batch: Dictionary
	if _face_batches.has(key):
		batch = _face_batches[key]
	else:
		batch = {"verts": PackedVector2Array(), "colors": PackedColorArray(), "depth": depth, "textured": textured}
		_face_batches[key] = batch
	var verts: PackedVector2Array = batch.verts
	var colors: PackedColorArray = batch.colors
	if n == 4:
		verts.append(points[0]); verts.append(points[1]); verts.append(points[2])
		verts.append(points[0]); verts.append(points[2]); verts.append(points[3])
		for _k in 6:
			colors.append(color)
	else:
		for i in range(1, n - 1):
			verts.append(points[0]); verts.append(points[i]); verts.append(points[i + 1])
			colors.append(color); colors.append(color); colors.append(color)


func _flush_faces() -> void:
	for key in _face_batches:
		var batch: Dictionary = _face_batches[key]
		var verts: PackedVector2Array = batch.verts
		if verts.size() < 3:
			continue
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = verts
		arrays[Mesh.ARRAY_COLOR] = batch.colors
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		var inst := MeshInstance2D.new()
		inst.mesh = mesh
		inst.z_index = int(batch.depth)
		if bool(batch.textured):
			inst.material = _soil
		add_child(inst)
	_face_batches.clear()


func _detail(tex: Texture2D, p: Vector2, width: float, flip: bool) -> void:
	var sprite := Sprite2D.new()
	sprite.texture = tex
	sprite.position = p
	sprite.flip_h = flip
	sprite.scale = Vector2.ONE * width / tex.get_width()
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	sprite.z_index = -4
	add_child(sprite)


func _ledge(edge: PackedVector2Array, rng: RandomNumberGenerator) -> void:
	# Continue each layer across corners. The face is deeper on the camera side.
	var rim := PackedVector2Array()
	for i in edge.size()-1:
		var step := edge[i+1]-edge[i]
		var count := maxi(2, roundi(step.length()/19.0))
		for j in count:
			var pt := edge[i]+step*float(j)/count
			if j > 0:
				pt += step.normalized().orthogonal()*rng.randf_range(-4,4)
			rim.append(pt)
	rim.append(edge[-1])
	var prev := PackedVector2Array()
	for i in rim.size():
		var top := rim[i]
		var normal := (rim[mini(i+1,rim.size()-1)] - rim[maxi(0,i-1)]).normalized().orthogonal()
		var taper := clampf(mini(i,rim.size()-1-i)*0.46,0.18,1.0)
		var base := (normal*14 + Vector2.DOWN*maxf(0,normal.y)*26)*taper
		var layers := PackedVector2Array([top-normal*5,top,top+base*0.15,
			top+base*rng.randf_range(0.38,0.63),top+base,top+base+Vector2(7,11)*taper])
		if i>0:
			var colors := [Color("988c54"), Color("d3b479"), Color("95704c"),Color("614532"),Color("231b1599")]
			for j in 5:
				var tint: Color = colors[j]
				if j in [2,3]:
					tint = tint.darkened(rng.randf_range(0,0.24))
				_face([prev[j],layers[j],layers[j+1],prev[j+1]],tint,-7 if j==4 else -6,j in [1,2,3])
			if base.length()>19:
				_face([prev[3],layers[3],layers[3].lerp(layers[4],0.22)],Color("442f25"),-5)
		prev = layers
		if i < 2 or i >= rim.size()-2:
			continue
		if rng.randf() < 0.21:
			_detail(CRAG,top+base*0.28,rng.randf_range(35,63),rng.randf()<0.5)
		elif rng.randf() < 0.32:
			_detail(SLAB,top+base*0.76,rng.randf_range(18,37),rng.randf()<0.5)
		if rng.randf() < 0.32:
			_detail(FERN if rng.randf()<0.5 else SCRUB,top-normal*12,rng.randf_range(18,39),rng.randf()<0.5)
		if rng.randf() < 0.6:
			_detail(STONE,top+base+normal*rng.randf_range(6,15),rng.randf_range(6,16),rng.randf()<0.5)


func _ramp(h: Dictionary,side: int,rng: RandomNumberGenerator) -> void:
	var axis := Vector2(side,0).rotated(h.angle)
	var cross := axis.orthogonal()
	var lip: Vector2 = h.pos + axis*h.half.x
	var span: float = (h.gaps.x if side<0 else h.gaps.y)-LIP
	var path := PackedVector2Array()
	for i in 22:
		var t := TAU*i/22.0
		var rough := rng.randf_range(0.85,1.15)
		path.append(lip+axis*cos(t)*83*rough+cross*sin(t)*span*rough)
	var tint := Color(0.34,0.32,0.18,0.46) if h.basin else Color(0.68,0.54,0.32,0.48)
	RockyDistricts.feather_ground(self,path,tint,_soil,-7)
	for edge in [-1,1]:
		var outward := cross*float(edge)
		var start := lip + outward*(span+9) - axis*19
		var tip := lip + outward*(span+19) + axis*57
		_face([start,tip,start+outward*11],Color("543c2799"),-5)
		_detail(SLAB,start+axis*16,rng.randf_range(19,31),side>0)
		for j in 6:
			var p := start.lerp(tip,rng.randf())+outward*rng.randf_range(-6,13)
			_detail(STONE if j!=2 else SCRUB,p,rng.randf_range(7,18),edge<0)
	for i in 12:
		var p := lip+axis*rng.randf_range(-56,60)+cross*rng.randf_range(-span,span)
		_detail(STONE,p,rng.randf_range(3,8),i%2==0)
