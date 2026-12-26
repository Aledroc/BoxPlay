class_name RiverMargins
extends Node2D
## Alluvial banks follow the measured variable-width procedural river.
## Broken sand bars and wet sediment shelves appear in selected bends;
## actual deep-water collision and all river/road crossings stay intact.
const MATERIAL_SHADER:=preload("res://world/missions/river_margin.gdshader")
const SILT_TEX:=preload("res://assets/missions/terrain/silt.png")
const MUD_TEX:=preload("res://assets/missions/terrain/mud.png")
const ART_ROOT:="res://assets/missions/foliage/"
const ASSETS:Dictionary={"reeds":"marsh_rush.png","sedge":"marsh_cattail.png","pebbles":"rocky_slab.png","stone":"approved_stone.png","drift":"marsh_log.png","shore_scrub":"rocky_scrub.png","fern":"approved_fern.png"}
var _margins:Array[Dictionary]=[]
var _soil:ShaderMaterial
var _wet:ShaderMaterial
var _textures:Dictionary={}

static func _safe_point(plan:Dictionary,river:Dictionary,p:Vector2,margin:float)->bool:
	if p.x<70. or p.y<70. or p.x>4730. or p.y>4730.:return false
	for f in river.fords:
		var cross:=RiverGenerator.crossing_polygon(f,margin+32.)
		if JungleMassifs.bounds(cross).grow(4.).has_point(p) and Geometry2D.is_point_in_polygon(p,cross):return false
		if p.distance_to(f.pos)<100.+margin:return false
	for path in plan.trails:
		for i in range(path.size()-1):
			if Geometry2D.get_closest_point_to_segment(p,path[i],path[i+1]).distance_to(p)<84.+margin:return false
	for c in [plan.landing_pos,plan.extract_pos]:
		if p.distance_to(c)<220.+margin:return false
	for st in plan.get("stations",[])+plan.get("side_objectives",[])+plan.get("trophies",[])+plan.get("trophy_sites",[]):
		if st.get("pos",null) is Vector2 and p.distance_to(st.pos)<155.+margin:return false
	for grove in plan.jungle_massifs:
		if Rect2(grove.bounds).grow(margin).has_point(p) and JungleMassifs.point_distance(p,grove.poly)<margin:return false
	for rice in plan.rice_paddies:
		if RicePaddyFields.contains_district(rice,p,margin):return false
	if MarshDistricts.contains(plan.marsh_districts,p,margin) or RockyDistricts.contains(plan.rocky_districts,p,margin):return false
	for pond in plan.ponds:
		if p.distance_to(pond.pos)<float(pond.radius)*1.12+margin:return false
	return true

static func _samples(river:Dictionary)->Array[Dictionary]:
	var points:PackedVector2Array=river.points;var out:Array[Dictionary]=[];var step:=24.;var next_at:=step;var travelled:=0.
	for i in range(points.size()-1):
		var a:=points[i];var b:=points[i+1];var l:=a.distance_to(b)
		if l<.01:continue
		while next_at<=travelled+l:
			var t:=clampf((next_at-travelled)/l,0.,1.);var p:=a.lerp(b,t)
			var na:Vector2=(points[mini(i+1,points.size()-1)]-points[maxi(i-1,0)]).normalized().orthogonal()
			var nb:Vector2=(points[mini(i+2,points.size()-1)]-points[i]).normalized().orthogonal()
			var normal:=na.lerp(nb,t).normalized();var width:=RiverGenerator.width_at(river,i,t);var bank:=RiverGenerator.visible_bank_half_width(river,i,t)
			var water:=width*(float(river.width)+18.)/(2.*maxf(1.,float(river.width)))
			out.append({"pos":p,"normal":normal,"width":width,"bank":bank,"water":water,"distance":next_at})
			next_at+=step
		travelled+=l
	return out

static func _ribbon(a:PackedVector2Array,b:PackedVector2Array)->PackedVector2Array:
	var poly:=a.duplicate()
	for i in range(b.size()-1,-1,-1):poly.append(b[i])
	return poly

