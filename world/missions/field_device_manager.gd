extends Node2D
## Shared, finite field props. The mission authority owns every transaction.
const TYPES=["field_lantern","field_lure","field_lotus","field_stasis","signal_decoy"]
const SIGNAL_ART=preload("res://assets/utility/signal_decoy.svg")
const SIGNAL_ROOT=preload("res://world/missions/signal_decoy_visual.gd")
const SIGNAL_SECONDS:=8.0
const SIGNAL_AREA:=320.0
# Arcade presentation and a single virtual HP event when the timer ends.
const SIGNAL_BURST_AREA:=96.0
var signal_beeps:Dictionary={}
const WARD_VISUAL=preload("res://world/missions/field_ward_visual.gd")
const REACH=44.
const MAX_DEVICES=12
var world:MissionWorld
var devices:Dictionary={}
var art:Dictionary={}
var serial:=1
var prompt:Label
var scan_timer:=0.
var audio_timer:=0.
var _wire_previous:Dictionary={}

func setup(w:MissionWorld)->void:
 world=w
 y_sort_enabled=true
 prompt=_label(12)
 prompt.z_index=9
 add_child(prompt)
func _label(size:int)->Label:
 var l:=Label.new()
 l.add_theme_font_override("font",VietnamTheme.FONT_BOLD)
 l.add_theme_font_size_override("font_size",size)
 l.add_theme_color_override("font_color",Color("#e2cd94"))
 l.add_theme_color_override("font_outline_color",Color("#141811"))
 l.add_theme_constant_override("outline_size",3)
 l.mouse_filter=Control.MOUSE_FILTER_IGNORE
 l.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
 l.hide()
 return l
func is_device(kind:String)->bool:return kind in TYPES
func _name(kind:String)->String:return str({"field_lantern":"ПОЛЕВОЙ ПРОЖЕКТОР","field_lure":"ШУМОВОЙ МАЯК","field_lotus":"КОЛЮЧИЙ ЛОТОС","field_stasis":"ПОРОГ · ПРОВОЛОКА","signal_decoy":"ЭХО"}.get(kind,kind))
func _ward(r:Dictionary)->bool:return r.kind in ["field_lotus","field_stasis"]
func _empty(r:Dictionary)->bool:return float(r.remaining)<=0. or (_ward(r) and int(r.reserve)<=0)
func _tier(r:Dictionary,b:String,n:int)->bool:return r.branch==b and int(r.level)>=n
func _duration(r:Dictionary)->float:
 if _ward(r):return 90.*(1.35 if (r.kind=="field_lotus" and _tier(r,"a",2)) or (r.kind=="field_stasis" and _tier(r,"a",3)) else 1.)
 return (75. if r.kind=="field_lantern" else 24.)*(1.4 if _tier(r,"a",1) else 1.)
func _radius(r:Dictionary)->float:
 if r.kind=="signal_decoy":return SIGNAL_AREA
 if _ward(r):return 55. if r.kind=="field_lotus" else _wire_half_span(r)
 return (190. if r.kind=="field_lantern" else 150.)*(1.25 if _tier(r,"a",2) else 1.)
# Purely virtual footprint aligned to the illustrated horizontal sprite.
func _wire_half_span(r:Dictionary)->float:return 84. if _tier(r,"b",1) else 68.
func _wire_contact(r:Dictionary,point:Vector2)->bool:
 var d:=point-Vector2(r.pos)
 return absf(d.x)<=_wire_half_span(r) and absf(d.y)<=17.
func _wire_crossed(r:Dictionary,z:CreatureBase)->bool:
 var at:=z.global_position
 if _wire_contact(r,at):return true
 if bool(r.get("wire_first",false)):return false
 var old:Vector2=_wire_previous.get(z.get_instance_id(),at)
 if old==at or old.distance_to(at)>180.:return false
 var l:=Vector2(r.pos)-Vector2(_wire_half_span(r),17.)
 var h:=Vector2(r.pos)+Vector2(_wire_half_span(r),17.)
 if maxf(at.x,old.x)<l.x or minf(at.x,old.x)>h.x or maxf(at.y,old.y)<l.y or minf(at.y,old.y)>h.y:return false
 return Geometry2D.segment_intersects_segment(old,at,l,Vector2(h.x,l.y))!=null or Geometry2D.segment_intersects_segment(old,at,Vector2(h.x,l.y),h)!=null or Geometry2D.segment_intersects_segment(old,at,h,Vector2(l.x,h.y))!=null or Geometry2D.segment_intersects_segment(old,at,Vector2(l.x,h.y),l)!=null
