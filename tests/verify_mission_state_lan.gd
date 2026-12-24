extends Node
## Actual two-peer mission; a squad approaches the last objective first.
## Skip only the intervening gameplay after verifying real activation.
const PORT:=17957
var role:="host"
var baseline:=false
var capture:=false
var net:Node
var mission:MissionWorld
var begin:=0
var step:=0
var acknowledged:=-1
var last_send:=0
var failures:=0
var sample_at:=0
var target:MissionObjective
var client_samples:=0
var pending_capture:=false
func _ready()->void:
 for arg in OS.get_cmdline_user_args():
  if arg=="--client":role="client"
  if arg=="--baseline":baseline=true
  if arg=="--capture":capture=true
 net=get_node("/root/NetworkManager")
 get_tree().current_scene=null
 net.client_weapon_action_received.connect(func(_peer,id,value):
  if id=="qa_mission_state":acknowledged=maxi(acknowledged,int(value)))
 begin=Time.get_ticks_msec()
 if role=="host":assert(net.host_game(PORT)==OK)
 else:assert(net.join_game("127.0.0.1",PORT)==OK)
func _process(_delta:float)->void:
 var now:=Time.get_ticks_msec()
 if now-begin>75000:push_error(role+" mission state timeout");get_tree().quit(1);return
 if role=="host" and step==0 and net.get_connected_peer_count()==1 and net.players_info.size()==2:
  step=1; net.start_operation(3,1,{1:["pistol"],2:["pistol"]})
 if not is_instance_valid(mission):
  mission=get_tree().current_scene as MissionWorld
  if not is_instance_valid(mission):return
  mission.set_process(false)
  target=mission.objectives.back()
  assert(mission.objectives.size()>=2)
  print(role," mission ready target=",target.index," mode=",target.mode," objectives=",mission.objectives.size())
 if role=="host":
  if step==1 and acknowledged>=0:
   step=2
   mission.phase="station"
   mission.players[0].global_position=target.zone
   mission._tick_station(0.0)
   assert(mission.station_index==target.index and target.state.started)
   if target.stage<target.route.size():target.stage_time=float(target.route[target.stage][3])*.5
   publish()
   print("HOST last task active progress=",target.progress_ratio()," instruction=",target.instruction())
  elif step==2 and acknowledged>=1:
   step=3;target._finish("QA completion");publish()
   print("HOST last task done; first pending=",not mission.objectives[0].done)
  elif step==3 and acknowledged>=2:
   step=4
   for obj in mission.objectives:obj._finish("QA completion")
   assert(mission.phase=="extraction")
   publish()
   print("HOST extraction ready")
  elif step==4 and acknowledged>=3:
   print("HOST_MISSION_STATE_RESULT raw=",net.snapshot_raw_bytes," wire=",net.snapshot_wire_bytes)
   get_tree().quit(0)
 else:
  if client_samples==0 and now-last_send>900:
   last_send=now;net.send_client_weapon_action("qa_mission_state",0)
  var state:Dictionary=mission.mission_state
  if int(state.get("station",-1))!=target.index:return
  var s:=1 if not bool(state.get("done",false)) else (3 if str(state.get("phase",""))=="extraction" else 2)
  if s!=client_samples+1 or pending_capture:return
  var rows:Dictionary=mission._hud.station_rows
  var first:Dictionary=rows[0];var last:Dictionary=rows[target.index]
  var barrier:=is_instance_valid(mission.get_node_or_null("FrontLine"))
  var active:=str(last.get("last_state",""))=="active"
  var complete:=bool(last.get("done",false))
  var progress:float=last.bar.value
  var desc:String=mission._hud.active_desc_label.text
  var expected_desc:String=str(state.get("active_desc",""))
  var ok:=not barrier
  if s==1:
   ok=ok and not bool(first.get("done",false)) and active and target.state.get("started",false) and absf(progress-float(state.get("progress",0))*100.0)<.1 and not expected_desc.is_empty() and desc==expected_desc
  elif s==2:ok=ok and not bool(first.get("done",false)) and complete and target.done
  else:
   ok=ok and bool(first.get("done",false)) and complete and mission.objectives[0].done and target.done
  client_samples+=1
  if not ok:failures+=1
  print("CLIENT sample=",s," first=",first.get("last_state")," last=",last.get("last_state")," progress=",progress," host_progress=",state.get("progress")," started=",target.state.get("started")," done=",target.done," wall=",barrier," desc=",desc," ok=",ok)
  if capture and s==1:
   pending_capture=true
   mission._update_minimap(1.0);mission._markers.queue_redraw()
   capture_frame(s)
  else:report(s)
func publish()->void:
 mission._update_station_markers()
 mission._publish_mission_state(target)
func capture_frame(s:int)->void:
 await RenderingServer.frame_post_draw
 get_viewport().get_texture().get_image().save_png("res://scratch/visual-qa/mission-state-"+("before" if baseline else "after")+".png")
 pending_capture=false;report(s)
func report(s:int)->void:
 net.send_client_weapon_action("qa_mission_state",s)
 if s==3:
  print("CLIENT_MISSION_STATE_RESULT samples=",client_samples," failures=",failures)
  await get_tree().create_timer(.6).timeout
  get_tree().quit(0 if baseline or failures==0 else 1)
