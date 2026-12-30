extends Node
const PORT:=18049
const CENTER:=Vector2(2400.,2400.)
const DOG_POS:=CENTER+Vector2(120.,-35.)
const HUMAN_POS:=CENTER+Vector2(80.,35.)
var host:=true
var nm:Node
var sm:Node
var mission:MissionWorld
var step:=0
var start:=0
var phase_at:=0
var ack:=0
var dog:SovietUnit
var soldier:SovietUnit
var bark_count:=0
var voice_count:=0

func _ready()->void:
 process_mode=Node.PROCESS_MODE_ALWAYS;host=not OS.get_cmdline_user_args().has("--client")
 nm=get_node("/root/NetworkManager");sm=get_node("/root/SoundManager")
 sm.sound_active=true;sm.sfx_volume=.8;sm.music_active=false
 get_tree().current_scene=null
 sm.sound_played.connect(func(id,pos):
  if id=="Soviet.Dog.Bark.ogg" and pos.distance_to(DOG_POS)<1.:bark_count+=1
  if id=="Soviet.Infantry.Alert1.ogg" and pos.distance_to(HUMAN_POS)<1.:voice_count+=1)
 nm.client_weapon_action_received.connect(func(_peer,id,v):
  if id=="qa_soviet_audio":ack=int(v))
 start=Time.get_ticks_msec()
 if host:assert(nm.host_game(PORT)==OK)
 else:assert(nm.join_game("127.0.0.1",PORT)==OK)

func fail(reason:String)->void:
 push_error("SOV_AUDIO_LAN_FAIL "+reason);get_tree().quit(1)
func _process(_delta:float)->void:
 if Time.get_ticks_msec()-start>65000:fail("timeout host="+str(host)+" step="+str(step)+" bark="+str(bark_count)+" voice="+str(voice_count));return
 if host and step==0 and nm.get_connected_peer_count()==1 and nm.players_info.size()==2:
  step=1;nm.start_operation(SovietFaction.mark_seed(22,true),9,{1:["pistol"],2:["pistol"]})
 if not is_instance_valid(mission):
  mission=get_tree().current_scene as MissionWorld
  if not is_instance_valid(mission):return
  mission.set_process(false);mission.phase="station"
  if not host:step=1;nm.send_client_weapon_action("qa_soviet_audio",1)
 if host and step==1 and ack==1:
  var listener:=mission._get_local_player()
  for p in mission.players:
   p.global_position=CENTER+Vector2(1250.,0.) if p==listener else CENTER
   p.set_physics_process(false)
  dog=mission.spawn_soviet(DOG_POS,"sov_dog")
  soldier=mission.spawn_soviet(HUMAN_POS,"sov_rifle")
  if not is_instance_valid(dog) or not is_instance_valid(soldier):fail("no regional units");return
  for u in [dog,soldier]:
   u.set_physics_process(false);u.tell_left=0.;u.visual_root._attack_anim_timer=0.
  mission.mission_state["qa_sov_audio_stage"]=1
  ack=0;step=2
 elif host and step==2 and ack==2:
  # Reliable cues must reach the guest even if the host is out of earshot
  # and there is no attack/tell pose in the snapshot at all.
  var listener:=mission._get_local_player()
  for p in mission.players:p.global_position=CENTER+Vector2(1250.,0.) if p==listener else CENTER
  dog._find_target();soldier._find_target()
  if bark_count!=0 or voice_count!=0:fail("host heard distant voices");return
  if dog.tell_left!=0. or soldier.tell_left!=0.:fail("unexpected active pose");return
  mission.mission_state["qa_sov_audio_stage"]=2
  step=3;phase_at=Time.get_ticks_msec()
 elif host and step==3 and ack==3:
  print("SOV_AUDIO_LAN_HOST_PASS distant_audio=0 poses=0")
  get_tree().quit()
 elif not host and step==1 and int(mission.mission_state.get("qa_sov_audio_stage",0))==1:
  var listener:=mission._get_local_player()
  listener.global_position=CENTER;listener.set_physics_process(false)
  step=2;nm.send_client_weapon_action("qa_soviet_audio",2)
 elif not host and step==2 and int(mission.mission_state.get("qa_sov_audio_stage",0))==2 and bark_count>=1 and voice_count>=1:
  step=3;phase_at=Time.get_ticks_msec()
 elif not host and step==3 and Time.get_ticks_msec()-phase_at>650:
  var listener:=mission._get_local_player()
  if bark_count!=1 or voice_count!=1:fail("duplicate or missing confirmed events");return
  if not is_instance_valid(sm._soviet_listener) or sm._soviet_listener.get_parent()!=listener:fail("not local guest listener");return
  print("SOV_AUDIO_LAN_GUEST_PASS bark=",bark_count," human=",voice_count," local_listener=true")
  step=4;nm.send_client_weapon_action("qa_soviet_audio",3)
  await get_tree().create_timer(.7).timeout;get_tree().quit()
