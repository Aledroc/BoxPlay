extends Node
## Confirmed ordinary task audio, positional extraction, no combat, no weapons.
var world:MissionWorld
var sm:Node
var counts:Dictionary={}
var checks:=0
var failures:=0
func ck(ok:bool,msg:String)->void:
 checks+=1;print("MISSION_CUE ",msg," ok=",ok)
 if not ok:failures+=1
func _ready()->void:run.call_deferred()
func n(id:String)->int:return int(counts.get(id,0))
func run()->void:
 sm=get_node("/root/SoundManager");sm.sound_active=true;sm.sfx_volume=.43
 sm.sound_played.connect(func(id,_pos):counts[id]=n(id)+1)
 world=load("res://world/missions/mission_world.tscn").instantiate() as MissionWorld
 world.mission_seed=777;world.difficulty_index=2;add_child(world)
 await get_tree().process_frame;await get_tree().process_frame
 world.set_process(false);world._end_intro();world.phase="station"
 for p in world.players:p.set_physics_process(false)
 for e in world.enemies():e.set_physics_process(false);e.set_process(false)
 var actor:=world._get_local_player()
 var task:MissionObjective=world.objectives[0];var other:MissionObjective=world.objectives[1]
 for file in ["mission/task_open.wav","mission/task_progress.wav","mission/task_complete.wav","mission/task_failure.wav","mission/departure.wav","brush/leaves_1.ogg","footsteps/wood_2.ogg","airlift/rotor.ogg"]:
  var stream:AudioStream=sm.get_sound_stream(file)
  ck(stream!=null and stream.get_length()>0.,"actual imported audio "+file)
 actor.global_position=task.zone;world._tick_station(0.)
 ck(n("mission/task_open.wav")==1 and task.state.started,"ordinary actual task start one cue")
 world.notify_objective_message(task,"QA: ordinary interaction")
 world.notify_objective_message(task,"QA: repeated ordinary interaction")
 ck(n("mission/task_progress.wav")==1,"progress bounded against duplicate noise")
 task._finish("controlled ordinary result")
 other.state.started=true;other.fail("controlled ordinary result")
 ck(n("mission/task_complete.wav")==1 and n("mission/task_failure.wav")==1,"different ordinary resolution cues, one each")
 var audio:Node=world._mission_cue_audio
 var serial:int=audio.last_serial
 audio.accept_confirmed(world,{"serial":serial,"cue":"complete","pos":task.zone})
 ck(n("mission/task_complete.wav")==1,"reliable duplicate ignored")
 sm.sfx_volume=0.
 world._emit_mission_cue("open",task.zone)
 ck(n("mission/task_open.wav")==1 and audio.last_serial>serial,"mute consumes without playback")
 sm.sfx_volume=.43
 for obj in world.objectives:obj.done=true
 world._complete_station();actor.global_position=world.extract_pos
 world.mission_state.force_call_extraction=true;world._tick_extraction(0.)
 ck(world.extraction_state=="holding" and n("mission/task_open.wav")==2,"ordinary extraction call")
 world.extraction_timer=4.
 audio.present_extraction(world,world.phase,world.extraction_state,world.extraction_timer,world.extract_pos)
 ck(audio.rotor.playing and audio.rotor.stream.get_length()>0.,"actual nearby rotor audio playing")
 actor.global_position=world.extract_pos+Vector2(2000,0)
 audio.present_extraction(world,world.phase,world.extraction_state,world.extraction_timer,world.extract_pos)
 ck(not audio.rotor.playing,"distant rotor stops")
 actor.global_position=world.extract_pos
 audio.present_extraction(world,world.phase,world.extraction_state,world.extraction_timer,world.extract_pos)
 sm.sfx_volume=0.
 audio.present_extraction(world,world.phase,world.extraction_state,world.extraction_timer,world.extract_pos)
 ck(not audio.rotor.playing,"zero slider stops resident loop")
 sm.sfx_volume=.43
 world.extraction_timer=.01;world._tick_extraction(.02)
 for i in 45:
  if world.extraction_heli_touchdown():break
  world._tick_extraction(.05)
 ck(world.extraction_state=="landed" and n("brush/leaves_1.ogg")==1,"actual landing cue")
 audio.present_extraction(world,world.phase,world.extraction_state,world.extraction_timer,world.extract_pos)
 ck(audio.rotor.playing,"landed rotor persists at confirmed visual phase")
 world._tick_extraction(.01)
 ck(world._finished and n("footsteps/wood_2.ogg")==1 and n("mission/departure.wav")==1 and not audio.rotor.playing,"actual successful boarding and departure, resident loop stops")
 print("MISSION_CUE_RESULT checks=",checks," failures=",failures," counts=",counts)
 get_tree().quit(1 if failures else 0)
