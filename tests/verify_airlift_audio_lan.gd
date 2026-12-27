extends Node
## Real ENet insertion and client-requested reinforcement; inspect actual
## Godot players and SoundManager events, not a physical-speaker claim.
const PORT:=18033
var host:=true
var nm:Node
var sm:Node
var mission:MissionWorld
var begin:=0
var step:=0
var failures:=0
var intro_music:=false
var intro_rotor:=false
var reinforced_rotor:=false
var silent_wait:=true
var hud_cue:=false
var music_gain_correct:=false
var rotor_gain_correct:=false
var started_scene:=false
var counts:Dictionary={}
var client_done:=false
func _ready()->void:
 process_mode=Node.PROCESS_MODE_ALWAYS;host="--client" not in OS.get_cmdline_user_args()
 nm=get_node("/root/NetworkManager");sm=get_node("/root/SoundManager")
 sm.sound_active=true;sm.music_active=true;sm.sfx_volume=.31;sm.music_volume=.63
 sm.sound_played.connect(func(id,_pos):counts[id]=int(counts.get(id,0))+1)
 nm.client_weapon_action_received.connect(func(_peer,id,_v):if id=="qa_airlift_audio_done":client_done=true)
 begin=Time.get_ticks_msec();get_tree().current_scene=null;print("AUDIO TEST role host=",host)
 if host:assert(nm.host_game(PORT)==OK)
 else:assert(nm.join_game("127.0.0.1",PORT)==OK)
func check(ok:bool,label:String)->void:
 print("AIRLIFT_AUDIO host=",host," ",label," ok=",ok)
 if not ok:failures+=1
func _process(_delta:float)->void:
 if Time.get_ticks_msec()-begin>90000:push_error("airlift sound timeout step="+str(step));get_tree().quit(1);return
 if host and step==0 and nm.get_connected_peer_count()==1 and nm.players_info.size()==2:
  step=1;nm.start_operation(3,1,{1:["pistol"],2:["pistol"]})
 if not is_instance_valid(mission):
  mission=get_tree().current_scene as MissionWorld
  if not is_instance_valid(mission):return
  print("AUDIO TEST mission ready host=",host)
 var a:Node=mission._airlift_audio
 if mission.phase=="landing":
  if is_instance_valid(a):
   intro_music=intro_music or a.music.playing
   intro_rotor=intro_rotor or a.intro_rotor.playing
   if a.music.playing:music_gain_correct=absf(a.music.volume_db+AudioServer.get_bus_volume_db(AudioServer.get_bus_index(a.music.bus))-linear_to_db(sm.music_volume*.8))<.2
   if a.intro_rotor.playing:rotor_gain_correct=rotor_gain_correct or a.intro_rotor.volume_db+AudioServer.get_bus_volume_db(AudioServer.get_bus_index("SFX"))<=linear_to_db(sm.sfx_volume*.85)+.01
   if a.interface_cued or mission._intro_hud_alpha>.001:silent_wait=false
  return
 if not is_instance_valid(a):return
 if step<2 and mission._intro_hud_alpha>=.99:
  check(intro_music and intro_rotor and a.music_committed,"actual streams played once during opening")
  check(a.intro_contacts==3 and not a.intro_rotor.playing,"both confirmed ground contacts; rotor stops")
  check(silent_wait and a.interface_cued and not is_instance_valid(mission._intro_bars) and int(counts.get("CLICK.wav",0))==1,"one UI cue strictly after bars")
  check(music_gain_correct and rotor_gain_correct and a.music!=a.intro_rotor,"independent Music/SFX gain settings even if project uses Master fallback")
  step=2
  if host:mission._get_player_by_index(1).die()
 if not host and step==2 and mission._get_player_by_index(1).is_dead:
  step=3;nm.send_client_stratagem("reinforce",mission._get_local_player().global_position+Vector2(45,28))
 if step<4 and mission.reinforcement_in_flight():
  if a.reinforcement_rotor.playing:reinforced_rotor=true
  if host:step=3
  return
 if step==3 and not mission._get_player_by_index(1).is_dead and reinforced_rotor:
  check(a.reinforcement_contacts==1 and not a.reinforcement_rotor.playing,"one actual ladder contact, no lasting rotor")
  check(not a.music.playing and a.music_committed,"no new deployment music during reinforcement")
  check(int(counts.get("CLICK.wav",0))==1,"no new UI cue during reinforcement")
  print("AUDIO_RESULT host=",host," failures=",failures," events=",counts)
  step=4
  if not host:
   nm.send_client_weapon_action("qa_airlift_audio_done");await get_tree().create_timer(.3).timeout;get_tree().quit(0 if failures==0 else 1)
 if host and step==4 and client_done:get_tree().quit(0 if failures==0 else 1)
