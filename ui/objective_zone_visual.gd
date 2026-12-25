extends RefCounted
## Pure field-map presentation. Coordinates, trigger radii and network
## packets are owned by MissionWorld, never modified by this renderer.
const INK:=Color("#292c1e")
const RING:=Color("#c1ab72")
const PROGRESS:=Color("#ddbd78")
const OPTIONAL:=Color("#a3ae72")
const MAP_ACTIVE:=Color("#e4c78b")
const MAP_IDLE:=Color("#c5c09b")
const MAP_DONE:=Color("#b5c18f")
const MAP_OPTIONAL:=Color("#d0bd7c")
const MAP_COOP:=Color("#afe0c8")
const MAP_FAILED:=Color("#c48167")
const MAP_EVAC:=Color("#bad0ab")

# Reservation: terrain up to -7 (drawn first), all scene objects at
# -6 and above. This places the dirt marks beneath even tiny pond props,
# rice shoots, bridges, dense foliage, structures and actors.
const GROUND_Z:=-7
const OBJECT_MIN_Z:=-6
# Dark soil, exposed soil and dry ochre for six generated biomes.
const TERRAIN_PALETTES:Dictionary={
	"jungle":["#4b4d2e","#b7a06a","#d0b779"],
	"clearing":["#625032","#bba06a","#d0b17a"],
	"rice_paddy":["#54452f","#b79b66","#c8af79"],
	"swamp":["#3b4832","#a7a26b","#bcb67a"],
	"rocks":["#5a5742","#bcb18d","#c9bb93"],
	"shore":["#64583e","#bca677","#d0b981"]
}
static var _geometry:Dictionary={}
static var _terrain_cache:Dictionary={}
static var _cached_room:int=0

static func zone_layout(radius:float, progress:float)->Dictionary:
	if radius<=0.0:return {}
	return {"radius":radius,"progress":clampf(progress,0.,1.),
		"count":clampi(roundi(TAU*radius/29.),8,36),
		"depth":clampf(radius*.12,7.0,12.0)}

static func biome_palette(biome:String)->Array[Color]:
	var spec:Array=TERRAIN_PALETTES.get(biome,TERRAIN_PALETTES["jungle"])
	return [Color(spec[0]),Color(spec[1]),Color(spec[2])]

static func _variate(i:int,salt:int,radius:float,variant:int)->float:
	var x:=posmod(i*43+salt*67+roundi(radius*17.)+variant*71,997)
	x=posmod(x*x*29+x*71+salt*101,997)
	return float(x)/996.

static func patch_geometry(radius:float,variant:=0)->Array:
	var layout:=zone_layout(radius,0.)
	if layout.is_empty():return []
	var key:=Vector2(radius,float(variant))
	if _geometry.has(key):return _geometry[key]
	# Uneven angular intervals, not a circle of evenly-spaced ticks. The
	# widths add up to one revolution, but long gaps alternate with
	# close, differently inclined scrapes. Separate variant for optional
	# marks; it is stable during movement and deterministic across peers.
	var result:Array=[]
	var count:int=layout.count
	var weights:=PackedFloat32Array()
	var total:=0.
	for i in count:
		var w:=.48+1.24*_variate(i,11,radius,variant)
		weights.append(w);total+=w
	var start:=-PI/2.
	var elapsed:=0.
	for i in count:
		var j:=_variate(i,2,radius,variant)
		var k:=_variate(i,7,radius,variant)
		var lean:=_variate(i,13,radius,variant)
		var slot:=TAU*weights[i]/total
		# Independent coverage and uneven left/right empty margins ensure
		# genuine asymmetry without expanding the authoritative circle.
		var gap:=slot*(.24+.39*k)
		var span:=slot-gap
		var left:=start+gap*(.14+.72*lean)
		var right:=left+span
		var mid:=lerpf(left,right,.32+.36*j)
		var depth:float=layout.depth*(.60+.76*_variate(i,17,radius,variant))
		var inset:=0. if i%3==0 else depth*(.13+.47*_variate(i,19,radius,variant))
		var edge:=radius-inset
		var tilt:=(lean-.5)*.8*depth
		var points:=PackedVector2Array([
			Vector2.from_angle(left)*clampf(edge-depth*.30-tilt*.30,1.,radius),
			Vector2.from_angle(lerpf(left,mid,.40))*edge,
			Vector2.from_angle(lerpf(mid,right,.31))*clampf(edge-depth*(.05+.19*k),1.,radius),
			Vector2.from_angle(right)*clampf(edge-depth*.30+tilt*.30,1.,radius),
			Vector2.from_angle(lerpf(mid,right,.76))*maxf(1.,edge-depth*(.85+.11*j)),
			Vector2.from_angle(lerpf(left,right,.35+.23*lean))*maxf(1.,edge-depth),
			Vector2.from_angle(lerpf(left,mid,.28))*maxf(1.,edge-depth*(.58+.22*k))
		])
		var cap:=PackedVector2Array([points[1],points[2],points[3],points[4].lerp(points[2],.20),points[5].lerp(points[1],.30),points[6].lerp(points[1],.25)])
		# An occasional smaller broken-off fleck, set inward from a
		# bigger scrape rather than another evenly spaced indicator.
		var chip:=PackedVector2Array()
		if i%4==1 or (i%7==3 and radius>=70.):
			var ca:=lerpf(left,right,.24)
			var cr:=maxf(2.,edge-depth*1.21)
			var cr2:=maxf(1.,cr-depth*.36)
			var cw:=span*.13
			chip=PackedVector2Array([Vector2.from_angle(ca-cw)*cr,
				Vector2.from_angle(ca)*clampf(cr+depth*.14,1.,radius),
				Vector2.from_angle(ca+cw)*cr2,
				Vector2.from_angle(ca-cw*.35)*cr2])
		var center:=Vector2.from_angle(mid)*maxf(1.,edge-depth*.45)
		var reach:=0.
		for point in points:reach=maxf(reach,point.distance_to(center))
		for point in chip:reach=maxf(reach,point.distance_to(center))
		result.append({"patch":points,"cap":cap,"chip":chip,"center":center,
			"reach":reach,"fraction":elapsed/TAU,"slot_fraction":slot/TAU,
			"slot_start":start,"slot_span":span,"slot_step":slot,
			"left":left,"right":right,"inset":inset,"tilt":tilt,
			"depth":depth,"variation":j})
		start+=slot;elapsed+=slot
	if _geometry.size()>96:_geometry.clear()
	_geometry[key]=result
	return result