func deliver(kind:String,pos:Vector2,mods:Dictionary)->int:
 if world._is_lan_client() or not is_device(kind) or not pos.is_finite():return 0
 for id in devices.keys():
  if _empty(devices[id]):devices.erase(id)
 if devices.values().filter(func(rec):return rec.kind!="signal_decoy").size()>=MAX_DEVICES:return 0
 if not world.is_spawn_pos_walkable(pos,12.):
  for i in 12:
   var candidate:=pos+Vector2.from_angle(TAU*i/12.)*28.
   if world.is_spawn_pos_walkable(candidate,12.):pos=candidate;break
 var id:=serial;serial+=1
 var r:Dictionary={"kind":kind,"pos":pos,"branch":str(mods.get("branch_id","a")),"level":clampi(int(mods.get("pack_level",0)),0,3),"remaining":0.,"active":false,"carrier":0,"operator":0,"warmup":0.,"reserve":0,"hp":0.,"origin":pos}
 r.remaining=_duration(r)
 if kind=="field_lure" and _tier(r,"a",3):r.reserve=1
 if _ward(r):
  r.reserve=(3+int(_tier(r,"a",1))) if kind=="field_lotus" else (12+4*int(_tier(r,"a",1)));r.seen={};r.started=false
 devices[id]=r
 _sync_art()
 return id

# The existing interactive card gives this non-damaging game marker a
# virtual destination. Its own pool never consumes a field-device slot.
func launch_signal_decoy(pos:Vector2,slot:int,time_mult:float)->int:
 if world._is_lan_client() or not pos.is_finite():return 0
 if devices.values().filter(func(rec):return rec.kind=="signal_decoy").size()>=12:return 0
 if not world.is_spawn_pos_walkable(pos,12.):
  var safe:=false
  for i in 12:
   var candidate:=pos+Vector2.from_angle(TAU*i/12.)*28.
   if world.is_spawn_pos_walkable(candidate,12.):pos=candidate;safe=true;break
  if not safe:return 0
 var id:=serial;serial+=1
 devices[id]={"kind":"signal_decoy","pos":pos,"branch":"a","level":0,"remaining":SIGNAL_SECONDS*clampf(time_mult,1.,1.5),"active":false,"carrier":slot,"source_slot":slot,"operator":0,"warmup":.32,"reserve":0,"hp":0.,"origin":pos}
 _sync_art();return id

func _eligible(p:PlayerEntity)->bool:
 return is_instance_valid(p) and not p.map_open and not p.is_aiding_ally() and world.field_packs._context(p)
func _near(p:PlayerEntity)->int:
 var best:=0;var dist:=REACH
 for id in devices:
  var r:Dictionary=devices[id]
  if r.kind=="signal_decoy":continue
  if int(r.carrier)==p.player_index:return int(id)
  if int(r.carrier)!=0 or _empty(r):continue
  var d:=p.global_position.distance_to(Vector2(r.pos))
  if d<dist:dist=d;best=int(id)
 return best
func action_for(p:PlayerEntity,shift:bool=false)->Dictionary:
 if not _eligible(p):return {}
 var id:=_near(p)
 if id==0:return {}
 var r:Dictionary=devices[id]
 if int(r.carrier)==p.player_index:
  return {"id":id,"action":"place","caption":"[E] ПОСТАВИТЬ"}
 if _empty(r):return {}
 if shift:
  if r.kind=="field_lantern" and _tier(r,"b",2) and not r.active and int(r.operator)==0:
   return {"id":id,"action":"carry","caption":"[SHIFT+E] ПЕРЕНЕСТИ"}
  return {}
 if int(r.operator)>0:
  if int(r.operator)==p.player_index:return {"id":id,"action":"cancel","caption":"[E] ПРЕРВАТЬ"}
  if _ward(r) and float(r.warmup)>.15:return {"id":id,"action":"confirm","caption":"[E] ПОМОЧЬ РАЗВЕРНУТЬ" if r.kind=="field_stasis" else "[E] ПОДТВЕРДИТЬ НАПАРНИКУ"}
  return {}
 if r.kind=="field_stasis":return {"id":id,"action":"off" if r.active else "on","caption":"[E] СЛОЖИТЬ" if r.active else "[E] РАЗВЕРНУТЬ"}
 return {"id":id,"action":"off" if r.active else "on","caption":("[E] ОТКЛЮЧИТЬ" if _ward(r) else "[E] ПОГАСИТЬ") if r.active else "[E] ВКЛЮЧИТЬ"}
