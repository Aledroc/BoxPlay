class_name FoliageScatter
extends RefCounted

## Deterministic dense foliage scatter generator for the 4800x4800 Vietnam sector.
## Uses a jittered grid for fast O(N) placement (~2000–2500 shared instances with the current 96 px grid) while avoiding
## clearings, trails, rivers, and ponds.

const LANDSCAPE := {"rocky_crag":86., "rocky_boulder":52., "rocky_scrub":35., "marsh_cattail":54., "marsh_rush":39., "marsh_stump":51., "rice_sheaf":47., "rice_stalks":54.}
const DETAILS := {
	MapNoise.Biome.JUNGLE: ["jungle_ginger","jungle_shelf"],
	MapNoise.Biome.SWAMP: ["marsh_iris","marsh_snag"],
	MapNoise.Biome.ROCKS: ["rocky_agave","rocky_cairn"],
	MapNoise.Biome.RICE_PADDY: ["rice_basket","rice_scarecrow"],
}
const DETAIL_HEIGHTS := {"jungle_ginger":38., "jungle_shelf":40., "marsh_iris":37., "marsh_snag":49.,
	"rocky_agave":33., "rocky_cairn":42., "rice_basket":32., "rice_scarecrow":74.}
const STATIC_DETAILS := ["jungle_shelf","marsh_snag","rice_basket","rice_scarecrow"]

# Keep accents on already clear plant sites, never add new collision footprints.
static func _accent(biome:int, fallback:String, pos:Vector2, rng:RandomNumberGenerator, used:Dictionary, chance:float)->String:
	if not DETAILS.has(biome) or rng.randf() >= chance:return fallback
	var rare := rng.randf() < .28
	var cell_size := 190. if rare else 76.
	var key := Vector3i(floori(pos.x/cell_size),floori(pos.y/cell_size),int(rare))
	if used.has(key):return fallback
	used[key]=true
	return DETAILS[biome][int(rare)]

const FOLIAGE_TYPES: Array[String] = ["jungle_ginger","jungle_shelf","marsh_iris","marsh_snag","rocky_agave","rocky_cairn","rice_basket","rice_scarecrow","rocky_crag","rocky_boulder","rocky_scrub","marsh_cattail","marsh_rush","marsh_stump","rice_sheaf","rice_stalks","groundcover_a","groundcover_b","groundcover_fern","grass_tuft","fern","small_bush","bush_ginger","bush_branching","bush_taro","bush_pandanus","bamboo_clump","vine_ground","palm_grove","tree_banyan","tree_dipterocarp","tree_banana","tree_mangrove","tree_leaning","vine_loop","vine_drape"]
const GRID_STEP: float = 150.0
const PROP_CELL: float = 128.0
const MAP_EDGE_MARGIN: float = 64.0
const CLEARING_AVOID_RADIUS: float = 240.0
const CLEARING_AVOID_RADIUS_SQ: float = CLEARING_AVOID_RADIUS * CLEARING_AVOID_RADIUS
const TRAIL_AVOID_DIST: float = 112.0
const TRAIL_AVOID_DIST_SQ: float = TRAIL_AVOID_DIST * TRAIL_AVOID_DIST
const RIVER_EXTRA_MARGIN: float = 24.0
const RIVER_AVOID_MARGIN: float = RIVER_EXTRA_MARGIN + 27.0
const POND_RADIUS_MULT: float = 1.15
const HEX_14_OFFSETS: Array[Vector2] = [
	Vector2(14.0, 0.0),
	Vector2(7.0, 12.124355),
	Vector2(-7.0, 12.124355),
	Vector2(-14.0, 0.0),
	Vector2(-7.0, -12.124355),
	Vector2(7.0, -12.124355),
]


