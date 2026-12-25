extends Node
## A real two-peer operation/debrief/lobby/second-operation cycle. Only
## elapsed waiting time is accelerated; task progression, pickup, recall,
## evacuation, save and scene transitions use the actual game paths.
const PORT:=17971
var client:=false
var baseline:=false
var net:Node
var sd:Node
var begin:=0
var step:=0
var ack:=-1
var round_no:=1
var samples:=0
var failures:=0
var mission:MissionWorld
var actor:PlayerEntity
var original_xp:=0
var original_dogtag:=0
var original_intel:=0
var after_first_xp:=0
var after_first_dogtag:=0
var after_first_intel:=0
var last_send:=0
var ended:=0
var lobby_checked:=false
func _ready()->void:
 process_mode=Node.PROCESS_MODE_ALWAYS
 client="--client" in OS.get_cmdline_user_args()
 baseline="--baseline" in OS.get_cmdline_user_args()
 net=get_node("/root/NetworkManager")
 sd=get_node("/root/SaveData")
 original_xp=sd.get_xp();original_dogtag=sd.get_trophy_count("dogtag");original_intel=sd.get_trophy_count("intel")
 net.client_weapon_action_received.connect(func(_peer,id,v):if id=="qa_rewards":ack=maxi(ack,int(v)))
 net.match_ended_received.connect(func(_a,_b,_c,_d,_e,_f):ended+=1)
 get_tree().current_scene=null
 begin=Time.get_ticks_msec()
 if client:assert(net.join_game("127.0.0.1",PORT)==OK)
 else:assert(net.host_game(PORT)==OK)
func check(ok:bool,label:String)->void:
 print("REWARD_CHECK ","CLIENT" if client else "HOST"," ",label," ok=",ok)
 if not ok:failures+=1
func _process(_delta:float)->void:
 var now:=Time.get_ticks_msec()
 if now-begin>200000:push_error("reward cycle timeout client=%s step=%d round=%d ack=%d"%[client,step,round_no,ack]);get_tree().quit(1);return
 var scene:=get_tree().current_scene
 if not client and step==0 and net.get_connected_peer_count()==1 and net.players_info.size()==2:
  step=1;net.start_operation(777,1,{1:["pistol"],2:["pistol"]})
 if scene is MissionWorld and not is_instance_valid(mission):
  mission=scene
  mission.set_process(false);mission.hazards.set_physics_process(false)
  actor=mission._get_player_by_index(2)
  if not client:
   for p in mission.players:
    p.set_physics_process(false);p.global_position=mission.landing_pos
   for e in mission.enemies():e.set_physics_process(false);e.global_position=mission.landing_pos
   for ms in mission.station_modifier_states:ms.mods=[];ms.state="hidden"
   mission.phase="station"
  else:
   if round_no==2:check(net.operation_result.is_empty(),"fresh result cleared on second deployment")
   last_send=0
 if is_instance_valid(mission) and scene==mission:
  if client:
   if round_no==1 and step==0 and now-last_send>500:
    last_send=now;net.send_client_weapon_action("qa_rewards",1)
   if round_no==1 and int(mission.mission_state.get("qa_reward_phase",0))==1 and step==0:
    var i:=int(mission.mission_state.qa_completed_index)
    check(mission.objectives[i].done and mission.phase=="extraction" and mission.extraction_state=="landed","completed real task and recall shown on client")
    check(sd.get_xp()==original_xp,"no XP before departure")
    step=2;net.send_client_weapon_action("qa_rewards",2)
   if round_no==2 and step==4 and now-last_send>500:
    last_send=now;net.send_client_weapon_action("qa_rewards",4)
  else:
   if step==1 and ack>=1:
    first_round_gameplay()
    step=2
   elif step==2 and ack>=2:
    mission._tick_extraction(.05)
    check(not mission._finished,"one arriving player does not prematurely end other player's boarding window")
    if not mission._finished:
     check(sd.get_xp()==original_xp,"no reward during boarding window")
     mission.extraction_timer=.02;mission._tick_extraction(.03)
    step=3
   elif step==4 and ack>=4:
    second_round_gameplay()
    step=5
 if scene is ScreenDebrief:
  if round_no==1 and ((client and step==2) or (not client and step==3)):
   var summary:Dictionary=scene.mission_summary
   inspect_first(summary)
   round_no=2;step=3
   mission=null
   scene._on_menu_pressed()
   return
  elif round_no==2 and ((client and step==4) or (not client and step==5)):
   var summary:Dictionary=scene.mission_summary
   inspect_second(summary)
   print("REWARD_CYCLE_RESULT ","CLIENT" if client else "HOST"," failures=",failures," events=",ended)
   step=6
   if client:net.send_client_weapon_action("qa_rewards",5)
   else:
    # Let the client's reliable debrief message be processed before leaving.
    await get_tree().create_timer(.9).timeout
    get_tree().quit(0 if baseline or failures==0 else 1)
   if client:
    await get_tree().create_timer(.7).timeout
    get_tree().quit(0 if baseline or failures==0 else 1)
   return
 if is_instance_valid(scene) and scene is LobbyWorld and round_no==2 and step==3:
  if not lobby_checked:
   lobby_checked=true
   check(net.is_network_active() and net.get_connected_peer_count()==1 and net.get_sorted_roster().size()==2,"returned to real LAN lobby with both slots")
  if client:
   step=4;net.send_client_weapon_action("qa_rewards",3)
  elif ack>=3:
   step=4;net.start_operation(3,1,{1:["pistol"],2:["pistol"]})
