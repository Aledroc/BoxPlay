extends Node2D
# A fictional, non-damaging visibility veil and finite cooperative rally mark.
# No creature/weapon/physics/AI state is modified.
const ART=preload("res://assets/stratagems/support_smoke.svg")
const VEIL=preload("res://effects/field_signal_mist.gdshader")
const RADIUS:=91.
const WAIT:=6.
var world:MissionWorld
var replica:=false
var records:Dictionary={}
var art:Dictionary={}
var serial:=1
var prompt:Label
func setup(w:MissionWorld)->void:
 world=w;replica=w._is_lan_client();y_sort_enabled=true
 prompt=_label(11);prompt.z_index=9;add_child(prompt)
func _label(size:int)->Label:
 var l:=Label.new();l.add_theme_font_override("font",VietnamTheme.FONT_BOLD);l.add_theme_font_size_override("font_size",size)
 l.add_theme_color_override("font_color",Color("#deddb1"));l.add_theme_color_override("font_outline_color",Color("#151b12"));l.add_theme_constant_override("outline_size",3)
 l.mouse_filter=Control.MOUSE_FILTER_IGNORE;l.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER;l.hide();return l
func _tier(r:Dictionary,b:String,n:int)->bool:return r.branch==b and int(r.level)>=n
func deliver(pos:Vector2,mods:Dictionary)->int:
 if replica or world._is_lan_client() or not world._valid_ping_point(pos):return 0
 pos=world._trophy_drop_anchor(pos)
 if not world.is_spawn_pos_walkable(pos,8.):return 0
 for key in records:
  if Vector2(records[key].pos).distance_to(pos)<RADIUS*1.6:return 0
 if records.size()>=4:return 0
 var id:=serial;serial+=1
 var r:Dictionary={"pos":pos,"branch":str(mods.get("branch_id","a")),"level":clampi(int(mods.get("pack_level",0)),0,3),"ttl":26.,"age":0.,"request":0,"identity":0,"wait":0.,"marked":false,"warned":false,"request_ping":{}}
 if _tier(r,"a",1):r.ttl=38.
 records[id]=r;_sync_art();return id
func _live(p:PlayerEntity)->bool:
 return is_instance_valid(p) and not p.is_dead and p.visible and not p.airlift_active and not p.input_locked and not is_instance_valid(p.network_mech)
func _near(r:Dictionary,p:PlayerEntity)->bool:
 return _live(p) and p.global_position.distance_squared_to(Vector2(r.pos))<=RADIUS*RADIUS
func _eligible(p:PlayerEntity)->bool:
 return _live(p) and not p.is_aiding_ally() and world.field_packs._context(p)
func action_for(p:PlayerEntity)->Dictionary:
 if records.is_empty() or not _eligible(p):return {}
 var out:Dictionary={};var best:=RADIUS+1.
 for id in records:
  var r:Dictionary=records[id]
  if r.marked or not _near(r,p):continue
  var d:=p.global_position.distance_to(Vector2(r.pos))
  if d>=best:continue
  if int(r.request)==0:out={"id":id,"action":"call","pos":p.global_position,"caption":"[E] ТОЧКА СБОРА"}
  elif int(r.request)==p.player_index and float(r.wait)>0.:out={"id":id,"action":"cancel","pos":p.global_position,"caption":"[E] ОТМЕНА · %dс"%ceili(float(r.wait))}
  elif int(r.request)==p.player_index:out={"id":id,"action":"solo","pos":p.global_position,"caption":"[E] МЕТКА СОЛО"}
  else:out={"id":id,"action":"confirm","pos":p.global_position,"caption":"[E] ПОДТВЕРДИТЬ СБОР"}
  best=d
 return out
func _publish(r:Dictionary,first:PlayerEntity,second:PlayerEntity=null)->bool:
 if r.marked or not _near(r,first):return false
 var pair:=is_instance_valid(second) and second!=first and _near(r,second)
 var ping:Dictionary=r.get("request_ping",{})
 if ping.is_empty() or not world.active_pings.has(ping):ping=world._append_confirmed_ping(Vector2(r.pos),"signal",first.player_index)
 if ping.is_empty():return false
 ping.ttl=(34. if pair else 24.) if _tier(r,"b",3) else (22. if pair else 14.)
 r.marked=true;r.request=0;r.identity=0;r.wait=0.;r.request_ping={}
 if pair:world.grant_shared_focus(first,second,"support")
 world._notify("ТУМАН СВЯЗИ · "+("СБОР ПОДТВЕРЖДЁН" if pair else "ТОЧКА СБОРА ОТМЕЧЕНА"))
 return true
func interact(p:PlayerEntity)->bool:
 if replica or world._is_lan_client():return false
 var a:=action_for(p)
 if a.is_empty():return false
 var r:Dictionary=records[int(a.id)]
 match str(a.action):
  "call":
   if world.get_alive_players().size()<=1:return _publish(r,p)
   r.request=p.player_index;r.identity=p.get_instance_id();r.wait=WAIT
   var ping:=world._append_confirmed_ping(Vector2(r.pos),"signal",p.player_index)
   if not ping.is_empty():ping.ttl=10.;r.request_ping=ping
   world._notify("ТУМАН СВЯЗИ · "+p.player_name+" · ПОДТВЕРДИТЕ СБОР ПО E");return true
  "cancel":_clear_request(r);return true
  "solo":return _publish(r,p)
  "confirm":
   var first:=world.rescue_owner(int(r.request),int(r.identity))
   if not _near(r,first):return false
   return _publish(r,first,p)
 return false