static func generate(
	seed_value: int,
	noise_data: Dictionary,
	trails: Array,
	rivers: Array,
	ponds: Array,
	clearings: Array,
	map_w: float = 4800.0,
	map_h: float = 4800.0,
	paddies:Array=[],
	massifs:Array=[],
	marshes:Array=[],
	rockies:Array=[],
	shorelines:Array=[],
	props:Array=[],
	foot_trails:Array=[]
) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value ^ 0x5F3759DF
	var prop_grid := _build_prop_grid(props)
	var accent_rng := RandomNumberGenerator.new()
	accent_rng.seed=seed_value ^ 0x79314
	var accent_cells := {}

	var types: Dictionary = {}
	var color_lists: Dictionary = {}
	for t in FOLIAGE_TYPES:
		var t_arr: Array[Transform2D] = []
		types[t] = {
			"transforms": t_arr,
			"colors": PackedColorArray(),
		}
		var c_arr: Array[Color] = []
		color_lists[t] = c_arr

	var trail_grid := _build_trail_grid(trails)
	var massif_grid := _build_massif_grid(massifs)
	var marsh_grid := _build_bounds_grid(marshes, 8.0)
	var rocky_grid := _build_bounds_grid(rockies, 8.0)
	var shore_grid := _build_bounds_grid(shorelines, 5.0)
	var paddy_grid := _build_paddy_grid(paddies, 20.0)
	var pond_circles: Array = []
	for pond in ponds:
		if pond is Dictionary:
			var ppos = pond.get("pos", null)
			if ppos is Vector2:
				var rad: float = float(pond.get("radius", 180.0)) * POND_RADIUS_MULT + 22.0
				pond_circles.append([ppos, rad * rad])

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
			if cover>threshold and not _is_blocked_fast(center,clearings,trail_grid,rivers,pond_circles,paddy_grid,massif_grid,marsh_grid,rocky_grid,shore_grid,prop_grid):
				var anchor:="bamboo_clump" if biome==MapNoise.Biome.SWAMP or biome==MapNoise.Biome.RICE_PADDY else "small_bush"
				if anchor=="small_bush":anchor=JungleMassifs.BUSHES[rng.randi_range(0,4)]
				if rng.randf()<.23:anchor="fern"
				match biome:
					MapNoise.Biome.SWAMP:anchor="marsh_rush"
					MapNoise.Biome.ROCKS:anchor="rocky_scrub"
					MapNoise.Biome.RICE_PADDY:anchor="rice_stalks"
				_append_plant(types,color_lists,anchor,center,rng.randf_range(.92,1.27),rng)
				total_count+=1
				var count:=rng.randi_range(2,4) if biome==MapNoise.Biome.JUNGLE else rng.randi_range(1,3)
				var angle:=rng.randf_range(0,TAU)
				for i in range(count):
					var p:=center+Vector2.from_angle(angle+TAU*float(i)/count+rng.randf_range(-.32,.32))*rng.randf_range(19,41)
					if p.x<MAP_EDGE_MARGIN or p.y<MAP_EDGE_MARGIN or p.x>map_w-MAP_EDGE_MARGIN or p.y>map_h-MAP_EDGE_MARGIN or _is_blocked_fast(p,clearings,trail_grid,rivers,pond_circles,paddy_grid,massif_grid,marsh_grid,rocky_grid,shore_grid,prop_grid):continue
					var kind:="fern" if rng.randf()<.67 else "grass_tuft"
					if biome==MapNoise.Biome.SWAMP and rng.randf()<.30:kind="marsh_cattail"
					if biome==MapNoise.Biome.RICE_PADDY:kind="rice_stalks"
					if biome==MapNoise.Biome.ROCKS:kind="grass_tuft"
					if i==0:
						kind=_accent(biome,kind,p,accent_rng,accent_cells,.52)
					_append_plant(types,color_lists,kind,p,rng.randf_range(.72,1.10),rng)
					total_count+=1
			elif cover>threshold-.12 and rng.randf()<.35 and not _is_blocked_fast(center,clearings,trail_grid,rivers,pond_circles,paddy_grid,massif_grid,marsh_grid,rocky_grid,shore_grid,prop_grid):
				_append_plant(types,color_lists,"grass_tuft",center,rng.randf_range(.75,1.0),rng)
				total_count+=1
			x+=cell
		y+=cell

	# In terrain classified as forest, add a lighter passable understory.
	# It makes the biome perceptible beyond the hard blocking polygons.
	# Existing groves seed an occupancy grid to avoid a carpet of duplicates.
	var occupied:Dictionary={}
	for kind in FOLIAGE_TYPES:
		for xf in types[kind].transforms:
			var p:Vector2=xf.origin
			occupied[Vector2i(floori(p.x/42.),floori(p.y/42.))]=true
	var under:=RandomNumberGenerator.new();under.seed=seed_value^0x712CA1
	var understory:=0
	var loose_trees:Array[Dictionary]=[]
	for y0 in range(220,int(map_h)-200,52):
		for x0 in range(220,int(map_w)-200,52):
			if understory>=1900:break
			var p:=Vector2(x0,y0)+Vector2(under.randf_range(-32.,32.),under.randf_range(-32.,32.))
			if MapNoise.sample_biome(noise_data,p)!=MapNoise.Biome.JUNGLE:continue
			var cell0:=Vector2i(floori(p.x/42.),floori(p.y/42.))
			if occupied.has(cell0):continue
			if groves.get_noise_2dv(p)<-.58 or _is_blocked_fast(p,clearings,trail_grid,rivers,pond_circles,paddy_grid,massif_grid,marsh_grid,rocky_grid,shore_grid,prop_grid):continue
			var roll:=under.randf()
			var kind:String=JungleMassifs.BUSHES[under.randi_range(0,4)] if roll<.45 else "fern" if roll<.74 else "vine_ground" if roll<.85 else "grass_tuft"
			var scale:=under.randf_range(.78,1.15)
			if roll>.91:
				kind=JungleMassifs.TREES[under.randi_range(0,5)]
				loose_trees.append({"pos":p,"kind":kind,"radius":14.*scale,"loose":true})
			_append_plant(types,color_lists,kind,p,scale,under)
			occupied[cell0]=true;understory+=1
			if under.randf()>.35:
				var q:=p+Vector2.from_angle(under.randf_range(0.,TAU))*under.randf_range(24.,39.)
				var cell1:=Vector2i(floori(q.x/42.),floori(q.y/42.))
				if not occupied.has(cell1) and not _is_blocked_fast(q,clearings,trail_grid,rivers,pond_circles,paddy_grid,massif_grid,marsh_grid,rocky_grid,shore_grid,prop_grid):
					_append_plant(types,color_lists,"fern",q,under.randf_range(.76,1.04),under)
					occupied[cell1]=true;understory+=1
	total_count+=understory
	# Native forest edges: the old hard vegetation exclusion made the
	# roads read as enormous bare plateaus. Populate the safe verge with
	# actual cuttable undergrowth and a small set of real trunk footprints.
	var fringe_rng:=RandomNumberGenerator.new()
	fringe_rng.seed=seed_value^0x3964F1
	var fringe_paths:=_build_trail_grid(foot_trails)
	var fringe_count:=0
	var fringe_trees:=0
	for road in trails:
		for ri in range(road.size()-1):
			if fringe_count>=340:break
			var a:Vector2=road[ri];var b:Vector2=road[ri+1]
			var seg_len:=a.distance_to(b)
			if seg_len<45.:continue
			var tangent:Vector2=(b-a).normalized()
			var normal:Vector2=tangent.orthogonal()
			var count:=maxi(1,floori(seg_len/54.))
			for j in count:
				if fringe_count>=340:break
				var center:=a.lerp(b,(float(j)+.5)/float(count))
				for side in [-1.,1.]:
					if fringe_count>=340 or fringe_rng.randf()<.19:continue
					var tree_choice:=fringe_trees<24 and fringe_rng.randf()<.17
					var offset:=fringe_rng.randf_range(105.,114.) if tree_choice else fringe_rng.randf_range(79.,103.)
					var p:=center+normal*float(side)*offset+tangent*fringe_rng.randf_range(-18.,18.)
					if p.x<150. or p.y<150. or p.x>map_w-150. or p.y>map_h-150.:continue
					var biome:=MapNoise.sample_biome(noise_data,p)
					if biome!=MapNoise.Biome.JUNGLE:continue
					if _is_blocked_fast(p,[],{},rivers,pond_circles,paddy_grid,massif_grid,marsh_grid,rocky_grid,shore_grid,prop_grid):continue
					var verge_cell:=Vector2i(floori(p.x/MASSIF_CELL),floori(p.y/MASSIF_CELL))
					var bad:=false
					for q in clearings:
						if q is Vector2 and p.distance_squared_to(q)<pow(190. if tree_choice else 150.,2.):bad=true;break
					if bad:continue
					for roadseg in trail_grid.get(verge_cell,[]):
						if p.distance_squared_to(Geometry2D.get_closest_point_to_segment(p,roadseg[0],roadseg[1]))<pow(102. if tree_choice else 74.,2.):bad=true;break
					if bad:continue
					for footseg in fringe_paths.get(verge_cell,[]):
						if p.distance_squared_to(Geometry2D.get_closest_point_to_segment(p,footseg[0],footseg[1]))<pow(35. if tree_choice else 26.,2.):bad=true;break
					if bad:continue
					var cell0:=Vector2i(floori(p.x/42.),floori(p.y/42.))
					if occupied.has(cell0):continue
					if tree_choice:
						var tree_near:=false
						for tr in loose_trees:
							if p.distance_squared_to(tr.pos)<60.*60.:tree_near=true;break
						if tree_near:continue
						var tree_kind:String=JungleMassifs.TREES[fringe_rng.randi_range(0,5)]
						var tree_scale:=fringe_rng.randf_range(.85,1.04)
						_append_plant(types,color_lists,tree_kind,p,tree_scale,fringe_rng)
						loose_trees.append({"pos":p,"kind":tree_kind,"radius":14.*tree_scale,"loose":true})
						fringe_trees+=1
					else:
						var kind:String=JungleMassifs.BUSHES[fringe_rng.randi_range(0,4)] if fringe_rng.randf()<.67 else "fern"
						_append_plant(types,color_lists,kind,p,fringe_rng.randf_range(.82,1.12),fringe_rng)
					occupied[cell0]=true
					fringe_count+=1
	total_count+=fringe_count
	# Dense connected silhouettes share the same five multisprites.
	var dense_rng:=RandomNumberGenerator.new();dense_rng.seed=seed_value^0x5C19A8
	var gate_indices:Dictionary={}
	var loose_sections:Array[Dictionary]=[]
	var trees:Array[Dictionary]=loose_trees.duplicate()
	var next_id:=JungleMassifs.section_count(massifs)
	for kind in JungleMassifs.BUSHES+["fern","bamboo_clump","vine_ground"]:
		var transforms:Array=types[kind].transforms
		for idx in transforms.size():
			var pos:Vector2=transforms[idx].origin
			# Every inner bush can be cut, even loose passable understory.
			# Do not create clearing nodes for the locked outside fringe.
			if minf(minf(pos.x,pos.y),minf(map_w-pos.x,map_h-pos.y))<175.:continue
			var poly:=PackedVector2Array()
			poly.resize(6)
			for j in 6:poly[j]=pos+HEX_14_OFFSETS[j]
			loose_sections.append({"id":next_id,"polygon":poly,"center":pos,"solid":false,"grove":-1})
			gate_indices[next_id]={kind:PackedInt32Array([idx])}
			next_id+=1
	var dominant := int(noise_data.get("dominant", MapNoise.Biome.JUNGLE))
	var dense_count:=0
	for plant in JungleMassifs.plants(massifs):
		var kind:String=plant.kind
		if plant.border and dominant != MapNoise.Biome.JUNGLE:
			if kind in JungleMassifs.VINES:continue
			var tall := bool(plant.get("tree",false))
			var pick := dense_rng.randf()
			match dominant:
				MapNoise.Biome.ROCKS:
					kind = "rocky_crag" if tall else ("rocky_boulder" if pick < .52 else "rocky_scrub")
				MapNoise.Biome.SWAMP:
					kind = "tree_mangrove" if tall else ("marsh_stump" if pick < .12 else ("marsh_cattail" if pick < .53 else "marsh_rush"))
				MapNoise.Biome.RICE_PADDY:
					kind = "bamboo_clump" if tall else ("rice_sheaf" if pick < .065 else "rice_stalks")
		# Dense massif plants bypass _is_blocked because they belong inside massifs.
		# Still keep them outside the footprint of mission props.
		if _overlaps_prop(plant.pos,prop_grid):continue
		if plant.border and not plant.get("tree",false) and kind not in JungleMassifs.VINES:
			kind=_accent(dominant,kind,plant.pos,accent_rng,accent_cells,.13)
		if kind=="rice_stalks" and plant.border:
			for dx in [-11.,11.]:
				var stalk:Vector2=plant.pos+Vector2(dx,dx*.32)
				if not _overlaps_prop(stalk,prop_grid):
					_append_plant(types,color_lists,kind,stalk,float(plant.scale)*.86,dense_rng)
					dense_count+=1
		_append_plant(types,color_lists,kind,plant.pos,float(plant.scale),dense_rng)
		dense_count+=1
		if bool(plant.get("tree",false)) and not bool(plant.get("border",false)):
			trees.append({"pos":plant.pos,"kind":kind,"radius":14.*float(plant.scale)})
		var gate_id:int=int(plant.gate)
		if gate_id<0 and not bool(plant.get("border",false)) and kind in JungleMassifs.BUSHES+["fern","bamboo_clump","vine_ground"]:
			var pos:Vector2=plant.pos
			var poly:=PackedVector2Array()
			poly.resize(6)
			for j in 6:poly[j]=pos+HEX_14_OFFSETS[j]
			gate_id=next_id;next_id+=1
			loose_sections.append({"id":gate_id,"polygon":poly,"center":pos,"solid":false,"grove":-1})
		if gate_id>=0:
			var by_type:Dictionary=gate_indices.get(gate_id,{})
			var indices:PackedInt32Array=by_type.get(kind,PackedInt32Array())
			indices.append(types[kind]["transforms"].size()-1)
			by_type[kind]=indices
			gate_indices[gate_id]=by_type
	total_count+=dense_count
	# Groundcover is deliberately separate from collision/brush generation.
	# Fill the over-wide road and clearing exclusions with native, low tufts,
	# preserving road cores, buildings, water and all original cuttable cells.
	var ground_rng:=RandomNumberGenerator.new()
	ground_rng.seed=seed_value^0x5E7389
	var ground_noise:=FastNoiseLite.new()
	ground_noise.seed=seed_value+381
	ground_noise.frequency=.015
	ground_noise.fractal_octaves=2
	var ground_occupied:Dictionary={}
	for k in FOLIAGE_TYPES:
		for xf0 in types[k].transforms:
			var p0:Vector2=xf0.origin
			ground_occupied[Vector2i(floori(p0.x/30.),floori(p0.y/30.))]=true
	var foot_grid:=_build_trail_grid(foot_trails)
	var ground_count:=0
	var candidates:Array[Vector2]=[]
	for yy in range(110,int(map_h)-110,48):
		for xx in range(110,int(map_w)-110,48):candidates.append(Vector2(xx,yy))
	for i in range(candidates.size()-1,0,-1):
		var j:=ground_rng.randi_range(0,i)
		var swap:=candidates[i];candidates[i]=candidates[j];candidates[j]=swap
	for origin in candidates:
		if ground_count>=1500:break
		var p:=origin+Vector2(ground_rng.randf_range(-18.,18.),ground_rng.randf_range(-18.,18.))
		var key:=Vector2i(floori(p.x/30.),floori(p.y/30.))
		if ground_occupied.has(key):continue
		var cell_key:=Vector2i(floori(p.x/MASSIF_CELL),floori(p.y/MASSIF_CELL))
		if _in_massif_grid(massif_grid,p,cell_key) or _overlaps_prop(p,prop_grid):continue
		if MarshDistricts.contains(marsh_grid.get(cell_key,[]),p,5.) or RockyDistricts.contains(rocky_grid.get(cell_key,[]),p,5.) or RiverMargins.contains(shore_grid.get(cell_key,[]),p,10.):continue
		var blocked:=false
		for district in paddy_grid.get(cell_key,[]):
			if RicePaddyFields.contains_district(district,p,16.):blocked=true;break
		if blocked:continue
		for c in clearings:
			if c is Vector2 and p.distance_squared_to(c)<90.*90.:blocked=true;break
		if blocked:continue
		for pc in pond_circles:
			if p.distance_squared_to(pc[0])<float(pc[1]):blocked=true;break
		if blocked or RiverGenerator.is_in_river_corridor(rivers,p,30.):continue
		var dist_sq:=INF
		for seg in trail_grid.get(cell_key,[]):
			dist_sq=minf(dist_sq,p.distance_squared_to(Geometry2D.get_closest_point_to_segment(p,seg[0],seg[1])))
		if dist_sq<58.*58.:continue
		for seg in foot_grid.get(cell_key,[]):
			if p.distance_squared_to(Geometry2D.get_closest_point_to_segment(p,seg[0],seg[1]))<28.*28.:blocked=true;break
		if blocked:continue
		var biome:=MapNoise.sample_biome(noise_data,p)
		var n:=ground_noise.get_noise_2dv(p)
		var shoulder:=dist_sq<116.*116.
		var chance:=.92 if shoulder else .55
		if biome==MapNoise.Biome.ROCKS:chance*=.45
		elif biome==MapNoise.Biome.RICE_PADDY:chance*=.65
		elif biome==MapNoise.Biome.SWAMP:chance*=.90
		if n<-.42 or ground_rng.randf()>chance*(.58+.76*smoothstep(-.42,.40,n)):continue
		var scale:=ground_rng.randf_range(.68,1.05)
		var ground_kind:="groundcover_a" if ground_rng.randf()<.56 else "groundcover_b"
		if biome==MapNoise.Biome.JUNGLE and dist_sq>77.*77. and ground_rng.randf()<.29:ground_kind="groundcover_fern"
		_append_plant(types,color_lists,ground_kind,p,scale,ground_rng)
		ground_occupied[key]=true
		ground_count+=1
	total_count+=ground_count
	# Finalize PackedColorArray once per foliage type (avoids O(N^2) CoW copies in Dictionary).
	for kind in FOLIAGE_TYPES:
		types[kind]["colors"] = PackedColorArray(color_lists[kind])
	# Painter's-order Y-sort per foliage type so closer plants naturally occlude farther ones.
	var old_to_new_by_kind:Dictionary={}
	for kind in FOLIAGE_TYPES:
		var bucket:Dictionary=types[kind]
		var t_list:Array[Transform2D]=bucket["transforms"]
		var c_arr:PackedColorArray=bucket["colors"]
		var n:=t_list.size()
		if n<=1:continue
		var keys:Array[Vector2]=[]
		keys.resize(n)
		for i in n:keys[i]=Vector2(t_list[i].origin.y,float(i))
		keys.sort()
		var sorted_t:Array[Transform2D]=[]
		sorted_t.resize(n)
		var sorted_c:=PackedColorArray()
		sorted_c.resize(n)
		var old_to_new:=PackedInt32Array()
		old_to_new.resize(n)
		for new_i in n:
			var old_i:int=int(keys[new_i].y)
			sorted_t[new_i]=t_list[old_i]
			sorted_c[new_i]=c_arr[old_i]
			old_to_new[old_i]=new_i
		bucket["transforms"]=sorted_t
		bucket["colors"]=sorted_c
		old_to_new_by_kind[kind]=old_to_new
	for gate_id in gate_indices.keys():
		var by_type:Dictionary=gate_indices[gate_id]
		for kind in by_type.keys():
			if not old_to_new_by_kind.has(kind):continue
			var remap:PackedInt32Array=old_to_new_by_kind[kind]
			var arr:PackedInt32Array=by_type[kind]
			for j in arr.size():
				var oi:int=arr[j]
				if oi>=0 and oi<remap.size():arr[j]=remap[oi]
			by_type[kind]=arr
	return {"types":types,"total_count":total_count,"dense_count":dense_count,"gate_indices":gate_indices,"loose_sections":loose_sections,"tree_footprints":trees,"clearable_count":next_id,"groundcover_count":ground_count,"fringe_count":fringe_count,"fringe_trees":fringe_trees}


