extends Node
var failures:=0
func ck(ok:bool,label:String)->void:
 print("REBIND ",label," ok=",ok)
 if not ok:failures+=1
func _ready()->void:run.call_deferred()
func run()->void:
 var visual_script=load("res://assets/characters/boxhead_visual.gd")
 var cadence_ok:=true
 for elapsed in range(1,13):
  cadence_ok=cadence_ok and visual_script.crowd_shadow_refresh_allowed(100+elapsed,100,false,true)==(elapsed>=5)
  cadence_ok=cadence_ok and visual_script.crowd_shadow_refresh_allowed(100+elapsed,100,true,true)
  cadence_ok=cadence_ok and visual_script.crowd_shadow_refresh_allowed(100+elapsed,100,false,false)
 ck(cadence_ok,"ordinary crowded walk amortized only under low FPS; changed pose and sparse crowds immediate")
 var z:=load("res://entities/zombie.tscn").instantiate() as CreatureBase
 add_child(z);z.set_physics_process(false);z.visual_root.set_process(false)
 var rig:Node=z.visual_root.get("_body_rig")
 var ok:=true
 for skin in ["runner","zombie","screamer","spitter","swamper","bomber","tank","devil"]:
  if not rig.configure(skin,z.visual_root.char_sprite.scale,z.visual_root.char_sprite.offset):
   ok=false;continue
  rig.reset_life_pose()
  rig.set_gait_identity(17,"normal",2)
  var state:Dictionary={"burn":2,"jaw":1}
  rig.record_hit(state,"forearm_left",rig.get_part("forearm_left").to_global(rig.get_part("forearm_left").get_rect().get_center()),true,1.)
  rig.apply_trauma(state,false,Vector2.RIGHT)
  var arm:Sprite2D=rig.get_part("forearm_left")
  var slot:Variant=arm.get_instance_shader_parameter("surface_slot")
  var wound:Variant=arm.get_instance_shader_parameter("wound")
  ok=ok and float(slot)>=0.
  var atlas_path:="res://assets/characters/skeletons/variants/%s_rice_paddy.webp"%skin
  var textures:Dictionary={}
  for cycle in 2:
   for direction in 8:
    rig._set_direction(direction)
    for part in rig.ORDER:
     var art:Sprite2D=rig.get_part(part)
     var tex:=art.texture as AtlasTexture
     if not tex or tex.atlas.resource_path!=atlas_path:ok=false;continue
     var expected:Array=rig._skin_data.directions[str(direction)][part].independent_rect
     ok=ok and tex.region==Rect2(expected[0],expected[1],expected[2],expected[3])
     var key:="%d:%s"%[direction,part]
     if cycle==0:textures[key]=tex
     else:ok=ok and textures[key]==tex
    var expected_jaw:=0. if direction>=5 else (1. if direction<2 else (-1. if direction>2 else .01))
    var head:Sprite2D=rig.get_part("head")
    ok=ok and is_equal_approx(float(head.get_instance_shader_parameter("jaw_cut")),expected_jaw)
    ok=ok and arm.get_instance_shader_parameter("surface_slot")==slot and arm.get_instance_shader_parameter("wound")==wound
  rig.update_death_pose(.25,Vector2.RIGHT)
  ok=ok and (rig.get_part("head").texture as AtlasTexture).atlas.resource_path==atlas_path
 ck(ok,"eight infected skins, repeated eight angles, stable painted state, jaw and corpse atlas")
 print("REBIND_RESULT failures=",failures)
 get_tree().quit(1 if failures else 0)
