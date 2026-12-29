extends Node
var failures:=0
func ck(ok:bool,label:String)->void:
 print("REBIND ",label," ok=",ok)
 if not ok:failures+=1
func _ready()->void:run.call_deferred()
func run()->void:
 print("REBIND contour test start cores=",OS.get_processor_count())
 var contour_worker=load("res://world/missions/actor_contour_batch.gd")
 var jobs:Array=[]
 var expected_contours:Array=[]
 for n in range(32):
  var a:=PackedVector2Array([Vector2(0,0),Vector2(3,0),Vector2(3,3),Vector2(0,3)])
  var x:=1.0 if n%2==0 else 4.0
  var b:=PackedVector2Array([Vector2(x,1),Vector2(x+2,1),Vector2(x+2,4),Vector2(x,4)])
  var all:=a.duplicate();all.append_array(b)
  jobs.append([[a,b],all])
  expected_contours.append(contour_worker.combine([a,b],all))
 var batch=contour_worker.new()
 print("REBIND contour inputs prepared=",jobs.size())
 var results:Array=batch.run(jobs,mini(4,maxi(1,ceili(float(OS.get_processor_count())*.5))))
 print("REBIND contour outputs=",results.size())
 ck(results==expected_contours,"parallel geometry union equals original sequential contours (joined and disconnected)")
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
 var compact:=true
 for skin in ["runner","zombie","screamer","spitter","swamper","bomber","tank","devil"]:
  if not rig.configure(skin,z.visual_root.char_sprite.scale,z.visual_root.char_sprite.offset):
   ok=false;continue
  rig.reset_life_pose()
  compact=compact and rig._hidden_parts.is_empty() and rig._joint_sockets.is_empty() and rig.part_count()==15 and rig.illustration_sprites().size()==16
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
 ck(compact,"all eight infected use 15 painted parts without 27 permanently hidden legacy sprites")
 var legacy_ok:bool=rig.configure("gijoe",z.visual_root.char_sprite.scale,z.visual_root.char_sprite.offset)
 legacy_ok=legacy_ok and rig._hidden_parts.size()==15 and rig._joint_sockets.size()==12
 for name in rig.ORDER:
  var bone:Node=rig._bones[name]
  var first:Node=rig._joint_sockets.get(name,rig._hidden_parts[name])
  legacy_ok=legacy_ok and bone.get_child(0)==first
  legacy_ok=legacy_ok and rig._hidden_parts[name].get_index()<rig._parts[name].get_index()
 ck(legacy_ok,"fallback legacy skin restores original layer order")
 print("REBIND_RESULT failures=",failures)
 get_tree().quit(1 if failures else 0)
