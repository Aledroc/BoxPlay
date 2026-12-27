class_name MarshDistricts
extends Node2D
## Low-lying SE Asian wetland districts. Their outlines follow connected
## moisture cells, not circular puddles or rectangular terrain tiles.
const STEP:=64.0
const MAX_DISTRICTS:=8
const COORDS:=75
const DIRECTIONS:Array[Vector2i]=[Vector2i.RIGHT,Vector2i.DOWN,Vector2i.LEFT,Vector2i.UP]
const MUD_TEX:=preload("res://assets/missions/terrain/mud.png")
const SILT_TEX:=preload("res://assets/missions/terrain/silt.png")
const SOIL_SHADER:=preload("res://world/missions/marsh_soil.gdshader")
const WATER_SHADER:=preload("res://world/missions/marsh_water.gdshader")
const BOG_SHADER:=preload("res://world/missions/marsh_bog.gdshader")
const ASSET_DIR:="res://assets/missions/foliage/"
const ASSETS:Dictionary={"cattail":"marsh_cattail.png","rush":"marsh_rush.png","lotus":"marsh_lotus.png","stump":"marsh_stump.png","log":"marsh_log.png","hummock":"marsh_hummock.png","mangrove":"jungle_tree_mangrove.png","fern":"approved_fern.png"}
var _districts:Array[Dictionary]=[]
var _soil:ShaderMaterial
var _water:ShaderMaterial
var _fallback:Dictionary={"cattail":"reeds.svg","rush":"reeds.svg","lotus":"lily_flower.svg","stump":"approved_log.png","log":"approved_log.png","hummock":"jungle_bush_taro.png"}
var _texture_cache:Dictionary={}

static func _permitted(plan:Dictionary,p:Vector2,segs:Array[Dictionary],keepouts:Array[Dictionary])->bool:
	if MapNoise.sample_biome(plan.noise_data,p)!=MapNoise.Biome.SWAMP:return false
	for exclusion in keepouts:
		if Rect2(exclusion.bounds).grow(42.).has_point(p) and p.distance_to(exclusion.pos)<float(exclusion.r)+42.:return false
	for s in segs:
		if not Rect2(s.bounds).grow(43.).has_point(p):continue
		if Geometry2D.get_closest_point_to_segment(p,s.a,s.b).distance_to(p)<float(s.r)+43.:return false
	for rice in plan.rice_paddies:
		if RicePaddyFields.contains_district(rice,p,50.):return false
	for grove in plan.jungle_massifs:
		if Rect2(grove.bounds).grow(43.).has_point(p) and JungleMassifs.point_distance(p,grove.poly)<43.:return false
	return true

static func _cell_center(cell:Vector2i)->Vector2:return (Vector2(cell)+Vector2.ONE*.5)*STEP

static func _components(cells:Dictionary)->Array[Array]:
	var result:Array[Array]=[]
	while not cells.is_empty():
		var start:Vector2i=cells.keys()[0];var todo:Array[Vector2i]=[start];cells.erase(start)
		var component:Array[Vector2i]=[]
		while not todo.is_empty():
			var c:Vector2i=todo.pop_back();component.append(c)
			for dir in DIRECTIONS:
				var n:=c+dir
				if cells.has(n):cells.erase(n);todo.append(n)
		if component.size()>=5:result.append(component)
	result.sort_custom(func(a:Array,b:Array)->bool:return a.size()>b.size())
	return result

