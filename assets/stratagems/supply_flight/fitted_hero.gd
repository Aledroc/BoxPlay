extends "res://assets/characters/hero_reference_rig.gd"
## Private costume fitting only. Two painted rear-diagonal chest ridges of
## G.I. Joe were slightly off the neck/pelvis line. The other six views and
## all immutable body atlas cells are unchanged. No shared hero script edit.
const GIJOE_REAR_CHEST_SHIFT:Dictionary={5:-6.1,7:6.1} # local rig units; mirrored
func _set_direction(direction:int)->void:
 var changed:=direction!=_direction
 super._set_direction(direction)
 if not changed or not is_configured():return
 var dx:=float(GIJOE_REAR_CHEST_SHIFT.get(direction,0.)) if _skin=="gijoe" else 0.
 var torso:=get_part("torso")
 if torso==null:return
 torso.position.x=dx
 # Keep both independently painted arms attached to their own shoulder
 # caps. The native head, pelvis, torso root and feet are not repositioned.
 if absf(dx)>.01:
  for limb in ["left","right"]:
   var key:String="upper_arm_"+limb
   var home:=Vector2(_bases[key])+Vector2(dx,0.)
   _bases[key]=home
   var b:=get_part(key).get_parent() as Bone2D
   b.rest=Transform2D(0.,home)
