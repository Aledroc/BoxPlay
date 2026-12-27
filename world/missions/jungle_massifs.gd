class_name JungleMassifs
extends RefCounted

const GRID:=164.0
const MAX_INTERIOR:=76
const ROAD_CLEARANCE:=88.0
const SECTION_SIZE:=48.0
const BUSHES:Array[String]=["small_bush","bush_ginger","bush_branching","bush_taro","bush_pandanus"]
const TREES:Array[String]=["palm_grove","tree_banyan","tree_dipterocarp","tree_banana","tree_mangrove","tree_leaning"]
const VINES:Array[String]=["vine_ground","vine_loop","vine_drape"]

static func bounds(poly:PackedVector2Array)->Rect2:
	var rect:=Rect2(poly[0],Vector2.ZERO)
	for p in poly:rect=rect.expand(p)
	return rect

static func area(poly:PackedVector2Array)->float:
	var sum:=0.
	for i in poly.size():sum+=poly[i].cross(poly[(i+1)%poly.size()])
	return absf(sum)*.5

static func edge_distance(p:Vector2,poly:PackedVector2Array)->float:
	var n:=poly.size()
	if n==0:return INF
	var near_sq:=INF
	var prev:=poly[n-1]
	for i in n:
		var curr:=poly[i]
		var q:=Geometry2D.get_closest_point_to_segment(p,prev,curr)
		var d_sq:=p.distance_squared_to(q)
		if d_sq<near_sq:near_sq=d_sq
		prev=curr
	return sqrt(near_sq)

static func point_distance(p:Vector2,poly:PackedVector2Array)->float:
	return 0. if Geometry2D.is_point_in_polygon(p,poly) else edge_distance(p,poly)

static func _segment(a:Vector2,b:Vector2,radius:float)->Dictionary:
	return {"a":a,"b":b,"r":radius,"bounds":Rect2(a,Vector2.ZERO).expand(b).grow(radius)}

static func corridors(plan:Dictionary)->Array[Dictionary]:
	var segs:Array[Dictionary]=[]
	for road in plan.get("trails",[]):
		for i in range(road.size()-1):segs.append(_segment(road[i],road[i+1],ROAD_CLEARANCE))
	for river in plan.get("rivers",[]):
		var points:PackedVector2Array=river.get("points",PackedVector2Array())
		for i in range(points.size()-1):
			var radius:=maxf(RiverGenerator.width_at(river,i),RiverGenerator.width_at(river,i+1))*.5+49.
			segs.append(_segment(points[i],points[i+1],radius))
	return segs

static func corridor_clear(poly:PackedVector2Array,rect:Rect2,segs:Array[Dictionary])->bool:
	for s in segs:
		if not rect.intersects(s.bounds):continue
		var a:Vector2=s.a;var b:Vector2=s.b;var radius:float=s.r
		if point_distance(a,poly)<radius or point_distance(b,poly)<radius:return false
		for i in poly.size():
			var p:=poly[i];var q:=poly[(i+1)%poly.size()]
			if Geometry2D.segment_intersects_segment(a,b,p,q)!=null:return false
			if Geometry2D.get_closest_point_to_segment(p,a,b).distance_to(p)<radius:return false
	return true

static func _transform(poly:PackedVector2Array,center:Vector2,angle:float)->PackedVector2Array:
	var world:=PackedVector2Array()
	for q in poly:world.append(center+q.rotated(angle))
	return world

static func _shape(half:Vector2,rng:RandomNumberGenerator)->PackedVector2Array:
	var outline:=PackedVector2Array()
	var offset:=rng.randf_range(0,TAU)
	var lobe:=rng.randf_range(0,TAU)
	for i in 16:
		var t:=TAU*float(i)/16.
		var r:=.87+.15*sin(t*3.+lobe)+.08*sin(t*5.+offset)+rng.randf_range(-.035,.035)
		outline.append(Vector2(cos(t)*half.x,sin(t)*half.y)*r)
	return outline

static func _clip_box(x0:float,x1:float,h:float)->PackedVector2Array:
	return PackedVector2Array([Vector2(x0,-h),Vector2(x1,-h),Vector2(x1,h),Vector2(x0,h)])