# Oriented grid edges produce a true concave footprint with lobes and
# narrow necks. A Chaikin pass erases the square tile corners. Holes are
# not filled: reject an outer polygon that would cover an excluded cell.
static func _outline(cells:Array)->PackedVector2Array:
	var occupancy:Dictionary={};for c in cells:occupancy[c]=true
	var edges:Dictionary={}
	for c in cells:
		var a:Vector2i=c
		var corners:Array[Vector2i]=[a,a+Vector2i.RIGHT,a+Vector2i.ONE,a+Vector2i.DOWN]
		for i in 4:
			var neighbor:Vector2i=c+DIRECTIONS[posmod(i-1,4)]
			if occupancy.has(neighbor):continue
			var from:Vector2i=corners[i];var target:Vector2i=corners[(i+1)%4]
			if not edges.has(from):edges[from]=[]
			edges[from].append(target)
	var loops:Array[PackedVector2Array]=[]
	while not edges.is_empty():
		var start:Vector2i=edges.keys()[0];var at:=start;var loop:=PackedVector2Array();var guard:=0
		while edges.has(at) and guard<2000:
			guard+=1;loop.append(Vector2(at)*STEP)
			var next:Vector2i=edges[at].pop_back()
			if edges[at].is_empty():edges.erase(at)
			at=next
			if at==start:break
		if at==start and loop.size()>=4:loops.append(loop)
	if loops.size()!=1:return PackedVector2Array()
	var raw:=loops[0];var corners:=PackedVector2Array()
	for i in raw.size():
		var p:=raw[i];var prev:=raw[posmod(i-1,raw.size())];var next:=raw[(i+1)%raw.size()]
		if absf((p-prev).cross(next-p))>.1:corners.append(p)
	if corners.size()<3:return PackedVector2Array()
	var poly:=corners
	for _i in 3:
		var smooth:=PackedVector2Array()
		for i in poly.size():
			var a:=poly[i];var b:=poly[(i+1)%poly.size()]
			smooth.append(a.lerp(b,.23));smooth.append(a.lerp(b,.77))
		poly=smooth
	# Break the residual grid alignment with restrained natural bank drift.
	for i in poly.size():
		var p:=poly[i];var prev:=poly[posmod(i-1,poly.size())];var next:=poly[(i+1)%poly.size()]
		var normal:Vector2=(next-prev).normalized().orthogonal()
		poly[i]+=normal*(sin(p.x*.045+p.y*.037)*3.9+cos(p.y*.079-p.x*.066)*2.1)
	# Check the actual polygon interior against the permitted cell mask.
	var bounds:=JungleMassifs.bounds(poly)
	for y in range(floori(bounds.position.y/STEP),ceili(bounds.end.y/STEP)):
		for x in range(floori(bounds.position.x/STEP),ceili(bounds.end.x/STEP)):
			var c:=Vector2i(x,y)
			if not occupancy.has(c) and Geometry2D.is_point_in_polygon(_cell_center(c),poly):return PackedVector2Array()
	return poly

static func _insets(poly:PackedVector2Array,amount:float,min_area:float)->Array[PackedVector2Array]:
	var result:Array[PackedVector2Array]=[]
	for p in Geometry2D.offset_polygon(poly,-amount,Geometry2D.JOIN_ROUND):
		if p.size()>=3 and JungleMassifs.area(p)>=min_area and not Geometry2D.is_polygon_clockwise(p):result.append(p)
	# Clipper's output winding is stable but independent of screen axes;
	# select exterior polygons even on platforms that reverse the winding.
	if result.is_empty():
		for p in Geometry2D.offset_polygon(poly,-amount,Geometry2D.JOIN_ROUND):
			if p.size()>=3 and JungleMassifs.area(p)>=min_area:result.append(p)
	return result

static func _inside(polygons:Array,p:Vector2)->bool:
	for poly in polygons:
		if Geometry2D.is_point_in_polygon(p,poly):return true
	return false

static func _rectangle(a:Vector2,b:Vector2,width:float)->PackedVector2Array:
	var side:Vector2=(b-a).normalized().orthogonal()*width*.5
	return PackedVector2Array([a-side,b-side,b+side,a+side])

static func _boardwalk(water:PackedVector2Array,rng:RandomNumberGenerator)->Dictionary:
	var box:=JungleMassifs.bounds(water);var center:=box.get_center();var best:Dictionary={};var best_score:=INF
	# Test actual intersections with the water outline. The boardwalk must
	# continue at both ends past the water, not terminate in the pool.
	for direction in [Vector2.RIGHT,Vector2.DOWN,Vector2(.94,.342).normalized(),Vector2(.342,.94).normalized()]:
		var axis:Vector2=direction
		for shift in [-.20,0.,.20]:
			var origin:Vector2=center+axis.orthogonal()*box.size.length()*.38*float(shift)
			var intersections:Array[Vector2]=[]
			for i in water.size():
				var hit:Variant=Geometry2D.segment_intersects_segment(origin-axis*900.,origin+axis*900.,water[i],water[(i+1)%water.size()])
				if hit is Vector2:intersections.append(hit)
			intersections.sort_custom(func(a:Vector2,b:Vector2)->bool:return (a-origin).dot(axis)<(b-origin).dot(axis))
			for j in range(0,intersections.size()-1,2):
				var a:=intersections[j]-axis*24.;var b:=intersections[j+1]+axis*24.
				# Extend the entire width until each end rests on dry shore.
				for _attempt in 5:
					if _inside([water],a-axis*2.+axis.orthogonal()*16.) or _inside([water],a-axis*2.-axis.orthogonal()*16.):a-=axis*6.
					if _inside([water],b+axis*2.+axis.orthogonal()*16.) or _inside([water],b+axis*2.-axis.orthogonal()*16.):b+=axis*6.
				var length:=a.distance_to(b)
				if length<100. or length>310.:continue
				if _inside([water],a) or _inside([water],b):continue
				var score:=absf(length-190.)+absf(float(shift))*25.+rng.randf_range(0.,8.)
				if score<best_score:best_score=score;best={"a":a,"b":b,"width":32.,"poly":_rectangle(a,b,32.)}
	return best

