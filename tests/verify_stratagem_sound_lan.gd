extends Node
## Existing authorized recorded SFX, real local/remote confirmed game calls.
const PORT:=17998
var host:=true
var baseline:=false
var nm:Node
var sm:Node
var mission:MissionWorld
var step:=0
var ack:=-1
var t0:=0
var phase_at:=0
var counts:Dictionary={"Stratagem.Drop.Air.wav":0,"Stratagem.Drop.Heavy.wav":0,"Stratagem.Beacon.wav":0}
func _ready()->void:
 process_mode=Node.PROCESS_MODE_ALWAYS
 host=not OS.get_cmdline_user_args().has("--client")
 baseline=OS.get_cmdline_user_args().has("--baseline")
 nm=get_node("/root/NetworkManager");sm=get_node("/root/SoundManager")
 sm.sound_active=true;sm.sfx_volume=.65;get_tree().current_scene=null
 sm.sound_played.connect(func(id,_pos):
  if counts.has(id):counts[id]+=1)
 nm.client_weapon_action_received.connect(func(_peer,id,v):
  if id=="qa_arrival":ack=maxi(ack,int(v)))
 t0=Time.get_ticks_msec()
 if host:assert(nm.host_game(PORT)==OK)
 else:assert(nm.join_game("127.0.0.1",PORT)==OK)
func _process(_delta:float)->void:
 var now:=Time.get_ticks_msec()
 if now-t0>60000:push_error("stratagem sound timeout host="+str(host)+" step="+str(step));get_tree().quit(1);return
 if host and step==0 and nm.get_connected_peer_count()==1 and nm.players_info.size()==2:
  step=1;nm.start_operation(3,1,{1:["pistol"],2:["pistol"]})
 if not is_instance_valid(mission):
  mission=get_tree().current_scene as MissionWorld
  if not is_instance_valid(mission):return
  mission.set_process(false);mission.phase="station"
  if host:
   for actor in mission.players:actor.input_locked=false
  else:
   step=1;nm.send_client_weapon_action("qa_arrival",0)
 if host:
  if step==1 and ack>=0:
   mission.mission_state["qa_arrival_phase"]=1;step=2
  elif step==2 and mission._remote_stratagem_controllers.has(2):
   var remote:StratagemController=mission._remote_stratagem_controllers[2]
   if remote.active_beacons.is_empty():return
   remote.tick(10.,mission)
   var local:=mission.stratagem_controller;var actor:=mission._get_local_player()
   local.armed_stratagem_id="napalm_f4"
   assert(local.throw_beacon(actor.global_position+Vector2(-150,180),actor,mission))
   local.tick(10.,mission)
   mission.mission_state["qa_arrival_phase"]=2;step=3
  elif step==3 and ack>=1:
   var ok:=int(counts["Stratagem.Drop.Air.wav"])==1 and int(counts["Stratagem.Drop.Heavy.wav"])==1
   print("HOST_ARRIVAL_SOUND counts=",counts," ok=",ok);get_tree().quit(0 if ok else 1)
 else:
  var phase:=int(mission.mission_state.get("qa_arrival_phase",0))
  if step==1 and phase==1:
   var actor:=mission._get_local_player();actor.input_locked=false
   step=2;nm.send_client_stratagem("resupply",actor.global_position+Vector2(120,130))
  elif step==2 and phase==2:step=3;phase_at=now
  elif step==3 and now-phase_at>1200:
   var air:AudioStream=sm.get_sound_stream("Stratagem.Drop.Air.wav")
   var heavy:AudioStream=sm.get_sound_stream("Stratagem.Drop.Heavy.wav")
   var ok:=int(counts["Stratagem.Drop.Air.wav"])==1 and int(counts["Stratagem.Drop.Heavy.wav"])==1 and air!=null and heavy!=null
   print("CLIENT_ARRIVAL_SOUND counts=",counts," actual_resources=",air.resource_path," / ",heavy.resource_path," ok=",ok)
   step=4;nm.send_client_weapon_action("qa_arrival",1)
   await get_tree().create_timer(.6).timeout
   get_tree().quit(0 if baseline or ok else 1)
