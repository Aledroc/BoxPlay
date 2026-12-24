extends Node
## Actual map trophies, remote physical E, host ownership and carried counts.
const PORT:=17997
var host:=true
var baseline:=false
var nm:Node
var mission:MissionWorld
var actor:PlayerEntity
var first:TrophyPickup
var second:TrophyPickup
var step:=0
var ack:=-1
var t0:=0
var phase_at:=0
var failures:=0
var origin:=Vector2.ZERO
var last_diag:=0
func _ready()->void:
 process_mode=Node.PROCESS_MODE_ALWAYS
 host=not OS.get_cmdline_user_args().has("--client")
 baseline=OS.get_cmdline_user_args().has("--baseline")
 nm=get_node("/root/NetworkManager");get_tree().current_scene=null
 nm.client_weapon_action_received.connect(func(_peer,id,value):
  if id=="qa_trophy":ack=maxi(ack,int(value)))
 t0=Time.get_ticks_msec()
 if host:assert(nm.host_game(PORT)==OK)
 else:assert(nm.join_game("127.0.0.1",PORT)==OK)
func check(ok:bool,label:String)->void:
 print("PASS " if ok else "FAIL ",label)
 if not ok:failures+=1
func key_e(pressed:bool)->void:
 var e:=InputEventKey.new();e.keycode=KEY_E;e.physical_keycode=KEY_E;e.pressed=pressed;Input.parse_input_event(e)
func _process(_delta:float)->void:
 var now:=Time.get_ticks_msec()
 if now-t0>60000:push_error("trophy LAN timeout host="+str(host)+" step="+str(step));get_tree().quit(1);return
 if host and step==0 and nm.get_connected_peer_count()==1 and nm.players_info.size()==2:
  step=1;nm.start_operation(3,1,{1:["pistol"],2:["pistol"]})
 if not is_instance_valid(mission):
  mission=get_tree().current_scene as MissionWorld
  if not is_instance_valid(mission):return
  mission.set_process(false);mission.phase="station";actor=mission._get_player_by_index(2)
  origin=actor.global_position
  if not host:step=1;nm.send_client_weapon_action("qa_trophy",0)
 if now-last_diag>5000:
  last_diag=now;print("DIAG host=",host," step=",step," phase=",mission.mission_state.get("qa_trophy_phase",0)," actor=",actor.global_position," origin=",origin," net=",mission._net_objects.size())
 if host:
  if step==1 and ack>=0:
   mission._get_player_by_index(1).global_position=origin+Vector2(-320,0)
   actor.global_position=origin;actor.input_locked=false
   first=mission.spawn_trophy("dogtag",origin+Vector2(12,0),"qa_dogtag")
   mission.mission_state["qa_trophy_sites"]=site_count()
   mission.mission_state["qa_trophy_origin"]=origin
   mission.mission_state["qa_trophy_phase"]=1;step=2;phase_at=now
  elif step==2 and ack>=1 and now-phase_at>800:
   check(not is_instance_valid(first) and int(actor.carried_trophies.dogtag)==1,"actual remote E collects for correct host-owned slot")
   second=mission.spawn_trophy("intel",origin+Vector2(20,0),"qa_intel")
   key_e(true);step=3;phase_at=now
  elif step==3 and now-phase_at>350:
   key_e(false)
   check(is_instance_valid(second) and int(actor.carried_trophies.intel)==0,"host's distant E cannot collect for other player")
   mission.mission_state["qa_trophy_phase"]=2;step=4;phase_at=now
  elif step==4 and ack>=2 and now-phase_at>750:
   check(int(actor.carried_trophies.dogtag)==1 and int(actor.carried_trophies.intel)==1 and not is_instance_valid(second),"second confirmed pickup belongs to remote player")
   var dropped:=mission.drop_player_trophies(actor)
   mission.mission_state["qa_trophy_drops"]=dropped.size()
   mission.mission_state["qa_trophy_phase"]=3;step=5
  elif step==5 and ack>=3:
   check(not actor.has_carried_trophies(),"actual death-drop path clears host inventory")
   print("HOST_TROPHY_RESULT failures=",failures," wire=",nm.snapshot_wire_bytes);get_tree().quit(0 if baseline or failures==0 else 1)
 else:
  var phase:=int(mission.mission_state.get("qa_trophy_phase",0))
  if step==1 and phase==1:
   origin=mission.mission_state.qa_trophy_origin
   if actor.global_position.distance_to(origin)>=45.:return
   check(site_count()==int(mission.mission_state.qa_trophy_sites) and site_count()>0,"actual procedural trophy site art host/client "+str(mission.mission_state.qa_trophy_sites)+"/"+str(site_count()))
   var t:=find_type("dogtag",origin+Vector2(12,0))
   check(is_instance_valid(t) and t in mission._trophies,"correct dogtag visual and minimap registry")
   if is_instance_valid(t):check(not t.collect_by(actor),"client cannot award its own trophy")
   actor.input_locked=false;key_e(true);step=2;phase_at=now
  elif step==2 and now-phase_at>100:
   key_e(false);step=3;nm.send_client_weapon_action("qa_trophy",1)
  elif step==3 and phase==2:
   check(int(actor.carried_trophies.dogtag)==1,"confirmed carried trophy visible in client's player state")
   check(not is_instance_valid(find_type("dogtag",origin+Vector2(12,0))),"collected trophy disappears")
   var t:=find_type("intel",origin+Vector2(20,0))
   check(is_instance_valid(t),"second correct trophy visible")
   key_e(true);step=4;phase_at=now
  elif step==4 and now-phase_at>100:
   key_e(false);step=5;nm.send_client_weapon_action("qa_trophy",2)
  elif step==5 and phase==3:
   var drops:=0
   for t in mission._trophies:
    if is_instance_valid(t) and t.global_position.distance_to(origin)<55.:drops+=1
   check(drops==int(mission.mission_state.qa_trophy_drops) and drops==2,"actual dropped trophies visible after inventory clear count="+str(drops))
   check(not actor.has_carried_trophies(),"client's carried trophies clear on host drop")
   print("CLIENT_TROPHY_RESULT failures=",failures);step=6;nm.send_client_weapon_action("qa_trophy",3)
   await get_tree().create_timer(.6).timeout
   get_tree().quit(0 if baseline or failures==0 else 1)
func site_count()->int:
 var count:=0
 for n in mission.get_children():
  if str(n.name).begins_with("TrophySite_"):count+=1
 return count
func find_type(kind:String,pos:Vector2)->TrophyPickup:
 for t in mission._trophies:
  if is_instance_valid(t) and t.trophy_type==kind and t.global_position.distance_to(pos)<2.:return t
 return null
