extends Node
const PORT:=18059
const CENTER:=Vector2(2400.,2400.)
const GONG_POS:=CENTER+Vector2(120.,-35.)
const CALL_POS:=CENTER+Vector2(80.,35.)
var host:=true
var nm:Node
var sm:Node
var mission:MissionWorld
var step:=0
var start:=0
var phase_at:=0
var ack:=0
var gong:VietnamUnit
var soldier:VietnamUnit
var gong_count:=0
var call_count:=0

func _ready()->void:
 process_mode=Node.PROCESS_MODE_ALWAYS;host=not OS.get_cmdline_user_args().has("--client")
 nm=get_node("/root/NetworkManager");sm=get_node("/root/SoundManager")
 sm.sound_active=true;sm.sfx_volume=.8;sm.music_active=false
 get_tree().current_scene=null
 sm.sound_played.connect(func(id,pos):
  if str(id).begins_with("gong_") and pos.distance_to(GONG_POS)<1.:gong_count+=1
  if str(id).begins_with("bamboo_") and pos.distance_to(CALL_POS)<1.:call_count+=1)
 nm.client_weapon_action_received.connect(func(_peer,id,v):
  if id=="qa_delta_audio":ack=int(v))
 start=Time.get_ticks_msec()
 if host:assert(nm.host_game(PORT)==OK)
 else:assert(nm.join_game("127.0.0.1",PORT)==OK)

func fail(reason:String)->void:
 push_error("DELTA_AUDIO_LAN_FAIL "+reason);get_tree().quit(1)
func _process(_delta:float)->void:
 if Time.get_ticks_msec()-start>65000:fail("timeout host="+str(host)+" step="+str(step)+" gong="+str(gong_count)+" call="+str(call_count));return
 if host and step==0 and nm.get_connected_peer_count()==1 and nm.players_info.size()==2:
  step=1;nm.start_operation(FactionRegistry.mark_seed(22,VietnamFaction.ID),9,{1:["pistol"],2:["pistol"]})
 if not is_instance_valid(mission):
  mission=get_tree().current_scene as MissionWorld
  if not is_instance_valid(mission):return
  mission.set_process(false);mission.phase="station"
  if not mission.is_vietnam_operation():fail("wrong regional seed");return
  if not host:step=1;nm.send_client_weapon_action("qa_delta_audio",1)
 if host and step==1 and ack==1:
  var listener:=mission._get_local_player()
  for p in mission.players:
   p.global_position=CENTER+Vector2(1250.,0.) if p==listener else CENTER
   p.set_physics_process(false)
  gong=mission.spawn_vietnam(GONG_POS,"vn_gong")
  soldier=mission.spawn_vietnam(CALL_POS,"vn_bamboo")
  if not is_instance_valid(gong) or not is_instance_valid(soldier):fail("no regional units");return
  for u in [gong,soldier]:u.set_physics_process(false)
  mission.mission_state["qa_delta_audio_stage"]=1
  ack=0;step=2
 elif host and step==2 and ack==2:
  var listener:=mission._get_local_player()
  for p in mission.players:p.global_position=CENTER+Vector2(1250.,0.) if p==listener else CENTER
  gong._begin_warning("gong",GONG_POS,1.35)
  soldier._begin_warning("action",CALL_POS,.62)
  if gong_count!=0 or call_count!=0:fail("host heard distant voices");return
  mission.mission_state["qa_delta_audio_stage"]=2
  step=3;phase_at=Time.get_ticks_msec()
 elif host and step==3 and ack==3:
  print("DELTA_AUDIO_LAN_HOST_PASS distant_audio=0 faction=vietnam")
  get_tree().quit()
 elif not host and step==1 and int(mission.mission_state.get("qa_delta_audio_stage",0))==1:
  var listener:=mission._get_local_player()
  listener.global_position=CENTER;listener.set_physics_process(false)
  step=2;nm.send_client_weapon_action("qa_delta_audio",2)
 elif not host and step==2 and int(mission.mission_state.get("qa_delta_audio_stage",0))==2 and gong_count>=1 and call_count>=1:
  step=3;phase_at=Time.get_ticks_msec()
 elif not host and step==3 and Time.get_ticks_msec()-phase_at>650:
  var listener:=mission._get_local_player()
  if gong_count!=1 or call_count!=1:fail("duplicate or missing confirmed events");return
  if not is_instance_valid(sm._soviet_listener) or sm._soviet_listener.get_parent()!=listener:fail("not local guest listener");return
  print("DELTA_AUDIO_LAN_GUEST_PASS gong=",gong_count," call=",call_count," local_listener=true")
  step=4;nm.send_client_weapon_action("qa_delta_audio",3)
  await get_tree().create_timer(.7).timeout;get_tree().quit()
