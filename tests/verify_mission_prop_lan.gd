extends Node
## Two real LAN peers, actual mission objectives and their server-owned art.
const PORT:=17953
var role:="host"
var baseline:=false
var nm:Node
var started:=0
var phase:=0
var mission:MissionWorld
var ready_flag:=false
var escort:MissionObjective
var jeep:Node2D
var radio:Node2D
var barrier:Node2D
var host_phase_at:=0
var expected:Dictionary={}
var samples:=0
var failures:=0
var finished_at:=0
var last_ready_send:=0
var debug_once:=false
func _ready()->void:
 for a in OS.get_cmdline_user_args():
  if a=="--client":role="client"
  if a=="--baseline":baseline=true
 nm=get_node("/root/NetworkManager");nm.auto_launch_world_on_start=false
 nm.operation_started.connect(func(seed,_difficulty,_loadouts):print(role," operation RPC seed=",seed," local_slot=",nm.get_local_player_index()))
 get_tree().current_scene=null
 nm.client_weapon_action_received.connect(func(_peer,id,_value):
  if id=="qa_prop_ready":
   ready_flag=true;print(role," QA_READY received")
  if id=="qa_prop_done":finished_at=Time.get_ticks_msec())
 nm.world_event_received.connect(func(id,payload):
  if id=="qa_prop_expected":expected=payload.duplicate(true);host_phase_at=Time.get_ticks_msec())
 nm.peer_disconnected.connect(func(id):print(role," QA peer disconnected ",id))
 started=Time.get_ticks_msec()
 if role=="host":assert(nm.host_game(PORT)==OK)
 else:assert(nm.join_game("127.0.0.1",PORT)==OK)
func _process(_dt:float)->void:
 var now:=Time.get_ticks_msec()
 if now-started>80000:push_error("prop test timeout");get_tree().quit(1);return
 if role=="host" and phase==0 and nm.get_connected_peer_count()==1 and nm.players_info.size()==2:
  phase=1;print("HOST seed 3 (contains escort)");nm.start_operation(3,1,{1:["pistol"],2:["pistol"]})
 if not is_instance_valid(mission):
  mission=get_tree().current_scene as MissionWorld
  if not is_instance_valid(mission):return
  # Keep the actual network physics active, but pause unrelated mission
  # timers while the test reaches the escort's moving-art case.
  mission.set_process(false)
  for obj in mission.objectives:
   if obj.mode=="escort":escort=obj;break
  assert(escort!=null)
  print(role," MISSION_READY peers=",nm.get_connected_peer_count()," local=",nm.get_local_player_index()," players=",mission.players.size())
  if role=="client":print("CLIENT escort index=",escort.index," station prop exists=",is_instance_valid(escort.station_prop));call_deferred("send_ready")
 if role=="host":
  if phase==1 and ready_flag:
   phase=2;host_phase_at=now;print("HOST begins actual escort route")
   assert(is_instance_valid(escort.station_prop));jeep=escort.station_prop
   # Start the actual escort objective (skip prerequisite stages only in
   # the test). The production terrain route and prop builder are used.
   escort.stage=escort.route.size();escort._start_escort();jeep=escort.state.jeep;print("HOST route ready")
   radio=mission.spawn_prop("radio",jeep.global_position+Vector2(70,0));barrier=mission.spawn_prop("barricade",jeep.global_position+Vector2(180,0))
   mission._refresh_net_registry()
   send_expected(0)
  if phase==2 and now-host_phase_at>1100:
   phase=3;host_phase_at=now
   # The same art update the real objective invokes; verify two headings
   # and wheel samples on the actual client, not a local imitation.
   jeep.call("drive",Vector2.UP,5.0);jeep.global_position+=Vector2(0,-62)
   var bg:=barrier.get_node("BarricadeProgressBg") as ColorRect;var bar:=barrier.get_node("BarricadeProgress") as ColorRect;bg.show();bar.show();bar.size.x=27.0
   radio.queue_free();send_expected(1)
  if finished_at>0 and now-finished_at>900:
   print("HOST final raw=",nm.snapshot_raw_bytes," wire=",nm.snapshot_wire_bytes);get_tree().quit(0)
 else:
  if samples==0 and expected.is_empty() and now-last_ready_send>1000:
   last_ready_send=now;nm.send_client_weapon_action("qa_prop_ready",0)
   if not debug_once:debug_once=true;print("CLIENT_READY_SEND peers=",nm.get_connected_peer_count()," net_objs=",mission._net_objects.size())
  if not expected.is_empty() and now-host_phase_at>450:
   var e:=expected;expected={};var j:Node2D=mission._net_objects.get(int(e.jeep_id),null)
   var r:Node2D=mission._net_objects.get(int(e.radio_id),null)
   var b:Node2D=mission._net_objects.get(int(e.barrier_id),null)
   var ok:=is_instance_valid(j) and int(j.get("heading"))==int(e.heading) and j.global_position.distance_to(Vector2(e.pos))<6.0 and is_instance_valid(b)
   if is_instance_valid(j):ok=ok and (j as Sprite2D).region_rect==e.frame
   if int(e.step)==0:ok=ok and is_instance_valid(r)
   else:ok=ok and not is_instance_valid(r) and is_instance_valid(b) and is_equal_approx((b.get_node("BarricadeProgress") as ColorRect).size.x,27.)
   samples+=1;if not ok:failures+=1
   print("CLIENT sample=",e.step," jeep=",is_instance_valid(j)," radio=",is_instance_valid(r)," barrier=",is_instance_valid(b)," expected_heading=",e.heading," observed_heading=",j.get("heading") if is_instance_valid(j) else "missing"," ok=",ok)
   if int(e.step)==1:
    nm.send_client_weapon_action("qa_prop_done",0);print("CLIENT_PROP_RESULT samples=",samples," failures=",failures);get_tree().quit(0 if baseline or (samples==2 and failures==0) else 1)
func send_ready()->void:
 await get_tree().create_timer(.6).timeout
 nm.send_client_weapon_action("qa_prop_ready",0)
func send_expected(step:int)->void:
 var radio_id:int=int(radio.get_meta("net_id")) if is_instance_valid(radio) else -1
 if step==0:mission.set_meta("qa_radio_id",radio_id)
 else:radio_id=int(mission.get_meta("qa_radio_id"))
 nm.send_world_event("qa_prop_expected",{"step":step,"jeep_id":int(jeep.get_meta("net_id")),"pos":jeep.global_position,"heading":jeep.get("heading"),"frame":(jeep as Sprite2D).region_rect,"radio_id":radio_id,"barrier_id":int(barrier.get_meta("net_id"))})
