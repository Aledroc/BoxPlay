extends RefCounted
## Deterministic native stage architecture. No mission RNG draw, no
## extra spawn or objective. Supply post is the first authored location.
const ROOT:="res://assets/missions/sites/"
const SUPPLY_PARTS:=[
	{"role":"shelter","art":"supply_shelter.svg","at":Vector2(74,-130),"width":152.,"foot":Vector2(106,54),"anchor":.69,"shadow_kind":"hut"},
	{"role":"stores","art":"supply_crate_rack.svg","at":Vector2(-129,0),"width":92.,"foot":Vector2(70,36),"anchor":.75,"shadow_kind":"samples"},
	{"role":"water","art":"supply_water_rack.svg","at":Vector2(68,118),"width":86.,"foot":Vector2(67,36),"anchor":.76,"shadow_kind":"samples"},
	{"role":"sign","art":"supply_sign.svg","at":Vector2(-91,116),"width":43.,"foot":Vector2(10,9),"anchor":.88,"shadow_kind":"flag"}
]
const OUTPOST_PARTS:=[
	{"role":"lean_to","art":"site_lean_to.svg","at":Vector2(-165,149),"width":105.,"foot":Vector2(72,40),"anchor":.78,"shadow_kind":"hut"},
	{"role":"sandbags_north","art":"site_sandbags.svg","at":Vector2(-95,-155),"width":106.,"foot":Vector2(79,26),"anchor":.76,"shadow_kind":"sandbags"},
	{"role":"sandbags_east","art":"site_sandbags.svg","at":Vector2(182,45),"width":106.,"foot":Vector2(79,26),"anchor":.76,"shadow_kind":"sandbags","flip_h":true}
]
const CAPTURE_PARTS:=[
	{"role":"journal_kiosk","art":"capture_journal.svg","at":Vector2(-165,-89),"width":122.,"foot":Vector2(88,45),"anchor":.78,"shadow_kind":"hut"},
	{"role":"banner_store","art":"capture_flag_store.svg","at":Vector2(155,102),"width":79.,"foot":Vector2(58,30),"anchor":.79,"shadow_kind":"samples"},
	{"role":"signal_platform","art":"capture_watch.svg","at":Vector2(117,-152),"width":84.,"foot":Vector2(53,42),"anchor":.86,"shadow_kind":"hut"},
	{"role":"sandbags_post","art":"site_sandbags.svg","at":Vector2(-91,157),"width":88.,"foot":Vector2(63,24),"anchor":.76,"shadow_kind":"sandbags"},
	{"role":"sandbags_signal","art":"site_sandbags.svg","at":Vector2(186,-25),"width":82.,"foot":Vector2(59,24),"anchor":.76,"shadow_kind":"sandbags","flip_h":true}
]
const TERRACE_HALF:=Vector2(230,185)

# A continuous game-elevation profile, with a walkable slope. Height feeds
# the existing camera/surface queries; no arbitrary wall around the yard.
static func height_at(terraces:Array,point:Vector2)->float:
	for terrace in terraces:
		var half:Vector2=terrace.half
		var distance:=((point-Vector2(terrace.pos))/half).length()
		if distance<1.:return float(terrace.height)*(1.-smoothstep(.62,1.,distance))
	return 0.


