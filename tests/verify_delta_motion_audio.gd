extends Node2D
const UNIT:=preload("res://entities/vietnam_unit.tscn")
const PLAYER:=preload("res://entities/player.tscn")
var sm:Node
var player:PlayerEntity
var events:Array[String]=[]
var failed:=false
var capture:AudioEffectCapture
func _ready()->void:run.call_deferred()
func ck(ok:bool,msg:String)->void:
 print("DELTA_STEP ",msg," ok=",ok)
 if not ok:failed=true
func wait_time(sec:float)->void:await get_tree().create_timer(sec).timeout
func unit(id:String,pos:Vector2)->VietnamUnit:
 var u:=UNIT.instantiate() as VietnamUnit;u.role_id=id;u.position=pos;add_child(u);u.set_physics_process(false);return u
func peak()->float:
 var n:=capture.get_frames_available()
 if n<=0:return 0.
 var v:=0.
 for f in capture.get_buffer(n):v=maxf(v,maxf(absf(f.x),absf(f.y)))
 return v
func reset_audio()->void:
 sm.stop_all_sfx();await wait_time(.12);events.clear();capture.clear_buffer()
func run()->void:
 sm=get_node("/root/SoundManager");sm.sound_active=true;sm.sfx_volume=.7;sm.music_active=false;sm.stop_zombie_ambience()
 player=PLAYER.instantiate() as PlayerEntity;player.position=Vector2(1900,1900);player.use_mouse_aim=false;add_child(player);player.set_physics_process(false)
 sm.sound_played.connect(func(id,_pos):
  if str(id).begins_with("footsteps/") or id=="Creature.Crawl.wav":events.append(str(id)))
 capture=AudioEffectCapture.new();capture.buffer_length=3.
 AudioServer.add_bus_effect(AudioServer.get_bus_index("Foley"),capture)
 var original_pool:int=sm._other_step_pool.size()
 var light:=unit("vn_shadow",player.global_position+Vector2(18,0))
 await reset_audio();await wait_time(.4);ck(events.is_empty(),"idle silent")
 light.velocity=Vector2(92,0);await wait_time(.85)
 ck(events.size()>=2 and events.any(func(id):return id.begins_with("footsteps/")) and peak()>.001,"real moving rig recorded dry sample mixed")
 var light_pitch:=0.
 var light_until:=Time.get_ticks_msec()+500
 while Time.get_ticks_msec()<light_until:
  for voice in sm._other_step_pool:
   if voice.playing:light_pitch=maxf(light_pitch,voice.pitch_scale)
  await get_tree().process_frame
 ck(light_pitch>1.05,"light role higher pitch")
 light.set_meta("in_swamp",true);await reset_audio();await wait_time(.8)
 ck(not events.is_empty() and events.all(func(id):return id.begins_with("footsteps/water_")) and peak()>.001,"water sample selected by native terrain channel")
 light.velocity=Vector2.ZERO;await reset_audio();await wait_time(.5);ck(events.is_empty(),"stop silent")
 # A second role, network visual puppet uses the same local-only contact.
 var heavy:=unit("vn_thunder",player.global_position+Vector2(20,0));heavy.set_meta("network_visual_puppet",true);heavy.velocity=Vector2(45,0)
 await reset_audio();var heavy_pitch:=2.
 var heavy_until:=Time.get_ticks_msec()+1100
 while Time.get_ticks_msec()<heavy_until:
  await get_tree().process_frame
  for voice in sm._other_step_pool:
   if voice.playing:heavy_pitch=minf(heavy_pitch,voice.pitch_scale)
 ck(not events.is_empty() and heavy_pitch<.95 and peak()>.001,"heavy local replica uses lower-pitched mixed step")
 heavy.global_position=player.global_position+Vector2(1200,0);await reset_audio();await wait_time(.8);ck(events.is_empty(),"far actors do not play")
 heavy.global_position=player.global_position+Vector2(15,0);sm.sfx_volume=0.;await reset_audio();await wait_time(.8)
 ck(events.is_empty() and peak()<.0001 and sm._other_step_pool.size()==original_pool,"mute and constant shared budget")
 print("DELTA_STEP_RESULT failed=",failed)
 get_tree().quit(1 if failed else 0)
