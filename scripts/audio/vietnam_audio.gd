extends RefCounted
## Original synthetic nonverbal draft cries and native game cue lifecycle.
const EVENT:="delta_action_sound"
const CUES:Dictionary={
 "gong_1":Vector2(800.,.9),"gong_2":Vector2(800.,.9),"gong_3":Vector2(800.,.9),
 "call_1":Vector2(500.,.72),"call_2":Vector2(500.,.72),"call_3":Vector2(500.,.72),
 "hurt_1":Vector2(430.,.76),"hurt_2":Vector2(430.,.76),
 "tree":Vector2(480.,.7),"trap":Vector2(420.,.75),"finish":Vector2(650.,.8)
}
static var _cache:Dictionary={}
static func local_play(context:Node,id:String,pos:Vector2)->AudioStreamPlayer2D:
 if not is_instance_valid(context) or not context.is_inside_tree() or not CUES.has(id) or not pos.is_finite():return null
 var cfg:Vector2=CUES[id]
 var listener:=CreatureBase._action_sound_listener(context,pos,cfg.x)
 if not is_instance_valid(listener):return null
 var sm:=context.get_node_or_null("/root/SoundManager")
 if not is_instance_valid(sm) or not bool(sm.get("sound_active")):return null
 var tree:=context.get_tree()
 if tree.get_node_count_in_group("delta_game_voice")>=10:return null
 if not _cache.has(id):_cache[id]=load("res://assets/factions/vietnam/audio/"+id+".wav")
 var stream:=_cache.get(id) as AudioStream
 if not stream:return null
 var parent:=tree.current_scene
 if not is_instance_valid(parent):parent=tree.root
 var player:=AudioStreamPlayer2D.new();player.stream=stream;player.max_distance=cfg.x;player.volume_db=linear_to_db(cfg.y)
 player.bus="SFX" if AudioServer.get_bus_index("SFX")>=0 else "Master"
 parent.add_child(player);player.global_position=pos;player.add_to_group("delta_game_voice")
 player.finished.connect(player.queue_free);player.play()
 return player
static func action(actor:Node2D,id:String)->void:
 if not is_instance_valid(actor) or actor.get_meta("network_visual_puppet",false):return
 if id=="gong" or id=="call":
  var count:=int(actor.get_meta("delta_voice_count",0));actor.set_meta("delta_voice_count",count+1)
  id+=" "+str(1+posmod(count+actor.get_instance_id(),3))
  id=id.replace(" ","_")
 if not CUES.has(id):return
 var pos:=actor.global_position;local_play(actor,id,pos)
 var nm:=actor.get_node_or_null("/root/NetworkManager")
 if is_instance_valid(nm) and nm.is_host():nm.send_world_event(EVENT,{"cue":id,"pos":pos})
static func hurt(actor:Node2D)->void:
 if not is_instance_valid(actor) or actor.get_meta("network_visual_puppet",false):return
 var now:=Time.get_ticks_msec()
 if now<int(actor.get_meta("delta_hurt_next",0)):return
 actor.set_meta("delta_hurt_next",now+850)
 action(actor,"hurt_1" if (actor.get_instance_id()+now)%2==0 else "hurt_2")
static func receive(context:Node,payload:Dictionary)->void:
 var id:=str(payload.get("cue",""));var pos:Variant=payload.get("pos",null)
 if CUES.has(id) and pos is Vector2:local_play(context,id,pos)