func interact(p:PlayerEntity,shift:bool=false)->bool:
 if world._is_lan_client():return false
 var a:=action_for(p,shift)
 if a.is_empty():return false
 var r:Dictionary=devices[a.id]
 match a.action:
  "place":
   r.carrier=0;r.pos=p.global_position
  "carry":
   r.carrier=p.player_index
  "off":
   r.active=false
  "cancel":
   r.operator=0;r.warmup=0.;r.erase("coop_checker");r.erase("coop_identity")
  "confirm":
   var operator:=world._get_player_by_index(int(r.operator))
   if not _eligible(operator) or operator.health<float(r.hp)-.01 or operator.global_position.distance_to(Vector2(r.origin))>13. or operator.global_position.distance_to(Vector2(r.pos))>REACH:return false
   r.warmup=minf(float(r.warmup),.15);r.coop_checker=p.player_index;r.coop_identity=p.get_instance_id()
  "on":
   r.operator=p.player_index;r.hp=p.health;r.origin=p.global_position;r.activation_owner=p.player_index;r.erase("coop_checker");r.erase("coop_identity")
   r.warmup=.45 if ((r.kind=="field_lantern" and _tier(r,"b",1)) or (r.kind=="field_lure" and _tier(r,"b",2)) or (r.kind=="field_lotus" and _tier(r,"b",1)) or (r.kind=="field_stasis" and _tier(r,"b",2))) else 1.2
 _sync_art()
 return true

func tick(dt:float)->void:
 if not world._is_lan_client():
  for id in devices.keys():
   var r:Dictionary=devices[id]
   if r.kind=="signal_decoy":
    if float(r.warmup)>0.:
     r.warmup=maxf(0.,float(r.warmup)-dt)
     if float(r.warmup)<=0.:r.active=true;r.carrier=0;scan_timer=0.
    elif r.active:
     r.remaining=maxf(0.,float(r.remaining)-dt)
     if float(r.remaining)<=0.:
      r.active=false;_release_lure(id);_signal_game_burst(r);devices.erase(id);signal_beeps.erase(id)
    continue
   if int(r.carrier)>0:
    var carrier:=world._get_player_by_index(int(r.carrier))
    if not is_instance_valid(carrier) or carrier.is_dead or is_instance_valid(JeepM151.nearest_for(carrier)) and carrier in JeepM151.nearest_for(carrier).riders:r.carrier=0
    else:r.pos=carrier.global_position
   if int(r.operator)>0:
    var p:=world._get_player_by_index(int(r.operator))
    if not _eligible(p) or p.health<float(r.hp)-.01 or p.global_position.distance_to(Vector2(r.origin))>13. or p.global_position.distance_to(Vector2(r.pos))>REACH:
     r.operator=0;r.warmup=0.;r.erase("coop_checker");r.erase("coop_identity")
    else:
     r.warmup=maxf(0.,float(r.warmup)-dt)
     if float(r.warmup)<=0.:
      r.operator=0;r.active=true
      if r.kind=="field_stasis":r.wire_first=true
      if int(r.get("coop_checker",0))>0:
       var helper:=world.rescue_owner(int(r.coop_checker),int(r.coop_identity))
       if is_instance_valid(helper) and _eligible(helper) and helper.global_position.distance_to(Vector2(r.pos))<=REACH:
        world.record_coop_action(p,helper,"support","ward:"+str(id))
        if r.kind=="field_stasis" and _tier(r,"b",3) and not bool(r.get("started",false)):r.reserve=int(r.reserve)+4
       r.erase("coop_checker");r.erase("coop_identity")
      if _ward(r):r.started=true
      p.play_action_sound("CLICK.wav",240.,.5)
      continue
   # A control ward has a finite mission lifetime after its first start.
   var expires_while_off:bool=_ward(r) and bool(r.get("started",false)) and not (r.kind=="field_lotus" and _tier(r,"b",3))
   if r.active or (expires_while_off and not _empty(r)):
    r.remaining=maxf(0.,float(r.remaining)-dt)
    if float(r.remaining)<=0.:
     r.active=false
     if r.kind=="field_lure" and int(r.reserve)>0:r.reserve=0;r.remaining=_duration(r)
     elif _ward(r):_expire_ward(r)
  scan_timer-=dt
  if scan_timer<=0.:
   scan_timer=.5
   var scan_needed:bool=devices.values().any(func(r):return bool(r.active) and (r.kind in ["field_lure","signal_decoy"] or _ward(r))) or not lure_members.is_empty()
   if scan_needed:
    var actors:Array=world.enemies() if world.is_soviet_operation() or world.is_vietnam_operation() else get_tree().get_nodes_in_group("zombies")
    _update_lures(actors)
    _update_wards(actors)
   else:_wire_previous.clear()
 _sync_art()
 _update_prompt()
 _tick_signal_audio(dt)
 audio_timer-=dt
 if audio_timer<=0.:
  audio_timer=1.5
  var local:=world._get_local_player()
  if is_instance_valid(local):
   for r in devices.values():
    if r.kind=="field_lure" and r.active and local.global_position.distance_to(Vector2(r.pos))<240.:
     get_node("/root/SoundManager").play_sound_positional("CLICK.wav",local.global_position,Vector2(r.pos),240.,.55)