static func _near_existing(plan:Dictionary,p:Vector2,radius:float)->bool:
	for col in plan.chunk_colliders:
		if bool(col.get("passable",false)):continue
		var r:=float(col.get("radius",40.))
		if col.type=="box":r=maxf(r,Vector2(col.get("size",Vector2(80,40))).length()*.5)
		if p.distance_to(col.pos)<r+radius+7.:return true
	return false

static func _near_existing_list(colliders:Array,p:Vector2,radius:float)->bool:
	for col in colliders:
		var r:float=col.r
		if p.distance_squared_to(col.pos)<(r+radius+7.)*(r+radius+7.):return true
	return false

static func _near_walk(d:Dictionary,p:Vector2,margin:float)->bool:
	if d.walk.is_empty():return false
	return Geometry2D.get_closest_point_to_segment(p,d.walk.a,d.walk.b).distance_to(p)<float(d.walk.width)*.5+margin

static func _decorations(plan:Dictionary,d:Dictionary,rng:RandomNumberGenerator)->void:
	var outline:PackedVector2Array=d.poly;var box:Rect2=d.bounds
	var plants:Array[Dictionary]=[];var blockers:Array[Dictionary]=[];var occupied:Array[Vector2]=[]
	var local_cols:Array=[]
	var col_box:=box.grow(160.)
	for col in plan.chunk_colliders:
		if bool(col.get("passable",false)):continue
		var r:=float(col.get("radius",40.))
		if col.type=="box":r=maxf(r,Vector2(col.get("size",Vector2(80,40))).length()*.5)
		if col_box.grow(r).has_point(col.pos):local_cols.append({"pos":col.pos,"r":r})
	var pool_bounds:Array[Rect2]=[]
	for pool in d.pools:pool_bounds.append(JungleMassifs.bounds(pool))
	# Irregular edge clusters: tall reeds, low rushes and hummocks in wet mud.
	for y in range(floori(box.position.y/32.)*32,ceili(box.end.y),32):
		for x in range(floori(box.position.x/32.)*32,ceili(box.end.x),32):
			var p:=Vector2(x,y)+Vector2(rng.randf_range(-10,10),rng.randf_range(-10,10))
			if not Geometry2D.is_point_in_polygon(p,outline) or _near_walk(d,p,16.):continue
			var wet:=false
			for pi in d.pools.size():
				if pool_bounds[pi].has_point(p) and Geometry2D.is_point_in_polygon(p,d.pools[pi]):wet=true;break
			var roll:=rng.randf();var kind:="";var width:=0.
			if wet:
				if roll<.54:
					var shore:=INF
					for pi in d.pools.size():
						if shore<INF and not pool_bounds[pi].grow(shore).has_point(p):continue
						shore=minf(shore,JungleMassifs.edge_distance(p,d.pools[pi]))
					if shore>22. and roll<.19:kind="lotus";width=rng.randf_range(24.,39.)
					elif shore<25.:kind="cattail";width=rng.randf_range(29.,41.)
			elif roll<.78:
				var shore:=INF
				for pi in d.pools.size():
					if not pool_bounds[pi].grow(48.).has_point(p):continue
					shore=minf(shore,JungleMassifs.edge_distance(p,d.pools[pi]))
				if shore<48.:
					kind=["cattail","rush","hummock","fern"][rng.randi_range(0,3)];width=rng.randf_range(27.,41.)
				elif roll<.23:kind="hummock";width=rng.randf_range(25.,37.)
			if kind.is_empty() or _near_existing_list(local_cols,p,8.):continue
			plants.append({"kind":kind,"pos":p,"width":width,"flip":rng.randf()<.5,"wet":wet});occupied.append(p)
			# Group low rushes and individual reeds organically around tall
			# anchors, not evenly across the water. Keep deck access legible.
			if kind in ["cattail","rush","hummock"] and rng.randf()<.63:
				var q:=p+Vector2.from_angle(rng.randf_range(0.,TAU))*rng.randf_range(13.,20.)
				if Geometry2D.is_point_in_polygon(q,outline) and not _near_walk(d,q,17.) and not _near_existing_list(local_cols,q,8.):
					var qwet:=false
					for pi in d.pools.size():
						if pool_bounds[pi].has_point(q) and Geometry2D.is_point_in_polygon(q,d.pools[pi]):qwet=true;break
					plants.append({"kind":"rush" if kind!="rush" else "hummock","pos":q,"width":rng.randf_range(18.,27.),"flip":rng.randf()<.5,"wet":qwet})
	# The old mangrove art and new gray root/stump/log silhouettes provide
	# solid cover rather than littering the wetland with normal bushes.
	for attempt in 26:
		if blockers.size()>=clampi(roundi(JungleMassifs.area(outline)/30000.),2,6):break
		var p:=box.position+Vector2(rng.randf(),rng.randf())*box.size
		if not Geometry2D.is_point_in_polygon(p,outline) or _inside(d.pools,p) or _near_walk(d,p,32.) or _near_existing_list(local_cols,p,21.):continue
		var safe:=true
		for other in blockers:
			if p.distance_to(other.pos)<73.:safe=false;break
		if not safe:continue
		var kind:String=["stump","mangrove","log"][blockers.size()%3];var width:=rng.randf_range(44.,61.) if kind!="mangrove" else rng.randf_range(65.,85.)
		var radius:=width*.24 if kind!="log" else width*.31
		plants.append({"kind":kind,"pos":p,"width":width,"flip":rng.randf()<.5,"wet":false,"solid":true})
		blockers.append({"type":"circle","kind":"marsh_root","pos":p,"radius":radius,"passable":false})
	# One dark, clearly distinguishable bog for the existing quicksand
	# mechanic, located far from the dry deck or any required route.
	var bog:Dictionary={}
	for attempt in 44:
		var q:=box.position+Vector2(rng.randf(),rng.randf())*box.size
		if q.x<370. or q.y<370. or q.x>4430. or q.y>4430. or not _inside(d.pools,q) or _near_walk(d,q,70.) or _near_existing_list(local_cols,q,43.):continue
		var root_clear:=true
		for blocker in blockers:
			if q.distance_to(blocker.pos)<float(blocker.radius)+58.:root_clear=false;break
		if not root_clear:continue
		var deep:=false
		for pool in d.pools:
			if Geometry2D.is_point_in_polygon(q,pool) and JungleMassifs.edge_distance(q,pool)>47.:deep=true;break
		if deep:bog={"pos":q,"radius":rng.randf_range(32.,43.)};break
	d.plants=plants;d.blockers=blockers;d.bog=bog