static func _append_plant(types:Dictionary,color_lists:Dictionary,kind:String,pos:Vector2,sc:float,rng:RandomNumberGenerator)->void:
	var bucket:Dictionary=types[kind]
	var t_list:Array[Transform2D]=bucket["transforms"]
	var flip:float=-1.0 if rng.randf()<.43 else 1.0
	var xf:=Transform2D(rng.randf_range(-.045,.045),pos).scaled_local(Vector2(sc*flip,sc))
	t_list.append(xf)
	var color:=rng.randf_range(.83,1.02)
	var cols:Array[Color]=color_lists[kind]
	cols.append(Color(color,color*1.01,color*.98,1.0))


const MASSIF_CELL: float = 256.0

static func _build_massif_grid(massifs:Array)->Dictionary:
	var grid:Dictionary={}
	for m in massifs:
		var r := Rect2(m.bounds)
		var lo := Vector2i(floori(r.position.x / MASSIF_CELL), floori(r.position.y / MASSIF_CELL))
		var hi := Vector2i(floori(r.end.x / MASSIF_CELL), floori(r.end.y / MASSIF_CELL))
		for y in range(lo.y, hi.y + 1):
			for x in range(lo.x, hi.x + 1):
				var key := Vector2i(x, y)
				if not grid.has(key):
					grid[key] = []
				grid[key].append(m)
	return grid