# Every interior grove is a collection of small adjacent removable
# foliage cells. The outer border remains one uncuttable footprint.
static func _make_sections(grove:Dictionary,start:int)->Array[Dictionary]:
	var poly:PackedVector2Array=grove.local
	var box:=bounds(poly)
	var sections:Array[Dictionary]=[]
	var ix:=0
	var y:=floorf(box.position.y/SECTION_SIZE)*SECTION_SIZE
	while y<box.end.y:
		var x:=floorf(box.position.x/SECTION_SIZE)*SECTION_SIZE
		while x<box.end.x:
			var rect:=PackedVector2Array([Vector2(x,y),Vector2(x+SECTION_SIZE,y),Vector2(x+SECTION_SIZE,y+SECTION_SIZE),Vector2(x,y+SECTION_SIZE)])
			var clipped:=Geometry2D.intersect_polygons(poly,rect)
			for local in clipped:
				if local.size()<3 or area(local)<2.:continue
				var world:=_transform(local,grove.center,grove.angle)
				var center:=bounds(world).get_center()
				sections.append({"id":start+ix,"polygon":world,"center":center,"solid":true,"grove":int(grove.id)})
				ix+=1
			x+=SECTION_SIZE
		y+=SECTION_SIZE
	return sections

static func _section_at(m:Dictionary,p:Vector2)->int:
	for sec in m.get("sections",[]):
		var box:=bounds(sec.polygon)
		if box.grow(.2).has_point(p) and (Geometry2D.is_point_in_polygon(p,sec.polygon) or edge_distance(p,sec.polygon)<.3):return int(sec.id)
	return -1

static func section_count(massifs:Array)->int:
	var count:=0
	for m in massifs:count+=m.get("sections",[]).size()
	return count

static func _fit(plan:Dictionary,local:PackedVector2Array,center:Vector2,angle:float,segs:Array[Dictionary],keepouts:Array[Dictionary])->bool:
	var poly:=_transform(local,center,angle)
	var rect:=bounds(poly)
	if rect.position.x<90. or rect.position.y<90. or rect.end.x>4710. or rect.end.y>4710.:return false
	var jungle:=1
	var total:=1
	for i in range(0,local.size(),2):
		var p:=center+local[i].rotated(angle)*.76
		total+=1
		var b:=MapNoise.sample_biome(plan.noise_data,p)
		if b==MapNoise.Biome.JUNGLE:jungle+=1
	if jungle<ceili(total*.56):return false
	for exclusion in keepouts:
		if not rect.intersects(exclusion.bounds):continue
		if point_distance(exclusion.pos,poly)<float(exclusion.r):return false
	if not corridor_clear(poly,rect,segs):return false
	for rice in plan.get("rice_paddies",[]):
		var plot:=RicePaddyFields._bounds(rice,27.)
		if rect.intersects(bounds(plot)) and not Geometry2D.intersect_polygons(poly,plot).is_empty():return false
	# Existing solid vegetation can naturally be inside the connected
	# thicket. The original colliders remain and the nav bake unions their
	# outlines; only a gate's new playable crossing must stay clear.
	return true

static func _exclusion(p:Vector2,radius:float)->Dictionary:
	return {"pos":p,"r":radius,"bounds":Rect2(p-Vector2.ONE*radius,Vector2.ONE*radius*2.)}

static func _keepouts(plan:Dictionary)->Array[Dictionary]:
	var out:Array[Dictionary]=[]
	for pos in [Vector2(plan.landing_pos),Vector2(plan.extract_pos)]:out.append(_exclusion(pos,220.))
	for st in plan.get("stations",[])+plan.get("side_objectives",[])+plan.get("trophies",[])+plan.get("trophy_sites",[]):
		if st.get("pos",null) is Vector2:out.append(_exclusion(st.pos,175.))
	for clearing in plan.get("clearings",[]):
		if clearing is Vector2:out.append(_exclusion(clearing,170.))
	for pond in plan.get("ponds",[]):
		out.append(_exclusion(pond.pos,float(pond.get("radius",120.))*1.18+48.))
	return out

