extends Node
## Existing fictional vehicle seat, then ordinary walking input. No combat,
## firing, targeting, or equipment functionality is exercised.
const PORT:=17998
var nm:Node
var world:MissionWorld
var vehicle:FurryMech
var host:=true
var t0:=0
var step:=0
var ack:=0
var failures:=0
var exit_pos:=Vector2.ZERO
var walk_started:=0
func check(ok:bool,label:String)->void:
 print("VEHICLE_INPUT_LAN ", "host" if host else "client"," ",label," ok=",ok)
 if not ok:failures+=1
func _ready()->void:
 process_mode=Node.PROCESS_MODE_ALWAYS;get_tree().current_scene=null
 host=not OS.get_cmdline_user_args().has("--client")
 nm=get_node("/root/NetworkManager")
 nm.client_ping_requested.connect(func(_peer,pos):
  if pos.x==-10000.:ack=maxi(ack,roundi(pos.y)))
 t0=Time.get_ticks_msec()
 if host:assert(nm.host_game(PORT)==OK)
 else:assert(nm.join_game("127.0.0.1",PORT)==OK)
func _process(_delta:float)->void:
 if not host and step==4:return
 var now:=Time.get_ticks_msec()
 if now-t0>90000:push_error("vehicle input LAN timeout "+str(step));get_tree().quit(1);return
 if host and step==0 and nm.players_info.size()==2:
  step=1;nm.start_operation(777,1,{1:["pistol"],2:["pistol"]})
 if not is_instance_valid(world):
  world=get_tree().current_scene as MissionWorld
  if not is_instance_valid(world):return
  world.set_process(false);world._end_intro();world.phase="station"
  if host:
   for node in world.entities.get_children():
    if node is CreatureBase and not node is PlayerEntity:node.set_physics_process(false);node.set_process(false)
   var rider:=world._get_player_by_index(2)
   rider.global_position=world.landing_pos
   vehicle=FurryMech.new();world.entities.add_child(vehicle)
   vehicle.global_position=rider.global_position
   vehicle.set_process(false);vehicle.set_physics_process(false)
  else:step=1;nm.send_client_ping(Vector2(-10000.,1.))
 if host:
  var rider:=world._get_player_by_index(2)
  if not is_instance_valid(rider):return
  if step==1 and ack>=1:
   check(vehicle.enter(rider) and rider.input_locked and not rider.visible,"real seat claimed")
   step=2
  elif step==2 and ack>=2:
   check(vehicle.exit()==rider and not rider.input_locked and rider.visible,"real seat released")
   exit_pos=rider.global_position;step=3
   world.mission_state["qa_exit_pos"]=exit_pos
  elif step==3 and ack>=3 and rider.global_position.distance_to(exit_pos)>10.:
   check(rider.remote_move_vec.x>.5 or rider.velocity.x>.5,"ordinary walking input returned to on-foot avatar")
   step=4
   world.mission_state["qa_walk_confirmed"]=true
  elif step==4 and ack>=4:
   check(not rider.input_locked and rider.visible and not rider.collision_shape.disabled,"host input, visual and collision unlocked")
   finish()
 else:
  var local:=world._get_local_player()
  if not is_instance_valid(local):return
  if step==1 and is_instance_valid(local.network_mech):
   check(local.input_locked and not local.visible and local._network_vehicle_claim,"replica owns seat and hides avatar")
   nm.send_client_ping(Vector2(-10000.,2.));step=2
  elif step==2 and not is_instance_valid(local.network_mech) and world.mission_state.has("qa_exit_pos"):
   check(not local.input_locked and local.visible and not local._network_vehicle_claim,"replica releases seat and restores foot control")
   Input.action_press("p1_move_right");walk_started=now
   nm.send_client_ping(Vector2(-10000.,3.));step=3
  elif step==3 and bool(world.mission_state.get("qa_walk_confirmed",false)):
   Input.action_release("p1_move_right")
   check(not local.input_locked and local.visible and not local.collision_shape.disabled,"local visual and input remain available after movement")
   nm.send_client_ping(Vector2(-10000.,4.));step=4
   await get_tree().create_timer(.6).timeout
   finish()
  elif step==3 and now-walk_started>5000:
   Input.action_release("p1_move_right");check(false,"on-foot movement confirmation timeout");finish()

func finish()->void:
 print("VEHICLE_INPUT_LAN_RESULT host=",host," failures=",failures)
 get_tree().quit(1 if failures else 0)