func _tick_signal_audio(dt:float)->void:
 var local:=world._get_local_player()
 if not is_instance_valid(local):return
 for id in signal_beeps.keys():
  if not devices.has(id):signal_beeps.erase(id)
 for id in devices:
  var r:Dictionary=devices[id]
  if r.kind!="signal_decoy" or not r.active:continue
  var left:float=float(signal_beeps.get(id,0.))-dt
  if left<=0.:
   left=clampf(float(r.remaining)*.12,.15,.85)
   get_node("/root/SoundManager").play_sound_positional("Field.Echo.Beep.wav",local.global_position,Vector2(r.pos),420.,.75)
  signal_beeps[id]=left

# Only ordinary virtual game characters participate in the stationary lure.
# The separate thrown marker attracts the active fictional crowd.
# Cache prior members, release them without scanning the world when off.
var lure_members:Dictionary={}
func _update_lures(actors:Array)->void:
 for id in lure_members.keys():
  if not devices.has(id) or not bool(devices[id].active):
   _release_lure(id)
 var ordered:Array=devices.keys()
 ordered.sort_custom(func(a,b):return devices[a].kind=="signal_decoy" and devices[b].kind!="signal_decoy")
 for id in ordered:
  var r:Dictionary=devices[id]
  if r.kind not in ["field_lure","signal_decoy"] or not art.has(id) or not r.active:continue
  var root:Node2D=art[id]
  var thrown:bool=r.kind=="signal_decoy"
  root.set_meta("operation_lure_active",true)
  var members:Array=[]
  for z in actors:
   if not z is ZombieEntity or z.is_dead:continue
   if thrown:
    if z.monster_id=="queen" or z.is_ground_emerging() or ("submerged" in z and z.submerged):continue
   elif z.get_script()!=preload("res://entities/zombie.gd") or z.zombie_variant!="normal" or z.is_patrolling:continue
   var prior:Variant=z.get_meta("operation_lure_target") if z.has_meta("operation_lure_target") else null
   if not is_instance_valid(prior):
    if z.has_meta("operation_lure_target"):z.remove_meta("operation_lure_target")
    prior=null
   if z.global_position.distance_squared_to(Vector2(r.pos))>_radius(r)*_radius(r):continue
   if prior==root:members.push_front(z)
   elif prior==null or (thrown and not prior.get_meta("operation_signal_decoy",false)):members.append(z)
  if not thrown:members=members.slice(0,6)
  for z in lure_members.get(id,[]):
   if is_instance_valid(z) and not z in members and z.has_meta("operation_lure_target") and z.get_meta("operation_lure_target")==root:z.remove_meta("operation_lure_target");z.path_refresh_timer=0.
  for z in members:
   if not z.has_meta("operation_lure_target") or z.get_meta("operation_lure_target")!=root:z.set_meta("operation_lure_target",root);z.path_refresh_timer=0.
  lure_members[id]=members