static func generate(plan:Dictionary)->Array[Dictionary]:
	var segments:=JungleMassifs.corridors(plan);var keepouts:=JungleMassifs._keepouts(plan)
	var cells:Dictionary={}
	for y in range(4,COORDS-4):
		for x in range(4,COORDS-4):
			var c:=Vector2i(x,y)
			if _permitted(plan,_cell_center(c),segments,keepouts):cells[c]=true
	var rng:=RandomNumberGenerator.new();rng.seed=int(plan.seed)^0x4D415253
	var districts:Array[Dictionary]=[]
	for component in _components(cells):
		if districts.size()>=MAX_DISTRICTS:break
		var outline:=_outline(component)
		if outline.size()<3 or JungleMassifs.area(outline)<14500.:continue
		var pools:=_insets(outline,rng.randf_range(20.,27.),2400.)
		if pools.is_empty():continue
		pools.sort_custom(func(a:PackedVector2Array,b:PackedVector2Array)->bool:return JungleMassifs.area(a)>JungleMassifs.area(b))
		var walk:=_boardwalk(pools[0],rng) if districts.size()<5 else {}
		var d:Dictionary={"id":districts.size(),"poly":outline,"bounds":JungleMassifs.bounds(outline),"pools":pools,"walk":walk,"seed":rng.randi()}
		_decorations(plan,d,rng);districts.append(d)
	return districts