static func _far_from_selected(poly:PackedVector2Array,rect:Rect2,existing:Array[Dictionary])->bool:
	for m in existing:
		var b:Rect2=m.bounds
		if not rect.grow(34.).intersects(b):continue
		var other:PackedVector2Array=m.poly
		if not Geometry2D.intersect_polygons(poly,other).is_empty():return false
		for p in poly:
			if point_distance(p,other)<34.:return false
		for p in other:
			if point_distance(p,poly)<34.:return false
	return true

static func _gate_clear(plan:Dictionary,gate:PackedVector2Array)->bool:
	var rect:=bounds(gate)
	for col in plan.get("chunk_colliders",[]):
		if bool(col.get("passable",false)):continue
		var p:=Vector2(col.pos)
		var radius:=float(col.get("radius",45.))
		if str(col.get("type","circle"))=="box":radius=Vector2(col.get("size",Vector2(80,40))).length()*.5
		if rect.grow(radius+15.).has_point(p) and point_distance(p,gate)<radius+15.:return false
	return true

static func _border_fit(plan:Dictionary,poly:PackedVector2Array,segs:Array[Dictionary],keepouts:Array[Dictionary])->bool:
	if poly.size()<3 or area(poly)<1500.:return false
	var rect:=bounds(poly)
	for e in keepouts:
		if rect.intersects(e.bounds) and point_distance(e.pos,poly)<float(e.r):return false
	if not corridor_clear(poly,rect,segs):return false
	for rice in plan.get("rice_paddies",[]):
		var r:=RicePaddyFields._bounds(rice,24.)
		if rect.intersects(bounds(r)) and not Geometry2D.intersect_polygons(poly,r).is_empty():return false
	return true

static func _border_massifs(plan:Dictionary,segs:Array[Dictionary],keepouts:Array[Dictionary])->Array[Dictionary]:
	var rng:=RandomNumberGenerator.new();rng.seed=int(plan.seed)^0x179E2A
	var result:Array[Dictionary]=[]
	var map_poly:=PackedVector2Array([Vector2(2,2),Vector2(4798,2),Vector2(4798,4798),Vector2(2,4798)])
	# Dense natural belt on each map edge. Overlapping neighbouring
	# silhouettes are intentional; navigation union preserves river
	# mouths and all reserved approaches. No border sector can be cut.
	for side in 4:
		for along in range(65,4800,192):
			var dep:=rng.randf_range(91.,126.)
			var shift:=clampf(float(along)+rng.randf_range(-18.,18.),40.,4760.)
			var angle:=0. if side%2==0 else PI*.5
			var center:=Vector2(shift,dep) if side==0 else Vector2(4800.-dep,shift) if side==1 else Vector2(shift,4800.-dep) if side==2 else Vector2(dep,shift)
			var h:=Vector2(rng.randf_range(134.,175.),rng.randf_range(115.,152.))
			var added:=false
			for factor in [1.0,.76,.53]:
				var half:=h*float(factor)
				var local:=_shape(half,rng)
				var clipped:=Geometry2D.intersect_polygons(_transform(local,center,angle),map_poly)
				if clipped.size()!=1 or not _border_fit(plan,clipped[0],segs,keepouts):continue
				var poly:PackedVector2Array=clipped[0]
				var actual_local:=PackedVector2Array()
				for q in poly:actual_local.append((q-center).rotated(-angle))
				result.append({"center":center,"half":half,"angle":angle,"poly":poly,"local":actual_local,"bounds":bounds(poly),"area":area(poly),"seed":rng.randi(),"id":result.size(),"permanent":[poly],"gate":PackedVector2Array(),"border":true})
				added=true;break
			if not added:
				# A shallow fringe still covers the outer edge wherever a
				# deeper massif would approach a landing/road too closely.
				# Real river mouths remain naturally open.
				var shallow_center:=Vector2(shift,38.) if side==0 else Vector2(4762.,shift) if side==1 else Vector2(shift,4762.) if side==2 else Vector2(38.,shift)
				var fringe:=Vector2(105.,65.)
				var raw:=_shape(fringe,rng)
				var clipped:=Geometry2D.intersect_polygons(_transform(raw,shallow_center,angle),map_poly)
				if clipped.size()!=1 or not _border_fit(plan,clipped[0],segs,keepouts):continue
				var poly:PackedVector2Array=clipped[0]
				var actual_local:=PackedVector2Array()
				for q in poly:actual_local.append((q-shallow_center).rotated(-angle))
				result.append({"center":shallow_center,"half":fringe,"angle":angle,"poly":poly,"local":actual_local,"bounds":bounds(poly),"area":area(poly),"seed":rng.randi(),"id":result.size(),"permanent":[poly],"gate":PackedVector2Array(),"border":true})
	# Close residual gaps between the organic lobes. This second shallow
	# fringe never obstructs a river mouth or required route.
	for side in 4:
		for along in range(25,4800,80):
			var p:=Vector2(along,42) if side==0 else Vector2(4758,along) if side==1 else Vector2(along,4758) if side==2 else Vector2(42,along)
			if contains(result,p) or RiverGenerator.is_in_river_corridor(plan.rivers,p,25.):continue
			var angle:=0. if side%2==0 else PI*.5
			var half:=Vector2(rng.randf_range(70.,102.),rng.randf_range(65.,88.))
			var local:=_shape(half,rng)
			var clipped:=Geometry2D.intersect_polygons(_transform(local,p,angle),map_poly)
			if clipped.size()!=1 or not _border_fit(plan,clipped[0],segs,keepouts):continue
			var poly:PackedVector2Array=clipped[0]
			var actual_local:=PackedVector2Array()
			for q in poly:actual_local.append((q-p).rotated(-angle))
			result.append({"center":p,"half":half,"angle":angle,"poly":poly,"local":actual_local,"bounds":bounds(poly),"area":area(poly),"seed":rng.randi(),"id":result.size(),"permanent":[poly],"gate":PackedVector2Array(),"border":true})
	return result