func _release_lure(id:int)->void:
 var root:Variant=art.get(id)
 for z in lure_members.get(id,[]):
  if is_instance_valid(z) and z.has_meta("operation_lure_target") and (not is_instance_valid(z.get_meta("operation_lure_target")) or z.get_meta("operation_lure_target")==root):
   z.remove_meta("operation_lure_target");z.path_refresh_timer=0.
   if z.current_target==root:z.current_target=null
 lure_members.erase(id)

# Fictional game effects: lotus remains non-damaging; the illustrated
# wire uses a bounded contact effect. Once per eligible game actor.
func _ward_actor(z:Variant)->bool:
 if not is_instance_valid(z) or not z is CreatureBase or z.is_dead or z.is_ground_emerging():return false
 if z is ZombieEntity:return z.monster_id not in ["queen","tank"]
 return (world.is_soviet_operation() and z is SovietUnit and z.role_id not in ["sov_tank","sov_air"]) or (world.is_vietnam_operation() and z is VietnamUnit)
func _update_wards(actors:Array)->void:
 for id in devices:
  var r:Dictionary=devices[id]
  if not _ward(r) or not r.active or _empty(r):continue
  var status:StringName=DamageSystem.STATUS_STUN if r.kind=="field_lotus" else DamageSystem.STATUS_SLOW
  for z in actors:
   if not _ward_actor(z):continue
   if r.seen.has(z.get_instance_id()):continue
   if r.kind=="field_stasis":
    if ("submerged" in z and z.submerged) or not _wire_crossed(r,z):continue
   elif z.has_status(status) or z.global_position.distance_squared_to(Vector2(r.pos))>_radius(r)*_radius(r):continue
   z.apply_status(status,1.8 if r.kind=="field_lotus" else (5. if _tier(r,"a",2) else 3.5))
   if not z.has_status(status):continue
   r.seen[z.get_instance_id()]=true
   if r.kind=="field_stasis":
    # Abstract HP event only; no new projectile, targeting or real device model.
    var owner:=world._get_player_by_index(int(r.get("activation_owner",0)))
    z.take_damage(minf(12.,z.max_health*.12),owner,Vector2.ZERO)
   r.reserve=int(r.reserve)-1
   if int(r.reserve)<=0:
    _expire_ward(r)
    break
  if r.kind=="field_stasis":r.wire_first=false
 _wire_previous.clear()
 if devices.values().any(func(row):return row.kind=="field_stasis" and bool(row.active)):
  for z in actors:
   if _ward_actor(z):_wire_previous[z.get_instance_id()]=z.global_position
func _expire_ward(r:Dictionary)->void:
 var was_available:bool=int(r.reserve)>0 or bool(r.active)
 r.reserve=0;r.remaining=0.;r.active=false;r.operator=0;r.warmup=0.
 if was_available and r.kind=="field_stasis" and _tier(r,"b",3):world._notify("ПОРОГ · РЕСУРС ИСЧЕРПАН")

# Game-only burst. The mission host applies the virtual health event once;
# the existing disappearing marker replicates the visual and sound.
func _signal_game_burst(r:Dictionary)->void:
 if world._is_lan_client():return
 var owner:=world._get_player_by_index(int(r.get("source_slot",0)))
 var center:Vector2=r.pos
 if world.is_soviet_operation() or world.is_vietnam_operation():
  # Living opponents never follow the lure. Its final arcade effect instead
  # gives a brief, visible control window on lightweight game actors.
  for z in world.enemies():
   if not _ward_actor(z) or not (z is SovietUnit or z is VietnamUnit):continue
   if z.global_position.distance_squared_to(center)>SIGNAL_BURST_AREA*SIGNAL_BURST_AREA:continue
   z.apply_status(DamageSystem.STATUS_STUN,1.8)
   z.take_damage(minf(60.,z.max_health*.40),owner,Vector2.ZERO)
  return
 for z in get_tree().get_nodes_in_group("zombies"):
  if not z is ZombieEntity or z.is_dead or z.is_ground_emerging():continue
  if z.monster_id=="queen" or ("submerged" in z and z.submerged):continue
  if z.global_position.distance_squared_to(center)>SIGNAL_BURST_AREA*SIGNAL_BURST_AREA:continue
  z.take_damage(minf(120.,z.max_health*.85),owner,Vector2.ZERO)

