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
 var special:=w.spawn_monster(points[1],"bomber") as CreatureBase
 special.set_physics_process(false)
 var origin:=special.global_position
 advance(special,.35)
 var safe:bool=special.is_ground_emerging() and not bool(special.get("fuse_active")) and special.global_position.distance_to(origin)<.01
 advance(special,1.);await frames(3)
 check(safe and not special.is_ground_emerging() and not special.collision_shape.disabled,"special infected abilities wait until the authored emergence completes")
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