static func generate(plan:Dictionary)->Array[Dictionary]:
	var rng:=RandomNumberGenerator.new();rng.seed=int(plan.seed)^0x4A7E9F
	var segs:=corridors(plan)
	var keepouts:=_keepouts(plan)
	var candidates:Array[Dictionary]=[]
	for y in range(170,4650,int(GRID)):
		for x in range(170,4650,int(GRID)):
			var center:=Vector2(x,y)+Vector2(rng.randf_range(-38,38),rng.randf_range(-38,38))
			var biome:=MapNoise.sample_biome(plan.noise_data,center)
			if biome!=MapNoise.Biome.JUNGLE:continue
			var preferred:=Vector2(rng.randf_range(149.,225.),rng.randf_range(105.,168.))
			var angle:=rng.randf_range(-PI,PI)
			for factor in [1.0,.82,.67,.55]:
				var half:=preferred*float(factor)
				var local:=_shape(half,rng)
				if not _fit(plan,local,center,angle,segs,keepouts):continue
				var poly:=_transform(local,center,angle)
				var a:=area(poly)
				candidates.append({"center":center,"half":half,"angle":angle,"poly":poly,"local":local,"bounds":bounds(poly),"area":a,"seed":rng.randi(),"score":a+rng.randf_range(0,6000.)})
				break
	candidates.sort_custom(func(a:Dictionary,b:Dictionary)->bool:return float(a.score)>float(b.score))
	var chosen:Array[Dictionary]=_border_massifs(plan,segs,keepouts)
	var interior_count:=0
	for m in candidates:
		if not _far_from_selected(m.poly,m.bounds,chosen):continue
		m.id=chosen.size()
		m.border=false
		m.permanent=[]
		m.gate=PackedVector2Array()
		m.sections=_make_sections(m,section_count(chosen))
		chosen.append(m)
		interior_count+=1
		if interior_count>=MAX_INTERIOR:break
	return chosen

# Dense vegetation uses the existing approved art classes. Position and
# material assignments are deterministic and reused by the foliage batch.
static func contains(massifs:Array,pos:Vector2)->bool:
	for m in massifs:
		if Rect2(m.bounds).has_point(pos) and Geometry2D.is_point_in_polygon(pos,m.poly):return true
	return false

