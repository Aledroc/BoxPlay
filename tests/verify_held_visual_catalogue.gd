extends Node2D
## Visual rig + existing artwork only. It never uses an item or sends
## an action. Tests every authored held-image variant, all eight octants
## and four visual postures on the shared character skeleton.
var failures:=0
var checks:=0
var max_grip:=0.
var max_height:=0.
func check(ok:bool,label:String)->void:
 checks+=1
 if not ok:failures+=1;print("HELD_ART_FAIL ",label)
func _ready()->void:call_deferred("run")
func run()->void:
 var p:=load("res://entities/player.tscn").instantiate() as PlayerEntity
 p.skin_id="boxhead";p.use_mouse_aim=false;add_child(p);p.set_physics_process(false)
 var vis=p.visual_root;var rig=vis._body_rig
 var variants:Array[String]=[]
 for filename in DirAccess.get_files_at("res://assets/weapons/held_hd"):
  if filename.ends_with(".png"):variants.append(filename.trim_suffix(".png"))
 variants.sort()
 for id in variants:
  var texture:Texture2D=vis._get_weapon_sprite_tex(id)
  check(is_instance_valid(texture),"existing held artwork "+id)
  if not texture:continue
  rig.set_weapon_mode(id)
  var layout:Dictionary=vis._held_art_layout(texture,rig.held_visual_is_compact())
  var cropped:Texture2D=layout.texture
  var img:=cropped.get_image()
  var bounds:=img.get_used_rect()
  check(bounds.size.x==img.get_width() and bounds.size.y==img.get_height(),"visible canvas "+id)
  for key in ["near","far"]:
   var uv:=Vector2(layout[key])
   var sample:=Vector2i(clampi(floori(uv.x*img.get_width()),0,img.get_width()-1),clampi(floori(uv.y*img.get_height()),0,img.get_height()-1))
   check(img.get_pixelv(sample).a>=.5,"opaque artistic contact "+id+" "+key)
  rig.set_held_art_layout(float(layout.aspect),Vector2(layout.near),Vector2(layout.far))
  rig.set_reference_item_mode(true)
  for stance in ["idle","walk","crouch","run"]:
   for octant in 8:
    var direction:=Vector2.from_angle(float(octant)*PI/4.)
    var speed:=0. if stance=="idle" else 64. if stance=="crouch" else 192. if stance=="run" else 128.
    for i in 12:
     rig.set_call_pose(false,stance=="crouch",0.,.05)
     rig.set_locomotion_mode(stance=="run")
     rig.update_pose(octant,direction,direction*speed,false,true,.05,Color.WHITE)
    var pose:Dictionary=rig.held_visual_pose()
    var error:=float(pose.grip_error)
    max_grip=maxf(max_grip,error)
    max_height=maxf(max_height,float(pose.length)*float(layout.aspect))
    var label:String=id+" "+str(stance)+" "+str(octant)
    check(bool(pose.visible) and error<2.0,"both hands stay aligned "+label)
    check(float(pose.length)*float(layout.aspect)<=21.05,"tall artwork stays within avatar art envelope "+label)
    check(rig.get_part("foot_left").is_visible_in_tree() and rig.get_part("foot_right").is_visible_in_tree(),"both visible feet "+label)
    check(int(pose.z)==(-1 if direction.y<-.50 else 3),"front / back art layer "+label)
 print("HELD_ART_RESULT variants=",variants.size()," checks=",checks," max_grip=",max_grip," max_art_height=",max_height," failures=",failures)
 get_tree().quit(1 if failures else 0)
