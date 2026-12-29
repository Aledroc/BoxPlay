class_name RockyDistricts
extends Node2D
## Dry laterite/limestone uplands. Connected high, dry ground has exposed
## rock layers, clustered solid outcrops and gravel underfoot; natural
## passages remain open between rock groups instead of random walls.
const STEP:=64.0
const MAX_DISTRICTS:=7
const SOIL_SHADER:=preload("res://world/missions/rocky_soil.gdshader")
const SILT_TEX:=preload("res://assets/missions/terrain/silt.png")
const MUD_TEX:=preload("res://assets/missions/terrain/mud.png")
const FOLIAGE_VARIANTS:=preload("res://world/missions/foliage_variants.gd")
const ART_ROOT:="res://assets/missions/foliage/"
const ART:Dictionary={"crag":"rocky_crag.png","boulder":"rocky_boulder.png","slab":"rocky_slab.png","scrub":"rocky_scrub.png","stone":"approved_stone.png"}
var _districts:Array[Dictionary]=[]
var _soil:ShaderMaterial
var _textures:Dictionary={}

static func _permitted(plan:Dictionary,p:Vector2,segs:Array[Dictionary],keepouts:Array[Dictionary])->bool:
	var biome:=MapNoise.sample_biome(plan.noise_data,p)
	if biome!=MapNoise.Biome.ROCKS and (biome!=MapNoise.Biome.CLEARING or MapNoise.sample_height(plan.noise_data,p)<.575 or MapNoise.sample_moisture(plan.noise_data,p)>.48):return false
	for exclusion in keepouts:
		if Rect2(exclusion.bounds).grow(42.).has_point(p) and p.distance_to(exclusion.pos)<float(exclusion.r)+42.:return false
	for s in segs:
		if Rect2(s.bounds).grow(42.).has_point(p) and Geometry2D.get_closest_point_to_segment(p,s.a,s.b).distance_to(p)<float(s.r)+42.:return false
	for rice in plan.rice_paddies:
		if RicePaddyFields.contains_district(rice,p,50.):return false
	for grove in plan.jungle_massifs:
		if Rect2(grove.bounds).grow(43.).has_point(p) and JungleMassifs.point_distance(p,grove.poly)<43.:return false
	if MarshDistricts.contains(plan.marsh_districts,p,42.):return false
	return true

static func _scree_shape(p:Vector2,half:Vector2,angle:float,rng:RandomNumberGenerator)->PackedVector2Array:
	var out:=PackedVector2Array();var phase:=rng.randf_range(0.,TAU)
	for i in 14:
		var a:=TAU*float(i)/14.;var r:=1.+.11*sin(a*3.+phase)+.055*cos(a*5.-phase)
		out.append(p+(Vector2.from_angle(a)*half*r).rotated(angle))
	return out

static func _prepare_props(plan:Dictionary,d:Dictionary,rng:RandomNumberGenerator)->void:
	var outline:PackedVector2Array=d.poly;var box:Rect2=d.bounds;var center:=box.get_center()
	var angle:=0. if box.size.x>=box.size.y else PI*.5
	angle+=rng.randf_range(-.19,.19)
	var axis:=Vector2.from_angle(angle);var span:=box.size.length()*.68
	var travel_a:=center-axis*span;var travel_b:=center+axis*span
	var candidates:Array[Dictionary]=[]
	for y in range(floori(box.position.y/62.)*62,ceili(box.end.y),62):
		for x in range(floori(box.position.x/62.)*62,ceili(box.end.x),62):
			var p:=Vector2(x,y)+Vector2(rng.randf_range(-17.,17.),rng.randf_range(-17.,17.))
			if not Geometry2D.is_point_in_polygon(p,outline) or JungleMassifs.edge_distance(p,outline)<25.:continue
			# Every ridge retains an unblocked, natural winding passage.
			var dist:=Geometry2D.get_closest_point_to_segment(p,travel_a,travel_b).distance_to(p)
			if dist<41. or MarshDistricts._near_existing(plan,p,32.):continue
			var score:=MapNoise.sample_height(plan.noise_data,p)+rng.randf_range(0.,.20)
			candidates.append({"pos":p,"score":score})
	candidates.sort_custom(func(a:Dictionary,b:Dictionary)->bool:return float(a.score)>float(b.score))
	var props:Array[Dictionary]=[];var blockers:Array[Dictionary]=[];var scree:Array[PackedVector2Array]=[]
	var limit:=clampi(roundi(JungleMassifs.area(outline)/14300.),3,11)
	for c in candidates:
		if blockers.size()>=limit:break
		var p:Vector2=c.pos;var ok:=true
		for b in blockers:
			if p.distance_to(b.pos)<82.:ok=false;break
		if not ok:continue
		var kind:="crag" if blockers.size()%3==0 else "boulder" if blockers.size()%3==1 else "stone"
		var width:=rng.randf_range(84.,112.) if kind=="crag" else rng.randf_range(57.,84.)
		var support:=Vector2(width*.69,width*.29) if kind=="crag" else Vector2(width*.55,width*.38)
		props.append({"kind":kind,"pos":p,"width":width,"flip":rng.randf()<.5,"solid":true})
		blockers.append({"type":"box","kind":"rocky_outcrop","pos":p,"size":support,"rot":0.,"radius":support.x*.42,"passable":false})
		# Weathered chips and broken low slabs form talus at the base.
		var side:=rng.randf_range(0.,TAU)
		for i in rng.randi_range(3,5):
			var q:=p+Vector2.from_angle(side+TAU*float(i)/5.+rng.randf_range(-.3,.3))*rng.randf_range(30.,54.)
			if not Geometry2D.is_point_in_polygon(q,outline) or q.distance_to(p)<width*.32 or MarshDistricts._near_existing(plan,q,8.):continue
			var crumb:="slab" if i%2==0 else "scrub"
			props.append({"kind":crumb,"pos":q,"width":rng.randf_range(18.,37.),"flip":rng.randf()<.5,"solid":false})
		var debris:=_scree_shape(p+Vector2(0,7.),Vector2(width*.81,width*.50),rng.randf_range(-.27,.27),rng)
		for clipped in Geometry2D.intersect_polygons(debris,outline):
			if clipped.size()>=3 and JungleMassifs.area(clipped)>650.:scree.append(clipped)
	# Sparse dry hill scrub occupies the fissures, not tropical vegetation.
	for y in range(floori(box.position.y/76.)*76,ceili(box.end.y),76):
		for x in range(floori(box.position.x/76.)*76,ceili(box.end.x),76):
			var p:=Vector2(x,y)+Vector2(rng.randf_range(-21,21),rng.randf_range(-21,21))
			if not Geometry2D.is_point_in_polygon(p,outline) or rng.randf()>.26 or MarshDistricts._near_existing(plan,p,10.):continue
			var near:=false
			for b in blockers:
				if p.distance_to(b.pos)<35.:near=true;break
			if near:continue
			props.append({"kind":"scrub","pos":p,"width":rng.randf_range(25.,42.),"flip":rng.randf()<.5,"solid":false})
	d.props=props;d.blockers=blockers;d.scree=scree;d.passage=PackedVector2Array([travel_a,travel_b])

