extends Node
## Existing middle-click ping entry point and real ENet delivery, both directions.
const PORT:=17979
var host:=true
var baseline:=false
var capture:=false
var net:Node
var mission:MissionWorld
var begin:=0
var step:=0
var ack:=-1
var phase_at:=0
var failure_count:=0
var points:Array=[]
var capture_pending:=false
var qa_phase:=0
var last_send:=0
func _ready()->void:
 process_mode=Node.PROCESS_MODE_ALWAYS
 host=not "--client" in OS.get_cmdline_user_args()
 baseline="--baseline" in OS.get_cmdline_user_args()
 capture="--capture" in OS.get_cmdline_user_args()
 net=get_node("/root/NetworkManager")
 get_tree().current_scene=null
 net.client_weapon_action_received.connect(func(_peer,id,v):if id=="qa_ping":ack=maxi(ack,int(v)))
 net.world_event_received.connect(func(id,data):
  if id=="qa_ping_fixture":
   qa_phase=int(data.phase);points=data.points)
 begin=Time.get_ticks_msec()
 if host:assert(net.host_game(PORT)==OK)
 else:assert(net.join_game("127.0.0.1",PORT)==OK)
func check(ok:bool,label:String)->void:
 print("PING ", "HOST" if host else "CLIENT"," ",label," ok=",ok)
 if not ok:failure_count+=1
func set_phase(n:int)->void:
 mission.mission_state["qa_ping_phase"]=n;mission._publish_mission_state(null);phase_at=Time.get_ticks_msec()
 net.send_world_event("qa_ping_fixture",{"phase":n,"points":points})
 print("HOST fixture ",n," points=",points)
func _process(_delta:float)->void:
 var now:=Time.get_ticks_msec()
 if now-begin>95000:push_error("ping timeout host=%s step=%d ack=%d"%[host,step,ack]);get_tree().quit(1);return
 if host and step==0 and net.get_connected_peer_count()==1 and net.players_info.size()==2:
  step=1; net.start_operation(3,1,{1:["pistol"],2:["pistol"]})
 if not is_instance_valid(mission):
  mission=get_tree().current_scene as MissionWorld
  if not is_instance_valid(mission):return
  mission.set_process(false);mission.hazards.set_physics_process(false)
  for p in mission.players:
   p.set_physics_process(false);p.input_locked=false
  print("READY ",host," actors=",mission.players.size())
  if not host:step=1;net.send_client_weapon_action("qa_ping",0)
 if host:
  if step>=2 and now-last_send>600:
   last_send=now;net.send_world_event("qa_ping_fixture",{"phase":mission.mission_state.qa_ping_phase,"points":points});mission._broadcast_world_snapshot()
  if step==1 and ack>=0:
   for enemy in mission.enemies():enemy.set_physics_process(false)
   var origin:=mission.landing_pos
   points=[origin+Vector2(-55,-80),origin+Vector2(80,-65),origin+Vector2(80,65)]
   mission.spawn_trophy("dogtag",points[1],"qa_ping_trophy")
   var enemy:=mission.spawn_zombie(points[2],"normal");enemy.set_physics_process(false);enemy.global_position=points[2]
   mission.mission_state["qa_ping_points"]=points
   mission.place_ping(points[0],1)
   set_phase(1);step=2
  elif step==2 and ack>=1 and now-phase_at>750:
   check(has_ping(0,1,"ground"),"host original ground mark")
   check(has_ping(1,2,"trophy"),"client trophy mark reaches host, snapped and correct owner")
   set_phase(2);step=3
  elif step==3 and ack>=2 and now-phase_at>750:
   check(has_ping(2,2,"enemy"),"client enemy mark reaches host, snapped and correct owner")
   check(all_visuals(3),"three actual world rings and minimap marks")
   set_phase(3);step=4
  elif step==4 and ack>=3:
   mission._tick_pings(8.1);set_phase(4);step=5
  elif step==5 and ack>=4:
   check(all_visuals(0),"all marks expire, no stale map or world rings");finish()
 else:
  var n:=maxi(qa_phase,int(mission.mission_state.get("qa_ping_phase",0)))
  if capture_pending:return
  if step==1 and n==1:
   if points.is_empty():points=mission.mission_state.qa_ping_points
   # Delay only the fixture check, not the actual network event.
   step=2;phase_at=now
  elif step==2 and now-phase_at>750:
   check(has_ping(0,1,"ground"),"host ground mark reaches client")
   mission.place_ping(points[1]+Vector2(8,3),2)
   net.send_client_weapon_action("qa_ping",1);step=3;phase_at=now
  elif step==3 and n==2:
   if not has_ping(1,2,"trophy") and now-phase_at<3500:return
   check(has_ping(1,2,"trophy"),"own confirmed trophy mark")
   mission.place_ping(points[2]+Vector2(-10,6),2)
   net.send_client_weapon_action("qa_ping",2);step=4;phase_at=now
  elif step==4 and n==3:
   if not all_visuals(3) and now-phase_at<3500:return
   check(has_ping(2,2,"enemy"),"own confirmed enemy mark")
   check(all_visuals(3),"three actual world rings and minimap marks")
   step=5
   if capture:capture_pending=true;capture_frame()
   else:net.send_client_weapon_action("qa_ping",3)
  elif step==5 and n==4:
   mission._tick_pings(8.1);step=6;phase_at=now
  elif step==6 and now-phase_at>180:
   check(all_visuals(0),"all marks expire, no stale map or world rings")
   net.send_client_weapon_action("qa_ping",4);step=7
   await get_tree().create_timer(.6).timeout;finish()
func has_ping(i:int,slot:int,kind:String)->bool:
 for p in mission.active_pings:
  if int(p.player_index)==slot and str(p.kind)==kind and Vector2(p.pos).distance_to(points[i])<.1:return true
 return false
func all_visuals(count:int)->bool:
 var rings:=0
 for n in mission._ping_layer.get_children():
  if not n.is_queued_for_deletion():rings+=1
 return mission.active_pings.size()==count and rings==count and mission._hud.tactical_map.pings.size()==count
func capture_frame()->void:
 mission._update_minimap(1.)
 for i in range(3):await RenderingServer.frame_post_draw
 get_viewport().get_texture().get_image().save_png("res://scratch/ping-qa/"+("before" if baseline else "after")+".png")
 capture_pending=false;net.send_client_weapon_action("qa_ping",3)
func finish()->void:
 print("SQUAD_PING_RESULT role=", "host" if host else "client"," failures=",failure_count)
 get_tree().quit(0 if baseline or failure_count==0 else 1)
