extends Node2D
## Ambient native modular rigs. The props are painted cosmetic shapes and
## stay on the actual hand joint, not free-floating over the character.
const RIG:=preload("res://world/rooms/blue_oyster_npc_rig.gd")
const SEATED:=preload("res://assets/characters/lobby_seated_visual.gd")
var npc_id:=""
var rig:Node2D
var is_dead:=false
var _rest:Dictionary={}
var _item:Node2D
var _clock:=0.
var seated_measurement:Dictionary={}
var _direction:=2
func setup(id:String,data:Dictionary)->bool:
 npc_id=id;name="Camp_"+id.trim_prefix("camp_");position=data.position;_direction=int(data.direction)
 rig=RIG.new();add_child(rig)
 if not rig.configure_social(id):return false
 var face:=Vector2.from_angle(float(_direction)*PI/4.)
 rig.update_pose(_direction,face,Vector2.ZERO,false,false,.035,Color(.96,.96,.91))
 rig.fix_elbow_layers()
 if data.seated:seated_measurement=SEATED.apply(rig,self,_direction,15.2,0.)
 for joint in rig._bones:
  _rest[joint]=rig._bones[joint].rotation
 _item=Node2D.new();_item.name="HandProp"
 var hand:Bone2D=rig._bones["hand_right"]
 hand.add_child(_item);_item.position=Vector2(rig._hands["hand_right"])*.60
 _item.z_index=rig.get_part("hand_right").z_index+1
 _item.draw.connect(_draw_hand_prop)
 _clock=0.;return true
func _process(dt:float)->void:
 if not is_instance_valid(rig) or _rest.is_empty():return
 _clock=fposmod(_clock+dt,42.)
 var breath:=sin(_clock*1.6)
 _joint("head",.035*breath+.055*sin(_clock*.49))
 match npc_id:
  "camp_ember":
   # Seated hands stay on the thigh plane; a gentle fidget of the wrist.
   _joint("upper_arm_right",.10*sin(_clock*1.15));_joint("forearm_right",.14*sin(_clock*1.15+.6));_joint("hand_right",.20*sin(_clock*2.1));_joint("upper_arm_left",.025*breath)
   _item.rotation=.12*sin(_clock*2.1)
  "camp_signal":
   var lift:=.5+.5*sin(_clock*.83)
   _joint("upper_arm_right",-.43*lift);_joint("forearm_right",-.45*lift);_joint("hand_right",.14*sin(_clock*2.))
   _joint("upper_arm_left",.035*breath);_joint("forearm_left",.05*sin(_clock*.93));_item.rotation=.12*sin(_clock*1.1)
  "camp_store":
   var inspect:=.5+.5*sin(_clock*.74)
   _joint("upper_arm_right",-.27*inspect);_joint("forearm_right",-.50*inspect);_joint("hand_right",.10*sin(_clock*1.65));_joint("upper_arm_left",.035*breath)
   _item.rotation=.15*sin(_clock*.74)
func _joint(id:String,offset:float)->void:
 (rig._bones[id] as Bone2D).rotation=float(_rest[id])+offset
func _draw_hand_prop()->void:
 match npc_id:
  "camp_ember":
   # Small stylized utility knife held as an idle scene prop only.
   _item.draw_colored_polygon(PackedVector2Array([Vector2(-2,1),Vector2(2,1),Vector2(2,12),Vector2(-2,12)]),Color("#302b21"))
   _item.draw_colored_polygon(PackedVector2Array([Vector2(-3,12),Vector2(3,12),Vector2(2,20),Vector2(-1,23),Vector2(-3,17)]),Color("#878a78"))
   _item.draw_line(Vector2(-2,13),Vector2(-1,20),Color("#c2bda6"),.8,true)
  "camp_signal":
   _item.draw_rect(Rect2(-4,-9,8,16),Color("#242b23"));_item.draw_rect(Rect2(-3,-8,6,14),Color("#646d49"));_item.draw_line(Vector2(2,-8),Vector2(2,-14),Color("#352e24"),1.3,true)
   _item.draw_rect(Rect2(-2,-6,4,3),Color("#adab73"));_item.draw_line(Vector2(-2,0),Vector2(2,0),Color("#2e392e"),1.2)
  "camp_store":
   _item.draw_colored_polygon(PackedVector2Array([Vector2(-9,-12),Vector2(8,-10),Vector2(8,11),Vector2(-9,9)]),Color("#564b36"))
   _item.draw_colored_polygon(PackedVector2Array([Vector2(-7,-10),Vector2(6,-8),Vector2(6,9),Vector2(-7,7)]),Color("#c9bb8d"))
   for y in [-5.,-1.,3.]:_item.draw_line(Vector2(-5,y),Vector2(4,y+.7),Color("#746b51"),.8,true)
