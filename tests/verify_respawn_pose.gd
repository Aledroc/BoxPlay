extends Node2D
## Pure avatar lifecycle and visual bones. No damage source, attack or
## equipment functionality under test.
const SKINS=["boxhead","gijoe","bond","swat","bambo","chief","gordon","mando","deadpool","rambo","robocop","kratos","leon","boykisser"]
var failures:=0
var checks:=0
var baseline:=false
func check(ok:bool,label:String)->void:
 checks+=1
 if not ok:failures+=1;print("RESPAWN FAIL ",label)
func _ready()->void:
 baseline=OS.get_cmdline_user_args().has("--baseline")
 call_deferred("run")
func run()->void:
 for skin in SKINS:
  var actor:=load("res://entities/player.tscn").instantiate() as PlayerEntity
  actor.skin_id=skin;actor.use_mouse_aim=false;add_child(actor);actor.set_physics_process(false)
  var vis=actor.visual_root
  var rig=vis._body_rig
  var skeleton_id:int=rig._skeleton.get_instance_id() if rig.is_configured() else 0
  # The character can die after crouching; the live avatar should stand
  # on both legs again the instant the next life arrives.
  actor.is_crouching=true
  for i in 12:vis._sync_visuals(.05)
  actor.is_dead=true;actor.health=0.
  for i in 12:vis._sync_visuals(.05)
  actor.resurrect(100.,Vector2(120.,130.))
  if baseline:
   for i in 12:vis._sync_visuals(.05)
   var crouch_amount:float=rig._crouch if rig.is_configured() else 0.
   print("RESPAWN_BASELINE skin=",skin," crouched=",actor.is_crouching," rig_crouch=",crouch_amount," death_progress=",rig._death_progress)
   check(actor.is_crouching,"reproduced inherited crouch "+skin)
  else:
   vis._sync_visuals(.05)
   check(not actor.is_dead and not actor.is_crouching and not actor.is_diving and not actor.is_sprinting,"new life posture "+skin)
   if rig.is_configured():
    check(rig._skeleton.get_instance_id()==skeleton_id and rig.part_count()==15,"same complete skeleton "+skin)
    check(rig.get_part("foot_left").is_visible_in_tree() and rig.get_part("foot_right").is_visible_in_tree(),"both visible feet "+skin)
    check(absf(rig._bones["torso"].rotation)<.25 and rig._crouch<.15 and rig._crawl_blend<.01 and rig._death_progress==0.,"upright first visible frame "+skin)
   actor.velocity=Vector2(100.,0.)
   for i in 12:vis._sync_visuals(.05)
   if rig.is_configured():
    check(rig._locomotion_mode=="walk" and rig._crouch<.05 and rig._crawl_blend<.01,"ordinary walk after respawn "+skin)
    for direction in 8:
     actor.facing_direction=Vector2.from_angle(float(direction)*PI/4.)
     actor.velocity=actor.facing_direction*100.
     for i in 12:vis._sync_visuals(.05)
     var torso:=rig.get_part("torso") as Sprite2D
     var lf:=rig.get_part("foot_left") as Sprite2D
     var rf:=rig.get_part("foot_right") as Sprite2D
     check(rig._direction==direction and lf.is_visible_in_tree() and rf.is_visible_in_tree() and lf.texture!=null and rf.texture!=null and lf.global_position.y>torso.global_position.y and rf.global_position.y>torso.global_position.y,"two complete foot sprites below torso "+skin+" octant "+str(direction))
    # Repeated collapse must start a fresh pose, not instantly reuse progress 1.
    actor.is_dead=true;actor.health=0.;vis._sync_visuals(.05)
    check(rig._death_progress<.25,"second collapse restarts "+skin)
    actor.resurrect(100.,Vector2(120.,130.));vis._sync_visuals(.05)
    check(rig._death_progress==0. and rig.get_part("foot_left").is_visible_in_tree() and rig.get_part("foot_right").is_visible_in_tree(),"second resurrection complete "+skin)
  actor.queue_free()
  await get_tree().process_frame
 print("RESPAWN_RESULT baseline=",baseline," checks=",checks," failures=",failures)
 get_tree().quit(1 if failures else 0)
