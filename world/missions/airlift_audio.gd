extends Node
## Local audiovisual presentation driven only by the confirmed visual phase.
## Music is original; rotor, leaf rustle and contact cues are actual recordings.
const SCORE:AudioStream=preload("res://assets/sounds/airlift/insertion.ogg")
const ROTOR:AudioStream=preload("res://assets/sounds/airlift/rotor.ogg")
var music:AudioStreamPlayer
var intro_rotor:AudioStreamPlayer
var reinforcement_rotor:AudioStreamPlayer
var music_committed:=false
var intro_rope_mask:=0
var intro_contacts:=0
var reinforcement_contacts:=0
var reinforcement_id:=-1
var intro_rustle:=false
var reinforcement_rustle:=false
var interface_cued:=false
var sm:Node
func _ready()->void:
 sm=get_node("/root/SoundManager")
 music=_voice(SCORE,"Music")
 intro_rotor=_voice(ROTOR,"SFX")
 reinforcement_rotor=_voice(ROTOR,"SFX")

func _voice(stream:AudioStream,bus_name:String)->AudioStreamPlayer:
 var voice:=AudioStreamPlayer.new()
 voice.stream=stream
 voice.bus=bus_name if AudioServer.get_bus_index(bus_name)>=0 else "Master"
 add_child(voice)
 return voice

func _process(_delta:float)->void:
 if is_instance_valid(music) and music.playing:
  if not sm.music_active or sm.music_volume<=0.:music.stop()
  else:music.volume_db=linear_to_db(maxf(.0001,sm.music_volume*.80))

func _rotor(voice:AudioStreamPlayer,age:float,strength:float,distance:float)->void:
 var gain:float=clampf(strength,0.,1.)*pow(maxf(0.,1.-distance/1050.),1.3)*sm.sfx_volume*.85
 if not sm.sound_active or gain<.001:
  if voice.playing:voice.stop()
  return
 voice.volume_db=linear_to_db(gain)
 if not voice.playing:
  voice.play(clampf(3.0+age,0.,ROTOR.get_length()-.2))

func _listener(world:Node,center:Vector2)->Vector2:
 var p:PlayerEntity=world._get_local_player()
 if is_instance_valid(p) and (not p.is_dead or p.airlift_active):return p.global_position
 var spectator:PlayerEntity=world.spectator_target
 if is_instance_valid(spectator):return spectator.global_position
 return center

func _contact(world:Node,mask:int,old:int,slots:Array[int],spots:Dictionary,listener:Vector2)->int:
 var fresh:=mask&~old
 for slot in slots:
  if not (fresh&(1<<(slot-1))):continue
  if not is_instance_valid(world._get_player_by_index(slot)):continue
  if not sm.sound_active or sm.sfx_volume<=0.:continue
  var pos:Vector2=spots.get(slot,listener)
  var surface:="gravel"
  if is_instance_valid(world.current_room) and world.current_room.has_method("footstep_surface_at"):surface=world.current_room.footstep_surface_at(pos)
  if surface not in ["grass","gravel","wood","water"]:surface="gravel"
  sm.play_sound_positional("footsteps/%s_%d.ogg"%[surface,posmod(slot+1,5)],listener,pos,450.,.95)
 return old|mask

func present_intro(world:Node,age:float,strength:float,center:Vector2,mask:int,slots:Array[int],spots:Dictionary)->void:
 if age<=.01:return
 if not music_committed:
  music_committed=true
  if sm.music_active and sm.music_volume>0. and age<SCORE.get_length():
   music.volume_db=linear_to_db(maxf(.0001,sm.music_volume*.8))
   music.play(age)
 var listener:=_listener(world,center)
 _rotor(intro_rotor,age,strength,listener.distance_to(center))
 if strength>.72 and not intro_rustle:
  intro_rustle=true
  if sm.sound_active and sm.sfx_volume>0.:sm.play_sound_positional("brush/leaves_0.ogg",listener,center,650.,.55)
 intro_contacts=_contact(world,mask,intro_contacts,slots,spots,listener)

# Start once per real rider, not on rope creation, and never replay a
# missed event on catch-up. Four copies must not quadruple the loudness.
func cue_rope(world:Node,slot:int,point:Vector2,count:int,progress:float)->void:
 var bit:=1<<(slot-1)
 if intro_rope_mask&bit:return
 intro_rope_mask|=bit
 if progress>.32 or not sm.sound_active or sm.sfx_volume<=0.:return
 sm.play_sound_positional("airlift/rope_slide.ogg",_listener(world,point),point,520.,.88/sqrt(float(maxi(1,count))))

func end_intro()->void:
 if is_instance_valid(intro_rotor):intro_rotor.stop()

func cue_interface()->void:
 if interface_cued:return
 interface_cued=true
 if sm.sound_active and sm.sfx_volume>0.:sm.play_sound("CLICK.wav",.28,0.,.9)

func present_reinforcement(world:Node,id:int,age:float,strength:float,center:Vector2,mask:int,slots:Array[int],spots:Dictionary)->void:
 if id!=reinforcement_id:
  end_reinforcement()
  reinforcement_id=id;reinforcement_contacts=0;reinforcement_rustle=false
 var listener:=_listener(world,center)
 _rotor(reinforcement_rotor,age,strength,listener.distance_to(center))
 if strength>.72 and not reinforcement_rustle:
  reinforcement_rustle=true
  if sm.sound_active and sm.sfx_volume>0.:sm.play_sound_positional("brush/leaves_1.ogg",listener,center,650.,.52)
 reinforcement_contacts=_contact(world,mask,reinforcement_contacts,slots,spots,listener)

func end_reinforcement()->void:
 if is_instance_valid(reinforcement_rotor):reinforcement_rotor.stop()
