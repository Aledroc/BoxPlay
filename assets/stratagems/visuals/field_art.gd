extends RefCounted
## Pure drawing shared by the loadout card, LAN replicas and the host.
const JET := preload("phantom.svg")
const TRANSPORT := preload("transport.svg")
const SILK := preload("silk.svg")
const CRATE := preload("supply_crate.svg")
const BASE := preload("turret_base.svg")
const WALL := preload("sandbag_wall.svg")
# Native artwork aspect 456:224 = 114:56. Anchor is the ground collider center.
const WALL_RECT := Rect2(-57.,-39.,114.,56.)
const HEADS := {
	"turret_m60": preload("mount_m60.svg"),
	"turret_m2": preload("mount_m2.svg"),
	"turret_flamer": preload("mount_flamer.svg"),
	"turret_rocket": preload("mount_rocket.svg"),
	"turret_mortar": preload("mount_mortar.svg"),
}
const AIR := ["napalm_f4","b52","ac47_spooky","agent_orange","bird_dog","artillery_105"]

# Both flight and deployed draw use this exact ground-contact anchor.
static func barricade_drop_offset(u:float)->Vector2:
	var t:=clampf(u,0.,1.)
	return Vector2(sin(t*6.)*16.,-t*330.)

static func barricade_rect(anchor:Vector2=Vector2.ZERO,scale:float=1.)->Rect2:
	return Rect2(anchor+WALL_RECT.position*scale,WALL_RECT.size*scale)

static func tip(id:String) -> Vector2:
	return Vector2(-18,-12) + Vector2(.49,.5) * Vector2({
		"turret_m60":Vector2(96,19),"turret_m2":Vector2(96,18),
		"turret_mortar":Vector2(75,10),"turret_flamer":Vector2(96,24),
		"turret_rocket":Vector2(96,12)}.get(id,Vector2.ZERO))

static func mist_layer(parent:CanvasItem,duration:float) -> ColorRect:
	var rect := ColorRect.new()
	rect.mouse_filter=Control.MOUSE_FILTER_IGNORE
	var mat:=ShaderMaterial.new()
	mat.shader=preload("res://entities/strikes/orange_mist.gdshader")
	mat.set_shader_parameter("duration",duration)
	rect.material=mat
	parent.add_child(rect)
	return rect

static func rig(c:CanvasItem, anchor:Vector2, width:float, t:float) -> void:
	var top := anchor + Vector2(sin(t*4.)*.09,-.86)*width
	for x in [-.46,-.26,0.,.26,.46]:
		var a := top+Vector2(x,.16)*width
		var b := anchor+Vector2(x*.49,0)*width
		c.draw_line(a,b,Color("25251c"),2.,true)
		c.draw_line(a,b,Color("ead7a4"),.85,true)
	var dims := Vector2(width,width*.547)
	c.draw_texture_rect(SILK,Rect2(top-dims*.5,dims),false)

# Time relative to impact. Each payload leaves the moving aircraft and
# retains its horizontal velocity until it reaches its own patch of ground.
static func fly(c:CanvasItem,id:String,at:Vector2,t:float,s:float) -> void:
	var speed := 184. if id!="bird_dog" else 140.
	var height := 89.
	var plane := at/s+Vector2(speed*(t+.16),-height)
	var width := 88. if id=="bird_dog" else (160. if id=="b52" else 125.)
	var tex := JET if id in ["napalm_f4","artillery_105"] else TRANSPORT
	var dims := Vector2(width,width*.73)*s
	c.draw_texture_rect(tex,Rect2(plane*s+Vector2(0,77*s)-dims*.5,dims),false,Color(0,0,0,.19))
	if id in ["napalm_f4","b52","artillery_105","agent_orange"]:
		for i in (6 if id=="b52" else 3):
			var age := (t+.52-i*.105)/.52
			if age<0 or age>1: continue
			var pos := plane+Vector2(-30.*age,height*age*age)
			c.draw_set_transform(pos*s,atan2(2.*height*age,65.),Vector2.ONE*s)
			c.draw_colored_polygon(PackedVector2Array([Vector2(-9,-5),Vector2(-4,-3),Vector2(5,-3),Vector2(9,0),Vector2(5,3),Vector2(-4,3),Vector2(-9,5)]),Color("202119"))
			c.draw_line(Vector2(-4,0),Vector2(5,0),Color("ff953a") if id=="agent_orange" else Color("aba16b"),3.)
			c.draw_set_transform(Vector2.ZERO)
	c.draw_texture_rect(tex,Rect2(plane*s-dims*.5,dims),false)


static func cargo_texture(id:String) -> Texture2D:
	match id:
		"reinforce":
			var frames := load("res://assets/characters/boxhead_frames.tres") as SpriteFrames
			return frames.get_frame_texture("handgun_stand_2",0)
		"pack_supply","pack_medical","pack_repair","pack_survey","pack_courier","pack_screen","field_lantern","field_lure","field_lotus","field_stasis","field_stretcher","field_relay","field_crossing","support_smoke","transport_evacuator":return StratagemData.load_field_art(id)
		"barricade_sandbags": return WALL
		"furry_mech": return load("res://assets/vehicles/boykisser_mech.png")
		"jeep_m151":return preload("res://assets/vehicles/jeep_delivery.svg")
	return CRATE

static var blasts: Array[Texture2D] = []

static func explosion_frames() -> Array[Texture2D]:
	if blasts.is_empty():
		for i in range(1,19):
			blasts.append(load("res://assets/effects/explosion/%02d.png"%i))
	return blasts