static func contains(districts:Array,p:Vector2,margin:float=0.)->bool:
	for d in districts:
		if not Rect2(d.bounds).grow(margin).has_point(p):continue
		if Geometry2D.is_point_in_polygon(p,d.poly) or (margin>0. and JungleMassifs.edge_distance(p,d.poly)<margin):return true
	return false

func surface_at(world_pos:Vector2)->String:
	var p:=to_local(world_pos)
	for d in _districts:
		if not Rect2(d.bounds).grow(30.).has_point(p):continue
		if not d.walk.is_empty() and Geometry2D.is_point_in_polygon(p,d.walk.poly):return "wood"
		if _inside(d.pools,p):return "water"
		if Geometry2D.is_point_in_polygon(p,d.poly):return "mud"
	return ""

func configure(districts:Array)->void:
	_districts.assign(districts)
	_soil=ShaderMaterial.new();_soil.shader=SOIL_SHADER;preload("res://world/missions/surface_relief.gd").bind_ground(_soil);_soil.set_shader_parameter("mud_tex",MUD_TEX);_soil.set_shader_parameter("silt_tex",SILT_TEX)
	_water=ShaderMaterial.new();_water.shader=WATER_SHADER;_water.set_shader_parameter("mud_tex",MUD_TEX)
	for d in districts:_build(d)

func set_moonlight(value:float)->void:
	if _water:_water.set_shader_parameter("moonlight",clampf(value,0.,1.))

func _poly(parent:Node2D,points:PackedVector2Array,color:Color,z:int,material:ShaderMaterial=null)->Polygon2D:
	var node:=Polygon2D.new();node.polygon=points;node.color=color;node.z_index=z;node.antialiased=true;node.material=material;parent.add_child(node);return node

func _area(parent:Node2D,points:PackedVector2Array,kind:String,mult:float)->void:
	var area:=Area2D.new();area.name="Marsh_"+kind;area.monitorable=false;area.add_to_group("marsh_surface")
	if kind=="swamp":area.add_to_group("swamp_water")
	var c:=CollisionPolygon2D.new();c.polygon=points;area.add_child(c);TerrainSurface.configure(area,kind,mult);parent.add_child(area)

func _tex(kind:String)->Texture2D:
	if not _texture_cache.has(kind):
		var path:=ASSET_DIR+str(ASSETS[kind]);if not ResourceLoader.exists(path):path=ASSET_DIR+str(_fallback.get(kind,"approved_fern.png"))
		_texture_cache[kind]=load(path)
	return _texture_cache[kind] as Texture2D

func _add_quad(verts:PackedVector2Array,colors:PackedColorArray,quad:PackedVector2Array,color:Color)->void:
	verts.append(quad[0]);verts.append(quad[1]);verts.append(quad[2])
	verts.append(quad[0]);verts.append(quad[2]);verts.append(quad[3])
	for _i in 6:colors.append(color)

func _add_mesh_layer(parent:Node2D,verts:PackedVector2Array,colors:PackedColorArray,z:int)->void:
	if verts.is_empty():return
	var mesh:=ArrayMesh.new();var arrays:=[];arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX]=verts;arrays[Mesh.ARRAY_COLOR]=colors
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	var mi:=MeshInstance2D.new();mi.mesh=mesh;mi.z_index=z;parent.add_child(mi)