func _show_signal_burst(at:Vector2)->void:
 var fx:=ExplosionFX.new()
 fx.name="SignalDecoyBurst"
 fx.spawn_scorch=false
 fx.position=to_local(at)
 add_child(fx)
 var local:=world._get_local_player()
 if is_instance_valid(local):get_node("/root/SoundManager").play_sound_positional("Effect.Explosion.wav",local.global_position,at,320.,.85)

func _sync_art()->void:
 for id in art.keys():
  if not devices.has(id):
   if bool(art[id].get_meta("operation_signal_decoy",false)) and bool(art[id].get_meta("operation_lure_active",false)):_show_signal_burst(art[id].global_position)
   art[id].set_meta("operation_lure_active",false)
   _release_lure(int(id))
   art[id].queue_free();art.erase(id)
 for id in devices:
  var r:Dictionary=devices[id]
  if not art.has(id):
   var root:Node2D=SIGNAL_ROOT.new() if r.kind=="signal_decoy" else Node2D.new()
   root.name="FieldDevice_%d"%id;add_child(root)
   var s:=Sprite2D.new();s.name="Prop";s.texture=SIGNAL_ART if r.kind=="signal_decoy" else StratagemData.load_field_art(r.kind);s.scale=Vector2.ONE*(.20 if r.kind=="signal_decoy" else .32);s.position.y=-8. if r.kind=="signal_decoy" else -15.;root.add_child(s)
   GameGroundShadow.attach(root,s,"supplies",-2)
   var indicator:=Polygon2D.new();indicator.name="Indicator";indicator.polygon=PackedVector2Array([Vector2(-2,0),Vector2(0,-2),Vector2(2,0),Vector2(0,2)]);indicator.position=Vector2(1,-22);root.add_child(indicator)
   var caption:=_label(10);caption.name="Status";caption.z_index=9;caption.position=Vector2(-70,18 if _ward(r) else -50);caption.size=Vector2(140,16);root.add_child(caption)
   if _ward(r):
    var glyph:=WARD_VISUAL.new();glyph.name="WardGround";glyph.z_index=-3;root.add_child(glyph)
   art[id]=root
  var root:Node2D=art[id]
  root.global_position=Vector2(r.pos)
  root.set_meta("operation_lure_active",r.kind in ["field_lure","signal_decoy"] and r.active)
  root.set_meta("operation_signal_decoy",r.kind=="signal_decoy")
  var indicator:Polygon2D=root.get_node("Indicator")
  if r.kind=="signal_decoy":
   var s:Sprite2D=root.get_node("Prop")
   var t:=1.-clampf(float(r.warmup)/.32,0.,1.)
   var caller:=world._get_player_by_index(int(r.carrier))
   s.position=Vector2(0,-8.)
   if is_instance_valid(caller) and t<1.:
    s.position+=(caller.global_position-Vector2(r.pos))*(1.-t)+Vector2(0,-sin(PI*t)*25.)
   # Follow the red lens on the authored 128px sprite, not a floating icon.
   indicator.polygon=PackedVector2Array([Vector2(-1,0),Vector2(0,-1),Vector2(1,0),Vector2(0,1)])
   indicator.position=s.position+Vector2(29.3,-29.6)*s.scale
   indicator.visible=bool(r.active)
   indicator.modulate.a=.4+.6*absf(sin(float(r.remaining)*lerpf(18.,5.,clampf(float(r.remaining)/8.,0.,1.))))
  elif r.kind=="field_stasis":
   var wire_sprite:Sprite2D=root.get_node("Prop")
   wire_sprite.scale=Vector2(_wire_half_span(r)*2./320.,.44) if r.active else Vector2(.27,.30)
   wire_sprite.position.y=-12.;wire_sprite.modulate=Color.WHITE if not _empty(r) else Color(.58,.58,.52,.70)
   indicator.visible=false
  else:root.get_node("Prop").position.y=-32. if int(r.carrier)>0 else -15.
  indicator.color=(Color("#90c5b7") if r.kind=="field_stasis" else Color("#e5c777")) if r.active else Color("#675e48")
  if r.kind=="signal_decoy" and r.active:indicator.color=Color("#ff5947")
  if _ward(r):
   var glyph:Node2D=root.get_node("WardGround");glyph.configure(r.kind,_radius(r),int(r.reserve),bool(r.active),_tier(r,"b",2) if r.kind=="field_lotus" else _tier(r,"b",1))
   if _empty(r):indicator.color=Color("#4c5043")
  if r.active and (float(r.remaining)<10. or (_ward(r) and int(r.reserve)==1)) and (_tier(r,"a",3) or _tier(r,"b",3)):indicator.color=Color("#d27743")
  var light:=root.get_node_or_null("WarmLight") as LocalLight
  if r.kind=="field_lantern" and r.active:
   if not is_instance_valid(light):
    light=LocalLight.attach(root,Color("#f9d59a"),_radius(r),.85)
    if is_instance_valid(light):light.name="WarmLight";light.position.y=-20.
  elif is_instance_valid(light):light.free()
  var local:=world._get_local_player()
  var status:Label=root.get_node("Status")
  var status_visible:bool=is_instance_valid(local) and not local.map_open and local.global_position.distance_to(Vector2(r.pos))< (180. if _tier(r,"b",3) or (r.kind in ["field_lure","field_stasis"] and _tier(r,"b",1)) or (r.kind=="field_lotus" and _tier(r,"b",2)) else 65.)
  status.visible=status_visible
  if status_visible:
   status.text="%s · %dс"%[_name(r.kind),ceili(float(r.remaining))]
   if _ward(r):status.text="%s · %s · %d"%[_name(r.kind),("РАЗВЁРНУТ" if r.kind=="field_stasis" else "АКТИВЕН") if r.active else ("ИСЧЕРПАН" if _empty(r) else "ГОТОВ"),int(r.reserve)]
   if int(r.operator)>0:status.text="ЗАПУСК…"
   if r.active and (float(r.remaining)<10. or (_ward(r) and int(r.reserve)==1)) and (_tier(r,"a",3) or _tier(r,"b",3)):status.text="ЗАРЯД НА ИСХОДЕ · %d"% (int(r.reserve) if _ward(r) else ceili(float(r.remaining)))