static func generate(plan:Dictionary)->Array[Dictionary]:
	var segments:=JungleMassifs.corridors(plan);var keepouts:=JungleMassifs._keepouts(plan)
	var cells:Dictionary={}
	for y in range(4,71):
		for x in range(4,71):
			var i:=Vector2i(x,y)
			if _permitted(plan,MarshDistricts._cell_center(i),segments,keepouts):cells[i]=true
	var rng:=RandomNumberGenerator.new();rng.seed=int(plan.seed)^0x524F434B
	var result:Array[Dictionary]=[]
	for component in MarshDistricts._components(cells):
		if result.size()>=MAX_DISTRICTS:break
		var outline:=MarshDistricts._outline(component)
		if outline.size()<3 or JungleMassifs.area(outline)<15500.:continue
		var d:Dictionary={"id":result.size(),"poly":outline,"bounds":JungleMassifs.bounds(outline),"seed":rng.randi()}
		_prepare_props(plan,d,rng)
		if d.blockers.size()<2:continue
		result.append(d)
	return result

static func contains(districts:Array,p:Vector2,margin:float=0.)->bool:
	return MarshDistricts.contains(districts,p,margin)

func configure(districts:Array)->void:
	_districts.assign(districts)
	_soil=ShaderMaterial.new();_soil.shader=SOIL_SHADER;preload("res://world/missions/surface_relief.gd").bind_ground(_soil);_soil.set_shader_parameter("silt_tex",SILT_TEX);_soil.set_shader_parameter("mud_tex",MUD_TEX)
	for d in districts:_build(d)

func surface_at(world_pos:Vector2)->String:
	return "gravel" if contains(_districts,to_local(world_pos)) else ""

func _poly(parent:Node2D,points:PackedVector2Array,color:Color,z:int)->Polygon2D:
	var node:=Polygon2D.new();node.polygon=points;node.color=color;node.z_index=z;node.antialiased=true;node.material=_soil;parent.add_child(node);return node