static func _build_bounds_grid(items:Array, margin:float)->Dictionary:
	var grid:Dictionary={}
	for d in items:
		var r := Rect2(d.bounds).grow(margin)
		var lo := Vector2i(floori(r.position.x / MASSIF_CELL), floori(r.position.y / MASSIF_CELL))
		var hi := Vector2i(floori(r.end.x / MASSIF_CELL), floori(r.end.y / MASSIF_CELL))
		for y in range(lo.y, hi.y + 1):
			for x in range(lo.x, hi.x + 1):
				var key := Vector2i(x, y)
				if not grid.has(key):
					grid[key] = []
				grid[key].append(d)
	return grid

static func _build_paddy_grid(paddies:Array, margin:float)->Dictionary:
	var grid:Dictionary={}
	for d in paddies:
		var r := JungleMassifs.bounds(RicePaddyFields._bounds(d, margin))
		var lo := Vector2i(floori(r.position.x / MASSIF_CELL), floori(r.position.y / MASSIF_CELL))
		var hi := Vector2i(floori(r.end.x / MASSIF_CELL), floori(r.end.y / MASSIF_CELL))
		for y in range(lo.y, hi.y + 1):
			for x in range(lo.x, hi.x + 1):
				var key := Vector2i(x, y)
				if not grid.has(key):
					grid[key] = []
				grid[key].append(d)
	return grid

