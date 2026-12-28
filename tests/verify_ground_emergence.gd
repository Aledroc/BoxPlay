extends Node
var failures:=0
func check(ok:bool,caption:String)->void:
 print("GROUND_EMERGE ",caption," ok=",ok)
 if not ok:failures+=1
func _ready()->void:run.call_deferred()
func frames(n:int=3)->void:
 for i in n:await get_tree().process_frame
func capture(name:String)->void:
 if not OS.get_cmdline_user_args().has("--capture"):return
 await RenderingServer.frame_post_draw;get_viewport().get_texture().get_image().save_png("/tmp/lotus-fixes/emerge-"+name+".png")
func advance(actor:CreatureBase,seconds:float)->void:
 for i in ceili(seconds/.05):
  if not actor.is_emerging:break
  actor._physics_process(.05)
func dry_points(w:MissionWorld,base:Vector2)->Array[Vector2]:
 var pts:Array[Vector2]=[]
 for radius in [95.,140.,190.,230.]:
  for i in 16:
   var p:Vector2=base+Vector2.from_angle(float(i)*TAU/16.)*radius
   if w.is_spawn_pos_walkable(p,20.) and w.current_room.is_ground_mark_surface(p,12.) and not pts.any(func(q):return p.distance_to(q)<62.):pts.append(p)
   if pts.size()>=4:return pts
 return pts
