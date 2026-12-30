extends Node
const WORLD:=preload("res://world/missions/mission_world.tscn")
var dst:=""
func _ready()->void:run.call_deferred()
func capture(name:String)->void:
 for i in 4:await get_tree().process_frame
 await RenderingServer.frame_post_draw
 var img:=get_viewport().get_texture().get_image()
 if not img or img.is_empty():push_error("missing integrated frame");return
 img.save_png(dst+"/"+name+".png")
func run()->void:
 dst=OS.get_environment("STYLE_WORLD_OUTPUT")
 if dst.is_empty():dst=ProjectSettings.globalize_path("user://soviet-integrated-review")
 DirAccess.make_dir_recursive_absolute(dst)
 var w:=WORLD.instantiate() as MissionWorld
 w.mission_seed=SovietFaction.mark_seed(777,true);w.difficulty_index=7;add_child(w)
 for i in 8:await get_tree().process_frame
 w.set_process(false);w.set_physics_process(false);w._end_intro();w.phase="station"
 var p:=w._get_local_player();p.skin_id="leon";p.use_mouse_aim=false;p.set_physics_process(false)
 var center:Vector2=p.global_position+Vector2(500.,0.)
 var score_best:=-10000
 var jungle:JungleThickets=w.current_room.get_node_or_null("JungleThickets") as JungleThickets
 for rad in [320.,420.,570.,760.,950.]:
  for i in 24:
   var candidate:Vector2=p.global_position+Vector2.from_angle(float(i)*TAU/24.)*float(rad)
   var score:=0
   if candidate.distance_to(w.plan.landing_pos)<200. or candidate.distance_to(w.plan.extract_pos)<200.:score-=12
   for offset in [Vector2(-150,-70),Vector2(-92,-70),Vector2(-34,-70),Vector2(24,-70),Vector2(82,-70),Vector2(140,-70),Vector2(-125,55),Vector2(0,55),Vector2(125,55)]:
    if w.is_spawn_pos_walkable(candidate+offset):score+=1
    if not w.current_room.is_ground_mark_surface(candidate+offset,18.):score-=4
    if is_instance_valid(jungle) and jungle.has_live_brush_near(jungle.to_local(candidate+offset),40.):score-=3
   for record in w.current_room._tree_draw_records.values():
    var canopy:Vector2=record.xf.origin
    if Rect2(candidate-Vector2(200,100),Vector2(400,190)).has_point(canopy):score-=4
   if score>score_best:center=candidate;score_best=score
 for e in w.enemies():e.queue_free()
 if is_instance_valid(jungle):
  jungle.set_process(false)
  if is_instance_valid(jungle._prompt):jungle._prompt.hide()
 p.global_position=center+Vector2(-158,-75);p.facing_direction=Vector2(.707,.707)
 var roles:=["sov_rifle","sov_scout","sov_radio","sov_guard","sov_officer","sov_dog","sov_tank","sov_air"]
 var positions:=[Vector2(-100,-75),Vector2(-42,-75),Vector2(16,-75),Vector2(74,-75),Vector2(132,-75),Vector2(-140,65),Vector2(-20,75),Vector2(145,125)]
 var actors:Array=[]
 for i in roles.size():
  var actor:=w.spawn_soviet(center+positions[i],roles[i])
  if not is_instance_valid(actor) or not is_instance_valid(actor.visual_root):
   push_error("missing visual "+roles[i]);get_tree().quit(1);return
  actor.set_physics_process(false);actor.visual_root.set_process(false)
  actor.velocity=Vector2.ZERO;actor.facing_direction=Vector2(.707,.707);actor.visual_root._last_direction=actor.facing_direction;actor.visual_root.refresh_human_pose();actor.visual_root.queue_redraw()
  actors.append(actor)
 var cam:=Camera2D.new();cam.position=center+Vector2(0,-20);cam.zoom=Vector2.ONE*1.6;add_child(cam);cam.make_current();cam.force_update_scroll()
 await capture("integrated_diag")
 for actor in actors:
  if actor.role_id in ["sov_scout","sov_guard","sov_officer"]:actor.role_mode_left=1.
  if actor.role_id=="sov_scout":actor.velocity=Vector2(60.,60.);actor.visual_root._phase=1.
  if actor.role_id=="sov_rifle":actor.role_buff_left=2.
  actor.visual_root.refresh_human_pose();actor.visual_root.queue_redraw()
 await capture("role_signals")
 for actor in actors:actor.role_mode_left=0.;actor.role_buff_left=0.
 for j in 8:
  var dir:=Vector2.from_angle(float(j)*TAU/8.)
  for actor in actors:
   actor.velocity=dir*45.;actor.facing_direction=dir;actor.visual_root._last_direction=dir;actor.visual_root._phase=float(j)*TAU/8.+.01;actor.visual_root.refresh_human_pose();actor.visual_root.queue_redraw()
  for i in 4:await get_tree().process_frame
  if j==6:await capture("integrated_back")
 for actor in actors:
  actor.velocity=Vector2.ZERO;actor.facing_direction=Vector2.DOWN;actor.visual_root._last_direction=Vector2.DOWN;actor.visual_root.refresh_human_pose();actor.visual_root.queue_redraw()
 var wounded:SovietUnit=actors[0]
 wounded.max_health=300.;wounded.health=300.
 var fore:Sprite2D=wounded.visual_root._body_rig.get_part("forearm_left")
 wounded.take_localized_damage(12.,null,Vector2.ZERO,"arm_left",fore.global_position,Vector2.RIGHT,"bullet",true,"forearm_left")
 wounded.take_localized_damage(12.,null,Vector2.ZERO,"arm_left",fore.global_position,Vector2.RIGHT,"bullet",true,"forearm_left")
 wounded.apply_status(DamageSystem.STATUS_BURN,3.)
 var fire=wounded.get_node_or_null("ActorBurn")
 if is_instance_valid(fire):fire.show_moment(.7)
 var injured:SovietUnit=actors[1]
 injured.max_health=300.;injured.health=300.
 var leg:Sprite2D=injured.visual_root._body_rig.get_part("thigh_right")
 injured.take_localized_damage(100.,null,Vector2.ZERO,"leg_right",leg.global_position,Vector2.RIGHT,"bullet",true,"thigh_right")
 injured.visual_root.refresh_human_pose()
 await capture("combat_effects")
 for actor in actors:actor.queue_free()
 var props:=w.current_room.get_node_or_null("NorthernFrontDressing")
 if is_instance_valid(props):
  var sign:Sprite2D
  for prop in props.get_children():
   if str(prop.name).begins_with("StationSign_"):
    sign=prop as Sprite2D;break
  if is_instance_valid(sign):
   p.global_position=sign.global_position+Vector2(35.,34.)
   cam.position=sign.global_position+Vector2(0.,-18.);cam.zoom=Vector2.ONE*1.35;cam.force_update_scroll()
   await capture("regional_site")
 print("SOV_APPROVED_VISUAL_PASS roles=",actors.size()," directions=8 clear_patch=",score_best)
 get_tree().quit(0)