static func _build_trail_grid(trails:Array)->Dictionary:
	var grid:Dictionary={}
	for pts in trails:
		if pts.size() < 2:
			continue
		for i in range(pts.size() - 1):
			var a: Vector2 = pts[i]
			var b: Vector2 = pts[i + 1]
			var r := Rect2(a, Vector2.ZERO).expand(b).grow(TRAIL_AVOID_DIST)
			var lo := Vector2i(floori(r.position.x / MASSIF_CELL), floori(r.position.y / MASSIF_CELL))
			var hi := Vector2i(floori(r.end.x / MASSIF_CELL), floori(r.end.y / MASSIF_CELL))
			var seg: Array = [a, b]
			for y in range(lo.y, hi.y + 1):
				for x in range(lo.x, hi.x + 1):
					var key := Vector2i(x, y)
					if not grid.has(key):
						grid[key] = []
					grid[key].append(seg)
	return grid

static func _in_massif_grid(grid:Dictionary, pos:Vector2, key:Vector2i)->bool:
	if not grid.has(key):
		return false
	for m in grid[key]:
		if Rect2(m.bounds).has_point(pos) and Geometry2D.is_point_in_polygon(pos, m.poly):
			return true
	return false

static func _is_blocked_fast(pos: Vector2, clearings: Array, trail_grid: Dictionary, rivers: Array, pond_circles: Array, paddy_grid:Dictionary={},massif_grid:Dictionary={},marsh_grid:Dictionary={},rocky_grid:Dictionary={},shore_grid:Dictionary={},prop_grid:Dictionary={}) -> bool:
	var cell := Vector2i(floori(pos.x / MASSIF_CELL), floori(pos.y / MASSIF_CELL))
	if _in_massif_grid(massif_grid,pos,cell):return true
	var local_marshes: Array = marsh_grid.get(cell, [])
	if not local_marshes.is_empty() and MarshDistricts.contains(local_marshes,pos,8.):return true
	var local_rockies: Array = rocky_grid.get(cell, [])
	if not local_rockies.is_empty() and RockyDistricts.contains(local_rockies,pos,8.):return true
	var local_shores: Array = shore_grid.get(cell, [])
	if not local_shores.is_empty() and RiverMargins.contains(local_shores,pos,5.):return true
	if _overlaps_prop(pos,prop_grid):return true
	for district in paddy_grid.get(cell, []):
		if RicePaddyFields.contains_district(district,pos,20.):return true
	for c in clearings:
		if c is Vector2 and pos.distance_squared_to(c) < CLEARING_AVOID_RADIUS_SQ:
			return true

	for pc in pond_circles:
		if pos.distance_squared_to(pc[0]) < float(pc[1]):
			return true

	for seg in trail_grid.get(cell, []):
		var closest := Geometry2D.get_closest_point_to_segment(pos, seg[0], seg[1])
		if pos.distance_squared_to(closest) < TRAIL_AVOID_DIST_SQ:
			return true

	if RiverGenerator.is_in_river_corridor(rivers,pos,RIVER_AVOID_MARGIN):return true

	return false