func first_round_gameplay()->void:
 var task:MissionObjective
 for obj in mission.objectives:
  if obj.mode=="clear":task=obj;break
 assert(is_instance_valid(task))
 var other:MissionObjective=mission.objectives[1 if task.index==0 else 0]
 mission.station_modifier_states[task.index].mods=[MissionModifiers.get_by_id("monsoon")]
 mission.station_modifier_states[other.index].mods=[MissionModifiers.get_by_id("rice_fog")]
 actor.global_position=task.zone
 mission.tick_station_modifiers()
 mission._tick_station(0.)
 assert(task.state.started)
 for i in task.route.size():
  actor.global_position=task.checkpoint
  var duration:=float(task.route[task.stage][3])
  mission._tick_station(duration+.05)
  assert(task.stage==i+1)
 actor.global_position=task.zone
 mission._tick_station(14.1)
 check(task.done and mission.station_modifier_states[task.index].state=="cleared","actual route and clear objective finished")
 actor.global_position=other.zone
 mission.tick_station_modifiers()
 assert(mission.station_modifier_states[other.index].state=="active")
 mission.spawn_trophy("dogtag",actor.global_position,"qa_evacuated")
 mission._collect_nearest_trophy(actor)
 var host_actor:=mission._get_player_by_index(1)
 mission.spawn_trophy("intel",host_actor.global_position,"qa_left_behind")
 mission._collect_nearest_trophy(host_actor)
 assert(actor.carried_trophies.dogtag==1 and host_actor.carried_trophies.intel==1)
 mission._tick_operation_timer(mission.operation_time_remaining+.1)
 assert(mission.command_recall_triggered and mission.extraction_state=="holding")
 mission.extraction_timer=.03;mission._tick_extraction(.05)
 assert(mission.extraction_state=="landed")
 host_actor.global_position=mission.extract_pos+Vector2(-450,0)
 actor.global_position=mission.extract_pos
 mission._publish_mission_state(task)
 mission.mission_state["qa_reward_phase"]=1
 mission.mission_state["qa_completed_index"]=task.index
func inspect_first(summary:Dictionary)->void:
 var expected:=ProgressionData.calculate_mission_xp({"difficulty_index":1,"completed_objectives":1,"modifier_count":1,"deaths":0})
 check(bool(summary.get("success",false)) and int(summary.get("completed_objectives",0))==1,"actual successful debrief after partial recall")
 check(summary.get("evacuated_slots",[])==[2] and int(summary.get("evacuation_squad_size",0))==2,"shared debrief records only the actual evacuated slot")
 check(int(summary.get("modifier_count",0))==1 and int(summary.get("xp_breakdown",{}).get("total_xp",0))==int(expected.total_xp),"only completed objective modifier awards XP")
 check(sd.get_xp()-original_xp==int(expected.total_xp),"saved XP equals completed objective reward")
 check(sd.get_trophy_count("dogtag")-original_dogtag==1 and sd.get_trophy_count("intel")==original_intel,"only evacuated carrier trophy shared")
 var trophies:Dictionary=summary.get("extracted_trophies",{})
 check(int(trophies.get("dogtag",0))==1 and int(trophies.get("intel",0))==0,"debrief matches credited trophies")
 after_first_xp=sd.get_xp();after_first_dogtag=sd.get_trophy_count("dogtag");after_first_intel=sd.get_trophy_count("intel")
 sd.load_data()
 check(sd.get_xp()==after_first_xp and sd.get_trophy_count("dogtag")==after_first_dogtag and sd.get_trophy_count("intel")==after_first_intel,"reloaded actual save after first debrief")
 print("REWARD_FIRST gain=",after_first_xp-original_xp," dogtag=",after_first_dogtag-original_dogtag," intel=",after_first_intel-original_intel)
func second_round_gameplay()->void:
 var task:MissionObjective=mission.objectives[0]
 mission.station_modifier_states[0].mods=[MissionModifiers.get_by_id("rice_fog")]
 actor.global_position=task.zone
 mission.tick_station_modifiers()
 assert(mission.station_modifier_states[0].state=="active")
 mission.spawn_trophy("dogtag",actor.global_position,"qa_failed")
 mission._collect_nearest_trophy(actor)
 mission._tick_operation_timer(mission.operation_time_remaining+.1)
 mission.extraction_timer=.03;mission._tick_extraction(.05)
 for p in mission.players:p.global_position=mission.extract_pos+Vector2(-450,0)
 mission.extraction_timer=.02;mission._tick_extraction(.03)
 assert(mission._finished)
func inspect_second(summary:Dictionary)->void:
 check(not bool(summary.get("success",true)) and int(summary.get("completed_objectives",-1))==0,"second operation actually failed at empty extraction")
 check(int(summary.get("modifier_count",-1))==0 and int(summary.get("xp_breakdown",{}).get("total_xp",-1))==0,"unfinished revealed modifier earns no XP")
 check(sd.get_xp()==after_first_xp and sd.get_trophy_count("dogtag")==after_first_dogtag and sd.get_trophy_count("intel")==after_first_intel,"no unearned rewards on failed second run")
 sd.load_data()
 check(sd.get_xp()==after_first_xp and sd.get_trophy_count("dogtag")==after_first_dogtag and sd.get_trophy_count("intel")==after_first_intel,"failed-run save persists no extra reward")
 if client:check(ended==2,"exactly two confirmed debrief events")