func _boardwalk_art(parent:Node2D,walk:Dictionary)->void:
	var a:Vector2=walk.a;var b:Vector2=walk.b;var axis:Vector2=(b-a).normalized();var side:=axis.orthogonal();var len:=a.distance_to(b);var width:float=walk.width
	var deck:=Node2D.new();deck.name="RaisedDryBoardwalk";deck.z_index=-5;parent.add_child(deck)
	var ink:=Color("#29271b");var wood:=Color("#86704b");var top:=Color("#aa9263")
	var v0:=PackedVector2Array();var c0:=PackedColorArray()
	var v1:=PackedVector2Array();var c1:=PackedColorArray()
	var v2:=PackedVector2Array();var c2:=PackedColorArray()
	var v3:=PackedVector2Array();var c3:=PackedColorArray()
	var v4:=PackedVector2Array();var c4:=PackedColorArray()
	var v5:=PackedVector2Array();var c5:=PackedColorArray()
	_add_quad(v0,c0,_rectangle(a+Vector2(1,4),b+Vector2(1,4),width+4.),Color(.12,.12,.08,.52))
	_add_quad(v1,c1,walk.poly,ink)
	var steps:=maxi(2,roundi(len/10.5))
	for i in steps:
		var start:=a+axis*(len*float(i)/steps+1.);var end:=a+axis*(len*float(i+1)/steps-1.)
		var variation:=.91+.09*sin(float(i)*2.12)
		_add_quad(v2,c2,_rectangle(start,end,width-3.),wood*Color(variation,variation,variation))
		var highlight:=start-side*(width*.5-3.)
		_add_quad(v3,c3,PackedVector2Array([highlight, end-side*(width*.5-3.),end-side*(width*.5-5.),highlight+side*2.]),top*Color(variation,variation,variation))
		var notch:=highlight+side*(4.+float(i%3)*3.)
		_add_quad(v3,c3,PackedVector2Array([notch,notch+axis*5.5,notch+axis*3.0+side*1.3,notch+side*1.1]),Color(.33,.26,.17,.80))
	for point in [a+axis*6.,b-axis*6.]:
		for direction in [-1.,1.]:
			var base:Vector2=point+side*width*.49*float(direction);var tip:=base+Vector2(0,-7.)
			_add_quad(v4,c4,PackedVector2Array([base+Vector2(-3,1),base+Vector2(3,1),tip+Vector2(3,-1),tip+Vector2(-3,-1)]),ink)
			_add_quad(v5,c5,PackedVector2Array([base+Vector2(-1,0),base+Vector2(1,0),tip+Vector2(1,0),tip+Vector2(-1,0)]),top)
	_add_mesh_layer(deck,v0,c0,0)
	_add_mesh_layer(deck,v1,c1,1)
	_add_mesh_layer(deck,v2,c2,2)
	_add_mesh_layer(deck,v3,c3,3)
	_add_mesh_layer(deck,v4,c4,4)
	_add_mesh_layer(deck,v5,c5,5)