static func populate(plan:Dictionary)->void:
	var sites:Dictionary={}
	var roads:Array[PackedVector2Array]=[]
	var terraces:Array[Dictionary]=[]
	for station in plan.stations:
		var mode:=str(station.objective.get("mode",""))
		var placement:Dictionary={}
		if mode=="deliver":
			placement=_supply_site(plan,station,true)
			if placement.is_empty():placement=_supply_site(plan,station,true,true)
			if placement.is_empty():placement=_supply_site(plan,station,false)
		elif mode=="flag":
			placement=_capture_site(plan,station)
		else:continue
		if placement.is_empty():continue
		var sid:=int(station.index)
		sites[sid]={"mode":mode,"anchor":placement.anchor,"parts":placement.parts,"receipt_points":placement.get("receipt_points",[]),"stage_points":placement.get("stage_points",[]),"expanded":placement.expanded,"access_path":placement.access_path}
		var anchor:Vector2=placement.anchor
		var expanded:bool=placement.expanded
		if expanded:
			terraces.append({"pos":anchor,"half":placement.terrace_half,"height":.69 if mode=="flag" else .85,"site_index":sid})
			roads.append(placement.access_path)
			# The outer, ground-level work yard visually ties all departments
			# together; the stepped earth terrace is its smaller high point.
			plan.props.append({"kind":"site_ground","tex":ROOT+"supply_yard_ground.svg","pos":anchor,"target_w":425. if mode=="flag" else 510.,"ground_stretch_y":1.22,"ground_z":-9,"solid":false,"shadow":false,"site_index":sid,"site_role":"apron","ground_art":true})
		plan.props.append({"kind":"site_ground","tex":ROOT+("capture_ground.svg" if mode=="flag" else ("supply_terrace.svg" if expanded else "supply_yard_ground.svg")),"pos":anchor,"target_w":float(placement.terrace_half.x)*2. if expanded else 378.,"ground_stretch_y":(float(placement.terrace_half.y)*2.)/(float(placement.terrace_half.x)*2.*.8) if expanded else 1.20,"solid":false,"shadow":false,"site_index":sid,"site_role":"ground","ground_art":true})
		for part in placement.parts:
			var p:Vector2=part.pos
			var foot:Vector2=part.foot
			plan.props.append({"kind":part.shadow_kind,"tex":ROOT+str(part.art),"pos":p,"target_w":part.width,"solid":true,"shadow":true,"site_index":sid,"site_role":part.role,"site_anchor_y":part.anchor,"site_foot":foot,"flip_h":part.get("flip_h",false)})
			# Physical footprint is centered on the authored ground anchor.
			var col:Dictionary={"kind":"site_structure","type":"rect","pos":p,"size":foot,"radius":foot.length()*.5,"rot":0.,"site_index":sid,"site_role":part.role}
			plan.chunk_colliders.append(col)
			plan.obstacles.append(col)
	plan["mission_sites"]=sites
	plan["site_trails"]=roads
	plan["site_terraces"]=terraces

# The pole remains the real, original objective. Two physical work points
# serve the existing journal and folded-banner interactions, not new tasks.
static func _capture_site(plan:Dictionary,station:Dictionary)->Dictionary:
	var zone:Vector2=station.pos
	var direct:=_capture_layout(plan,station,zone)
	if not direct.is_empty():return direct
	# On cramped terrain create an adjoining signal yard instead of
	# overriding the original pole or drawing a slope through scenery.
	for radius in [105.,155.,210.]:
		for step in 12:
			var center:Vector2=(zone+Vector2.from_angle(float(step)*TAU/12.)*radius).snapped(Vector2(.25,.25))
			var nearby:=_capture_layout(plan,station,center)
			if not nearby.is_empty():return nearby
	return {}

static func _capture_layout(plan:Dictionary,station:Dictionary,center:Vector2)->Dictionary:
	var zone:Vector2=station.pos
	if not _safe(plan,center,40.,station,false):return {}
	var half:=Vector2.ZERO
	for candidate in [Vector2(196,166),Vector2(175,144),Vector2(154,125),Vector2(130,105),Vector2(110,90),Vector2(92,78),Vector2(72,59),Vector2(60,48)]:
		if _terrace_clear(plan,center,station,candidate):half=candidate;break
	if half==Vector2.ZERO:return {}
	for compact in [false,true]:
		for step in 24:
			var turn:=float(step)*TAU/24.
			var parts:Array=[]
			var valid:=true
			for i in CAPTURE_PARTS.size():
				var definition:Dictionary=CAPTURE_PARTS[i]
				var item:Dictionary=definition.duplicate()
				var placed:=false
				var distance_scale:=.86 if compact else 1.
				for turn_off in ([0.,PI/12.,-PI/12.,PI/6.,-PI/6.,PI/4.,-PI/4.] if i>=2 or compact else [0.]):
					for radius_scale in ([1.,1.12,.92,1.22] if i>=2 or compact else [1.]):
						var pos:Vector2=(center+Vector2(item.at).rotated(turn+float(turn_off))*distance_scale*float(radius_scale)).snapped(Vector2(.25,.25))
						var foot:Vector2=item.foot
						var reserve:=maxf(foot.length()*.5+16.,float(item.width)*.5+4.)
						if pos.distance_to(center)<reserve+70. or pos.distance_to(zone)<reserve+62. or not _safe(plan,pos,reserve,station,true) or _overlap_part(pos,foot,parts):continue
						item["pos"]=pos;parts.append(item);placed=true;break
					if placed:break
				if not placed:
					if i<3 or not compact:valid=false;break
			if not valid or parts.size()<4:continue
			var stage_points:Array[Vector2]=[]
			for part in parts.slice(0,2):
				var point:Vector2=(Vector2(part.pos)+Vector2(part.pos).direction_to(center)*(Vector2(part.foot).length()*.5+28.)).snapped(Vector2(.25,.25))
				if point.distance_to(center)<65. or point.distance_to(zone)<58. or not _safe(plan,point,28.,station,false) or parts.any(func(p):return point.distance_to(Vector2(p.pos))<Vector2(p.foot).length()*.5+21.):valid=false;break
				stage_points.append(point)
			if not valid or stage_points.size()!=2 or stage_points[0].distance_to(stage_points[1])<110.:continue
			var access:=_access_path(plan,station,center,parts)
			if access.size()<2:continue
			return {"anchor":center,"parts":parts,"stage_points":stage_points,"expanded":true,"access_path":access,"terrace_half":half}
	return {}

