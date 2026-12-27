class_name RicePaddyFields
extends Node2D
# Deterministic independent terraces with authored rice plants,
# never placed over existing solid props, rivers or mission routes.
const MAX_DISTRICTS:=18
var _districts:Array[Dictionary]=[]
var _water_material:ShaderMaterial
var _soil_material:ShaderMaterial
var _plant_material:ShaderMaterial
const RICE_ATLAS_PATH:String="res://assets/missions/foliage/approved_rice_atlas.svg"
const RICE_SHADER:=preload("res://world/missions/paddy_plants.gdshader")
const MUD_TEX:=preload("res://assets/missions/terrain/mud.png")
const SILT_TEX:=preload("res://assets/missions/terrain/silt.png")
const WATER_TEX:=preload("res://assets/missions/terrain/river_water.png")
const PADDY_SOIL_SHADER:=preload("res://world/missions/paddy_soil.gdshader")
const PADDY_WATER_SHADER:=preload("res://world/missions/paddy_water.gdshader")
const EDGE_FERN:=preload("res://assets/missions/foliage/approved_fern.png")

func set_wind(dir: Vector2, strength: float, phase: float) -> void:
	if is_instance_valid(_plant_material):
		_plant_material.set_shader_parameter("wind_dir", dir)
		_plant_material.set_shader_parameter("wind_strength", strength)
		_plant_material.set_shader_parameter("wind_phase", phase)

static func _world_pos(local:Vector2,center:Vector2,angle:float)->Vector2:
	return center+local.rotated(angle)
static func _safe_world_point(plan:Dictionary,p:Vector2)->bool:
	if p.x<170. or p.y<170. or p.x>4630. or p.y>4630.:return false
	for c in [plan.landing_pos,plan.extract_pos]:
		if Vector2(c).distance_squared_to(p)<240.0*240.0:return false
	for st in plan.get("stations",[])+plan.get("side_objectives",[])+plan.get("trophies",[])+plan.get("trophy_sites",[]):
		var pos:Variant=st.get("pos",null)
		if pos is Vector2 and pos.distance_squared_to(p)<165.0*165.0:return false
	for pond in plan.get("ponds",[]):
		if p.distance_to(Vector2(pond.pos))<float(pond.get("radius",120.))*1.12+28.:return false
	if RiverGenerator.is_in_river_corridor(plan.rivers,p,48.):return false
	for line in plan.trails:
		for i in range(line.size()-1):
			if Geometry2D.get_closest_point_to_segment(p,line[i],line[i+1]).distance_squared_to(p)<90.*90.:return false
	return true
static func _safe_solid(plan:Dictionary,center:Vector2,half:Vector2,angle:float)->bool:
	for col in plan.get("chunk_colliders",[]):
		if bool(col.get("passable",false)):continue
		var m:Vector2=(Vector2(col.pos)-center).rotated(-angle)
		var nearest:=Vector2(clampf(m.x,-half.x,half.x),clampf(m.y,-half.y,half.y))
		var radius:=float(col.get("radius",60.))
		if str(col.get("type","circle"))=="box":radius=maxf(radius,Vector2(col.get("size",Vector2(80,40))).length()*.5)
		if m.distance_to(nearest)<radius+18.:return false
	return true
# Test whole trail segments against the expanded oriented bounds, not only
# the sample grid. Paddies never overlay a required road/bridge or its verge.
static func _safe_route(plan:Dictionary,center:Vector2,half:Vector2,angle:float)->bool:
	var h:=half+Vector2.ONE*72.
	var corners:=PackedVector2Array([Vector2(-h.x,-h.y),Vector2(h.x,-h.y),Vector2(h.x,h.y),Vector2(-h.x,h.y)])
	var bounds:=Rect2(-h,h*2.)
	for line in plan.trails:
		for i in range(line.size()-1):
			var a:Vector2=(line[i]-center).rotated(-angle);var b:Vector2=(line[i+1]-center).rotated(-angle)
			if bounds.has_point(a) or bounds.has_point(b):return false
			for j in 4:
				if Geometry2D.segment_intersects_segment(a,b,corners[j],corners[(j+1)%4])!=null:return false
	return true
