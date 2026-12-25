extends Node
## Existing authored/edited game recordings on actual host actions. The
## two listeners are separated so hearing is based on their own position.
const PORT:=18012
const CUES:=["Creature.Zombie.Attack.wav","Creature.Devil.Cast.wav","Creature.Screamer.Cast.wav","Creature.Spitter.Cast.wav","Creature.Acid.Cast.wav"]
const KINDS:=["zombie","devil","screamer","spitter","queen"]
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
  if cue in CUES:events.append([cue,pos]))
 nm.client_weapon_action_received.connect(func(_peer,id,v):
  if id=="qa_creature_sound":ack=maxi(ack,int(v)))
 t0=Time.get_ticks_msec()
 if host:assert(nm.host_game(PORT)==OK)
 else:assert(nm.join_game("127.0.0.1",PORT)==OK)
func valid_events(center:Vector2)->bool:
 var count:Dictionary={}
 for e in events:
  count[e[0]]=int(count.get(e[0],0))+1
  if e[1].distance_to(center)>150.:return false
 return events.size()==5 and CUES.all(func(cue):return count.get(cue,0)==1)
func _process(_delta:float)->void:
 var now:=Time.get_ticks_msec()
 if now-t0>60000:push_error("creature sound timeout host="+str(host)+" step="+str(step));get_tree().quit(1);return
 if host and step==0 and nm.get_connected_peer_count()==1 and nm.players_info.size()==2:
  step=1;nm.start_operation(3,1,{1:["pistol"],2:["pistol"]})
 if not is_instance_valid(mission):
  mission=get_tree().current_scene as MissionWorld
  if not is_instance_valid(mission):return
  mission.set_process(false);mission.phase="station"
  if not host:step=1;nm.send_client_weapon_action("qa_creature_sound",0)
 if host:
  if step==1 and ack>=0:
   var p:=mission._get_player_by_index(1);var remote:=mission._get_player_by_index(2)
   p.global_position=Vector2(1850.,2300.);remote.global_position=Vector2(2950.,2300.)
   p.set_physics_process(false);remote.set_physics_process(false)
   mission.mission_state["qa_creature_host_pos"]=p.global_position;mission.mission_state["qa_creature_client_pos"]=remote.global_position;mission.mission_state["qa_creature_phase"]=1;step=2
  elif step==2 and ack>=1:
   trigger_actions(mission._get_player_by_index(1));mission.mission_state["qa_creature_phase"]=2;step=3
  elif step==3 and ack>=2:
   trigger_actions(mission._get_player_by_index(2));mission.mission_state["qa_creature_phase"]=3;step=4
  elif step==4 and ack>=3:
   var valid:=valid_events(mission.mission_state.qa_creature_host_pos)
   print("HOST_CREATURE_AUDIO count=",events.size()," correct=",valid," events=",events);get_tree().quit(0 if baseline or valid else 1)
 else:
  var phase:int=mission.mission_state.get("qa_creature_phase",0)
  if step==1 and phase==1:
   var local:=mission._get_local_player();local.set_physics_process(false);local.global_position=mission.mission_state.qa_creature_client_pos
   step=2;nm.send_client_weapon_action("qa_creature_sound",1)
  elif step==2 and phase==2:step=3;phase_at=now
  elif step==3 and now-phase_at>350:
   print("CLIENT_CREATURE_AUDIO far_events=",events.size());step=4;nm.send_client_weapon_action("qa_creature_sound",2)
  elif step==4 and phase==3:step=5;phase_at=now
  elif step==5 and now-phase_at>650:
   var valid:=valid_events(mission.mission_state.qa_creature_client_pos)
   var assets:=true
   for cue in CUES:
    var stream:AudioStream=sm.get_sound_stream(cue);assets=assets and stream!=null and stream.get_length()>0.
   print("CLIENT_CREATURE_AUDIO count=",events.size()," correct=",valid," recorded=",assets," events=",events)
   step=6;nm.send_client_weapon_action("qa_creature_sound",3);await get_tree().create_timer(.6).timeout
   get_tree().quit(0 if baseline or (valid and assets) else 1)
func trigger_actions(listener:PlayerEntity)->void:
 var dummy:=Node2D.new();mission.entities.add_child(dummy);dummy.global_position=listener.global_position+Vector2(100.,50.)
 for i in KINDS.size():
  var z:=load("res://entities/"+KINDS[i]+".tscn").instantiate() as CreatureBase;mission.entities.add_child(z);z.global_position=listener.global_position+Vector2(40.+i*12.,-45.);z.set_physics_process(false)
  match i:
   0:(z as ZombieEntity).perform_attack(dummy)
   1:(z as Devil)._start_attack_windup(Vector2.UP,false,dummy)
   2:(z as ScreamerEntity).current_target=listener;(z as ScreamerEntity).tick_scream(0.)
   3:(z as SpitterEntity)._fire_acid(Vector2.UP)
   4:(z as QueenEntity).fire_acid_burst(z.global_position+Vector2.UP*200.)