static func _supply_site(plan:Dictionary,station:Dictionary,expanded:bool,compact_bags:=false)->Dictionary:
	var zone:Vector2=station.pos
	# Match the old westward checkpoint preference; allow nearby alternate
	# places on the same station only when a whole yard cannot fit.
	for radius in [310.,232.5,170.5,120.]:
		for step in 24:
			var off:=ceilf(step/2.0)*(1. if step%2 else -1.)*TAU/24.
			var center:Vector2=(zone+Vector2.from_angle(PI+off)*float(radius)).snapped(Vector2(.25,.25))
			if not _safe(plan,center,113.,station,false):continue
			var terrace_half:=Vector2.ZERO
			if expanded:
				for half in [TERRACE_HALF,Vector2(200,165),Vector2(175,145)]:
					if _terrace_clear(plan,center,station,half):terrace_half=half;break
				if terrace_half==Vector2.ZERO:continue
			for turn in [0.,TAU/3.,-TAU/3.]:
				var parts:Array=[]
				var valid:=true
				for definition in SUPPLY_PARTS+(OUTPOST_PARTS if expanded else []):
					var item:Dictionary=definition.duplicate()
					if compact_bags and str(item.role).begins_with("sandbags"):
						item.width=88.;item.foot=Vector2(63,24)
					var width:float=float(item.width)
					var foot:Vector2=item.foot
					var extra:bool=definition in OUTPOST_PARTS
					var reserve:=maxf(foot.length()*.5+(15. if extra else 22.),width*.5+5.)
					var placed:=false
					for deviation in ([0.,PI/6.,-PI/6.,PI/3.,-PI/3.,PI/2.,-PI/2.,TAU/3.,-TAU/3.,5.*PI/6.,-5.*PI/6.,PI] if extra else [0.]):
						for scale_factor in ([1.,.88,.75,1.10] if extra else [1.]):
							var pos:Vector2=(center+Vector2(item.at).rotated(turn+float(deviation))*float(scale_factor)).snapped(Vector2(.25,.25))
							if pos.distance_to(zone)<reserve+(26. if extra else 44.) or not _safe(plan,pos,reserve,station,true) or _overlap_part(pos,foot,parts):continue
							item["pos"]=pos;parts.append(item);placed=true;break
						if placed:break
					if not placed:
						valid=false;break
				if valid:
					var receipts:=_physical_receipts(plan,station,center,parts)
					if receipts.size()!=3:continue
					var access:=_access_path(plan,station,center,parts) if expanded else PackedVector2Array()
					if expanded and access.size()<2:continue
					return {"anchor":center,"parts":parts,"receipt_points":receipts,"expanded":expanded,"access_path":access,"terrace_half":terrace_half}
	return {}

static func _overlap_part(pos:Vector2,foot:Vector2,parts:Array)->bool:
	for other in parts:
		if pos.distance_to(Vector2(other.pos))<foot.length()*.5+Vector2(other.foot).length()*.5+15.:return true
	return false

static func _terrace_clear(plan:Dictionary,center:Vector2,station:Dictionary,half:Vector2)->bool:
	# Keep the visible slope out of water and incompatible terrain.
	for i in 12:
		var pt:=center+Vector2.from_angle(float(i)*TAU/12.)*half*.90
		if not _safe(plan,pt,18.,station,false):return false
	return true

