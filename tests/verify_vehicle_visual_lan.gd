extends Node
## Exercises actual equipment delivery and host occupancy with two real peers.
const PORT:=17956
var role:="host"
var baseline:=false
var capture:=false
var nm:Node
var mission:MissionWorld
var jeep:JeepM151
var mech:FurryMech
var started:=0
var ready_flag:=false
var sent_ready:=0
var phase:=0
var phase_time:=0
var expected:Dictionary={}
var received:=0
var failures:=0
var samples:=0
var done:=0
var gait_peak:=0.0
var moved:=false
var released:=false
var mech_start:=Vector2.ZERO
var ack_step:=-1
var jeep_id:=0
func _ready()->void:
 for a in OS.get_cmdline_user_args():
  if a=="--client":role="client"
  if a=="--baseline":baseline=true
  if a=="--capture":capture=true
 nm=get_node("/root/NetworkManager")
 nm.auto_launch_world_on_start=false
 get_tree().current_scene=null
 nm.client_weapon_action_received.connect(func(_peer,id,_value):
  if id=="qa_vehicle_ready":ready_flag=true
  if id=="qa_vehicle_done":done=Time.get_ticks_msec()
  if id=="qa_vehicle_ack" and _value>ack_step:ack_step=_value;phase_time=Time.get_ticks_msec())
 nm.world_event_received.connect(func(id,payload):
  if id=="qa_vehicle_sample":expected=payload.duplicate(true);received=Time.get_ticks_msec())
 started=Time.get_ticks_msec()
 if role=="host":assert(nm.host_game(PORT)==OK)
 else:assert(nm.join_game("127.0.0.1",PORT)==OK)
func _process(_dt:float)->void:
 var now:=Time.get_ticks_msec()
 if now-started>70000:push_error("vehicle test timeout");get_tree().quit(1);return
 if role=="host" and phase==0 and nm.get_connected_peer_count()==1 and nm.players_info.size()==2:
  phase=1;nm.start_operation(777,1,{1:["pistol"],2:["pistol"]})
 if not is_instance_valid(mission):
  mission=get_tree().current_scene as MissionWorld
  if not is_instance_valid(mission):return
  mission.set_process(false)
  print(role," mission ready")
 if role=="host":
  if phase==1 and ready_flag:
   phase=2;phase_time=now
   var pilot:=mission._get_player_by_index(1)
   var origin:=pilot.global_position
   jeep=mission.spawn_equipment_drop("jeep_m151",origin+Vector2(-85,45)) as JeepM151
   mech=mission.spawn_equipment_drop("furry_mech",origin+Vector2(75,35)) as FurryMech
   assert(is_instance_valid(jeep) and is_instance_valid(mech))
   pilot.global_position=mech.global_position;assert(mech.enter(pilot))
   mission._refresh_net_registry();jeep_id=jeep.get_instance_id();mech_start=mech.global_position;send_sample(0)
  if phase==2 and ack_step==0 and not moved and now-phase_time>1250:
   moved=true;Input.action_press("p1_move_right")
  if phase==2 and ack_step==0 and not released and now-phase_time>2200:
   released=true;Input.action_release("p1_move_right")
  if phase==2 and ack_step==0 and now-phase_time>3000:
   phase=3;phase_time=now
   var pilot:=mech.exit();assert(pilot!=null)
   pilot.global_position=jeep.global_position;assert(jeep.enter(pilot))
   jeep.rotation=.65;send_sample(1)
  if phase==3 and ack_step==1 and now-phase_time>1500:
   phase=4;phase_time=now
   var pilot:=jeep.exit();assert(pilot!=null)
   pilot.global_position=mech.global_position;assert(mech.enter(pilot));send_sample(2)
  if phase==4 and ack_step==2 and now-phase_time>1200:
   phase=5;phase_time=now
   mech.exit();mech.queue_free();send_sample(3)
  if done>0 and now-done>400:print("HOST VEHICLE_RESULT raw=",nm.snapshot_raw_bytes," wire=",nm.snapshot_wire_bytes);get_tree().quit()
 else:
  for obj in mission._net_objects.values():
   if is_instance_valid(obj) and obj is FurryMech:gait_peak=maxf(gait_peak,float(obj.get("_gait_blend")))
  if samples==0 and sent_ready+800<now:
   sent_ready=now;nm.send_client_weapon_action("qa_vehicle_ready",0)
  if not expected.is_empty() and now-received>650:
   var e:=expected;expected={};var j:JeepM151=mission._replica_jeeps.get(int(e.jeep),null)
   var m:Node2D=mission._net_objects.get(int(e.mech),null);var pilot:=mission._get_player_by_index(1)
   var ok:=is_instance_valid(j) and j is JeepM151 and j.global_position.distance_to(Vector2(e.jp))<15 and pilot.visible==bool(e.pilot_visible)
   if is_instance_valid(j):ok=ok and j.replica and absf(angle_difference(j.rotation,float(e.jrot)))<.08
   if int(e.step)<3:
    ok=ok and is_instance_valid(m) and m is FurryMech and m.global_position.distance_to(Vector2(e.mp))<15
    if is_instance_valid(m):ok=ok and not m.is_physics_processing() and not m.is_processing_unhandled_input() and (m.get("driver")==pilot if int(e.step) in [0,2] else m.get("driver")==null)
    if int(e.step)==1:ok=ok and float(e.travel)>10. and gait_peak>.15
    if is_instance_valid(j):ok=ok and (j.get("driver")==pilot if int(e.step)==1 else j.get("driver")==null)
   else:ok=ok and not is_instance_valid(m) and j.get("driver")==null
   samples+=1
   if not ok:failures+=1
   print("CLIENT step=",e.step," jeep=",is_instance_valid(j)," mech=",is_instance_valid(m)," pilot_visible=",pilot.visible," gait_peak=",gait_peak," travel=",e.travel," ok=",ok)
   if capture:
    var camera:=mission.get_viewport().get_camera_2d()
    if camera:camera.position_smoothing_enabled=false;camera.global_position=Vector2(e.jp)+Vector2(85,-20);camera.reset_smoothing();camera.force_update_scroll()
    await RenderingServer.frame_post_draw
    get_viewport().get_texture().get_image().save_png("res://scratch/visual-qa/vehicle-%s-%d.png"%["before" if baseline else "after",e.step])
   nm.send_client_weapon_action("qa_vehicle_ack",int(e.step))
   if int(e.step)==3:
    nm.send_client_weapon_action("qa_vehicle_done",0);print("CLIENT_VEHICLE_RESULT samples=",samples," failures=",failures);get_tree().quit(0 if baseline or (samples==4 and failures==0) else 1)
func send_sample(step:int)->void:
 var jid:int=jeep_id
 var mid:int=int(mech.get_meta("net_id")) if is_instance_valid(mech) else -1
 nm.send_world_event("qa_vehicle_sample",{"step":step,"jeep":jid,"mech":mid,"jp":jeep.global_position,"mp":mech.global_position if is_instance_valid(mech) else Vector2.ZERO,"pilot_visible":mission._get_player_by_index(1).visible,"jrot":jeep.rotation,"travel":mech.global_position.distance_to(mech_start) if is_instance_valid(mech) else 0.})
