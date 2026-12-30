extends RefCounted
## Fictional Delta presentation only. Original nonverbal vocal synthesis,
## no samples from C-7 or other games. Host confirms action IDs independent
## of transient animation poses; guests play only the confirmed local mix.
const EVENT:="delta_action_sound"
const BUS:=&"DeltaVoices"
# radius, gain, priority, lane: critical warning / vocal / action foley.
const CUES:Dictionary={
 "gong_1":Vector4(800.,.98,4.,0.),"gong_2":Vector4(800.,.98,4.,0.),"gong_3":Vector4(800.,.98,4.,0.),
 "call_1":Vector4(500.,.72,2.,1.),"call_2":Vector4(500.,.72,2.,1.),"call_3":Vector4(500.,.72,2.,1.),
 "bamboo_1":Vector4(510.,.72,2.,1.),"bamboo_2":Vector4(510.,.72,2.,1.),
 "shadow_1":Vector4(370.,.59,2.,1.),"shadow_2":Vector4(370.,.59,2.,1.),
 "weaver_1":Vector4(470.,.70,2.,1.),"weaver_2":Vector4(470.,.70,2.,1.),
 "magpie_1":Vector4(590.,.74,2.,1.),"magpie_2":Vector4(590.,.74,2.,1.),
 "thunder_1":Vector4(550.,.79,2.,1.),"thunder_2":Vector4(550.,.79,2.,1.),
 "senior_1":Vector4(590.,.77,2.,1.),"senior_2":Vector4(590.,.77,2.,1.),
 "hurt_1":Vector4(430.,.76,1.,1.),"hurt_2":Vector4(450.,.78,1.,1.),
 "hurt_3":Vector4(430.,.72,1.,1.),"hurt_4":Vector4(450.,.78,1.,1.),
 "tree":Vector4(480.,.74,2.,2.),"trap":Vector4(420.,.76,2.,2.),"finish":Vector4(650.,.81,3.,2.)
}
const ROLE_CALL:Dictionary={"vn_bamboo":"bamboo","vn_shadow":"shadow","vn_weaver":"weaver","vn_magpie":"magpie","vn_thunder":"thunder","vn_elder":"senior"}
static var _cache:Dictionary={}

# Lifetime belongs to the active scene, not global actors or a new Timer
# per cue. The critical warning lane is never occupied by calls or foley.
class DeltaVoicePool extends Node:
 const START:=[0,3,7]
 const END:=[3,7,10]
 var voices:Array[AudioStreamPlayer2D]=[]
 func _ready()->void:
  for i in 10:
   var p:=AudioStreamPlayer2D.new()
   p.name="DeltaVoice"+str(i)
   p.bus=&"DeltaVoices"
   add_child(p);p.add_to_group("delta_game_voice");voices.append(p)
 func play_voice(stream:AudioStream,id:String,pos:Vector2,listener_pos:Vector2,settings:Vector4)->AudioStreamPlayer2D:
  var lane:=clampi(int(settings.w),0,2)
  var start:int=START[lane];var finish:int=END[lane]
  var rank:float=listener_pos.distance_to(pos)/settings.x
  var picked:AudioStreamPlayer2D
  for i in range(start,finish):
   if not voices[i].playing:picked=voices[i];break
  if picked==null:
   var worst:=voices[start]
   for i in range(start+1,finish):
    var other:=voices[i]
    var op:=float(other.get_meta("audio_priority",0.))
    var wp:=float(worst.get_meta("audio_priority",0.))
    if op<wp or (op==wp and float(other.get_meta("distance_rank",0.))>float(worst.get_meta("distance_rank",0.))):worst=other
   var worst_priority:=float(worst.get_meta("audio_priority",0.))
   if settings.z<worst_priority or (settings.z==worst_priority and rank>float(worst.get_meta("distance_rank",0.))+.07):return null
   picked=worst
  picked.stop();picked.stream=stream;picked.global_position=pos
  picked.max_distance=settings.x;picked.volume_db=linear_to_db(clampf(settings.y,.0001,1.))
  picked.pitch_scale=1.0;picked.set_meta("audio_priority",settings.z);picked.set_meta("distance_rank",rank)
  picked.set_meta("delta_cue",id);picked.play()
  return picked
 func _process(_delta:float)->void:
  var sm:=get_node_or_null("/root/SoundManager")
  if not is_instance_valid(sm) or not bool(sm.get("sound_active")) or float(sm.get("sfx_volume"))<=0.:
   for p in voices:
    if p.playing:p.stop()

static func _ensure_bus()->void:
 if AudioServer.get_bus_index(BUS)>=0:return
 AudioServer.add_bus()
 var idx:=AudioServer.get_bus_count()-1
 AudioServer.set_bus_name(idx,BUS)
 var send:=&"Creatures" if AudioServer.get_bus_index("Creatures")>=0 else (&"SFX" if AudioServer.get_bus_index("SFX")>=0 else &"Master")
 AudioServer.set_bus_send(idx,send)
 AudioServer.set_bus_volume_db(idx,0.)