static func _fit_rice(plan:Dictionary,center:Vector2,half:Vector2,angle:float)->int:
	if not _safe_solid(plan,center,half,angle) or not _safe_route(plan,center,half,angle):return -1
	var rice:=0
	for i in range(5):
		for j in range(3):
			var p:=_world_pos(Vector2(lerpf(-half.x,half.x,float(i)/4.),lerpf(-half.y,half.y,float(j)/2.)),center,angle)
			if not _safe_world_point(plan,p):return -1
			if MapNoise.sample_biome(plan.noise_data,p)==MapNoise.Biome.RICE_PADDY:rice+=1
	return rice if rice>=10 else -1

static func _bounds(d:Dictionary,margin:float)->PackedVector2Array:
	var h:=Vector2(d.half)+Vector2.ONE*margin
	var corners:=PackedVector2Array()
	for q in [Vector2(-h.x,-h.y),Vector2(h.x,-h.y),Vector2(h.x,h.y),Vector2(-h.x,h.y)]:
		corners.append(_world_pos(q,d.center,d.angle))
	return corners

static func generate(plan:Dictionary)->Array[Dictionary]:
	var rng:=RandomNumberGenerator.new();rng.seed=int(plan.seed)^0x3E5D11
	var candidates:Array[Dictionary]=[]
	var noise_data:Dictionary=plan.noise_data
	for y in range(270,4540,235):
		for x in range(270,4540,235):
			var center:=Vector2(x,y)+Vector2(rng.randf_range(-47,47),rng.randf_range(-47,47))
			if MapNoise.sample_biome(noise_data,center)!=MapNoise.Biome.RICE_PADDY:continue
			# Nearby plots are worked as one agricultural landscape. Their
			# approach follows the same regional contour, not independent
			# random 90-degree rotations of identical narrow rectangles.
			var region:=Vector2i(floori(center.x/920.),floori(center.y/920.))
			var orientation:=RandomNumberGenerator.new();orientation.seed=hash(Vector3i(region.x,region.y,int(plan.seed)))
			# Ground rows read horizontally from the fixed game camera.
			# Small shared contour variation keeps them organic; no 90-degree
			# swaps or rotated flat plant decals.
			var angle:float=orientation.randf_range(-.09,.09)+rng.randf_range(-.025,.025)
			var preferred:=Vector2(rng.randf_range(188,238),rng.randf_range(122,154))
			var half:=Vector2.ZERO
			var rice:=-1
			# Fit broad, shared terrace complexes wherever the geography
			# allows; gracefully fall back to a smaller farm on constrained
			# land, never over water, objects, routes or objectives.
			for factor in [1.0,.86,.73,.60]:
				var attempt:Vector2=preferred*float(factor)
				var result:=_fit_rice(plan,center,attempt,angle)
				if result>=0:
					half=attempt;rice=result;break
			if rice<0:continue
			candidates.append({"center":center,"half":half,"angle":angle,"score":float(rice)+half.x*half.y*.000065+rng.randf()*.3,"seed":rng.randi()})
	candidates.sort_custom(func(a:Dictionary,b:Dictionary)->bool:return float(a.score)>float(b.score))
	var districts:Array[Dictionary]=[]
	for c in candidates:
		var ok:=true
		var candidate_bounds:=_bounds(c,18.)
		for other in districts:
			if not Geometry2D.intersect_polygons(candidate_bounds,_bounds(other,18.)).is_empty():ok=false;break
		if not ok:continue
		districts.append(c)
		if districts.size()>=MAX_DISTRICTS:break
	return districts
static func contains_district(district:Dictionary,p:Vector2,margin:float=0.)->bool:
	var v:Vector2=(p-Vector2(district.center)).rotated(-float(district.angle));var h:=Vector2(district.half)+Vector2.ONE*margin
	return absf(v.x)<=h.x and absf(v.y)<=h.y
# Same polygon as the passable wet area, also usable on a network
# puppet whose local Area2D overlap may not be populated yet.
func is_flooded_at(world_pos:Vector2)->bool:
	var p:=to_local(world_pos)
	for i in _districts.size():
		if not contains_district(_districts[i],p,4.):continue
		var holder:=get_child(i) as Node2D
		for child in holder.get_children():
			if child is Area2D and child.is_in_group("rice_paddy_water"):
				var polygon:=child.get_child(0) as CollisionPolygon2D
				if Geometry2D.is_point_in_polygon(child.to_local(world_pos),polygon.polygon):return true
	return false