static func plants(massifs:Array)->Array[Dictionary]:
	var result:Array[Dictionary]=[]
	var occupied:Dictionary={}
	var total_area:=0.
	for m in massifs:total_area+=float(m.area)
	# Budget is shared with the existing instanced grass/understory; broad
	# independent trees add canopy without multiplying little bushes.
	var spacing:=clampf(sqrt(total_area/3750.),29.,46.)
	for m in massifs:
		var rng:=RandomNumberGenerator.new();rng.seed=int(m.seed)^0x3506E8
		var h:=Vector2(m.half)
		var local:PackedVector2Array=m.local
		var border:=bool(m.border)
		var tree_positions:Array[Vector2]=[]
		var grove_type:=rng.randi_range(0,TREES.size()-1)
		var tree_count:=clampi(roundi(float(m.area)/14800.),1,8)
		for i in tree_count*3:
			if tree_positions.size()>=tree_count:break
			var p:=Vector2(rng.randf_range(-h.x*.76,h.x*.76),rng.randf_range(-h.y*.74,h.y*.74))
			if not Geometry2D.is_point_in_polygon(p,local) or edge_distance(p,local)<25.:continue
			var world:Vector2=Vector2(m.center)+p.rotated(float(m.angle))
			var too_close:=false
			for q in tree_positions:
				if q.distance_squared_to(world)<68.*68.:too_close=true;break
			if too_close:continue
			var key:=Vector2i(floori(world.x/18.),floori(world.y/18.))
			if occupied.has(key):continue
			occupied[key]=true;tree_positions.append(world)
			var kind:String=TREES[(grove_type+rng.randi_range(0,2))%TREES.size()]
			var scale:=rng.randf_range(.85,1.14)
			result.append({"pos":world,"kind":kind,"scale":scale,"gate":-1,"tree":true,"border":border})
			if rng.randf()<.44:
				var vine_kind:String=VINES[rng.randi_range(1,2)]
				result.append({"pos":world+Vector2(rng.randf_range(-12.,12.),-rng.randf_range(42.,65.)*scale),"kind":vine_kind,"scale":rng.randf_range(.68,.92)*scale,"gate":-1,"border":border})
		var row:=0
		var y:float=-h.y
		var preferred_bush:=rng.randi_range(0,BUSHES.size()-1)
		while y<h.y:
			var x:float=-h.x+(spacing*.5 if row%2==1 else 0.)
			while x<h.x:
				var p:=Vector2(x,y)+Vector2(rng.randf_range(-7.,7.),rng.randf_range(-7.,7.))
				if Geometry2D.is_point_in_polygon(p,local) and rng.randf()>.04:
					var world:Vector2=Vector2(m.center)+p.rotated(float(m.angle))
					var edge:=edge_distance(p,local)
					var roll:=rng.randf()
					var kind:String=BUSHES[(preferred_bush+rng.randi_range(0,2))%BUSHES.size()]
					if edge<20. and roll<.46:kind="fern"
					elif roll<.13:kind="bamboo_clump"
					elif roll<.23:kind="vine_ground"
					elif roll<.37:kind="fern"
					var sc:=rng.randf_range(.75,1.15)
					var key:=Vector2i(floori(world.x/14.),floori(world.y/14.))
					if not occupied.has(key):
						occupied[key]=true
						result.append({"pos":world,"kind":kind,"scale":sc,"gate":_section_at(m,world) if not border else -1,"border":border})
				x+=spacing
			y+=spacing*.90;row+=1
		# Every physical cell has visible removable vegetation. This also
		# prevents a hidden collision cell at a narrow edge or between trunks.
		if not border:
			for sec in m.get("sections",[]):
				var found:=false
				for plant in result.slice(maxi(0,result.size()-100)):
					if int(plant.get("gate",-1))==int(sec.id):found=true;break
				if not found:
					var poly:PackedVector2Array=sec.polygon
					var centroid:=Vector2.ZERO
					for v in poly:centroid+=v
					centroid/=float(poly.size())
					var kind:String=BUSHES[rng.randi_range(0,BUSHES.size()-1)] if rng.randf()>.32 else "fern"
					result.append({"pos":centroid,"kind":kind,"scale":rng.randf_range(.68,.98),"gate":int(sec.id),"border":false})
	result.sort_custom(func(a:Dictionary,b:Dictionary)->bool:return Vector2(a.pos).y<Vector2(b.pos).y)
	return result
