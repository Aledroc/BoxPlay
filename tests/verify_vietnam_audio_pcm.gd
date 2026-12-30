extends Node2D
const UNIT:=preload("res://entities/vietnam_unit.tscn")
const PLAYER:=preload("res://entities/player.tscn")
const AUDIO:=preload("res://scripts/audio/vietnam_audio.gd")
var entities:Node2D
var p:PlayerEntity
var sm:Node
var failures:=0
var checks:=0
var events:Array[String]=[]
var capture:AudioEffectCapture

func ck(ok:bool,label:String)->void:
 checks+=1
 if not ok:failures+=1;push_error("DELTA_AUDIO_FAIL "+label)
func _ready()->void:run.call_deferred()
func make_unit(id:String,at:Vector2)->VietnamUnit:
 var u:=UNIT.instantiate() as VietnamUnit;u.role_id=id;u.position=at;entities.add_child(u);u.set_physics_process(false);return u
func wait_time(sec:float)->void:await get_tree().create_timer(sec).timeout
func captured()->Vector2:
 var n:=capture.get_frames_available()
 if n<=0:return Vector2.ZERO
 var frames:=capture.get_buffer(n)
 var peak:=0.;var sum:=0.
 for f in frames:
  peak=maxf(peak,maxf(absf(f.x),absf(f.y)));sum+=f.length_squared()*.5
 return Vector2(peak,sqrt(sum/maxi(1,frames.size())))
func reset_audio()->void:
 for v in get_tree().get_nodes_in_group("delta_game_voice"):
  if v is AudioStreamPlayer2D:v.stop()
 await wait_time(.12);capture.clear_buffer();events.clear()
func prefix_count(prefix:String)->int:
 var n:=0
 for id in events:
  if id.begins_with(prefix):n+=1
 return n
func setup()->void:
 entities=Node2D.new();entities.name="Entities";add_child(entities)
 p=PLAYER.instantiate() as PlayerEntity;p.position=Vector2(1900.,1900.);p.use_mouse_aim=false;entities.add_child(p);p.set_physics_process(false)
 var camera:=Camera2D.new();add_child(camera);camera.position=Vector2.ZERO;camera.make_current()
 sm=get_node("/root/SoundManager");sm.sound_active=true;sm.sfx_volume=.4;sm.music_active=false;sm.stop_zombie_ambience()
 sm.sound_played.connect(func(id,_pos):events.append(str(id)))
 AUDIO._ensure_bus()
 var idx:=AudioServer.get_bus_index(AUDIO.BUS)
 ck(idx>=0 and AudioServer.get_bus_send(idx)==&"Creatures","separate Delta bus through shared Creatures/SFX")
 capture=AudioEffectCapture.new();capture.buffer_length=3.
 AudioServer.add_bus_effect(idx,capture)
 await get_tree().physics_frame

func resources()->void:
 var hashes:Dictionary={}
 for id in AUDIO.CUES:
  var stream:=load("res://assets/factions/vietnam/audio/"+str(id)+".wav") as AudioStreamWAV
  ck(is_instance_valid(stream),str(id)+" WAV imported")
  if not is_instance_valid(stream):continue
  # Godot may compress/remap the imported AudioStreamWAV. Verify the
  # authored RIFF PCM separately; actual playback is captured below.
  var raw:=FileAccess.get_file_as_bytes("res://assets/factions/vietnam/audio/"+str(id)+".wav")
  var valid_raw:=raw.size()>44 and raw.slice(0,4).get_string_from_ascii()=="RIFF" and raw.slice(8,12).get_string_from_ascii()=="WAVE" and raw.decode_u16(20)==1 and raw.decode_u16(22)==1 and raw.decode_u32(24)==24000 and raw.decode_u16(34)==16
  ck(valid_raw,str(id)+" authored mono 24k 16bit PCM")
  if not valid_raw:continue
  var data:=raw.slice(44);var peak:=0.;var sum:=0.
  for offset in range(0,data.size()-1,2):
   var x:=float(data.decode_s16(offset))/32768.
   peak=maxf(peak,absf(x));sum+=x*x
  var rms:=sqrt(sum/maxf(1.,float(data.size())/2.))
  ck(peak>.25 and peak<.98 and rms>.04,str(id)+" non-silent and unclipped")
  var key:=hash(data);ck(not hashes.has(key),str(id)+" distinct original PCM");hashes[key]=true
  if str(id).begins_with("gong_"):ck(stream.get_length()<=1.35 and stream.get_length()>=.8,str(id)+" fits warning window")
 print("DELTA_AUDIO_RESOURCES clips=",hashes.size())