func configure(districts:Array)->void:
	_water_material=ShaderMaterial.new();_water_material.shader=PADDY_WATER_SHADER
	_water_material.set_shader_parameter("water_tex",WATER_TEX)
	_water_material.set_shader_parameter("mud_tex",MUD_TEX)
	_soil_material=ShaderMaterial.new();_soil_material.shader=PADDY_SOIL_SHADER;preload("res://world/missions/surface_relief.gd").bind_ground(_soil_material)
	_soil_material.set_shader_parameter("mud_tex",MUD_TEX)
	_soil_material.set_shader_parameter("silt_tex",SILT_TEX)
	_plant_material=ShaderMaterial.new();_plant_material.shader=RICE_SHADER
	_districts.assign(districts)
	for d in districts:_make_district(d)
func set_moonlight(value:float)->void:
	if _water_material:_water_material.set_shader_parameter("moonlight",clampf(value,0.,1.))

func _poly(parent:Node2D,points:PackedVector2Array,tint:Color)->Polygon2D:
	var poly:=Polygon2D.new();poly.polygon=points;poly.color=tint;parent.add_child(poly);return poly

# Feather the soil apron through a vertex-color ring instead of adding
# another sharply bounded rectangle to the natural terrain.
func _paint_apron(holder:Node2D,inner:PackedVector2Array,outer:PackedVector2Array)->void:
	var verts:=PackedVector2Array([Vector2.ZERO])
	verts.append_array(inner);verts.append_array(outer)
	var faces:Array[PackedInt32Array]=[]
	var colors:=PackedColorArray([Color(.43,.405,.245,.47)])
	for i in inner.size():colors.append(Color(.41,.405,.25,.32))
	for i in outer.size():colors.append(Color(.40,.39,.245,0.0))
	for i in inner.size():
		var n:=(i+1)%inner.size()
		faces.append(PackedInt32Array([0,1+i,1+n]))
		faces.append(PackedInt32Array([1+i,1+inner.size()+i,1+inner.size()+n,1+n]))
	var poly:=Polygon2D.new();poly.polygon=verts;poly.vertex_colors=colors;poly.polygons=faces;poly.material=_soil_material;holder.add_child(poly)

# Rice terraces follow a sequence of broad, slightly curved contour
# lines. Each shared line forms the same dry berm for the two adjacent
# fields. Width and center drift with the terrain, not a rectangular grid.
func _terrace_curves(h:Vector2,rows:int,rng:RandomNumberGenerator)->Array[PackedVector2Array]:
	var curves:Array[PackedVector2Array]=[]
	var phase:=rng.randf_range(-.6,.6)
	var skew:=rng.randf_range(-.16,.16)
	for r in range(rows+1):
		var t:=float(r)/rows
		var fullness:=.69+.30*sin(PI*t)
		var width:=h.x*fullness*rng.randf_range(.94,1.02)
		var center_x:=h.x*(sin(t*PI*1.35+phase)*.11+skew*(t-.5))
		var y_level:=lerpf(-h.y,h.y,t)
		var curve:=PackedVector2Array()
		for k in range(10):
			var u:=float(k)/9.
			var x:=center_x+lerpf(-width,width,u)
			var bend:=(sin(u*PI*1.14+phase)*h.y*.125+sin(u*TAU+phase*1.5)*h.y*.028)
			var py:=y_level+bend+rng.randf_range(-1.9,1.9)
			if r==0:py=maxf(-h.y,py)
			elif r==rows:py=minf(h.y,py)
			curve.append(Vector2(clampf(x,-h.x,h.x),py))
		curves.append(curve)
	return curves

func _ledge_outline(top:PackedVector2Array,bottom:PackedVector2Array)->PackedVector2Array:
	var poly:=top.duplicate()
	# Angular, terraced side banks taper into the following contour.
	var right_mid:=top[-1].lerp(bottom[-1],.48)+Vector2(4.,0)
	var left_mid:=top[0].lerp(bottom[0],.52)-Vector2(4.,0)
	poly.append(right_mid)
	for i in range(bottom.size()-1,-1,-1):poly.append(bottom[i])
	poly.append(left_mid)
	return poly

