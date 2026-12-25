extends Node
## Real ENet replication of two avatar postures and the existing arrival.
## No damage source, attack or equipment function is tested.
const PORT:=17996
var nm:Node
var world:MissionWorld
var host:=true
var t0:=0
var step:=0
var failures:=0
var ack:=0
var checked_at:=0
func check(ok:bool,label:String)->void:
 print("RESPAWN_LAN ", "host" if host else "client"," ",label," ok=",ok)
 if not ok:failures+=1
func _ready()->void:
 process_mode=Node.PROCESS_MODE_ALWAYS;get_tree().current_scene=null
 host=not OS.get_cmdline_user_args().has("--client")
 nm=get_node("/root/NetworkManager")
 nm.register_player_profile("QA-pose-host" if host else "QA-pose-client","gijoe" if host else "swat")
 nm.client_ping_requested.connect(func(_peer,pos):
  if pos.x==-10000.:ack=maxi(ack,roundi(pos.y)))
 t0=Time.get_ticks_msec()
 if host:assert(nm.host_game(PORT)==OK)
 else:assert(nm.join_game("127.0.0.1",PORT)==OK)
func _process(delta:float)->void:
 if Time.get_ticks_msec()-t0>90000:push_error("respawn LAN timeout "+str(step));get_tree().quit(1);return
 if host and step==0 and nm.players_info.size()==2:
  step=1;nm.start_operation(777,1,{1:["pistol"],2:["pistol"]})
 if not is_instance_valid(world):
  world=get_tree().current_scene as MissionWorld
  if not is_instance_valid(world):return
  world.set_process(false);world._end_intro();world.phase="station"
  if host:
   for node in world.entities.get_children():
    if node is CreatureBase and not node is PlayerEntity:node.set_physics_process(false);node.set_process(false)
   for p in world.players:
    p.is_crouching=true;p.is_dead=true;p.health=0.
  else:step=1
 if world.players.size()!=2:return
 if host:
  world._publish_mission_state(world.objectives[0])
  world._tick_reinforcement_flight(delta)
  if step==1 and ack>=1:
   check(world.revive_dead_players_at(world.landing_pos)==2,"actual existing arrival reserved both slots")
   step=2
  elif step==2 and ack>=2 and not world.reinforcement_in_flight():
   check(validate_pose(),"both authoritative avatars stand with two feet")
   print("RESPAWN_LAN_RESULT host=true failures=",failures)
   get_tree().quit(1 if failures else 0)
 else:
  world._tick_reinforcement_flight(delta)
  if step==1 and world.players.all(func(p):return p.is_dead and p.is_crouching):
   check(true,"both pre-respawn crouched states received")
   nm.send_client_ping(Vector2(-10000.,1.));step=2
  elif step==2 and world.players.all(func(p):return not p.is_dead) and not world.reinforcement_in_flight():
   if checked_at==0:checked_at=Time.get_ticks_msec()
   if Time.get_ticks_msec()-checked_at<500:return
   check(validate_pose(),"both replicated avatars stand with two feet")
   nm.send_client_ping(Vector2(-10000.,2.));step=3
   await get_tree().create_timer(.6).timeout
   print("RESPAWN_LAN_RESULT host=false failures=",failures)
   get_tree().quit(1 if failures else 0)
func validate_pose()->bool:
 var ok:=true
 for p in world.players:
  var rig=p.visual_root._body_rig
  var left:Sprite2D=rig.get_part("foot_left")
  var right:Sprite2D=rig.get_part("foot_right")
  ok=ok and not p.is_dead and not p.is_crouching and not p.airlift_active and p.visible and is_instance_valid(left) and left.is_visible_in_tree() and is_instance_valid(right) and right.is_visible_in_tree() and rig._death_progress==0. and rig._crawl_blend<.01 and rig._crouch<.15
 return ok
