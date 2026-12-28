extends Node2D
## Shared, finite field props. The mission authority owns every transaction.
const TYPES=["field_lantern","field_lure"]
const REACH=44.
const MAX_DEVICES=12
var world:MissionWorld
var devices:Dictionary={}
var art:Dictionary={}
var serial:=1
var prompt:Label
var scan_timer:=0.
var audio_timer:=0.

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
func _name(kind:String)->String:return "ДЕЖУРНЫЙ СВЕТ" if kind=="field_lantern" else "ПОГРЕМУШКА"
func _tier(r:Dictionary,b:String,n:int)->bool:return r.branch==b and int(r.level)>=n
func _duration(r:Dictionary)->float:return (75. if r.kind=="field_lantern" else 24.)*(1.4 if _tier(r,"a",1) else 1.)
func _radius(r:Dictionary)->float:return (190. if r.kind=="field_lantern" else 150.)*(1.25 if _tier(r,"a",2) else 1.)
func deliver(kind:String,pos:Vector2,mods:Dictionary)->int:
 if world._is_lan_client() or not is_device(kind) or not pos.is_finite():return 0
 for id in devices.keys():
  if float(devices[id].remaining)<=0.:devices.erase(id)
 if devices.size()>=MAX_DEVICES:return 0
 if not world.is_spawn_pos_walkable(pos,12.):
  for i in 12:
   var candidate:=pos+Vector2.from_angle(TAU*i/12.)*28.
   if world.is_spawn_pos_walkable(candidate,12.):pos=candidate;break
 var id:=serial;serial+=1
 var r:Dictionary={"kind":kind,"pos":pos,"branch":str(mods.get("branch_id","a")),"level":clampi(int(mods.get("pack_level",0)),0,3),"remaining":0.,"active":false,"carrier":0,"operator":0,"warmup":0.,"reserve":0,"hp":0.,"origin":pos}
 r.remaining=_duration(r)
 if kind=="field_lure" and _tier(r,"a",3):r.reserve=1
 devices[id]=r
 _sync_art()
 return id

func _eligible(p:PlayerEntity)->bool:
 return is_instance_valid(p) and not p.map_open and not p.is_aiding_ally() and world.field_packs._context(p)
func _near(p:PlayerEntity)->int:
 var best:=0;var dist:=REACH
 for id in devices:
  var r:Dictionary=devices[id]
  if int(r.carrier)==p.player_index:return int(id)
  if int(r.carrier)!=0:continue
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
 if float(r.remaining)<=0.:return {}
 if shift:
  if r.kind=="field_lantern" and _tier(r,"b",2) and not r.active and int(r.operator)==0:
   return {"id":id,"action":"carry","caption":"[SHIFT+E] ПЕРЕНЕСТИ"}
  return {}
 if int(r.operator)>0:
  if int(r.operator)==p.player_index:return {"id":id,"action":"cancel","caption":"[E] ПРЕРВАТЬ"}
  return {}
 return {"id":id,"action":"off" if r.active else "on","caption":"[E] ПОГАСИТЬ" if r.active else "[E] ВКЛЮЧИТЬ"}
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
   r.operator=0;r.warmup=0.
  "on":
   r.operator=p.player_index;r.hp=p.health;r.origin=p.global_position
   r.warmup=.45 if ((r.kind=="field_lantern" and _tier(r,"b",1)) or (r.kind=="field_lure" and _tier(r,"b",2))) else 1.2
 _sync_art()
 return true

func tick(dt:float)->void:
 if not world._is_lan_client():
  for id in devices:
   var r:Dictionary=devices[id]
   if int(r.carrier)>0:
    var carrier:=world._get_player_by_index(int(r.carrier))
    if not is_instance_valid(carrier) or carrier.is_dead or is_instance_valid(JeepM151.nearest_for(carrier)) and carrier in JeepM151.nearest_for(carrier).riders:r.carrier=0
    else:r.pos=carrier.global_position
   if int(r.operator)>0:
    var p:=world._get_player_by_index(int(r.operator))
    if not _eligible(p) or p.health<float(r.hp)-.01 or p.global_position.distance_to(Vector2(r.origin))>13. or p.global_position.distance_to(Vector2(r.pos))>REACH:
     r.operator=0;r.warmup=0.
    else:
     r.warmup=maxf(0.,float(r.warmup)-dt)
     if float(r.warmup)<=0.:
      r.operator=0;r.active=true
      p.play_action_sound("CLICK.wav",240.,.5)
      continue
   if r.active:
    r.remaining=maxf(0.,float(r.remaining)-dt)
    if float(r.remaining)<=0.:
     r.active=false
     if int(r.reserve)>0:r.reserve=0;r.remaining=_duration(r)
  scan_timer-=dt
  if scan_timer<=0.:
   scan_timer=.5
   _update_lures()
 _sync_art()
 _update_prompt()
 audio_timer-=dt
 if audio_timer<=0.:
  audio_timer=1.5
  var local:=world._get_local_player()
  if is_instance_valid(local):
   for r in devices.values():
    if r.kind=="field_lure" and r.active and local.global_position.distance_to(Vector2(r.pos))<240.:
     get_node("/root/SoundManager").play_sound_positional("CLICK.wav",local.global_position,Vector2(r.pos),240.,.55)