func _terrace_perimeter(curves:Array[PackedVector2Array])->PackedVector2Array:
	var outline:=curves[0].duplicate()
	for r in range(1,curves.size()):
		outline.append(curves[r-1][-1].lerp(curves[r][-1],.48)+Vector2(4.,0.))
		outline.append(curves[r][-1])
	for i in range(curves[-1].size()-2,-1,-1):outline.append(curves[-1][i])
	for r in range(curves.size()-1,0,-1):
		outline.append(curves[r][0].lerp(curves[r-1][0],.48)-Vector2(4.,0.))
		if r>1:outline.append(curves[r-1][0])
	return outline

func _rect_of(poly:PackedVector2Array)->Rect2:
	var rect:=Rect2(poly[0],Vector2.ZERO)
	for point in poly:rect=rect.expand(point)
	return rect

func _facet(verts:PackedVector2Array,colors:PackedColorArray,a:Vector2,b:Vector2,c:Vector2,tint:Color)->void:
	verts.append(a);verts.append(b);verts.append(c)
	colors.append(tint);colors.append(tint);colors.append(tint)

func _facet_gradient(verts:PackedVector2Array,colors:PackedColorArray,a:Vector2,b:Vector2,c:Vector2,ca:Color,cb:Color,cc:Color)->void:
	verts.append(a);verts.append(b);verts.append(c)
	colors.append(ca);colors.append(cb);colors.append(cc)

func _bank_mesh(holder:Node2D,verts:PackedVector2Array,colors:PackedColorArray)->void:
	if verts.is_empty():return
	var mesh:=ArrayMesh.new();var arrays:=[];arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX]=verts;arrays[Mesh.ARRAY_COLOR]=colors
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	var mi:=MeshInstance2D.new();mi.name="FacetedEarthBanks";mi.mesh=mesh;mi.material=_soil_material
	holder.add_child(mi)