static func _ground_record(room:Node,point:Vector2,radius:float,patches:Array,variant:int)->Dictionary:
	# Common static markers redraw every 60 ms. Terrain is generated
	# once; cache surface samples per room and local marker position.
	var id:=room.get_instance_id() if is_instance_valid(room) else 0
	if _cached_room!=id:
		_terrain_cache.clear()
		_cached_room=id
	var key:="%d:%d:%.2f:%d"%[roundi(point.x),roundi(point.y),radius,variant]
	if _terrain_cache.has(key):return _terrain_cache[key]
	var biome:="jungle"
	if is_instance_valid(room) and room.has_method("get_biome_at"):
		biome=str(room.call("get_biome_at",point))
	var skipped:=PackedByteArray()
	skipped.resize(patches.size())
	if is_instance_valid(room):
		for i in patches.size():
			var center:=point+Vector2(patches[i].center)
			if room.has_method("is_ground_mark_surface"):
				skipped[i]=int(not bool(room.call("is_ground_mark_surface",center,float(patches[i].reach))))
			elif room.has_method("footstep_surface_at"):
				var surface:=str(room.call("footstep_surface_at",center))
				skipped[i]=int(surface in ["water","wood"])
	var result:Dictionary={"palette":biome_palette(biome),"skipped":skipped}
	if _terrain_cache.size()>192:_terrain_cache.clear()
	_terrain_cache[key]=result
	return result

static func draw_world_zone(canvas:CanvasItem,point:Vector2,radius:float,progress:float,optional:=false,room:Node=null)->void:
	var layout:=zone_layout(radius,progress)
	if layout.is_empty():return
	var variant:=int(optional)
	var patches:=patch_geometry(radius,variant)
	var terrain:=_ground_record(room,point,radius,patches,variant)
	var palette:Array[Color]=terrain.palette
	for i in patches.size():
		if terrain.skipped[i]!=0:continue
		var record:Dictionary=patches[i]
		var variation:float=record.variation
		var completed:=clampf((float(layout.progress)-float(record.fraction))/maxf(.001,float(record.slot_fraction)),0.,1.)
		var soil:=palette[0].lerp(palette[1],.16+variation*.24)
		var pigment:=palette[1].lerp(palette[2],completed*.72)
		pigment=pigment.lerp(palette[0],.035+variation*.16)
		if optional:pigment=pigment.lerp(Color("#889071"),.30)
		var main:=PackedVector2Array()
		for p:Vector2 in record.patch:main.append(p+point)
		var cap:=PackedVector2Array()
		for p:Vector2 in record.cap:cap.append(p+point)
		canvas.draw_colored_polygon(main,Color(soil,.86))
		canvas.draw_colored_polygon(cap,Color(pigment,.92))
		if not record.chip.is_empty():
			var chip:=PackedVector2Array()
			for p:Vector2 in record.chip:chip.append(p+point)
			canvas.draw_colored_polygon(chip,Color(soil.lerp(pigment,.62),.82))