# Feather natural erosion into the existing map ground instead of laying a
# sharply bounded uniform tan strip. The tiny one-time alpha mask is in
# world space, not a repeating texture or a per-frame CPU operation.
static func feather_ground(parent:Node2D,outline:PackedVector2Array,tint:Color,material:ShaderMaterial,z_index:int=-9)->void:
	const PIXEL:=5.0
	var bounds:=JungleMassifs.bounds(outline).grow(PIXEL*4.)
	var w:=maxi(3,ceili(bounds.size.x/PIXEL));var h:=maxi(3,ceili(bounds.size.y/PIXEL))
	var inside:=PackedByteArray();inside.resize(w*h)
	var din:=PackedFloat32Array();din.resize(w*h)
	var dout:=PackedFloat32Array();dout.resize(w*h)
	for y in h:
		for x in w:
			var idx:=y*w+x;var p:=bounds.position+Vector2(x+.5,y+.5)*PIXEL
			inside[idx]=1 if Geometry2D.is_point_in_polygon(p,outline) else 0
			din[idx]=1.e5 if inside[idx] else 0.;dout[idx]=0. if inside[idx] else 1.e5
	# Eight-neighbor chamfer distance. Linear mask sampling then yields a
	# continuous edge rather than a visibly tiled or polygonal stripe.
	for distance in [din,dout]:
		for y in h:
			for x in w:
				var i:=y*w+x;var value:float=distance[i]
				if x>0:value=minf(value,distance[i-1]+1.)
				if y>0:
					value=minf(value,distance[i-w]+1.)
					if x>0:value=minf(value,distance[i-w-1]+1.414)
					if x<w-1:value=minf(value,distance[i-w+1]+1.414)
				distance[i]=value
		for y in range(h-1,-1,-1):
			for x in range(w-1,-1,-1):
				var i:=y*w+x;var value:float=distance[i]
				if x<w-1:value=minf(value,distance[i+1]+1.)
				if y<h-1:
					value=minf(value,distance[i+w]+1.)
					if x>0:value=minf(value,distance[i+w-1]+1.414)
					if x<w-1:value=minf(value,distance[i+w+1]+1.414)
				distance[i]=value
	var mask:=Image.create(w,h,false,Image.FORMAT_RGBA8)
	for y in h:
		for x in w:
			var i:=y*w+x;var d:float=din[i] if inside[i] else -dout[i]
			var p:=bounds.position+Vector2(x,y)*PIXEL
			var drift:=sin(p.x*.095+cos(p.y*.062))* .42
			mask.set_pixel(x,y,Color(1,1,1,smoothstep(-1.7,3.3,d+drift)*.94))
	var ground:=Sprite2D.new();ground.name="ErodedRidgeSurface";ground.set_meta("ground_receiver",true);ground.texture=ImageTexture.create_from_image(mask);ground.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR;ground.centered=false;ground.position=bounds.position;ground.scale=Vector2.ONE*PIXEL;ground.modulate=tint;ground.z_index=z_index;ground.material=material;parent.add_child(ground)

func _texture(kind:String,pos:Vector2)->Texture2D:
	var path:=ART_ROOT+str(ART[kind])
	path=FOLIAGE_VARIANTS.prop_path(path,pos,0)
	if not _textures.has(path):
		if not ResourceLoader.exists(path):path=ART_ROOT+("approved_fern.png" if kind=="scrub" else "approved_stone.png")
		_textures[path]=load(path)
	return _textures[path] as Texture2D

func _build(d:Dictionary)->void:
	var holder:=Node2D.new();holder.name="LimestoneRidge_%d"%int(d.id);holder.y_sort_enabled=true;add_child(holder)
	feather_ground(holder,d.poly,Color(.57,.52,.39,.91),_soil)
	if not d.scree.is_empty():
		var scree_verts:=PackedVector2Array();var scree_colors:=PackedColorArray()
		var scree_color:=Color(.49,.46,.36,.62)
		var area:=Area2D.new();area.name="LooseScree";area.monitorable=false;area.add_to_group("rocky_scree")
		TerrainSurface.configure(area,"scree",.84)
		for debris in d.scree:
			var tris:=Geometry2D.triangulate_polygon(debris)
			for idx in tris:
				scree_verts.append(debris[idx]);scree_colors.append(scree_color)
			var collision:=CollisionPolygon2D.new();collision.polygon=debris;area.add_child(collision)
		if not scree_verts.is_empty():
			var mesh:=ArrayMesh.new();var arrays:=[];arrays.resize(Mesh.ARRAY_MAX)
			arrays[Mesh.ARRAY_VERTEX]=scree_verts;arrays[Mesh.ARRAY_COLOR]=scree_colors
			mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
			var mi:=MeshInstance2D.new();mi.name="ScreeMesh";mi.mesh=mesh;mi.z_index=-8;mi.material=_soil
			holder.add_child(mi)
		holder.add_child(area)
	for p in d.props:
		var tex:=_texture(p.kind,p.pos)
		if not tex:continue
		var art:=Sprite2D.new();art.texture=tex;art.position=p.pos;art.flip_h=bool(p.flip);art.scale=Vector2.ONE*float(p.width)/float(tex.get_width())
		art.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS;art.offset=Vector2(0,-float(tex.get_height())*.43);art.z_index=-4;holder.add_child(art)
		if bool(p.solid):
			var sh:=GameGroundShadow.attach(holder,art,"rock",-6)
			var cast:Polygon2D=sh.get("cast")
			if is_instance_valid(cast):
				var hull:=Geometry2D.convex_hull(cast.polygon)
				if hull.size()>3 and hull[0].is_equal_approx(hull[-1]):hull.remove_at(hull.size()-1)
				cast.polygon=hull;cast.set_meta("cast_profile",.19);GameGroundShadow.refresh_cast(cast)
		else:
			var contact:=GameGroundShadow.contact_only(holder,p.pos,float(p.width)*.58,5.,-7);contact.modulate.a=.46