func _make_district(d:Dictionary)->void:
	var rng:=RandomNumberGenerator.new();rng.seed=int(d.seed)
	var holder:=Node2D.new();holder.name="TerracedDistrict_%d"%get_child_count();holder.position=d.center;holder.rotation=d.angle;holder.z_index=-7;add_child(holder)
	var h:=Vector2(d.half)
	var rows:=3 if h.y>107. else 2
	var curves:=_terrace_curves(h,rows,rng)
	var perimeter:=_terrace_perimeter(curves)
	holder.set_meta("dry_crossing",curves[1][5])
	var apron:=PackedVector2Array()
	var outer_apron:=PackedVector2Array()
	for q in perimeter:
		var out:=q.normalized()
		apron.append(q+out*7.)
		outer_apron.append(q+out*23.)
	_paint_apron(holder,apron,outer_apron)
	var field_soil:=_poly(holder,perimeter,Color(.40,.39,.24,.22))
	field_soil.name="SharedTerraceEarth";field_soil.material=_soil_material
	var bank_vertices:=PackedVector2Array();var bank_colors:=PackedColorArray()
	var rim_vertices:=PackedVector2Array();var rim_colors:=PackedColorArray()
	var rim_color:=Color(.31,.33,.20,.46)
	var plant_positions:Array[Vector2]=[]
	var plant_scales:Array[float]=[]
	var plant_colors:Array[Color]=[]
	var plots:=0
	for r in rows:
		var outer:=_ledge_outline(curves[r],curves[r+1])
		var mid:=Vector2.ZERO
		for point in outer:mid+=point
		mid/=float(outer.size())
		var inset:=Geometry2D.offset_polygon(outer,-13.5,Geometry2D.JOIN_MITER)
		if inset.is_empty():continue
		var inner:PackedVector2Array=inset[0]
		if inner.size()<3:continue
		# Uneven water follows the contour ledge. Shared earth banks and
		# approved ground texture between terraces remain walkable.
		var rim:=Geometry2D.offset_polygon(inner,2.1,Geometry2D.JOIN_MITER)
		if not rim.is_empty():
			var rim_poly:PackedVector2Array=rim[0]
			for idx in Geometry2D.triangulate_polygon(rim_poly):
				rim_vertices.append(rim_poly[idx]);rim_colors.append(rim_color)
		var water_color:=Color(1.14,1.08,.96,1.).lerp(Color(1.02,1.09,.90,1.),rng.randf_range(.05,.65))
		var fill:=_poly(holder,inner,water_color)
		fill.name="FloodedPlot_%d"%plots;fill.material=_water_material
		# Naturally variable earthen shoulders fade into the same dry
		# ground rather than presenting a solid brown rectangular band.
		# Preserve the exact water polygon and the walkable berm width.
		var bank_sites:=PackedVector2Array()
		for i in inner.size():
			var a:=inner[i]
			var b:=inner[(i+1)%inner.size()]
			bank_sites.append(a)
			if a.distance_to(b)>32.:
				bank_sites.append(a.lerp(b,rng.randf_range(.33,.68)))
		var shoulders:=PackedVector2Array()
		var tints:=PackedColorArray()
		for i in bank_sites.size():
			var a:=bank_sites[i]
			var prev:=bank_sites[posmod(i-1,bank_sites.size())]
			var next:=bank_sites[(i+1)%bank_sites.size()]
			var outward:Vector2=(next-prev).normalized().orthogonal()
			if outward.dot(a-mid)<0.:outward=-outward
			var lit:=outward.rotated(float(d.angle)).dot(Vector2(-.52,-.85))
			var width:=lerpf(3.2,9.3,.5+.5*sin(float(i)*.83+float(r)*1.7))+rng.randf_range(-.6,.6)
			shoulders.append(a+outward*width)
			var tint:=Color("#7b7249").lerp(Color("#938756"),clampf(lit*.21+.10,0.,.38)) if lit>-.05 else Color("#615f3e").lerp(Color("#746949"),clampf(lit+.6,0.,.5))
			tint.a=lerpf(.43,.66,.5+.5*sin(float(i)*.54+float(r)))
			tints.append(tint)
		for i in bank_sites.size():
			var n:=(i+1)%bank_sites.size()
			var a:=bank_sites[i];var b:=bank_sites[n]
			var d1:=shoulders[i];var d2:=shoulders[n]
			var ca:=tints[i];var cb:=tints[n]
			var oa:=Color(ca.r,ca.g,ca.b,.035);var ob:=Color(cb.r,cb.g,cb.b,.035)
			_facet_gradient(bank_vertices,bank_colors,a,b,d1,ca,cb,oa)
			_facet_gradient(bank_vertices,bank_colors,b,d2,d1,cb,ob,oa)
		var area:=Area2D.new();area.name="RiceWater_%d"%plots;area.add_to_group("rice_paddy_water")
		var shape:=CollisionPolygon2D.new();shape.polygon=inner;area.add_child(shape)
		TerrainSurface.configure(area,"rice_paddy",.78);holder.add_child(area)
		plots+=1
		# Plantings remain horizontal relative to the camera. Each row
		# naturally terminates at the curved wet bank, so lengths are
		# uneven and no identical rectangular stamp is repeated.
		var box:=_rect_of(inner)
		var y:=box.position.y+7.
		var row:=0
		while y<box.end.y-4.:
			var x:=box.position.x+9.+(3.0 if row%2==1 else 0.)
			while x<box.end.x-6.:
				var p:=Vector2(x,y)+Vector2(rng.randf_range(-1.2,1.2),rng.randf_range(-.7,.7))
				if Geometry2D.is_point_in_polygon(p,inner) and rng.randf()>.04:
					plant_positions.append(p);plant_scales.append(rng.randf_range(.88,1.11))
					var g:=rng.randf_range(.84,1.08);plant_colors.append(Color(g,g,g*.95,1.0))
				x+=22.0
			y+=19.5;row+=1
	if not rim_vertices.is_empty():
		var rim_mesh:=ArrayMesh.new();var rim_arrays:=[];rim_arrays.resize(Mesh.ARRAY_MAX)
		rim_arrays[Mesh.ARRAY_VERTEX]=rim_vertices;rim_arrays[Mesh.ARRAY_COLOR]=rim_colors
		rim_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,rim_arrays)
		var rim_mi:=MeshInstance2D.new();rim_mi.name="TerraceRims";rim_mi.mesh=rim_mesh
		holder.add_child(rim_mi)
	_bank_mesh(holder,bank_vertices,bank_colors)
	var fern_verts:=PackedVector2Array()
	var fern_uvs:=PackedVector2Array()
	var fern_colors:=PackedColorArray()
	var fern_indices:=PackedInt32Array()
	var fw:=float(EDGE_FERN.get_width())
	var fh:=float(EDGE_FERN.get_height())
	var fern_max:=maxf(fw,fh)
	var fern_tint:=Color(.83,.88,.72,1.)
	var fern_offset:=Vector2(0.,-fh*.26)
	var fern_rot:=-float(d.angle)
	var fern_half:=Vector2(fw*.5,fh*.5)
	for i in range(5):
		var q:Vector2=perimeter[rng.randi_range(0,perimeter.size()-1)]
		var fpos:Vector2=q+q.normalized()*rng.randf_range(5.,14.)
		var fscale:float=rng.randf_range(11.,19.)/fern_max
		var xf:=Transform2D(fern_rot,fpos).scaled_local(Vector2.ONE*fscale)
		var base:=fern_verts.size()
		fern_verts.append(xf*(fern_offset+Vector2(-fern_half.x,-fern_half.y)))
		fern_verts.append(xf*(fern_offset+Vector2(fern_half.x,-fern_half.y)))
		fern_verts.append(xf*(fern_offset+Vector2(fern_half.x,fern_half.y)))
		fern_verts.append(xf*(fern_offset+Vector2(-fern_half.x,fern_half.y)))
		fern_uvs.append(Vector2(0.,0.));fern_uvs.append(Vector2(1.,0.));fern_uvs.append(Vector2(1.,1.));fern_uvs.append(Vector2(0.,1.))
		fern_colors.append(fern_tint);fern_colors.append(fern_tint);fern_colors.append(fern_tint);fern_colors.append(fern_tint)
		fern_indices.append(base);fern_indices.append(base+1);fern_indices.append(base+2)
		fern_indices.append(base);fern_indices.append(base+2);fern_indices.append(base+3)
	if not fern_verts.is_empty():
		var fern_mesh:=ArrayMesh.new();var fern_arrays:=[];fern_arrays.resize(Mesh.ARRAY_MAX)
		fern_arrays[Mesh.ARRAY_VERTEX]=fern_verts
		fern_arrays[Mesh.ARRAY_TEX_UV]=fern_uvs
		fern_arrays[Mesh.ARRAY_COLOR]=fern_colors
		fern_arrays[Mesh.ARRAY_INDEX]=fern_indices
		fern_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,fern_arrays)
		var fern_mi:=MeshInstance2D.new();fern_mi.name="EdgeFernsBatch";fern_mi.mesh=fern_mesh;fern_mi.texture=EDGE_FERN;fern_mi.z_index=1
		holder.add_child(fern_mi)
	var tex:=load(RICE_ATLAS_PATH) as Texture2D
	var mesh:=ArrayMesh.new();var arrays:=[];arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX]=PackedVector2Array([Vector2(-12.2,-23.9),Vector2(12.2,-23.9),Vector2(12.2,2),Vector2(-12.2,2)])
	arrays[Mesh.ARRAY_TEX_UV]=PackedVector2Array([Vector2(0,0),Vector2(1,0),Vector2(1,1),Vector2(0,1)])
	arrays[Mesh.ARRAY_INDEX]=PackedInt32Array([0,1,2,0,2,3]);mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	var mm:=MultiMesh.new();mm.transform_format=MultiMesh.TRANSFORM_2D;mm.use_colors=true;mm.use_custom_data=true;mm.mesh=mesh;mm.instance_count=plant_positions.size()
	for i in plant_positions.size():
		var xf:=Transform2D(-float(d.angle),plant_positions[i]).scaled_local(Vector2.ONE*plant_scales[i])
		mm.set_instance_transform_2d(i,xf);mm.set_instance_color(i,plant_colors[i])
		var variant:=rng.randi_range(0,3)
		mm.set_instance_custom_data(i,Color(float(variant%2),0. if variant<2 else 1.,rng.randf(),1.))
	var mmi:=MultiMeshInstance2D.new();mmi.multimesh=mm;mmi.texture=tex;mmi.material=_plant_material;mmi.z_index=1;holder.add_child(mmi)
	holder.set_meta("rice_plant_count",plant_positions.size());holder.set_meta("plot_count",plots)
