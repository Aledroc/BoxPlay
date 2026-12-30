extends RefCounted
## C-7 presentation only: a whitelisted, host-confirmed audio event is
## independent of the short, lossy pose snapshot. No AI or combat rules here.
const EVENT:="soviet_action_sound"
# range, gain, priority, voice lane (1 = vocal; 0 = action)
const CUES:Dictionary={
 "Soviet.Rifle.Fire.ogg":Vector4(800.,.96,2.,0.),
 "Soviet.Scout.Fire.ogg":Vector4(760.,.93,2.,0.),
 "Soviet.Radio.Fire.ogg":Vector4(790.,.95,2.,0.),
 "Soviet.Guard.Fire.ogg":Vector4(820.,.98,2.,0.),
 "Soviet.Officer.Fire.ogg":Vector4(760.,.93,2.,0.),
 "Soviet.Tank.Fire.ogg":Vector4(950.,1.,3.,0.),
 "Soviet.Tank.Hit1.ogg":Vector4(610.,.78,1.,0.),
 "Soviet.Tank.Hit2.ogg":Vector4(650.,.82,1.,0.),
 "Soviet.Air.Pass.ogg":Vector4(950.,.86,2.,0.),
 "Soviet.Air.Impact.ogg":Vector4(950.,1.,3.,0.),
 "Stratagem.Radio.wav":Vector4(650.,.67,1.,0.),
 "Weapon.Reload.Start.wav":Vector4(430.,.54,1.,0.),
 "Soviet.Dog.Bark.ogg":Vector4(820.,1.,3.,1.),
 "Soviet.Dog.Bark.2.ogg":Vector4(820.,1.,3.,1.),
 "Soviet.Dog.Bark.3.ogg":Vector4(820.,1.,3.,1.),
 "Soviet.Dog.Action.ogg":Vector4(440.,.79,2.,1.),
 "Soviet.Infantry.Alert1.ogg":Vector4(580.,.99,1.,1.),
 "Soviet.Infantry.Alert2.ogg":Vector4(580.,.99,1.,1.),
 "Soviet.Infantry.Alert3.ogg":Vector4(580.,.99,1.,1.),
 "Soviet.Infantry.Alert4.ogg":Vector4(580.,.99,1.,1.),
 "Soviet.Infantry.Hurt1.ogg":Vector4(500.,.92,2.,1.),
 "Soviet.Infantry.Hurt2.ogg":Vector4(500.,.92,2.,1.)
}
const LOCAL_MOTION:Dictionary={
 "Soviet.Dog.Paw.ogg":Vector2(240.,.42),
 "Soviet.Tank.Move.ogg":Vector2(620.,.56)
}
const BARKS:=["Soviet.Dog.Bark.ogg","Soviet.Dog.Bark.2.ogg","Soviet.Dog.Bark.3.ogg"]
const ALERTS:=["Soviet.Infantry.Alert1.ogg","Soviet.Infantry.Alert2.ogg","Soviet.Infantry.Alert3.ogg","Soviet.Infantry.Alert4.ogg"]
const HUMAN_ROLES:=["sov_rifle","sov_scout","sov_radio","sov_guard","sov_officer"]
const HURTS:=["Soviet.Infantry.Hurt1.ogg","Soviet.Infantry.Hurt2.ogg"]

static func local_play(context:Node,id:String,pos:Vector2)->AudioStreamPlayer2D:
 if not is_instance_valid(context) or not context.is_inside_tree() or not pos.is_finite():return null
 var settings:Vector4=CUES.get(id,Vector4.ZERO)
 var move:Vector2=LOCAL_MOTION.get(id,Vector2.ZERO)
 if settings.x<=0. and move.x<=0.:return null
 var radius:float=settings.x if settings.x>0. else move.x
 var listener:=CreatureBase._action_sound_listener(context,pos,radius)
 if not is_instance_valid(listener) or listener.global_position.distance_squared_to(pos)>=radius*radius:return null
 var sm:=context.get_node_or_null("/root/SoundManager")
 if not is_instance_valid(sm):return null
 sm.ensure_soviet_local_listener(listener)
 if settings.x>0.:return sm.play_soviet_positional(id,listener.global_position,pos,settings)
 return sm.play_sound_positional(id,listener.global_position,pos,move.x,move.y)

static func cue(actor:Node2D,id:String)->void:
 if not is_instance_valid(actor) or not actor.is_inside_tree():return
 var networked:bool=CUES.has(id)
 if not networked and not LOCAL_MOTION.has(id):return
 # Guests receive confirmed action cues separately. Their motion-only
 # audio is local, so interpolated paws/tracks don't consume network events.
 if networked and actor.get_meta("network_visual_puppet",false):return
 var pos:=actor.global_position
 local_play(actor,id,pos)
 var nm:=actor.get_node_or_null("/root/NetworkManager")
 if networked and is_instance_valid(nm) and nm.is_host():
  nm.send_world_event(EVENT,{"cue":id,"pos":pos})

static func receive(context:Node,payload:Dictionary)->void:
 var id:=str(payload.get("cue",""))
 var pos:Variant=payload.get("pos",null)
 if not CUES.has(id) or not pos is Vector2:return
 local_play(context,id,pos)

static func bark(actor:Node2D,windup:bool=false)->void:
 if not is_instance_valid(actor) or actor.get_meta("network_visual_puppet",false) or bool(actor.get("is_dead")):return
 var now:=Time.get_ticks_msec()
 var last:=int(actor.get_meta("soviet_bark_last",-10000))
 # One clear bark on approach, followed by short spaced variations.
 # The attack wind-up doesn't pile another bark on the preceding one.
 var interval:=900 if windup else 2550+int(actor.get_instance_id()%5)*180
 if now-last<interval:return
 var count:=int(actor.get_meta("soviet_bark_count",0))
 actor.set_meta("soviet_bark_last",now)
 actor.set_meta("soviet_bark_count",count+1)
 cue(actor,BARKS[count%BARKS.size()])

static func contact(actor:Node2D,target:Node2D)->void:
 if not is_instance_valid(actor) or actor.get_meta("network_visual_puppet",false) or bool(actor.get("is_dead")) or bool(actor.call("is_stunned")) or not is_instance_valid(target):return
 var dist:=actor.global_position.distance_squared_to(target.global_position)
 if str(actor.get("role_id"))=="sov_dog":
  if dist<430.*430.:bark(actor)
  return
 var role:int=HUMAN_ROLES.find(str(actor.get("role_id")))
 if role<0 or dist>335.*335.:return
 var now:=Time.get_ticks_msec()
 if now<int(actor.get_meta("soviet_alert_next",0)):return
 actor.set_meta("soviet_alert_next",now+6800+int(actor.get_instance_id()%7)*320)
 var count:=int(actor.get_meta("soviet_alert_count",0))
 actor.set_meta("soviet_alert_count",count+1)
 cue(actor,ALERTS[(role+count)%ALERTS.size()])

static func hurt(actor:Node2D)->void:
 if not is_instance_valid(actor) or actor.get_meta("network_visual_puppet",false) or not (str(actor.get("role_id")) in HUMAN_ROLES):return
 var now:=Time.get_ticks_msec()
 if now<int(actor.get_meta("soviet_hurt_next",0)):return
 actor.set_meta("soviet_hurt_next",now+850)
 var count:=int(actor.get_meta("soviet_hurt_count",0))
 actor.set_meta("soviet_hurt_count",count+1)
 cue(actor,HURTS[(int(actor.get_instance_id())+count)%HURTS.size()])