func actual_warning()->void:
 resources()
 var gong:=make_unit("vn_gong",p.global_position+Vector2(115.,0.))
 await reset_audio()
 AUDIO.contact(gong,p)
 ck(events.is_empty(),"no false warning from Gong approach")
 gong._begin_warning("gong",gong.global_position,1.35)
 ck(prefix_count("gong_")==1 and is_equal_approx(gong.warning_left,1.35),"actual warning starts exactly one original cry")
 ck(is_instance_valid(sm._soviet_listener) and sm._soviet_listener.get_parent()==p and sm._soviet_listener.is_current(),"real local listener ignores distant camera")
 await wait_time(1.31)
 var pcm:=captured()
 print("DELTA_AUDIO_GONG peak=",pcm.x," rms=",pcm.y)
 ck(pcm.x>.005 and pcm.y>.0005,"actual mixed Gong warning PCM")
 await reset_audio()
 var bamboo:=make_unit("vn_bamboo",p.global_position+Vector2(80.,35.))
 bamboo._begin_warning("action",bamboo.global_position,.62)
 ck(prefix_count("bamboo_")==1,"actual Bamboo action distinct call")
 await wait_time(.67)
 pcm=captured();print("DELTA_AUDIO_BAMBOO peak=",pcm.x," rms=",pcm.y)
 ck(pcm.x>.005 and pcm.y>.0005,"actual mixed role voice PCM")

func lifecycle()->void:
 var units:Dictionary={}
 for id in AUDIO.ROLE_CALL:
  units[id]=make_unit(str(id),p.global_position+Vector2(85.,20.))
 await reset_audio()
 for id in AUDIO.ROLE_CALL:
  AUDIO.action(units[id],"call")
  ck(prefix_count(str(AUDIO.ROLE_CALL[id])+"_")==1,str(id)+" actual distinct role bank")
 await reset_audio()
 var shadow:VietnamUnit=units["vn_shadow"]
 AUDIO.action(shadow,"tree")
 ck(prefix_count("shadow_")==1 and events.count("tree")==1,"tree voice and foley lanes")
 await wait_time(.7)
 var pcm:=captured();print("DELTA_AUDIO_TREE peak=",pcm.x," rms=",pcm.y)
 ck(pcm.x>.004 and pcm.y>.0004,"actual mixed tree+shadow PCM")
 await reset_audio()
 var senior:VietnamUnit=units["vn_elder"]
 AUDIO.contact(senior,p);AUDIO.contact(senior,p);AUDIO.contact(senior,p)
 ck(prefix_count("senior_")==1,"approach cooldown avoids flooding")
 await wait_time(.76)
 pcm=captured();print("DELTA_AUDIO_SENIOR peak=",pcm.x," rms=",pcm.y)
 ck(pcm.x>.004 and pcm.y>.0004,"actual senior call mixed")
 await reset_audio()
 senior.take_damage(2.0,p);senior.take_damage(2.0,p)
 ck(prefix_count("hurt_")==1,"actual injury reaction rate-limited")
 await wait_time(.5)
 pcm=captured();print("DELTA_AUDIO_HURT peak=",pcm.x," rms=",pcm.y)
 ck(pcm.x>.004 and pcm.y>.0004,"actual hurt PCM")
 await reset_audio()
 var urgent:Array[AudioStreamPlayer2D]=[]
 for id in ["gong_1","gong_2","gong_3"]:
  urgent.append(AUDIO.local_play(self,id,p.global_position+Vector2(100.,0.)))
 for i in 12:
  AUDIO.local_play(self,"call_1",p.global_position+Vector2(120.,10.))
  AUDIO.local_play(self,"trap",p.global_position+Vector2(120.,-10.))
 ck(get_tree().get_node_count_in_group("delta_game_voice")==10,"fixed 10 voices after flood")
 ck(is_instance_valid(urgent[0]) and urgent[0].playing and is_instance_valid(urgent[1]) and urgent[1].playing and is_instance_valid(urgent[2]) and urgent[2].playing,"reserved warning lane survives call/foley flood")
 ck(AUDIO.local_play(self,"gong_1",p.global_position+Vector2(1200.,0.))==null,"out-of-earshot skipped")
 sm.sfx_volume=0.;await wait_time(.15);capture.clear_buffer();events.clear()
 var active:=0
 for v in get_tree().get_nodes_in_group("delta_game_voice"):
  if v is AudioStreamPlayer2D and v.playing:active+=1
 ck(active==0 and AUDIO.local_play(self,"gong_1",p.global_position)==null,"mute stops old voices and rejects new")
 await wait_time(.20)
 ck(events.is_empty() and captured().x<.0001,"zero SFX no stale or mixed cue")
 sm.sfx_volume=.4
 var old_pool:=get_node_or_null("DeltaVoicePool")
 old_pool.queue_free();await get_tree().process_frame;await get_tree().process_frame
 ck(get_tree().get_node_count_in_group("delta_game_voice")==0,"scene pool destruction frees all streams")
 ck(is_instance_valid(AUDIO.local_play(self,"call_1",p.global_position)) and get_tree().get_node_count_in_group("delta_game_voice")==10,"pool lazily recreated without leak")

func run()->void:
 await setup()
 var mode:="lifecycle" if OS.get_cmdline_user_args().has("--lifecycle") else "warning"
 if mode=="warning":await actual_warning()
 else:await lifecycle()
 print("DELTA_AUDIO_PCM_RESULT mode=",mode," checks=",checks," failures=",failures)
 get_tree().quit(1 if failures else 0)
