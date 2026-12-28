extends RefCounted
## Repair only the loose generated collectibles which finished terrain or
## authored construction would cover. IDs, counts, landmarks and RNG streams
## are untouched. Rendering uses the same native texture proportions.
const PAD:=13.
static var _aspects:Dictionary={}

static func prop_exclusions(plan:Dictionary)->Array[Rect2]:
	var result:Array[Rect2]=[]
	for prop in plan.get("props",[]):
		var kind:=str(prop.get("kind",""))
		if not bool(prop.get("solid",false)) or bool(prop.get("ground_art",false)):continue
		if not (kind in ["hut","rock","log","sandbags"] or prop.has("site_index")):continue
		var width:=float(prop.get("target_w",0.))
		if width<=0.:continue
		var aspect:=1.
		if prop.has("region"):
			var region:Rect2=prop.region
			aspect=region.size.y/maxf(1.,region.size.x)
		else:
			var path:=str(prop.get("tex",""))
			if not _aspects.has(path):
				var tex:=load(path) as Texture2D if not path.is_empty() and ResourceLoader.exists(path) else null
				_aspects[path]=float(tex.get_height())/maxf(1.,float(tex.get_width())) if is_instance_valid(tex) else .85
			aspect=float(_aspects[path])
		var height:=width*aspect
		var anchor:=float(prop.get("site_anchor_y",.5))
		var pos:Vector2=prop.pos
		# The pickup art is drawn above its contact point, allow space
		# around the whole perspective silhouette as well as its base.
		result.append(Rect2(pos-Vector2(width*.5,height*anchor),Vector2(width,height)).grow(PAD))
	return result

static func clear(plan:Dictionary,pos:Vector2,exclusions:Array[Rect2])->bool:
	if not pos.is_finite():return false
	if not Rect2(Vector2.ONE*74.,Vector2(float(plan.map_width),float(plan.map_height))-Vector2.ONE*148.).has_point(pos):return false
	for rect in exclusions:
		if rect.has_point(pos):return false
	if RiverGenerator.is_in_river_corridor(plan.rivers,pos,PAD+6.):return false
	for water in plan.get("water_bodies",[]):
		if bool(water.get("passable",false)):continue
		if pos.distance_to(Vector2(water.pos))<float(water.get("radius",90.))+PAD:return false
	for pond in plan.get("ponds",[]):
		if pos.distance_to(Vector2(pond.pos))<float(pond.get("radius",120.))+PAD:return false
	for mass in plan.get("jungle_massifs",[]):
		if Rect2(mass.bounds).grow(PAD).has_point(pos) and JungleMassifs.point_distance(pos,mass.poly)<=PAD:return false
	for district in plan.get("rice_paddies",[]):
		if RicePaddyFields.contains_district(district,pos,PAD):return false
	for district in plan.get("marsh_districts",[]):
		if not Rect2(district.bounds).grow(PAD).has_point(pos):continue
		for pool in district.get("pools",[]):
			if JungleMassifs.point_distance(pos,pool)<=PAD:return false
	for col in plan.get("obstacles",[]):
		if col.has("a") and col.has("b"):
			if Geometry2D.get_closest_point_to_segment(pos,col.a,col.b).distance_to(pos)<PAD+15.:return false
		elif col.has("pos"):
			var r:=float(col.get("radius",0.))
			if pos.distance_to(Vector2(col.pos))<r+PAD:return false
			if col.has("size"):
				var local:Vector2=(pos-Vector2(col.pos)).rotated(-float(col.get("rot",0.)))
				var half:=Vector2(col.size)*.5+Vector2.ONE*PAD
				if absf(local.x)<half.x and absf(local.y)<half.y:return false
	return true

static func repair(plan:Dictionary)->void:
	var exclusions:=prop_exclusions(plan)
	plan["trophy_prop_exclusions"]=exclusions
	var reserved:Array[Vector2]=[]
	for entry in plan.trophies:
		var old:Vector2=entry.pos
		if clear(plan,old,exclusions):
			reserved.append(old)
			continue
		var chosen:=Vector2.INF
		var turn:=float(posmod(hash(str(entry.id)+":"+str(plan.seed)),360))*PI/180.
		for radius in [24.,42.,64.,88.,116.,150.,200.,260.,340.,450.,600.,800.]:
			for i in 16:
				var p:Vector2=(old+Vector2.from_angle(turn+TAU*float(i)/16.)*float(radius)).snapped(Vector2(.25,.25))
				if reserved.any(func(at):return at.distance_to(p)<22.):continue
				if not clear(plan,p,exclusions):continue
				chosen=p;break
			if chosen.is_finite():break
		if not chosen.is_finite():
			# Exhaustive coarse fallback retains the item, never deletes it.
			# The nearest deterministic clear grid point wins.
			var best:=INF
			for x in range(90,int(plan.map_width)-90,100):
				for y in range(90,int(plan.map_height)-90,100):
					var p:=Vector2(x,y)
					var distance:=old.distance_squared_to(p)
					if distance>=best or reserved.any(func(at):return at.distance_to(p)<22.):continue
					if not clear(plan,p,exclusions):continue
					chosen=p;best=distance
		if chosen.is_finite():entry.pos=chosen
		reserved.append(Vector2(entry.pos))