func run()->void:
 var w:=load("res://world/missions/mission_world.tscn").instantiate() as MissionWorld
 w.mission_seed=777;w.difficulty_index=3;add_child(w)
 for i in 10:await get_tree().physics_frame
 w.set_process(false);w.set_physics_process(false);w._end_intro();w.phase="station"
 var p:=w._get_local_player();p.set_physics_process(false)
 var points:=dry_points(w,w.landing_pos)
 if points.size()<4:check(false,"dry grounded test positions");get_tree().quit(1);return
 var point:=points[0]
 p.global_position=w.landing_pos
 w.camera.global_position=point;w.camera.reset_smoothing();w.camera.force_update_scroll()
 w._hud.set_insertion_hud_alpha(1.)
 var z:=w.spawn_zombie(point)
 z.set_physics_process(false)
 z.facing_direction=Vector2.DOWN
 var body:=z.visual_root.get_node("BodyParts") as Node2D
 var base_scale:Vector2=z.visual_root.scale
 var full_hp:=z.health
 z.take_damage(25.)
 await frames(4)
 var underground:bool=z.is_ground_emerging() and z.collision_shape.disabled and z.health==full_hp and z.visual_root._illustration_light.get_shader_parameter("ground_reveal")==1.
 await capture("01-soil")
 advance(z,.38);await frames(4)
 var offset:float=body.position.y-z.visual_root._ground_rig_origin.y
 var emerging:bool=z.is_ground_emerging() and offset>2. and z.global_position.distance_to(point)<.01 and z.visual_root.scale==base_scale
 await capture("02-head")
 advance(z,.30);await frames(4);await capture("03-body")
 advance(z,.25);await frames(4);await capture("04-rise")
 advance(z,.40);await frames(4)
 var ready:bool=not z.is_emerging and not z.collision_shape.disabled and is_equal_approx(body.position.y,z.visual_root._ground_rig_origin.y) and z.visual_root._illustration_light.get_shader_parameter("ground_reveal")==0.
 await capture("05-upright")
 z.take_damage(1.)
 check(underground and emerging and ready and z.health<full_hp,"real normal zombie reveals from soil without scaling, no underground interaction, collision restored")
 # No unrelated attack/projectile test: move the operative beyond the
 # ability radius while keeping the camera on the actual birth.
 p.global_position=points[1]+Vector2(720,0)
 var all_ground:=true
 for kind in ["brute","runner","devil","screamer","spitter","bomber","tank","swamper","queen"]:
  var special:=w.spawn_monster(points[1],kind,0,true) as CreatureBase
  special.set_physics_process(false)
  var origin:=special.global_position
  var scale:Vector2=special.visual_root.scale
  var duration:float=special.emerge_total
  var source:="nest" if kind=="queen" else "ground"
  if kind=="queen":
   special.spawn_cooldown_timer=0.
   special.current_target=p
  advance(special,duration*.49);await frames(3)
  var safe:bool=special.is_ground_emerging() and special.emerge_source==source and special.global_position.distance_to(origin)<.01 and special.visual_root.scale==scale and special.collision_shape.disabled
  if kind=="bomber":safe=safe and not special.fuse_active
  if kind=="queen":
   safe=safe and special.active_minions.is_empty() and special.acid_charge_remaining==0. and special.visual_root._queen_motion.get_shader_parameter("ground_reveal")==1. and special.visual_root.char_sprite.position.y>3.
   w.camera.zoom=Vector2(1.7,1.7);w.camera.global_position=origin;w.camera.reset_smoothing();w.camera.force_update_scroll()
   await frames(3);await capture("queen-nest-early")
   advance(special,duration*.18);await frames(4);await capture("queen-nest")
  advance(special,duration+.05);await frames(3)
  var finished:bool=not special.is_emerging and not special.collision_shape.disabled
  if kind=="queen":
   finished=finished and special.visual_root._queen_motion.get_shader_parameter("ground_reveal")==0.
   var brood:Array=special.spawn_minions(2)
   finished=finished and brood.size()==2 and brood.all(func(child):return child.is_ground_emerging() and child.emerge_source=="ground")
   for child in brood:child.queue_free()
  all_ground=all_ground and safe and finished
  print("EMERGE_KIND ",kind," source=",source," ok=",safe and finished)
  special.queue_free();await frames(2)
 # A genuinely walkable flooded surface (not a deep river or a bridge).
 var wet_point:=Vector2.INF
 for district in w.plan.get("rice_paddies",[])+w.plan.get("marsh_districts",[]):
  var center:Vector2=district.get("pos",district.get("center",Vector2.INF))
  if not center.is_finite():continue
  for r in [0.,30.,60.,90.,120.,160.,200.]:
   for i in 12:
    var trial:Vector2=center+Vector2.from_angle(float(i)*TAU/12.)*r
    if w.is_spawn_pos_walkable(trial,12.) and w.current_room.footstep_surface_at(trial)=="water":wet_point=trial;break
   if wet_point.is_finite():break
  if wet_point.is_finite():break
 if not wet_point.is_finite():
  for x in range(90,int(w.plan.map_width)-90,80):
   for y in range(90,int(w.plan.map_height)-90,80):
    var trial:=Vector2(x,y)
    if w.current_room.footstep_surface_at(trial)=="water" and w.is_spawn_pos_walkable(trial,12.):wet_point=trial;break
   if wet_point.is_finite():break
 var swim_ok:=false
 if wet_point.is_finite():
  var sw:=w.spawn_swamper(wet_point)
  sw.set_physics_process(false)
  w.camera.global_position=wet_point;w.camera.reset_smoothing();w.camera.force_update_scroll()
  p.global_position=wet_point+Vector2(120,0)
  advance(sw,.60);await frames(6);await capture("swamper-water")
  swim_ok=sw.is_ground_emerging() and sw.emerge_source=="water" and sw.collision_shape.disabled
  advance(sw,1.5);await frames(3)
  swim_ok=swim_ok and not sw.is_emerging and not sw.collision_shape.disabled
  sw.queue_free()
 print("EMERGE_WET_SURFACE ",wet_point," ok=",swim_ok)
 check(all_ground and swim_ok,"all terrestrial types, queen brood and flooded swamper reveal and restore")
 var restored:=w.spawn_monster(points[2],"normal",0,false) as CreatureBase
 restored.set_physics_process(false)
 var ordinary:=not restored.is_emerging
 var host:=w.spawn_zombie(points[3],"brute");host.set_physics_process(false)
 advance(host,.45)
 var bytes:=PackedByteArray();w._append_enemy_action_pose(bytes,321,host)
 var pose:Vector3i=w._read_enemy_action_poses(bytes).get(321,Vector3i.ZERO)
 restored.set_meta("network_visual_puppet",true)
 w._apply_enemy_action_pose(restored,pose)
 var replica_ok:=restored.is_ground_emerging() and pose.z>0 and bytes.size()==WorldScene.ENEMY_POSE_RECORD
 w._apply_enemy_action_pose(restored,Vector3i.ZERO)
 var water_ok:=false
 for wb:Dictionary in w.plan.get("water_bodies",[]):
  var wet:Vector2=wb.get("pos",Vector2.ZERO)
  if not w.is_pos_in_water(wet):continue
  var wet_actor:=w.spawn_zombie(wet)
  wet_actor.set_physics_process(false)
  water_ok=not wet_actor.is_ground_emerging()
  wet_actor.queue_free()
  break
 if not water_ok:
  for river:Dictionary in w.plan.get("rivers",[]):
   var pts:Variant=river.get("points",[])
   for wet:Vector2 in pts:
    if not w.is_pos_in_water(wet):continue
    water_ok=not w.is_spawn_pos_walkable(wet,12.)
    break
   if water_ok:break
 check(ordinary and replica_ok and not restored.is_emerging and water_ok,"restored actors do not respawn, wet ground is rejected, existing replica pose shows and clears reveal")
 print("GROUND_EMERGE_RESULT failures=",failures)
 get_tree().quit(1 if failures else 0)
