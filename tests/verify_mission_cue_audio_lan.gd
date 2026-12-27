extends Node
## Real ENet peers; ordinary objective status and extraction cues only.
const PORT:=18330
var nm:Node
var sm:Node
var world:MissionWorld
var host:=true
var started:=0
var checks:=0
var failures:=0
var step:=0
var ack:=0
var stage:=0
var last_ack:=0
var counts:Dictionary={}
var opened:=false
var done_at:=0
func n(id:String)->int:return int(counts.get(id,0))
func ck(ok:bool,msg:String)->void:
 checks+=1;print("MISSION_CUE_LAN host=",host," ",msg," ok=",ok)
 if not ok:failures+=1
func _ready()->void:
 process_mode=Node.PROCESS_MODE_ALWAYS;get_tree().current_scene=null
 host=not OS.get_cmdline_user_args().has("--client")
 nm=get_node("/root/NetworkManager");sm=get_node("/root/SoundManager")
 sm.sound_active=true;sm.sfx_volume=.43
 nm.client_ping_requested.connect(func(_peer,pos):
  if pos.x==-10000.:ack=maxi(ack,roundi(pos.y)))
 nm.world_event_received.connect(func(id,payload):
  if id=="qa_mission_audio":stage=int(payload.stage))
 sm.sound_played.connect(func(id,_pos):counts[id]=n(id)+1)
 started=Time.get_ticks_msec()
 if host:assert(nm.host_game(PORT)==OK)
 else:assert(nm.join_game("127.0.0.1",PORT)==OK)
func publish(s:int)->void:
 world._publish_mission_state(null)
 nm.send_world_event("qa_mission_audio",{"stage":s})
func finish(bad:=false)->void:
 print("MISSION_CUE_LAN_RESULT host=",host," checks=",checks," failures=",failures," counts=",counts)
 get_tree().quit(1 if failures or bad else 0)
func ack_stage(s:int)->void:nm.send_client_ping(Vector2(-10000.,float(s)))
func _process(_delta:float)->void:
 var now:=Time.get_ticks_msec()
 if now-started>90000:push_error("mission cue LAN timeout "+str(step));finish(true);return
 if done_at>0:
  if now>=done_at:finish()
  return
 if host and not opened and nm.players_info.size()==2:
  opened=true;nm.start_operation(777,2,{1:["pistol"],2:["pistol"]})
 if not is_instance_valid(world) or not world.is_inside_tree():
  if step>=4:
   ck(n("footsteps/wood_2.ogg")==1 and n("mission/departure.wav")==1,"confirmed actual boarding and departure once across scene change")
   ck(n("mission/task_open.wav")==2 and n("mission/task_complete.wav")==1 and n("mission/task_failure.wav")==1 and n("mission/task_progress.wav")==1,"no duplicate task UI events")
   if host:done_at=now+500
   else:ack_stage(5);done_at=now+400
   return
  world=get_tree().current_scene as MissionWorld
  if not is_instance_valid(world):return
  world.set_process(false);world._end_intro();world.phase="station"
  for p in world.players:p.set_physics_process(false);p.input_locked=false
  for e in world.enemies():e.set_physics_process(false);e.set_process(false)
  if host:
   for p in world.players:p.global_position=world.objectives[0].zone
   world._refresh_net_registry();publish(1);step=1
 var actor:=world._get_local_player()
 if host:
  if step==1 and ack>=1:
   var task:MissionObjective=world.objectives[0];var other:MissionObjective=world.objectives[1]
   world._tick_station(0.);world.notify_objective_message(task,"ordinary fixture status");world.notify_objective_message(task,"duplicate fixture status")
   task._finish("controlled ordinary result");other.state.started=true;other.fail("controlled ordinary result")
   ck(n("mission/task_open.wav")==1 and n("mission/task_progress.wav")==1 and n("mission/task_complete.wav")==1 and n("mission/task_failure.wav")==1,"actual task start and result feedback")
   for obj in world.objectives:obj.done=true
   world._complete_station()
   for p in world.players:p.global_position=world.extract_pos
   publish(2);step=2
  elif step==2:
   world._tick_extraction(0.)
   if world.extraction_state=="holding":
    world.extraction_timer=4.;world._ensure_mission_cue_audio()
    world._mission_cue_audio.present_extraction(world,world.phase,world.extraction_state,world.extraction_timer,world.extract_pos)
    ck(n("mission/task_open.wav")==2 and world._mission_cue_audio.rotor.playing,"real E call and actual rotor stream")
    publish(3);step=3
  elif step==3 and ack>=3:
   world.extraction_timer=.01;world._tick_extraction(.02)
   world._tick_extraction(2.1)
   ck(n("brush/leaves_1.ogg")==1 and world.extraction_state=="landed","actual landing cue")
   publish(4);step=4
  elif step==4 and ack>=4:
   world._tick_extraction(.01)
   if world._finished:
    ck(n("footsteps/wood_2.ogg")==1 and n("mission/departure.wav")==1 and not world._mission_cue_audio.rotor.playing,"actual boarding and departure and loop stops")
    step=5
  elif step==5 and ack>=5:finish()
 else:
  if stage==1 and step==0 and actor.global_position.distance_to(world.objectives[0].zone)<20.:
   ack_stage(1);step=1
  elif stage==2 and step==1 and actor.global_position.distance_to(world.extract_pos)<20.:
   ck(n("mission/task_open.wav")==1 and n("mission/task_progress.wav")==1 and n("mission/task_complete.wav")==1 and n("mission/task_failure.wav")==1,"confirmed task cues from authority")
   var key:=InputEventKey.new();key.keycode=KEY_E;key.pressed=true;world._input(key)
   step=2;last_ack=now
  elif stage==2 and step==2 and now-last_ack>750:
   var key:=InputEventKey.new();key.keycode=KEY_E;key.pressed=true;world._input(key);last_ack=now
  elif stage==3 and step==2 and world.extraction_state=="holding":
   world._ensure_mission_cue_audio();world._mission_cue_audio.present_extraction(world,world.phase,world.extraction_state,world.extraction_timer,world.extract_pos)
   ck(n("mission/task_open.wav")==2 and world._mission_cue_audio.rotor.playing,"confirmed extraction call and real local rotor")
   ack_stage(3);step=3
  elif stage==4 and step==3 and world.extraction_state=="landed":
   ck(n("brush/leaves_1.ogg")==1,"confirmed landing cue exactly once")
   ack_stage(4);step=4
