extends "res://assets/characters/enemy_reference_rig.gd"
## Opt-in art study only: an infected civilian resident of fictional Delta-9,
## not a new hostile human faction. Original class, sockets, atlas pivots,
## damage/crawl state and all gameplay systems remain the base ZMB-01.
const CLOTH=preload("res://assets/characters/resident_study/local_worker.svg")
const ART:Dictionary={"head":true,"torso":true,"pelvis":true,"upper_arm_left":true,"upper_arm_right":true,"thigh_left":true,"thigh_right":true,"shin_left":true,"shin_right":true,"foot_left":true,"foot_right":true}
static var _resident_cells:Dictionary={}
func _set_direction(direction:int)->void:
 var changed:=direction!=_direction
 super._set_direction(direction)
 if not changed or not is_configured() or _skin!="zombie":return
 var pose:Dictionary=_skin_data["directions"].get(str(direction),{})
 for part in ART:
  var info:Dictionary=pose.get(part,{})
  if not info.has("independent_rect"):continue
  var r:Array=info["independent_rect"];var region:=Rect2(float(r[0]),float(r[1]),float(r[2]),float(r[3]))
  var key:=str(region)
  if not _resident_cells.has(key):
   var a:=AtlasTexture.new();a.atlas=CLOTH;a.region=region;a.filter_clip=true;_resident_cells[key]=a
  get_part(part).texture=_resident_cells[key]