static func _is_blocked(pos: Vector2, clearings: Array, trails: Array, rivers: Array, ponds: Array, paddies:Array=[],massifs:Array=[],marshes:Array=[],rockies:Array=[],shorelines:Array=[],prop_grid:Dictionary={}) -> bool:
	if JungleMassifs.contains(massifs,pos):return true
	if MarshDistricts.contains(marshes,pos,8.):return true
	if RockyDistricts.contains(rockies,pos,8.):return true
	if RiverMargins.contains(shorelines,pos,5.):return true
	if _overlaps_prop(pos,prop_grid):return true
	for district in paddies:
		if RicePaddyFields.contains_district(district,pos,20.):return true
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

	if RiverGenerator.is_in_river_corridor(rivers,pos,RIVER_EXTRA_MARGIN+27.):return true

	return false


# Index each exclusion circle into every cell touched by its bounding box.
# The final squared-distance test preserves the original placement rule.
static func _build_prop_grid(props:Array)->Dictionary:
	var grid:Dictionary={}
	for pr in props:
		if not pr is Dictionary:continue
		var ppos:Vector2=pr.get("pos",Vector2.ZERO)
		var kind:=str(pr.get("kind",""))
		var pr_r:=float(pr.get("target_w",140.0 if kind=="hut" else 90.0))*(0.58 if kind=="hut" else 0.52)+14.0
		if kind=="sandbags":pr_r=maxf(pr_r,70.0)
		pr_r=absf(pr_r)
		var lo:=Vector2i(floori((ppos.x-pr_r)/PROP_CELL),floori((ppos.y-pr_r)/PROP_CELL))
		var hi:=Vector2i(floori((ppos.x+pr_r)/PROP_CELL),floori((ppos.y+pr_r)/PROP_CELL))
		var entry: Array = [ppos, pr_r*pr_r]
		for y in range(lo.y,hi.y+1):
			for x in range(lo.x,hi.x+1):
				var cell:=Vector2i(x,y)
				if not grid.has(cell):grid[cell]=[]
				grid[cell].append(entry)
	return grid


static func _overlaps_prop(pos:Vector2,prop_grid:Dictionary)->bool:
	var cell:=Vector2i(floori(pos.x/PROP_CELL),floori(pos.y/PROP_CELL))
	if not prop_grid.has(cell):return false
	for entry in prop_grid[cell]:
		if pos.distance_squared_to(entry[0])<float(entry[1]):return true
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