static func _access_path(plan:Dictionary,station:Dictionary,center:Vector2,parts:Array)->PackedVector2Array:
	var candidates:Array[Dictionary]=[]
	for trail in plan.trails:
		for i in range(trail.size()-1):
			var point:=Geometry2D.get_closest_point_to_segment(center,trail[i],trail[i+1])
			var d:=center.distance_to(point)
			if d<30. or d>620.:continue
			candidates.append({"pos":point,"distance":d})
	candidates.sort_custom(func(a,b):return float(a.distance)<float(b.distance))
	for candidate in candidates.slice(0,12):
		var end:Vector2=candidate.pos
		var direction:=end.direction_to(center)
		for bend in [0.,42.,-42.,82.,-82.]:
			var middle:=end.lerp(center,.48)+direction.orthogonal()*float(bend)
			var points:=PackedVector2Array([end,middle,center])
			var clear:=true
			for i in range(points.size()-1):
				var count:=maxi(1,ceili(points[i].distance_to(points[i+1])/18.))
				for j in count+1:
					var at:=points[i].lerp(points[i+1],float(j)/count)
					if not _safe(plan,at,25.,station,false) or parts.any(func(part):return at.distance_to(Vector2(part.pos))<Vector2(part.foot).length()*.5+26.):
						clear=false;break
				if not clear:break
			if clear:return points
	return PackedVector2Array()

# Receipts belong to their actual physical departments: shelter/med,
# water rack, and ration crates. They stay outside solid footprints.
static func _physical_receipts(plan:Dictionary,station:Dictionary,center:Vector2,parts:Array)->Array[Vector2]:
	var result:Array[Vector2]=[]
	for role in ["shelter","water","stores"]:
		var part:Dictionary={}
		for entry in parts:
			if str(entry.role)==role:part=entry;break
		if part.is_empty():return []
		var at:=Vector2(part.pos)
		var point:Vector2=(at+at.direction_to(center)*(Vector2(part.foot).length()*.5+29.)).snapped(Vector2(.25,.25))
		if point.distance_to(center)<48. or not _safe(plan,point,28.,station,false):return []
		for existing in result:
			if point.distance_to(existing)<58.:return []
		for structure in parts:
			if point.distance_to(Vector2(structure.pos))<Vector2(structure.foot).length()*.5+25.:return []
		result.append(point)
	return result

static func _safe(plan:Dictionary,pos:Vector2,pad:float,station:Dictionary,solid:bool)->bool:
	var margin:=pad+65.
	if not Rect2(Vector2.ONE*margin,Vector2(float(plan.map_width),float(plan.map_height))-Vector2.ONE*margin*2.).has_point(pos):return false
	for landing in plan.get("landing_sites",[plan.landing_pos]):
		if pos.distance_to(Vector2(landing))<pad+120.:return false
	if pos.distance_to(Vector2(plan.extract_pos))<pad+130.:return false
	for group in [plan.stations,plan.side_objectives]:
		for entry in group:
			if group==plan.stations and int(entry.index)==int(station.index):continue
			if pos.distance_to(Vector2(entry.pos))<pad+112.:return false
	for trophy in plan.get("trophy_sites",[]):
		if pos.distance_to(Vector2(trophy.pos))<pad+45.:return false
	if RiverGenerator.is_in_river_corridor(plan.rivers,pos,pad):return false
	for pond in plan.ponds:
		if pos.distance_to(Vector2(pond.pos))<pad+float(pond.get("radius",120.)):return false
	for col in plan.chunk_colliders:
		if col.has("a") and col.has("b"):
			if Geometry2D.get_closest_point_to_segment(pos,col.a,col.b).distance_to(pos)<pad+20.:return false
		elif col.has("pos"):
			var r:=float(col.get("radius",0.))
			if col.has("size"):r=maxf(r,Vector2(col.size).length()*.5)
			if pos.distance_to(Vector2(col.pos))<pad+r:return false
	for group in [plan.jungle_massifs,plan.marsh_districts,plan.rocky_districts,plan.shore_margins,plan.plateaus]:
		for district in group:
			if district.has("poly") and JungleMassifs.point_distance(pos,PackedVector2Array(district.poly))<=pad:return false
	for district in plan.rice_paddies:
		if RicePaddyFields.contains_district(district,pos,pad):return false
	# The yard's earth may meet a trail, but physical structures must not
	# block existing through routes. Leave the entire inner receipt area open.
	if solid:
		for trail in plan.trails:
			for i in range(trail.size()-1):
				if Geometry2D.get_closest_point_to_segment(pos,trail[i],trail[i+1]).distance_to(pos)<pad+19.:return false
	return true