func _update_prompt()->void:
 prompt.hide()
 var p:=world._get_local_player()
 if is_instance_valid(world._shared_supply_near(p)):return
 if is_instance_valid(world.field_crossings) and not world.field_crossings.action_for(p).is_empty():return
 if is_instance_valid(world.field_relays) and not world.field_relays.action_for(p).is_empty():return
 if is_instance_valid(world.field_stretchers) and not world.field_stretchers.action_for(p).is_empty():return
 var a:=action_for(p)
 if a.is_empty():return
 var r:Dictionary=devices[a.id]
 prompt.text=str(a.caption)
 if not action_for(p,true).is_empty() and a.action!="place":prompt.text+=" / SHIFT+E ПЕРЕНЕСТИ"
 prompt.size=Vector2(250,18)
 prompt.global_position=Vector2(r.pos)+Vector2(-125,34 if _ward(r) else 8)
 prompt.show()
func state()->PackedFloat32Array:
 var wire:=PackedFloat32Array()
 for id in devices:
  var r:Dictionary=devices[id]
  wire.append_array(PackedFloat32Array([id,TYPES.find(r.kind),r.pos.x,r.pos.y,r.remaining,int(r.active),r.level,int(r.branch=="b"),r.carrier,r.operator,r.warmup,r.reserve]))
 return wire
func apply_state(wire:PackedFloat32Array)->void:
 if not world._is_lan_client() or wire.size()%12!=0:return
 devices.clear()
 for i in range(0,wire.size(),12):
  var kind:=int(wire[i+1])
  if kind<0 or kind>=TYPES.size():continue
  devices[int(wire[i])]={"kind":TYPES[kind],"pos":Vector2(wire[i+2],wire[i+3]),"remaining":wire[i+4],"active":bool(wire[i+5]),"level":int(wire[i+6]),"branch":"b" if int(wire[i+7]) else "a","carrier":int(wire[i+8]),"operator":int(wire[i+9]),"warmup":wire[i+10],"reserve":int(wire[i+11])}
 _sync_art()