func _build(d:Dictionary)->void:
	var holder:=Node2D.new();holder.name="Wetland_%d"%int(d.id);add_child(holder)
	var outline:PackedVector2Array=d.poly
	_poly(holder,outline,Color(.44,.43,.285,.37),-9,_soil)
	for apron in _insets(outline,9.,300.):_poly(holder,apron,Color(.37,.355,.235,.48),-9,_soil)
	_area(holder,outline,"marsh_mud",.78)
	for pool in d.pools:
		_poly(holder,pool,Color(.32,.43,.305,1.),-8,_water)
		for deeper in _insets(pool,10.,600.):_poly(holder,deeper,Color(.255,.365,.298,1.),-8,_water)
		_area(holder,pool,"swamp",.55)
	if not d.bog.is_empty():
		var p:Vector2=d.bog.pos;var r:float=d.bog.radius
		var bog_material:=ShaderMaterial.new();bog_material.shader=BOG_SHADER;bog_material.set_shader_parameter("mud_tex",MUD_TEX);bog_material.set_shader_parameter("bog_center",p);bog_material.set_shader_parameter("radius",r);bog_material.set_shader_parameter("seed_offset",float(d.seed%17))
		var h:=Vector2.ONE*r*1.3;var shape:=PackedVector2Array([p-h,p+Vector2(h.x,-h.y),p+h,p+Vector2(-h.x,h.y)])
		_poly(holder,shape,Color.WHITE,-7,bog_material)

	if not d.walk.is_empty():_boardwalk_art(holder,d.walk);_area(holder,d.walk.poly,"marsh_boardwalk",1.)
	var plant_batches:Dictionary={}
	var shadow_verts:=PackedVector2Array()
	var shadow_colors:=PackedColorArray()
	var shadow_color:=Color(0.10,0.11,0.07,0.55)
	for item in d.plants:
		var kind:String=item.kind;var tex:=_tex(kind)
		if not tex:continue
		var z:int=-6 if kind=="lotus" else -4
		var s:float=float(item.width)/float(tex.get_width())
		if bool(item.get("solid",false)):
			var art:=Sprite2D.new();art.texture=tex;art.position=item.pos;art.flip_h=bool(item.flip);art.scale=Vector2.ONE*s
			art.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
			art.z_index=z
			if kind!="lotus":art.offset=Vector2(0,-float(tex.get_height())*.43)
			holder.add_child(art)
			var shadow:=GameGroundShadow.attach(holder,art,"palm" if kind=="mangrove" else "log",-6)
			var cast:Polygon2D=shadow.get("cast")
			if is_instance_valid(cast):
				var hull:=Geometry2D.convex_hull(cast.polygon)
				if hull.size()>3 and hull[0].is_equal_approx(hull[-1]):hull.remove_at(hull.size()-1)
				cast.polygon=hull;cast.set_meta("cast_profile",.31 if kind=="mangrove" else .22);GameGroundShadow.refresh_cast(cast)
		else:
			var key:String="%s:%d"%[kind,z]
			if not plant_batches.has(key):
				plant_batches[key]={"tex":tex,"z":z,"verts":PackedVector2Array(),"uvs":PackedVector2Array()}
			var batch:Dictionary=plant_batches[key]
			var bv:PackedVector2Array=batch["verts"]
			var bu:PackedVector2Array=batch["uvs"]
			var w:float=float(tex.get_width())*s
			var h:float=float(tex.get_height())*s
			var off_y:float=0.0 if kind=="lotus" else -h*.43
			var pos:Vector2=item.pos+Vector2(0.0,off_y)
			var hw:float=w*.5
			var hh:float=h*.5
			var p0:=Vector2(pos.x-hw,pos.y-hh)
			var p1:=Vector2(pos.x+hw,pos.y-hh)
			var p2:=Vector2(pos.x+hw,pos.y+hh)
			var p3:=Vector2(pos.x-hw,pos.y+hh)
			var u0:float=1.0 if bool(item.flip) else 0.0
			var u1:float=0.0 if bool(item.flip) else 1.0
			bv.append(p0);bv.append(p1);bv.append(p2);bv.append(p0);bv.append(p2);bv.append(p3)
			bu.append(Vector2(u0,0.0));bu.append(Vector2(u1,0.0));bu.append(Vector2(u1,1.0))
			bu.append(Vector2(u0,0.0));bu.append(Vector2(u1,1.0));bu.append(Vector2(u0,1.0))
			batch["verts"]=bv
			batch["uvs"]=bu
			if kind!="lotus":
				var sp:Vector2=item.pos
				var rx:float=float(item.width)*.28
				var ry:float=3.0
				for seg in 8:
					var a0:float=TAU*float(seg)/8.0
					var a1:float=TAU*float(seg+1)/8.0
					shadow_verts.append(sp)
					shadow_verts.append(sp+Vector2(cos(a0)*rx,sin(a0)*ry))
					shadow_verts.append(sp+Vector2(cos(a1)*rx,sin(a1)*ry))
					shadow_colors.append(shadow_color)
					shadow_colors.append(shadow_color)
					shadow_colors.append(shadow_color)
	if not shadow_verts.is_empty():
		var smesh:=ArrayMesh.new();var sarrays:=[];sarrays.resize(Mesh.ARRAY_MAX)
		sarrays[Mesh.ARRAY_VERTEX]=shadow_verts;sarrays[Mesh.ARRAY_COLOR]=shadow_colors
		smesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,sarrays)
		var smi:=MeshInstance2D.new();smi.name="PlantContactShadows";smi.mesh=smesh;smi.z_index=-7;smi.modulate.a=.46;holder.add_child(smi)
	for key in plant_batches:
		var batch:Dictionary=plant_batches[key]
		var bv:PackedVector2Array=batch["verts"]
		if bv.is_empty():continue
		var pmesh:=ArrayMesh.new();var parrays:=[];parrays.resize(Mesh.ARRAY_MAX)
		parrays[Mesh.ARRAY_VERTEX]=bv;parrays[Mesh.ARRAY_TEX_UV]=batch["uvs"]
		pmesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,parrays)
		var pmi:=MeshInstance2D.new();pmi.name="PlantBatch_"+str(key).replace(":","_");pmi.mesh=pmesh
		pmi.texture=batch["tex"];pmi.z_index=int(batch["z"])
		pmi.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		holder.add_child(pmi)
