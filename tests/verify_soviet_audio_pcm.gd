extends Node2D
const UNIT:=preload("res://entities/soviet_unit.tscn")
const PLAYER:=preload("res://entities/player.tscn")
var entities:Node2D
var p:PlayerEntity
var sm:Node
var failures:=0
var checks:=0
var events:Array[String]=[]
var capture:AudioEffectCapture

func ck(ok:bool,label:String)->void:
 checks+=1
 print("SOV_AUDIO_PCM_CHECK ","PASS " if ok else "FAIL ",label)
 if not ok:failures+=1

func _ready()->void:run.call_deferred()
func make_unit(id:String,at:Vector2)->SovietUnit:
 var u:=UNIT.instantiate() as SovietUnit
 u.role_id=id
 u.position=at
 entities.add_child(u)
 u.set_physics_process(false)
 return u

func _wait(sec:float)->void:
 await get_tree().create_timer(sec).timeout

func captured_peak()->Vector2:
 var n:=capture.get_frames_available()
 if n<=0:return Vector2.ZERO
 var frames:=capture.get_buffer(n)
 var peak:=0.
 var sum:=0.
 for f in frames:
  peak=maxf(peak,maxf(absf(f.x),absf(f.y)))
  sum+=f.length_squared()*.5
 return Vector2(peak,sqrt(sum/maxi(1,frames.size())))

func reset_audio()->void:
 sm.stop_all_sfx()
 await _wait(.12)
 capture.clear_buffer()
 events.clear()

func run()->void:
 entities=Node2D.new();entities.name="Entities";add_child(entities)
 p=PLAYER.instantiate() as PlayerEntity;p.position=Vector2(1900,1900);p.use_mouse_aim=false
 entities.add_child(p);p.set_physics_process(false)
 if not p.is_in_group("players"):p.add_to_group("players")
 # Intentionally keep Camera2D far away to reproduce the old listener bug.
 var camera:=Camera2D.new();add_child(camera);camera.position=Vector2.ZERO;camera.make_current()
 sm=get_node("/root/SoundManager");sm.sound_active=true;sm.sfx_volume=.4;sm.music_active=false;sm.stop_zombie_ambience()
 sm.sound_played.connect(func(id,_pos):events.append(str(id)))
 capture=AudioEffectCapture.new();capture.buffer_length=2.0
 AudioServer.add_bus_effect(AudioServer.get_bus_index("Creatures"),capture)
 await get_tree().physics_frame
 var dog:=make_unit("sov_dog",p.global_position+Vector2(250.,0.))
 await get_tree().physics_frame
 await reset_audio()
 dog._find_target()
 ck(dog.tell_left==0. and dog.current_target==p and "Soviet.Dog.Bark.ogg" in events,"first bark occurs on ordinary approach before attack")
 ck(is_instance_valid(sm._soviet_listener) and sm._soviet_listener.get_parent()==p and sm._soviet_listener.is_current(),"2D listener follows operative rather than distant camera")
 await _wait(.58)
 var dog_pcm:=captured_peak()
 print("SOV_AUDIO_PCM dog peak=",dog_pcm.x," rms=",dog_pcm.y)
 ck(dog_pcm.x>.003 and dog_pcm.y>.00025,"actual mixed bark PCM captured at default SFX level")
 dog._find_target();dog._find_target()
 ck(events.count("Soviet.Dog.Bark.ogg")==1,"approach cue does not flood each target refresh")
 await _wait(3.35)
 await reset_audio()
 dog._find_target()
 ck("Soviet.Dog.Bark.2.ogg" in events,"later pursuit gives a spaced double-bark variation")
 await _wait(.90)
 var double_pcm:=captured_peak()
 print("SOV_AUDIO_PCM bark_variation peak=",double_pcm.x," rms=",double_pcm.y)
 ck(double_pcm.x>.003 and double_pcm.y>.00025,"actual mixed repeated bark is present")
 dog.queue_free()
 var soldier:=make_unit("sov_rifle",p.global_position+Vector2(115.,0.))
 await get_tree().physics_frame
 await reset_audio()
 soldier._find_target()
 ck("Soviet.Infantry.Alert1.ogg" in events,"human contact gives independent voice")
 await _wait(.95)
 var alert_pcm:=captured_peak()
 print("SOV_AUDIO_PCM alert peak=",alert_pcm.x," rms=",alert_pcm.y)
 ck(alert_pcm.x>.003 and alert_pcm.y>.00025,"actual mixed infantry voice captured")
 await reset_audio()
 soldier.take_damage(2.0,p)
 ck("Soviet.Infantry.Hurt1.ogg" in events or "Soviet.Infantry.Hurt2.ogg" in events,"human injury has a voice cue")
 await _wait(.7)
 var hurt_pcm:=captured_peak()
 print("SOV_AUDIO_PCM hurt peak=",hurt_pcm.x," rms=",hurt_pcm.y)
 ck(hurt_pcm.x>.003 and hurt_pcm.y>.00025,"actual mixed human injury cue captured")
 ck(sm._soviet_pool.size()==12 and sm._spatial_pool.size()==24,"two bounded dedicated lanes; existing spatial pool unchanged")
 sm.sfx_volume=0.
 await _wait(.15);capture.clear_buffer();events.clear()
 soldier._cue("Soviet.Infantry.Alert2.ogg")
 await _wait(.25)
 ck(events.is_empty() and captured_peak().x<.0001,"zero SFX mutes C-7 voices immediately")
 print("SOV_AUDIO_PCM_RESULT checks=",checks," failures=",failures)
 get_tree().quit(1 if failures else 0)
