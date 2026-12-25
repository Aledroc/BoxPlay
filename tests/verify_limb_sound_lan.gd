extends Node
## Game-only limb events, audience is the player's own position, not the
## nearest squadmate. Existing recorded SFX, no new gore or game damage stats.
const PORT:=18006
var host:=true
var baseline:=false
var nm:Node
var mission:MissionWorld
var zombie:CreatureBase
var t0:=0
var ack:=-1
var step:=0
var phase_at:=0
var event_positions:Array[Vector2]=[]
func _ready()->void:
 process_mode=Node.PROCESS_MODE_ALWAYS;host=not OS.get_cmdline_user_args().has("--client");baseline=OS.get_cmdline_user_args().has("--baseline")
 nm=get_node("/root/NetworkManager");var sm:=get_node("/root/SoundManager");sm.sound_active=true;sm.sfx_volume=.7;get_tree().current_scene=null
 sm.sound_played.connect(func(cue,pos):
  if cue=="Creature.Limb.Lost.wav":event_positions.append(pos))
 nm.client_weapon_action_received.connect(func(_peer,id,v):
  if id=="qa_limb_sound":ack=maxi(ack,int(v)))
 t0=Time.get_ticks_msec()
 if host:assert(nm.host_game(PORT)==OK)
 else:assert(nm.join_game("127.0.0.1",PORT)==OK)
func _process(_delta:float)->void:
 var now:=Time.get_ticks_msec()
 if now-t0>60000:push_error("limb audio timeout host="+str(host)+" step="+str(step));get_tree().quit(1);return
 if host and step==0 and nm.get_connected_peer_count()==1 and nm.players_info.size()==2:
  step=1;nm.start_operation(3,1,{1:["pistol"],2:["pistol"]})
 if not is_instance_valid(mission):
  mission=get_tree().current_scene as MissionWorld
  if not is_instance_valid(mission):return
  mission.set_process(false);mission.phase="station"
  if not host:step=1;nm.send_client_weapon_action("qa_limb_sound",0)
 if host:
  if step==1 and ack>=0:
   var p:=mission._get_player_by_index(1);var remote:=mission._get_player_by_index(2)
   var center:=Vector2(2400.,2400.)
   p.global_position=center+Vector2(-420.,0.);remote.global_position=center+Vector2(420.,0.)
   p.set_physics_process(false);remote.set_physics_process(false)
   zombie=load("res://entities/zombie.tscn").instantiate() as CreatureBase;mission.entities.add_child(zombie);zombie.global_position=p.global_position+Vector2(45.,0.);zombie.set_physics_process(false)
   mission.mission_state["qa_limb_host_pos"]=p.global_position
   mission.mission_state["qa_limb_client_pos"]=remote.global_position
   mission.mission_state["qa_limb_phase"]=1;step=2
  elif step==2 and ack>=1:
   var pos:=zombie.global_position
   zombie.take_localized_damage(zombie.max_health*.31,mission._get_player_by_index(1),Vector2.ZERO,"leg_left",pos,Vector2.RIGHT,"bullet",true,"thigh_left")
   assert(zombie.has_lost_limb("leg_left") and not zombie.is_dead)
   mission.mission_state["qa_limb_event1"]=pos;mission.mission_state["qa_limb_phase"]=2;step=3
  elif step==3 and ack>=2:
   zombie.global_position=mission._get_player_by_index(2).global_position+Vector2(-45.,0.)
   var pos:=zombie.global_position
   zombie.take_localized_damage(zombie.max_health*.27,mission._get_player_by_index(2),Vector2.ZERO,"arm_left",pos,Vector2.LEFT,"bullet",true,"forearm_left")
   assert(zombie.has_lost_limb("arm_left") and not zombie.is_dead)
   mission.mission_state["qa_limb_event2"]=pos;mission.mission_state["qa_limb_phase"]=3;step=4
  elif step==4 and ack>=3:
   var valid:=event_positions.size()==1 and event_positions[0].distance_to(mission.mission_state.qa_limb_event1)<1.
   print("HOST_LIMB_SOUNDS ",event_positions," expected_first_only=",valid);get_tree().quit(0 if baseline or valid else 1)
 else:
  var phase:int=mission.mission_state.get("qa_limb_phase",0)
  if step==1 and phase==1:
   var local:=mission._get_local_player()
   local.set_physics_process(false);local.global_position=mission.mission_state.qa_limb_client_pos
   print("CLIENT test listener=",local.global_position," teammate=",mission.mission_state.qa_limb_host_pos)
   step=2;nm.send_client_weapon_action("qa_limb_sound",1)
  elif step==2 and phase==2:step=3;phase_at=now
  elif step==3 and now-phase_at>350:
   print("CLIENT_AFTER_DISTANT_SOUND count=",event_positions.size());step=4;nm.send_client_weapon_action("qa_limb_sound",2)
  elif step==4 and phase==3:step=5;phase_at=now
  elif step==5 and now-phase_at>700:
   var valid:=event_positions.size()==1 and event_positions[0].distance_to(mission.mission_state.qa_limb_event2)<1.
   var stream:AudioStream=get_node("/root/SoundManager").get_sound_stream("Creature.Limb.Lost.wav")
   print("CLIENT_LIMB_SOUNDS ",event_positions," expected_second_only=",valid," real_recording=",stream.resource_path if stream else "none")
   step=6;nm.send_client_weapon_action("qa_limb_sound",3);await get_tree().create_timer(.6).timeout
   get_tree().quit(0 if baseline or (valid and stream!=null) else 1)