static func _fit(plan:Dictionary,river:Dictionary,points:Array,side:float,rng:RandomNumberGenerator)->Dictionary:
	var inner:=PackedVector2Array();var wet_outer:=PackedVector2Array();var outer:=PackedVector2Array();var shallow:=PackedVector2Array();var shallow_outer:=PackedVector2Array()
	var phase:=rng.randf_range(0.,TAU);var max_extra:=rng.randf_range(43.,98.);var count:=points.size()
	for i in count:
		var s:Dictionary=points[i];var p:Vector2=s.pos;var n:Vector2=s.normal*side
		var t:=float(i)/maxf(1.,float(count-1));var bloom:=pow(sin(PI*t),.78)
		if float(s.width)<46.:return {}
		var inset:=maxf(float(s.width)*.40,float(s.water)-5.)
		var edge:=float(s.water)+8.+bloom*lerpf(12.,27.,.5+.5*sin(t*5.1+phase))
		var rim:=maxf(edge+5.,float(s.bank)+5.+bloom*(max_extra+sin(t*8.+phase)*10.))
		var near:=p+n*inset;var wet:=p+n*edge;var far:=p+n*rim
		if not _safe_point(plan,river,near,5.) or not _safe_point(plan,river,wet,6.) or not _safe_point(plan,river,far,10.):return {}
		# The deposit may not cross another portion of a meander or any
		# neighbouring river; the visible water geometry itself is unchanged.
		if RiverGenerator.is_in_river_corridor(plan.rivers,far,3.):return {}
		inner.append(near);wet_outer.append(wet);outer.append(far);shallow.append(p+n*maxf(float(s.width)*.43,float(s.water)-4.));shallow_outer.append(p+n*(float(s.water)+5.))
	var poly:=_ribbon(inner,outer);var wet_poly:=_ribbon(inner,wet_outer);var shallow_poly:=_ribbon(shallow,shallow_outer)
	if poly.size()<6 or Geometry2D.triangulate_polygon(poly).is_empty() or Geometry2D.triangulate_polygon(wet_poly).is_empty() or JungleMassifs.area(poly)<3000.:return {}
	# Check the complete new bank polygon against existing crossings, not
	# just sampled centers. No sand/slowdown/props can reach a bridge deck.
	var bounds:=JungleMassifs.bounds(poly)
	for f in river.fords:
		var cross:=RiverGenerator.crossing_polygon(f,20.)
		if bounds.intersects(JungleMassifs.bounds(cross)) and not Geometry2D.intersect_polygons(poly,cross).is_empty():return {}
	return {"poly":poly,"wet":wet_poly,"shallow":shallow_poly,"outer":outer,"inner":inner,"bounds":JungleMassifs.bounds(poly),"side":side,"seed":rng.randi()}

static func _decorate(plan:Dictionary,river:Dictionary,d:Dictionary,rng:RandomNumberGenerator)->void:
	var plants:Array[Dictionary]=[];var blockers:Array[Dictionary]=[]
	var inner:PackedVector2Array=d.inner;var outer:PackedVector2Array=d.outer
	for i in range(1,outer.size()-1):
		var inside:Vector2=inner[i];var dry:Vector2=outer[i];var outward:Vector2=(dry-inside).normalized();var tangent:=outward.orthogonal()
		if i%2==0 and rng.randf()<.79:
			var p:=inside.lerp(dry,rng.randf_range(.27,.58))+tangent*rng.randf_range(-8.,8.)
			if _safe_point(plan,river,p,6.) and not MarshDistricts._near_existing(plan,p,6.):
				plants.append({"kind":"reeds" if i%4==0 else "sedge","pos":p,"width":rng.randf_range(23.,37.),"flip":rng.randf()<.5,"solid":false})
				var q:=p+outward*rng.randf_range(8.,14.)+tangent*rng.randf_range(8.,16.)
				if _safe_point(plan,river,q,6.) and Geometry2D.is_point_in_polygon(q,d.poly):plants.append({"kind":"reeds","pos":q,"width":rng.randf_range(14.,21.),"flip":rng.randf()<.5,"solid":false})
		if i%3==1:
			var p:=inside.lerp(dry,rng.randf_range(.55,.83))
			if _safe_point(plan,river,p,7.) and not MarshDistricts._near_existing(plan,p,8.):plants.append({"kind":"pebbles","pos":p,"width":rng.randf_range(15.,29.),"flip":rng.randf()<.5,"solid":false})
		if i%5==1 and rng.randf()<.62:
			var p:=inside.lerp(dry,.84)
			if _safe_point(plan,river,p,10.) and not MarshDistricts._near_existing(plan,p,12.):plants.append({"kind":"shore_scrub","pos":p,"width":rng.randf_range(25.,38.),"flip":rng.randf()<.5,"solid":false})
	# One occasional weathered drift log per broad dry deposit. Its small
	# cover footprint is placed away from the wading edge and every route.
	if outer.size()>=7 and rng.randf()<.52:
		var i:=outer.size()/2;var pos:Vector2=inner[i].lerp(outer[i],.78)
		var width:=rng.randf_range(54.,68.)
		if pos.distance_to(inner[i])>36. and _safe_point(plan,river,pos,25.) and not MarshDistricts._near_existing(plan,pos,25.):
			plants.append({"kind":"drift","pos":pos,"width":width,"flip":rng.randf()<.5,"solid":true})
			blockers.append({"type":"box","kind":"shore_driftwood","pos":pos,"size":Vector2(width*.70,width*.23),"radius":width*.29,"rot":0.,"passable":false})
	d.plants=plants;d.blockers=blockers

