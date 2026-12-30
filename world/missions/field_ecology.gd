extends Node2D
## Decorative paths and local wildlife. No AI, colliders, hitboxes,
## network traffic or effects on mission navigation.
const ROOT := "res://assets/missions/foliage/wildlife/"
const LIMIT := 64
const VISIBLE_LIMIT := 8
const FRAME_STEP := .083333
var animals:Array[Dictionary]=[]
var textures:Dictionary={}
var clock_time:=0.
var tick:=0.
var room:Node2D
var _visible:Array[int]=[]

static func _safe(plan:Dictionary,p:Vector2,margin:float)->bool:
	if not p.is_finite():return false
	if p.x<150. or p.y<150. or p.x>4650. or p.y>4650.:return false
	if RiverGenerator.is_in_river_corridor(plan.rivers,p,margin+16.):return false
	for pond in plan.ponds:
		if p.distance_to(pond.pos)<float(pond.get("radius",120.))+margin+18.:return false
	for c in plan.get("chunk_colliders",[]):
		if c.get("passable",false):continue
		if c.has("a") and c.has("b"):
			if p.distance_to(Geometry2D.get_closest_point_to_segment(p,c.a,c.b))<margin+14.:return false
		elif c.has("pos"):
			var radius:=float(c.get("radius",20.))
			if c.has("size"):radius=maxf(radius,Vector2(c.size).length()*.5)
			if p.distance_to(c.pos)<radius+margin:return false
	for key in ["jungle_massifs","marsh_districts","rocky_districts","shore_margins","plateaus"]:
		for district in plan.get(key,[]):
			if district.has("bounds") and not Rect2(district.bounds).grow(margin).has_point(p):continue
			if district.has("poly") and JungleMassifs.point_distance(p,PackedVector2Array(district.poly))<=margin:return false
	for district in plan.get("rice_paddies",[]):
		if RicePaddyFields.contains_district(district,p,margin):return false
	return true

static func _path_safe(plan:Dictionary,pts:PackedVector2Array)->bool:
	for i in range(pts.size()-1):
		var a:=pts[i];var b:=pts[i+1]
		var count:=maxi(1,ceili(a.distance_to(b)/18.))
		for j in range(count+1):
			if not _safe(plan,a.lerp(b,float(j)/float(count)),13.):return false
	return true

static func paths(plan:Dictionary)->Array[PackedVector2Array]:
	var rng:=RandomNumberGenerator.new()
	rng.seed=int(plan.seed)^0x218539
	var out:Array[PackedVector2Array]=[]
	var anchors:Array[Vector2]=[]
	# Short access paths lead to real optional sites when the road and
	# site clearing overlap. Do not invent a shortcut through solid growth.
	for site in plan.get("side_objectives",[]):
		if out.size()>=4:break
		if not site.has("pos"):continue
		var goal:Vector2=site.pos
		var near:=Vector2.ZERO
		var distance:=INF
		for road in plan.get("trails",[]):
			for i in range(road.size()-1):
				var q:=Geometry2D.get_closest_point_to_segment(goal,road[i],road[i+1])
				var d:=q.distance_to(goal)
				if d<distance:distance=d;near=q
		if distance<140. or distance>260.:continue
		var toward:Vector2=(goal-near).normalized()
		var end:=goal-toward*48.
		var pts:=PackedVector2Array()
		var bend:=toward.orthogonal()*rng.randf_range(-18.,18.)
		for j in 9:
			var t:=float(j)/8.
			pts.append(near.lerp(end,t)+bend*sin(t*PI))
		if _path_safe(plan,pts):out.append(pts);anchors.append(near.lerp(end,.5))
	# Modest foot trails branch from and rejoin roads. They occupy the
	# already-cleared verge, not unexplored solid jungle or water.
	for road in plan.get("trails",[]):
		for i in range(road.size()-1):
			if out.size()>=12:break
			var a:Vector2=road[i];var b:Vector2=road[i+1]
			var length:=a.distance_to(b)
			if length<125. or rng.randf()<.27:continue
			var mid:=a.lerp(b,.5)
			var near:=false
			for c in anchors:
				if c.distance_squared_to(mid)<235.*235.:near=true;break
			if near:continue
			var side:float=1. if rng.randf()<.5 else -1.
			for sign0 in [side,-side]:
				var normal:Vector2=(b-a).normalized().orthogonal()*float(sign0)
				var off:=rng.randf_range(70.,86.)
				var pts:=PackedVector2Array()
				for j in 9:
					var t:=float(j)/8.
					pts.append(a.lerp(b,.04+.92*t)+normal*(26.+(off-26.)*pow(maxf(0.,sin(t*PI)),.9)))
				if not _path_safe(plan,pts):continue
				out.append(pts);anchors.append(mid);break
	return out