# Only ordinary virtual characters participate; no spawning or damage changes.
func _update_lures()->void:
 for id in devices:
  var r:Dictionary=devices[id]
  if r.kind!="field_lure" or not art.has(id):continue
  var root:Node2D=art[id]
  root.set_meta("operation_lure_active",r.active)
  var members:Array=[]
  for z in get_tree().get_nodes_in_group("zombies"):
   if not z is ZombieEntity or z.get_script()!=preload("res://entities/zombie.gd") or z.zombie_variant!="normal" or z.is_dead or z.is_patrolling:continue
   if z.has_meta("operation_lure_target") and not is_instance_valid(z.get_meta("operation_lure_target")):z.remove_meta("operation_lure_target")
   if z.global_position.distance_to(Vector2(r.pos))>_radius(r):continue
   if z.has_meta("operation_lure_target") and z.get_meta("operation_lure_target")==root:members.push_front(z)
   elif not z.has_meta("operation_lure_target"):members.append(z)
  if r.active:
   for z in members.slice(0,6):
    if not z.has_meta("operation_lure_target") or z.get_meta("operation_lure_target")!=root:z.set_meta("operation_lure_target",root);z.path_refresh_timer=0.
  for z in get_tree().get_nodes_in_group("zombies"):
   if z is ZombieEntity and z.has_meta("operation_lure_target") and z.get_meta("operation_lure_target")==root and (not r.active or not z in members.slice(0,6)):
    z.remove_meta("operation_lure_target");z.path_refresh_timer=0.

func _sync_art()->void:
 for id in art.keys():
  if not devices.has(id):
   art[id].set_meta("operation_lure_active",false)
   art[id].queue_free();art.erase(id)
 for id in devices:
  var r:Dictionary=devices[id]
  if not art.has(id):
   var root:=Node2D.new();root.name="FieldDevice_%d"%id;add_child(root)
   var s:=Sprite2D.new();s.name="Prop";s.texture=StratagemData.load_icon(r.kind);s.scale=Vector2.ONE*.32;s.position.y=-15.;root.add_child(s)
   GameGroundShadow.attach(root,s,"supplies",-2)
   var indicator:=Polygon2D.new();indicator.name="Indicator";indicator.polygon=PackedVector2Array([Vector2(-2,0),Vector2(0,-2),Vector2(2,0),Vector2(0,2)]);indicator.position=Vector2(1,-22);root.add_child(indicator)
   var caption:=_label(10);caption.name="Status";caption.position=Vector2(-70,-50);caption.size=Vector2(140,16);root.add_child(caption)
   art[id]=root
  var root:Node2D=art[id]
  root.global_position=Vector2(r.pos)
  root.set_meta("operation_lure_active",r.kind=="field_lure" and r.active)
  root.get_node("Prop").position.y=-32. if int(r.carrier)>0 else -15.
  var indicator:Polygon2D=root.get_node("Indicator")
  indicator.color=Color("#e5c777") if r.active else Color("#675e48")
  if r.active and float(r.remaining)<10. and (_tier(r,"a",3) or _tier(r,"b",3)):indicator.color=Color("#d27743")
  var light:=root.get_node_or_null("WarmLight") as LocalLight
  if r.kind=="field_lantern" and r.active:
   if not is_instance_valid(light):
    light=LocalLight.attach(root,Color("#f9d59a"),_radius(r),.85)
    if is_instance_valid(light):light.name="WarmLight";light.position.y=-20.
  elif is_instance_valid(light):light.free()
  var local:=world._get_local_player()
  var status:Label=root.get_node("Status");status.hide()
  if is_instance_valid(local) and not local.map_open and local.global_position.distance_to(Vector2(r.pos))< (180. if _tier(r,"b",3) or (r.kind=="field_lure" and _tier(r,"b",1)) else 65.):
   status.text="%s · %dс"%[_name(r.kind),ceili(float(r.remaining))]
   if int(r.operator)>0:status.text="ЗАПУСК…"
   if r.active and float(r.remaining)<10. and (_tier(r,"a",3) or _tier(r,"b",3)):status.text="ЗАРЯД НА ИСХОДЕ · %dс"%ceili(float(r.remaining))
   status.show()
func _update_prompt()->void:
 prompt.hide()
 var p:=world._get_local_player()
 var a:=action_for(p)
 if a.is_empty():return
 var r:Dictionary=devices[a.id]
 prompt.text=str(a.caption)
 if not action_for(p,true).is_empty() and a.action!="place":prompt.text+=" / SHIFT+E ПЕРЕНЕСТИ"
 prompt.size=Vector2(250,18)
 prompt.global_position=Vector2(r.pos)+Vector2(-125,8)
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
