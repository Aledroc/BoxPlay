extends Node
## Only ordinary task feedback and extraction presentation. Consumes
## confirmed game events, never changes objectives or transport state.
const ROTOR:AudioStream=preload("res://assets/sounds/airlift/rotor.ogg")
const CUES:Dictionary={
 "open":["mission/task_open.wav",.72],
 "progress":["mission/task_progress.wav",.60],
 "complete":["mission/task_complete.wav",.84],
 "failure":["mission/task_failure.wav",.78],
 "extract_call":["mission/task_open.wav",.85],
 "land":["brush/leaves_1.ogg",.95],
 "board":["footsteps/wood_2.ogg",.92],
 "depart":["mission/departure.wav",.80]
}
var rotor:AudioStreamPlayer
var sm:Node
var last_serial:=0
var local_serial:=0
var progress_at:=-10000
func _ready()->void:
 sm=get_node("/root/SoundManager")
 rotor=AudioStreamPlayer.new();rotor.name="ExtractionRotor"
 var copy:=ROTOR.duplicate() as AudioStreamOggVorbis
 if copy:copy.loop=true;copy.loop_offset=3.0;rotor.stream=copy
 else:rotor.stream=ROTOR
 rotor.bus="Transport" if AudioServer.get_bus_index("Transport")>=0 else "Master"
 add_child(rotor)

func _listener(world:Node,source:Vector2)->Vector2:
 var p:PlayerEntity=world._get_local_player()
 if is_instance_valid(p) and (not p.is_dead or p.airlift_active):return p.global_position
 var watched:PlayerEntity=world.spectator_target
 if is_instance_valid(watched) and not watched.is_dead:return watched.global_position
 return source+Vector2(2000.,0.) # no local viewpoint, no phantom nearby rotor

# One reliable authoritative serial per cue. Cool down only low-priority
# progress notifications, not a simultaneous task completion/failure.
func emit_confirmed(world:Node,kind:String,source:Vector2)->void:
 if not CUES.has(kind) or not source.is_finite():return
 var now:=Time.get_ticks_msec()
 if kind=="progress":
  if now-progress_at<420:return
  progress_at=now
 local_serial+=1
 var payload:Dictionary={"serial":local_serial,"cue":kind,"pos":source}
 accept_confirmed(world,payload)
 if world._is_lan_host():get_node("/root/NetworkManager").send_world_event("mission_cue_audio",payload)

func accept_confirmed(world:Node,payload:Dictionary)->void:
 var kind:=str(payload.get("cue",""))
 var serial:=int(payload.get("serial",0))
 var source:Variant=payload.get("pos",Vector2.INF)
 if serial<=last_serial or not CUES.has(kind) or not source is Vector2 or not source.is_finite():return
 last_serial=serial # consume even while muted; enabling SFX does not replay
 if kind=="depart":stop_rotor()
 var cue:Array=CUES[kind]
 if kind in ["open","complete","failure","extract_call"]:
  # Teamwide ordinary objective feedback follows the shared HUD.
  sm.play_sound(str(cue[0]),float(cue[1]))
 else:
  sm.play_sound_positional(str(cue[0]),_listener(world,source),source,850. if kind!="progress" else 430.,float(cue[1]))

func present_extraction(world:Node,phase:String,state:String,time_left:float,source:Vector2)->void:
 if not is_instance_valid(rotor):return
 var level:=0.
 if phase=="extraction" and not world._finished:
  if state=="holding":level=.72*(1.-smoothstep(0.,8.,time_left))
  elif state=="landed":level=.68
 var distance:=_listener(world,source).distance_to(source)
 var gain:float=level*pow(maxf(0.,1.-distance/1050.),1.3)*.8
 if not sm.sound_active or sm.sfx_volume<=0. or gain<.001:
  stop_rotor();return
 rotor.volume_db=linear_to_db(gain)
 if not rotor.playing:rotor.play(3.0)

func stop_rotor()->void:
 if is_instance_valid(rotor) and rotor.playing:rotor.stop()