func _clear_request(r:Dictionary)->void:
 var ping:Dictionary=r.get("request_ping",{})
 if not ping.is_empty() and world.active_pings.has(ping):
  world.active_pings.erase(ping);world._rebuild_ping_visuals()
  if is_instance_valid(world._hud):world._hud.set_pings(world.active_pings)
 r.request=0;r.identity=0;r.wait=0.;r.request_ping={}
func tick(dt:float)->void:
 if records.is_empty() and art.is_empty():return
 if not replica:
  for id in records.keys():
   var r:Dictionary=records[id]
   r.ttl=maxf(0.,float(r.ttl)-dt);r.age=float(r.age)+dt
   if float(r.ttl)<=0.:
    if int(r.request)>0:_clear_request(r)
    records.erase(id);continue
   if int(r.request)>0:
    if not _near(r,world.rescue_owner(int(r.request),int(r.identity))):_clear_request(r)
    else:r.wait=maxf(0.,float(r.wait)-dt)
   if _tier(r,"a",3) and not r.warned and float(r.ttl)<=5.:
    r.warned=true;world._notify("ТУМАН СВЯЗИ · 5 СЕКУНД ДО РАССЕИВАНИЯ")
 _sync_roles();_sync_art();_update_prompt()
func _sync_roles()->void:
 for p in world.players:
  if not is_instance_valid(p):continue
  var obscured:=false
  for r in records.values():
   if _near(r,p):obscured=true;break
  if obscured:p.set_meta("operation_signal_mist",true)
  elif p.has_meta("operation_signal_mist"):p.remove_meta("operation_signal_mist")
func map_rows()->Array[Dictionary]:
 var rows:Array[Dictionary]=[]
 for r in records.values():
  if _tier(r,"b",1):rows.append({"pos":r.pos,"codename":"ТУМАН СВЯЗИ","done":false,"active":true,"signal_area":true,"area_radius":RADIUS,"mod_revealed":false,"mod_badges":[]})
 return rows
func _new_art(id:int)->Node2D:
 var root:=Node2D.new();root.name="FieldSignalMist_%d"%id;add_child(root)
 var veil:=ColorRect.new();veil.name="Veil";veil.position=Vector2(-RADIUS,-RADIUS);veil.size=Vector2.ONE*RADIUS*2.;veil.mouse_filter=Control.MOUSE_FILTER_IGNORE;veil.z_index=-4
 var mat:=ShaderMaterial.new();mat.shader=VEIL;mat.set_shader_parameter("phase",float(id)*1.71);veil.material=mat;root.add_child(veil)
 var marker:=Sprite2D.new();marker.name="Marker";marker.texture=ART;marker.scale=Vector2.ONE*.28;marker.position.y=-10.;marker.z_index=-2;root.add_child(marker);GameGroundShadow.attach(root,marker,"supplies",-2)
 var status:=_label(10);status.name="Status";status.z_index=8;status.position=Vector2(-65,10);status.size=Vector2(130,16);root.add_child(status)
 return root
func _sync_art()->void:
 for id in art.keys():
  if not records.has(id):art[id].queue_free();art.erase(id)
 var local:=world._get_local_player()
 for id in records:
  var r:Dictionary=records[id]
  if not art.has(id):art[id]=_new_art(int(id))
  var root:Node2D=art[id];root.global_position=r.pos
  var mat:ShaderMaterial=root.get_node("Veil").material
  mat.set_shader_parameter("edge_softness",.42 if _tier(r,"a",2) else .22)
  mat.set_shader_parameter("fade",clampf(minf(float(r.age)*2.,float(r.ttl)/3.),0.,1.))
  var label:Label=root.get_node("Status");var request:bool=int(r.request)>0
  var near:=is_instance_valid(local) and not local.map_open and local.global_position.distance_to(root.global_position)<RADIUS+40.
  label.visible=near
  if near:
   label.text=("СБОР ✓ · " if r.marked else "ЖДЁМ · " if request else "ТУМАН · ")+str(ceili(float(r.ttl)))+"с"
   if _tier(r,"a",3) and float(r.ttl)<=5.:label.add_theme_color_override("font_color",Color("#e4b16e"))
   else:label.add_theme_color_override("font_color",Color("#deddb1"))
func _update_prompt()->void:
 var p:=world._get_local_player();var a:=action_for(p)
 if not a.is_empty():
  for other in [world.field_crossings,world.field_relays,world.field_stretchers,world.field_devices]:
   if is_instance_valid(other) and not other.action_for(p).is_empty():a={};break
 prompt.visible=not a.is_empty()
 if a.is_empty():return
 prompt.text=a.caption;prompt.size=Vector2(200,18)
 # At the actor's feet, away from the character and name overhead.
 prompt.global_position=p.global_position+Vector2(-100,20)
 if art.has(int(a.id)):
  var tag:Label=art[int(a.id)].get_node("Status")
  if Vector2(records[int(a.id)].pos).distance_to(p.global_position)<50.:tag.hide()
func state()->PackedFloat32Array:
 var data:=PackedFloat32Array()
 for id in records:
  var r:Dictionary=records[id]
  data.append_array(PackedFloat32Array([id,r.pos.x,r.pos.y,r.level,int(r.branch=="b"),r.ttl,r.age,r.request,r.wait,int(r.marked)]))
 return data
func apply_state(data:PackedFloat32Array)->void:
 if not world._is_lan_client() or data.size()%10!=0:return
 replica=true;records.clear()
 for i in range(0,data.size(),10):
  records[int(data[i])]={"pos":Vector2(data[i+1],data[i+2]),"level":int(data[i+3]),"branch":"b" if int(data[i+4]) else "a","ttl":data[i+5],"age":data[i+6],"request":int(data[i+7]),"wait":data[i+8],"marked":bool(data[i+9])}
 _sync_roles();_sync_art();_update_prompt()
