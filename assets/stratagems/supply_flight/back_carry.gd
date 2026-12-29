extends Sprite2D
## Single visual item, attached to the game's torso bone. No gameplay, HUD or input.
const FAMILY:Dictionary={"prc25":true,"pack_supply":true,"pack_medical":true,"pack_repair":true,"pack_survey":true,"pack_courier":true,"pack_screen":true}
const PACK:Texture2D=preload("res://assets/stratagems/supply_flight/wear_radio_turnaround.svg")
const PACKS:Dictionary={"prc25":PACK,"pack_supply":preload("res://assets/stratagems/supply_flight/wear_supply_turnaround.svg"),"pack_medical":preload("res://assets/stratagems/supply_flight/wear_medical_turnaround.svg"),"pack_repair":preload("res://assets/stratagems/supply_flight/wear_repair_turnaround.svg"),"pack_survey":preload("res://assets/stratagems/supply_flight/wear_survey_turnaround.svg"),"pack_courier":preload("res://assets/stratagems/supply_flight/wear_courier_turnaround.svg"),"pack_screen":preload("res://assets/stratagems/supply_flight/wear_screen_turnaround.svg")}
static var frame_cache:Dictionary={}
var current:String=""
var rendered_direction:int=-1
var _last_torso_layer:int=-256
var _last_height:float=-1.
var _last_neck:float=-999.
var torso_art:Sprite2D
var straps:Sprite2D
static func cel(octant:int,row:int,id:String="prc25")->Texture2D:
 var k:="%s:%d"%[id,row*8+octant]
 if not frame_cache.has(k):
  var atlas:=AtlasTexture.new();atlas.atlas=PACKS.get(id,PACK);atlas.region=Rect2(128*octant,128*row,128,128);atlas.filter_clip=true;frame_cache[k]=atlas
 return frame_cache[k]
func attach(rig:Node2D)->bool:
 if not is_instance_valid(rig) or not rig.has_method("get_part"):return false
 torso_art=rig.get_part("torso") as Sprite2D
 if not is_instance_valid(torso_art) or torso_art.get_parent()==null:return false
 if get_parent()==null:torso_art.get_parent().add_child(self)
 name="FieldBackwear";texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR
 if straps==null:
  straps=Sprite2D.new();straps.name="WovenShoulders";straps.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR
  add_child(straps)
 hide();return true
func equip(id:String,direction:int)->bool:
 if id!="" and not FAMILY.has(id):return false
 current=id;rendered_direction=-1
 if current.is_empty():texture=null;straps.texture=null;hide();return true
 face(direction);return true
func face(direction:int)->void:
 if current.is_empty() or not is_instance_valid(torso_art):return
 var octant:=posmod(direction,8)
 var rear:=octant in [5,6,7]
 var w:=absf(torso_art.get_rect().size.x*torso_art.scale.x);var h:=absf(torso_art.get_rect().size.y*torso_art.scale.y)
 if w<1. or h<1.:hide();return
 var neck:=torso_art.position.y+torso_art.get_rect().position.y*torso_art.scale.y
 if octant==rendered_direction and torso_art.z_index==_last_torso_layer and is_equal_approx(h,_last_height) and is_equal_approx(neck,_last_neck):return
 rendered_direction=octant;_last_torso_layer=torso_art.z_index;_last_height=h;_last_neck=neck
 z_index=torso_art.z_index+1 if rear else torso_art.z_index-1
 if FAMILY.has(current):
  # A single authored solid seen from eight *different* angles; light does not mirror with the character.
  centered=false;offset=-Vector2(64,35);flip_h=false;texture=cel(octant,0,current)
  scale=Vector2.ONE*clampf(h/62.,.83,1.19)/1.32
  var seated:=cos(PI*.25*octant)*16. if rear else 0.
  position=Vector2(torso_art.position.x+seated,neck+2.6)
  straps.centered=false;straps.offset=offset;straps.position=Vector2(-seated*.84/scale.x,0.);straps.texture=cel(octant,1,current);straps.visible=true
  # The carrying body is behind a forward-facing torso; only its thin shoulder loops may cross the upper edge.
  straps.z_index=(torso_art.z_index+1)-z_index
 show()

func wear_center_world()->Vector2:
 if FAMILY.has(current):
  var theta:=PI*.25*rendered_direction
  # The atlas origin is at the neck: the midpoint of the canvas sack is below and behind it.
  return to_global(Vector2(-23.5*cos(theta),23.*.96-23.5*sin(theta)*.36)*1.32)
 return to_global(Vector2(0.,7.))
