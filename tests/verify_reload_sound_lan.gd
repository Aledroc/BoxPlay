extends Node
## Confirmed gameplay reload for both players, using existing recorded SFX.
const PORT:=18005
var host:=true
var baseline:=false
var nm:Node
var sm:Node
var mission:MissionWorld
var step:=0
var ack:=-1
var t0:=0
var phase_at:=0
var events:Array=[]
func _ready()->void:
 process_mode=Node.PROCESS_MODE_ALWAYS;host=not OS.get_cmdline_user_args().has("--client");baseline=OS.get_cmdline_user_args().has("--baseline")
 nm=get_node("/root/NetworkManager");sm=get_node("/root/SoundManager");sm.sound_active=true;sm.sfx_volume=.7;get_tree().current_scene=null
 sm.sound_played.connect(func(cue,pos):
  if str(cue).begins_with("Weapon.Reload."):events.append([cue,pos]))
 nm.client_weapon_action_received.connect(func(_peer,id,v):
  if id=="qa_reload":ack=maxi(ack,int(v)))
 t0=Time.get_ticks_msec()
 if host:assert(nm.host_game(PORT)==OK)
 else:assert(nm.join_game("127.0.0.1",PORT)==OK)
func valid_events()->bool:
 var count:Dictionary={}
 for e in events:
  count[e[0]]=int(count.get(e[0],0))+1
  if e[1]==Vector2.ZERO:return false
 return events.size()==4 and int(count.get("Weapon.Reload.sidearm.Start.wav",0))==1 and int(count.get("Weapon.Reload.sidearm.Finish.wav",0))==1 and int(count.get("Weapon.Reload.rifle.Start.wav",0))==1 and int(count.get("Weapon.Reload.rifle.Finish.wav",0))==1
func _process(_delta:float)->void:
 var now:=Time.get_ticks_msec()
 if now-t0>60000:push_error("reload sound timeout host="+str(host)+" step="+str(step));get_tree().quit(1);return
 if host and step==0 and nm.get_connected_peer_count()==1 and nm.players_info.size()==2:
  step=1;nm.start_operation(3,1,{1:["pistol"],2:["m16a1"]})
 if not is_instance_valid(mission):
  mission=get_tree().current_scene as MissionWorld
  if not is_instance_valid(mission):return
  mission.set_process(false);mission.phase="station"
  if not host:step=1;nm.send_client_weapon_action("qa_reload",0)
 if host:
  if step==1 and ack>=0:
   for actor in mission.players:actor.input_locked=false;actor.active_weapon.mag_ammo=actor.active_weapon.mag_size-1
   assert(mission._get_local_player().try_reload())
   mission.mission_state["qa_reload_phase"]=1;step=2;phase_at=now
  elif step==2 and ack>=1 and now-phase_at>1800:
   var complete:=true
   for actor in mission.players:
    if actor.active_weapon.is_reloading or actor.active_weapon.mag_ammo!=actor.active_weapon.mag_size:complete=false
   if not complete:return
   mission.mission_state["qa_reload_phase"]=2;step=3
  elif step==3 and ack>=2:
   print("HOST_RELOAD_SOUNDS ",events," valid=",valid_events());get_tree().quit(0 if baseline or valid_events() else 1)
 else:
  var phase:int=mission.mission_state.get("qa_reload_phase",0)
  if step==1 and phase==1:
   nm.send_client_weapon_action("reload");nm.send_client_weapon_action("qa_reload",1);step=2
  elif step==2 and phase==2:step=3;phase_at=now
  elif step==3 and now-phase_at>800:
   var all_assets:=true
   for family in ["sidearm","rifle"]:
    for suffix in ["Start","Finish"]:
     var stream:AudioStream=sm.get_sound_stream("Weapon.Reload.%s.%s.wav"%[family,suffix]);all_assets=all_assets and stream!=null and stream.get_length()>0.
   print("CLIENT_RELOAD_SOUNDS ",events," valid=",valid_events()," recorded_assets=",all_assets)
   step=4;nm.send_client_weapon_action("qa_reload",2)
   await get_tree().create_timer(.6).timeout
   get_tree().quit(0 if baseline or (valid_events() and all_assets) else 1)