static func generate(plan:Dictionary)->Array[Dictionary]:
	var rng:=RandomNumberGenerator.new();rng.seed=int(plan.seed)^0x53484F52
	var margins:Array[Dictionary]=[]
	for ri in plan.rivers.size():
		var river:Dictionary=plan.rivers[ri];var samples:=_samples(river)
		for side in [-1.,1.]:
			var at:=2+rng.randi_range(0,3)
			while at<samples.size()-5:
				var size:=rng.randi_range(7,13);var chosen:Dictionary={}
				for trial in [size,8,6]:
					var end:=mini(samples.size()-2,at+int(trial))
					if end-at<5:continue
					chosen=_fit(plan,river,samples.slice(at,end),side,rng)
					if not chosen.is_empty():break
				if not chosen.is_empty():
					var valid:=true
					for other in margins:
						if Rect2(other.bounds).grow(5.).intersects(chosen.bounds) and not Geometry2D.intersect_polygons(other.poly,chosen.poly).is_empty():valid=false;break
					if valid:
						chosen.id=margins.size();chosen.river=ri;_decorate(plan,river,chosen,rng);margins.append(chosen);at+=size+rng.randi_range(2,5);continue
				at+=4
	return margins

static func contains(margins:Array,p:Vector2,margin:float=0.)->bool:
	return MarshDistricts.contains(margins,p,margin)

func surface_at(world_pos:Vector2)->String:
	var p:=to_local(world_pos)
	for d in _margins:
		if Rect2(d.bounds).has_point(p) and Geometry2D.is_point_in_polygon(p,d.poly):
			if Geometry2D.is_point_in_polygon(p,d.shallow):return "water"
			return "gravel"
	return ""

func configure(margins:Array)->void:
	_margins.assign(margins)
	_soil=ShaderMaterial.new();_soil.shader=MATERIAL_SHADER;preload("res://world/missions/surface_relief.gd").bind_ground(_soil);_soil.set_shader_parameter("silt_tex",SILT_TEX);_soil.set_shader_parameter("mud_tex",MUD_TEX)
	_wet=_soil.duplicate() as ShaderMaterial;_wet.set_shader_parameter("wetness",1.)
	for d in margins:_build(d)

func set_moonlight(value:float)->void:
	if _wet:_wet.set_shader_parameter("moonlight",clampf(value,0.,1.))

func _texture(kind:String)->Texture2D:
	if not _textures.has(kind):_textures[kind]=load(ART_ROOT+str(ASSETS[kind]))
	return _textures[kind] as Texture2D

func _build(d:Dictionary)->void:
	var holder:=Node2D.new();holder.name="AlluvialBank_%d"%int(d.id);holder.y_sort_enabled=true;add_child(holder)
	RockyDistricts.feather_ground(holder,d.poly,Color(.65,.55,.365,.81),_soil,-9)
	RockyDistricts.feather_ground(holder,d.wet,Color(.46,.43,.30,.68),_wet,-7)
	var area:=Area2D.new();area.name="WetSilt";area.add_to_group("river_margin_wet");var collision:=CollisionPolygon2D.new();collision.polygon=d.wet;area.add_child(collision);TerrainSurface.configure(area,"shore_silt",.86);holder.add_child(area)
	for item in d.plants:
		var tex:=_texture(item.kind)
		if not tex:continue
		var art:=Sprite2D.new();art.texture=tex;art.position=item.pos;art.flip_h=bool(item.flip);art.scale=Vector2.ONE*float(item.width)/float(tex.get_width())
		art.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS;art.offset=Vector2(0,-float(tex.get_height())*.43);art.z_index=-4
		if item.kind in ["drift","pebbles","reeds","shore_scrub"]:art.modulate=Color(1.05,1.02,.92)
		holder.add_child(art)
		if bool(item.solid):
			var sh:=GameGroundShadow.attach(holder,art,"log",-6);var cast:Polygon2D=sh.get("cast")
			if is_instance_valid(cast):
				var hull:=Geometry2D.convex_hull(cast.polygon)
				if hull.size()>3 and hull[0].is_equal_approx(hull[-1]):hull.remove_at(hull.size()-1)
				cast.polygon=hull;cast.set_meta("cast_profile",.19);GameGroundShadow.refresh_cast(cast)
		elif item.kind!="pebbles":
			var contact:=GameGroundShadow.contact_only(holder,item.pos,float(item.width)*.52,5.,-7);contact.modulate.a=.38