static func local_play(context:Node,id:String,pos:Vector2)->AudioStreamPlayer2D:
 if not is_instance_valid(context) or not context.is_inside_tree() or not CUES.has(id) or not pos.is_finite():return null
 var cfg:Vector4=CUES[id]
 var listener:=CreatureBase._action_sound_listener(context,pos,cfg.x)
 if not is_instance_valid(listener) or listener.global_position.distance_squared_to(pos)>=cfg.x*cfg.x:return null
 var sm:=context.get_node_or_null("/root/SoundManager")
 if not is_instance_valid(sm) or not bool(sm.get("sound_active")) or float(sm.get("sfx_volume"))<=0.:return null
 if not _cache.has(id):_cache[id]=load("res://assets/factions/vietnam/audio/"+id+".wav")
 var stream:=_cache.get(id) as AudioStream
 if not stream:return null
 var scene:=context.get_tree().current_scene
 if not is_instance_valid(scene):return null
 _ensure_bus()
 sm.ensure_soviet_local_listener(listener) # Existing shared local-audience listener, no C-7 audio resource.
 var pool:=scene.get_node_or_null("DeltaVoicePool") as DeltaVoicePool
 if not is_instance_valid(pool):
  pool=DeltaVoicePool.new();pool.name="DeltaVoicePool";scene.add_child(pool)
 var voice:=pool.play_voice(stream,id,pos,listener.global_position,cfg)
 if is_instance_valid(voice):sm.sound_played.emit(id,pos)
 return voice

static func _variant(actor:Node2D,bank:String,count:int)->String:
 var key:="delta_voice_count_"+bank
 var n:=int(actor.get_meta(key,0));actor.set_meta(key,n+1)
 return bank+"_"+str(1+posmod(n+actor.get_instance_id(),count))

static func _role_call(actor:Node2D)->String:
 var bank:=str(ROLE_CALL.get(str(actor.get("role_id")),"call"))
 return _variant(actor,bank,3 if bank=="call" else 2)

static func _dispatch(actor:Node2D,id:String)->void:
 if not CUES.has(id) or not actor.is_inside_tree():return
 var pos:=actor.global_position;local_play(actor,id,pos)
 var nm:=actor.get_node_or_null("/root/NetworkManager")
 if is_instance_valid(nm) and nm.is_host():nm.send_world_event(EVENT,{"cue":id,"pos":pos})

static func action(actor:Node2D,id:String)->void:
 if not is_instance_valid(actor) or actor.get_meta("network_visual_puppet",false):return
 if id=="gong":
  _dispatch(actor,_variant(actor,"gong",3));return
 if id=="call":
  _dispatch(actor,_role_call(actor));return
 if id in ["tree","trap"]:
  _dispatch(actor,_role_call(actor))
 _dispatch(actor,id)

static func contact(actor:Node2D,target:Node2D)->void:
 # Gong's distinctive cry is exclusively tied to the real game warning.
 if not is_instance_valid(actor) or actor.get_meta("network_visual_puppet",false) or bool(actor.get("is_dead")) or not is_instance_valid(target):return
 if str(actor.get("role_id"))=="vn_gong" or actor.global_position.distance_squared_to(target.global_position)>320.*320.:return
 if actor.has_method("is_stunned") and bool(actor.call("is_stunned")):return
 var now:=Time.get_ticks_msec()
 if now<int(actor.get_meta("delta_contact_next",0)):return
 actor.set_meta("delta_contact_next",now+7200+int(actor.get_instance_id()%5)*320)
 _dispatch(actor,_role_call(actor))

static func hurt(actor:Node2D)->void:
 if not is_instance_valid(actor) or actor.get_meta("network_visual_puppet",false):return
 var now:=Time.get_ticks_msec()
 if now<int(actor.get_meta("delta_hurt_next",0)):return
 actor.set_meta("delta_hurt_next",now+850)
 var n:=int(actor.get_meta("delta_hurt_count",0));actor.set_meta("delta_hurt_count",n+1)
 var choices:Array=[1,3]
 if str(actor.get("role_id")) in ["vn_thunder","vn_elder"]:choices=[2,4]
 elif str(actor.get("role_id")) in ["vn_shadow","vn_magpie"]:choices=[3,1]
 _dispatch(actor,"hurt_"+str(choices[posmod(n+actor.get_instance_id(),2)]))

static func receive(context:Node,payload:Dictionary)->void:
 var id:=str(payload.get("cue",""));var pos:Variant=payload.get("pos",null)
 if CUES.has(id) and pos is Vector2 and pos.is_finite():local_play(context,id,pos)