func configure(owner_room:Node2D,plan:Dictionary,foot_paths:Array)->void:
	room=owner_room
	z_index=-4
	for kind in ["gecko","frog","groundbird"]:
		var tex:=load(ROOT+kind+".svg") as Texture2D
		if tex:textures[kind]=tex
	var rng:=RandomNumberGenerator.new()
	rng.seed=int(plan.seed)^0x56A98E
	var points:Array[Vector2]=[]
	for road in plan.get("trails",[])+foot_paths:
		for i in range(road.size()-1):
			var a:Vector2=road[i];var b:Vector2=road[i+1]
			if a.distance_to(b)<95.:continue
			var normal:Vector2=(b-a).normalized().orthogonal()
			for sign0 in [-1.,1.]:
				if animals.size()>=LIMIT:break
				var p:=a.lerp(b,rng.randf_range(.15,.85))+normal*float(sign0)*rng.randf_range(68.,100.)
				if not _safe(plan,p,16.):continue
				var spacing:=false
				for q in points:
					if q.distance_squared_to(p)<145.*145.:spacing=true;break
				if spacing:continue
				var biome:int=MapNoise.sample_biome(plan.noise_data,p)
				var kind:="groundbird" if biome==MapNoise.Biome.RICE_PADDY else ("frog" if biome==MapNoise.Biome.SWAMP else "gecko")
				if biome==MapNoise.Biome.JUNGLE and rng.randf()<.42:kind="groundbird"
				if biome==MapNoise.Biome.SWAMP and rng.randf()<.25:kind="groundbird"
				if not textures.has(kind):continue
				# Every motion segment stays in the same tiny, inspected habitat.
				var q:=p+Vector2.from_angle(rng.randf_range(0.,TAU))*rng.randf_range(14.,25.)
				if not _path_safe(plan,PackedVector2Array([p,q])):continue
				points.append(p)
				animals.append({"start":p,"end":q,"kind":kind,"phase":rng.randf_range(0.,7.),"period":rng.randf_range(3.9,7.4),"scale":rng.randf_range(.83,1.14)})
	set_process(not animals.is_empty())
	queue_redraw()

func _process(delta:float)->void:
	clock_time+=delta;tick+=delta
	if tick<FRAME_STEP:return
	tick=fmod(tick,FRAME_STEP)
	var cam:=get_viewport().get_camera_2d()
	var center:=to_local(cam.get_screen_center_position()) if is_instance_valid(cam) else Vector2(2400,2400)
	var span:=get_viewport_rect().size/(cam.zoom if is_instance_valid(cam) else Vector2.ONE)
	var view:=Rect2(center-span*.5-Vector2.ONE*55.,span+Vector2.ONE*110.)
	var next:Array[int]=[]
	for i in animals.size():
		if view.has_point(animals[i].start):next.append(i)
		if next.size()>=VISIBLE_LIMIT:break
	if next.is_empty() and _visible.is_empty():return
	_visible=next
	queue_redraw()

func _draw()->void:
	for i in _visible:
		var e:Dictionary=animals[i]
		var p:Vector2=e.start;var q:Vector2=e.end
		var cycle:=fposmod((clock_time+float(e.phase))/float(e.period),1.)
		var t:=smoothstep(.15,.35,cycle)*(1.-smoothstep(.65,.85,cycle))
		var pos:=p.lerp(q,t)
		var hop:=0.
		var moving:=cycle>.15 and cycle<.35 or cycle>.65 and cycle<.85
		var kind:String=e.kind
		if moving:
			hop=absf(sin(clock_time*13.+float(e.phase)))*(3.8 if kind=="frog" else .4 if kind=="gecko" else 1.8)
		var width:float=(20. if kind=="gecko" else 17. if kind=="groundbird" else 13.)*float(e.scale)
		var height:float=width*(.58 if kind=="gecko" else .85)
		var flip:float=1. if (q-p).x>=0. else -1.
		if cycle>.65 and cycle<.85:flip=-flip
		draw_set_transform(pos+Vector2(0,1.8),0.,Vector2(1.,.34))
		draw_circle(Vector2.ZERO,width*.35,Color(.11,.12,.08,.23))
		var turn:=sin(clock_time*12.+float(e.phase))*.095 if moving and kind=="gecko" else 0.
		if kind=="groundbird" and not moving:turn=maxf(0.,sin(clock_time*2.7+float(e.phase)))*.21
		draw_set_transform(pos+Vector2(0,-hop),turn*flip,Vector2(flip,1.))
		draw_texture_rect(textures[kind],Rect2(Vector2(-width*.5,-height*.78),Vector2(width,height)),false)
	draw_set_transform(Vector2.ZERO)
