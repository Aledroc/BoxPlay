extends Node
## Real remote E request, actual host helicopter arrival, shared final XP.
const PORT:=17996
var host:=true
var baseline:=false
var nm:Node
var sd:Node
var mission:MissionWorld
var actor:PlayerEntity
var step:=0
var ack:=-1
var t0:=0
var phase_at:=0
var failures:=0
var before_xp:=0
var received_end:=0
var host_result_seen:=0
func _ready()->void:
 process_mode=Node.PROCESS_MODE_ALWAYS
 host=not OS.get_cmdline_user_args().has("--client")
 baseline=OS.get_cmdline_user_args().has("--baseline")
 nm=get_node("/root/NetworkManager");sd=get_node("/root/SaveData")
 before_xp=sd.get_xp();get_tree().current_scene=null
 nm.client_weapon_action_received.connect(func(_peer,id,value):
  if id=="qa_extract":ack=maxi(ack,int(value)))
 nm.match_ended_received.connect(func(_reason,_a,_b,_c,_d,_e):received_end+=1)
 t0=Time.get_ticks_msec()
 if host:assert(nm.host_game(PORT)==OK)
 else:assert(nm.join_game("127.0.0.1",PORT)==OK)
func check(ok:bool,label:String)->void:
 print("PASS " if ok else "FAIL ",label)
 if not ok:failures+=1
func _process(_delta:float)->void:
 var now:=Time.get_ticks_msec()
 if now-t0>65000:push_error("extraction LAN timeout host="+str(host)+" step="+str(step));get_tree().quit(1);return
 if host and step==6:
  if ack>=3 or now-phase_at>6000:print("HOST_EXTRACT_RESULT failures=",failures);get_tree().quit(0 if baseline or failures==0 else 1)
  return
 if not host and step==4:
  var summary:Dictionary=get_node("/root/GameManager").last_mission_summary
  if summary.is_empty() and now-phase_at<4500:return
  var gain:int=sd.get_xp()-before_xp
  var expected:int=int(summary.get("xp_breakdown",{}).get("total_xp",0))
  check(bool(summary.get("success",false)) and int(summary.get("completed_objectives",0))==1 and expected>0 and gain==expected,"confirmed shared success and XP exactly once gain="+str(gain)+" expected="+str(expected))
  check(received_end==1,"one confirmed result event")
  print("CLIENT_EXTRACT_RESULT failures=",failures," events=",received_end)
  step=5;nm.send_client_weapon_action("qa_extract",3)
  await get_tree().create_timer(.6).timeout
  get_tree().quit(0 if baseline or failures==0 else 1)
  return
 if host and step==0 and nm.get_connected_peer_count()==1 and nm.players_info.size()==2:
  step=1;nm.start_operation(3,1,{1:["pistol"],2:["pistol"]})
 if not is_instance_valid(mission):
  mission=get_tree().current_scene as MissionWorld
  if not is_instance_valid(mission):return
  actor=mission._get_player_by_index(2)
  if host:mission.set_process(false)
  else:step=1;nm.send_client_weapon_action("qa_extract",0)
 if host:
  if step==1 and ack>=0:
   # Skip unrelated prerequisites only in the fixture; the actual extraction
   # call, visual landing, boarding and end-of-mission paths remain real.
   mission.objectives[0]._finish("QA")
   mission.phase="extraction";mission._open_extraction()
   mission._get_player_by_index(1).global_position=mission.extract_pos+Vector2(-450,0)
   actor.global_position=mission.extract_pos+Vector2(120,0);actor.input_locked=false
   mission.mission_state["qa_extract_phase"]=1;mission._publish_mission_state(null)
   step=2;phase_at=now
  elif step==2:
   mission._tick_extraction(.05)
   if mission.extraction_state=="holding":
    check(true,"remote E actually called the host helicopter")
    step=3;phase_at=now
   elif ack>=1 and now-phase_at>1800:
    check(false,"remote E never reached the host")
    # Continue exercising the real host extraction for the other checks.
    mission.call_extraction_from_stratagem(mission.extract_pos);step=3;phase_at=now
   mission._publish_mission_state(null)
  elif step==3:
   if now-phase_at>450:mission.extraction_timer=.03
   mission._tick_extraction(.05)
   if mission.extraction_state=="landed":
    mission.mission_state["qa_extract_phase"]=2;step=4;phase_at=now
   mission._publish_mission_state(null)
  elif step==4:
   mission._tick_extraction(.05);mission._publish_mission_state(null)
   if ack>=2:
    actor.global_position=mission.extract_pos;step=5
  elif step==5:
   mission._tick_extraction(.05)
   if not mission._finished:
    mission.extraction_timer=.02
    mission._tick_extraction(.03)
   if mission._finished:
    var summary:Dictionary=get_node("/root/GameManager").last_mission_summary
    check(bool(summary.get("success",false)) and int(summary.get("completed_objectives",0))==1,"host actual boarding produces mission success")
    print("HOST_EXTRACT_XP gain=",sd.get_xp()-before_xp," summary=",summary.get("xp_breakdown",{}).get("total_xp",0))
    step=6;phase_at=now
 else:
  var state:Dictionary=mission.mission_state if is_instance_valid(mission) else {}
  var phase:=int(state.get("qa_extract_phase",0))
  if step==1 and phase==1 and actor.global_position.distance_to(mission.extract_pos)<145.:
   actor.input_locked=false
   var e:=InputEventKey.new();e.keycode=KEY_E;e.physical_keycode=KEY_E;e.pressed=true
   Input.parse_input_event(e)
   # The runtime's _input receives the same actual E event, not an RPC
   # invented for the fixture.
   step=2;phase_at=now;nm.send_client_weapon_action("qa_extract",1)
  elif step==2 and phase==2:
   var release:=InputEventKey.new();release.keycode=KEY_E;release.physical_keycode=KEY_E;release.pressed=false;Input.parse_input_event(release)
   step=3;phase_at=now
  elif step==3 and now-phase_at>500:
   var same_heli:=is_instance_valid(mission._heli) and mission._heli_target.distance_to(mission.extract_pos)<1.
   check(same_heli,"actual helicopter at extraction, not old landing point")
   check(sd.get_xp()==before_xp,"no reward before host actual boarding")
   step=4;phase_at=now;nm.send_client_weapon_action("qa_extract",2)
