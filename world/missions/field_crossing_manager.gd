extends Node2D
# Temporary fictional game route. The real map collisions, terrain zones and
# vehicle/enemy movement are untouched. Only an admitted infantry player's
# existing deep-water slowdown is moderated while inside this game strip.
const REACH:=39.
const HALF_WIDTH:=19.
const PREP_TIME:=70.
const ICON=preload("res://assets/stratagems/field_crossing.svg")
const DECK=preload("res://assets/stratagems/visuals/crossing_deck.svg")
var world:MissionWorld
var replica:=false
var records:Dictionary={}
var sessions:Dictionary={}
var art:Dictionary={}
var serial:=1
var prompt:Label
func setup(w:MissionWorld)->void:
 world=w;replica=w._is_lan_client();y_sort_enabled=true
 prompt=_label(11);prompt.z_index=9;add_child(prompt)
func _label(size:int)->Label:
 var l:=Label.new();l.add_theme_font_override("font",VietnamTheme.FONT_BOLD);l.add_theme_font_size_override("font_size",size)
 l.add_theme_color_override("font_color",Color("#d9d4a0"));l.add_theme_color_override("font_outline_color",Color("#151b12"));l.add_theme_constant_override("outline_size",3)
 l.mouse_filter=Control.MOUSE_FILTER_IGNORE;l.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER;l.hide();return l
func _tier(r:Dictionary,b:String,n:int)->bool:return r.branch==b and int(r.level)>=n
func _route_for(origin:Vector2,old:Vector2=Vector2.INF)->Dictionary:
 var candidates:Array[Dictionary]=[]
 var rivers:Array=world.plan.get("rivers",[])
 for river in rivers:
  var ps:PackedVector2Array=river.points
  for i in range(2,ps.size()-2):
   var center:Vector2=ps[i];var span:=RiverGenerator.width_at(river,i)
   if center.distance_squared_to(origin)>400.*400. or span<55. or span>205.:continue
   if old.is_finite() and center.distance_to(old)<90.:continue
   if RiverGenerator.is_in_ford(rivers,center):continue
   var side:Vector2=(ps[i+1]-ps[i-1]).normalized().orthogonal()
   var a:=center+side*(span*.65+25.);var b:=center-side*(span*.65+25.)
   var distance:=minf(origin.distance_to(a),origin.distance_to(b))
   if distance>235.:continue
   if a.distance_to(origin)>b.distance_to(origin):
    var swap:=a;a=b;b=swap
   candidates.append({"a":a,"b":b,"center":center,"distance":distance})
 candidates.sort_custom(func(a,b):return a.distance<b.distance)
 var probe:=world._get_local_player()
 for c in candidates:
  var a:Vector2=c.a;var b:Vector2=c.b
  if not world.is_spawn_pos_walkable(a,15.) or not world.is_spawn_pos_walkable(b,15.):continue
  if not is_instance_valid(probe) or probe.test_move(Transform2D(0.,a),b-a):continue
  if not RiverGenerator.is_in_deep_water(rivers,c.center,0.):continue
  var overlap:=false
  for r in records.values():
   if int(r.mode)!=2 and Vector2(r.center).distance_to(c.center)<100.:overlap=true;break
  if not overlap:return c
 return {}
func _configure(r:Dictionary,route:Dictionary)->void:
 r.a=route.a;r.b=route.b;r.center=route.center;r.mode=0;r.ttl=PREP_TIME;r.checked=[0,0];r.identities=[0,0];r.users={};r.charges=6+3*int(_tier(r,"a",2))
func deliver(pos:Vector2,mods:Dictionary)->int:
 if replica or world._is_lan_client() or not pos.is_finite():return 0
 for id in records.keys():
  if int(records[id].mode)==2 and not records[id].replay:records.erase(id)
 if records.size()>=4:return 0
 var route:=_route_for(pos)
 if route.is_empty():return 0
 var id:=serial;serial+=1
 var r:Dictionary={"branch":str(mods.get("branch_id","a")),"level":clampi(int(mods.get("pack_level",0)),0,3),"replay":false}
 r.replay=_tier(r,"a",3);_configure(r,route);records[id]=r;_sync_art();return id
func _eligible(p:PlayerEntity)->bool:
 return is_instance_valid(p) and not p.is_aiding_ally() and world.field_packs._context(p)
func _reserved(uid:int,index:int)->bool:return sessions.values().any(func(s):return int(s.id)==uid and int(s.point)==index)
func action_for(p:PlayerEntity,shift:bool=false)->Dictionary:
 if not is_instance_valid(p) or records.is_empty():return {}
 if sessions.has(p.player_index):return {"action":"cancel","id":sessions[p.player_index].id,"pos":sessions[p.player_index].pos,"caption":"[E] ОТМЕНА"} if not shift else {}
 if not _eligible(p):return {}
 var out:Dictionary={};var best:=REACH+1.
 for id in records:
  var r:Dictionary=records[id]
  for j in 2:
   var point:Vector2=r.a if j==0 else r.b
   var d:=p.global_position.distance_to(point)
   if d>=best:continue
   if shift and int(r.mode)==2 and r.replay:
    out={"id":id,"action":"relocate","pos":point,"caption":"[SHIFT+E] ПЕРЕНЕСТИ"};best=d
   elif not shift and int(r.mode)==0 and int(r.checked[j])==0 and not _reserved(id,j):
    out={"id":id,"action":"check","point":j,"pos":point,"caption":"[E] БЕРЕГ "+("А" if j==0 else "Б")};best=d
 return out
func _partner(r:Dictionary,id:int,slot:int)->PlayerEntity:
 for j in 2:
  var other:=int(r.checked[j])
  if other>0 and other!=slot:
   var p:=world.rescue_owner(other,int(r.identities[j]))
   if is_instance_valid(p):return p
 for other in sessions:
  if int(other)!=slot and int(sessions[other].id)==id:
   var p:=world.rescue_owner(int(other),int(sessions[other].identity))
   if is_instance_valid(p):return p
 return null
func interact(p:PlayerEntity,shift:bool=false)->bool:
 if replica or world._is_lan_client():return false
 var a:=action_for(p,shift)
 if a.is_empty():return false
 var id:=int(a.id);var r:Dictionary=records[id]
 match str(a.action):
  "cancel":_end(p.player_index,false);return true
  "relocate":
   var route:=_route_for(p.global_position,r.center)
   if route.is_empty():world._notify("ПЕРЕПРАВА · НЕТ ДРУГОГО УЧАСТКА РЯДОМ");return false
   _configure(r,route);r.replay=false;_sync_art();return true
  "check":
   var partner:=_partner(r,id,p.player_index)
   var duration:=1.4 if is_instance_valid(partner) else (1.5 if _tier(r,"b",3) else 2.2)
   if _tier(r,"b",1):duration*=.75
   if is_instance_valid(partner):duration*=world.take_shared_focus(p,partner)
   sessions[p.player_index]={"id":id,"point":int(a.point),"pos":a.pos,"origin":p.global_position,"hp":p.health,"remaining":duration,"duration":duration,"identity":p.get_instance_id()}
   _pose(p,sessions[p.player_index],0.);return true
 return false
func _pose(p:PlayerEntity,s:Dictionary,progress:float)->void:
 if not is_instance_valid(p):return
 p.set_meta("operation_crossing_pose",true);world.field_packs._repair_pose(p,s.pos,progress)
func _clear_pose(p:PlayerEntity)->void:
 if is_instance_valid(p) and p.has_meta("operation_crossing_pose"):
  p.remove_meta("operation_crossing_pose");world._clear_ally_aid_pose(p)
func _end(slot:int,complete:bool)->void:
 if not sessions.has(slot):return
 var s:Dictionary=sessions[slot];sessions.erase(slot);_clear_pose(world._get_player_by_index(slot))
 if not complete or replica or not records.has(int(s.id)):return
 var r:Dictionary=records[int(s.id)]
 if int(r.mode)!=0:return
 var j:=int(s.point);r.checked[j]=slot;r.identities[j]=s.identity
 if int(r.checked[0])>0 and int(r.checked[1])>0:
  r.mode=1;r.ttl=60. if _tier(r,"a",1) else 42.
  if int(r.checked[0])!=int(r.checked[1]):world.grant_shared_focus(world.rescue_owner(int(r.checked[0]),int(r.identities[0])),world.rescue_owner(int(r.checked[1]),int(r.identities[1])),"route")
  world._notify("ПЕРЕПРАВА · ОТКРЫТА · %d ПРОХОДОВ"%r.charges)
 elif _tier(r,"b",2):world._notify("ПЕРЕПРАВА · БЕРЕГ "+("А" if j==0 else "Б")+" ГОТОВ")
func _inside(r:Dictionary,p:Vector2,padding:float=0.)->bool:
 return Geometry2D.get_closest_point_to_segment(p,r.a,r.b).distance_squared_to(p)<=pow(HALF_WIDTH+padding,2.)
func _live(p:PlayerEntity)->bool:
 return is_instance_valid(p) and not p.is_dead and p.visible and not p.airlift_active and not p.input_locked and not is_instance_valid(p.network_mech)
func _apply_mobility()->void:
 for p in world.players:
  if not is_instance_valid(p):continue
  var active:=false;var slot:=p.player_index
  if _live(p):
   for r in records.values():
    if int(r.mode)!=1 or not _inside(r,p.global_position):continue
    if r.users.has(slot):active=true;break
  if active:p.set_meta("operation_crossing_speed",.78)
  elif p.has_meta("operation_crossing_speed"):p.remove_meta("operation_crossing_speed")
func tick(dt:float)->void:
 if records.is_empty() and sessions.is_empty():return
 if not replica:
  for id in records:
   var r:Dictionary=records[id]
   if int(r.mode)==0:
    r.ttl=maxf(0.,float(r.ttl)-dt)
    if float(r.ttl)<=0.:
     r.ttl=PREP_TIME;r.checked=[0,0];r.identities=[0,0]
     for slot in sessions.keys():
      if int(sessions[slot].id)==id:_end(int(slot),false)
   elif int(r.mode)==1:
    r.ttl=maxf(0.,float(r.ttl)-dt)
    for slot in r.users.keys():
     var p:=world.rescue_owner(int(slot),int(r.users[slot]))
     if not _live(p) or not _inside(r,p.global_position,10.):r.users.erase(slot)
    if float(r.ttl)<=0. or (int(r.charges)<=0 and r.users.is_empty()):
     r.mode=2;r.users.clear();continue
    for p in world.players:
     if int(r.charges)<=0:break
     if not _live(p) or not bool(p.get_meta("in_deep_water",false)) or not _inside(r,p.global_position) or r.users.has(p.player_index):continue
     r.users[p.player_index]=p.get_instance_id();r.charges=int(r.charges)-1
  for slot in sessions.keys():
   var s:Dictionary=sessions[slot];var p:=world.rescue_owner(int(slot),int(s.identity))
   if not is_instance_valid(p) or not world.field_packs._eligible(p) or not p.has_meta("operation_crossing_pose") or p.health<float(s.hp)-.01 or p.global_position.distance_to(Vector2(s.origin))>13. or not records.has(int(s.id)) or int(records[int(s.id)].mode)!=0:
    _end(int(slot),false);continue
   s.remaining=maxf(0.,float(s.remaining)-dt);_pose(p,s,1.-float(s.remaining)/maxf(.01,float(s.duration)))
   if float(s.remaining)<=0.:_end(int(slot),true)
 _apply_mobility();_sync_art();_update_prompt()
func map_rows()->Array[Dictionary]:
 var rows:Array[Dictionary]=[]
 for r in records.values():
  if int(r.mode)==2:continue
  for j in 2:rows.append({"pos":r.a if j==0 else r.b,"codename":"ПЕРЕПРАВА "+("А" if j==0 else "Б"),"done":int(r.checked[j])>0,"active":true,"coop":true,"mod_revealed":false,"mod_badges":[]})
 return rows
func _new_art(id:int)->Node2D:
 var root:=Node2D.new();root.name="FieldCrossing_%d"%id;add_child(root)
 var shadow:=Sprite2D.new();shadow.name="StripShadow";shadow.texture=DECK;shadow.z_index=-7;shadow.self_modulate=Color(.12,.16,.09,.28);root.add_child(shadow)
 var deck:=Sprite2D.new();deck.name="Strip";deck.texture=DECK;deck.z_index=-6;root.add_child(deck)
 for j in 2:
  var bank:=Node2D.new();bank.name="Bank%d"%j;root.add_child(bank)
  var sprite:=Sprite2D.new();sprite.name="Kit";sprite.texture=ICON;sprite.scale=Vector2.ONE*.28;sprite.position.y=-9.;sprite.z_index=-1;bank.add_child(sprite);GameGroundShadow.attach(bank,sprite,"supplies",-2)
  var tag:=_label(10);tag.name="Status";tag.z_index=8;tag.position=Vector2(-55,9);tag.size=Vector2(110,16);bank.add_child(tag)
 return root
func _sync_art()->void:
 for id in art.keys():
  if not records.has(id):art[id].queue_free();art.erase(id)
 var local:=world._get_local_player()
 for id in records:
  var r:Dictionary=records[id]
  if not art.has(id):art[id]=_new_art(int(id))
  var root:Node2D=art[id];var deck:Sprite2D=root.get_node("Strip")
  deck.global_position=(Vector2(r.a)+Vector2(r.b))*.5;deck.rotation=Vector2(r.a).direction_to(Vector2(r.b)).angle()
  deck.scale=Vector2(Vector2(r.a).distance_to(Vector2(r.b))/256.,38./48.)
  deck.visible=int(r.mode)==1
  var shadow:Sprite2D=root.get_node("StripShadow");shadow.global_position=deck.global_position+Vector2(3,5);shadow.rotation=deck.rotation;shadow.scale=deck.scale;shadow.visible=deck.visible
  for j in 2:
   var bank:Node2D=root.get_node("Bank%d"%j);bank.global_position=r.a if j==0 else r.b
   bank.visible=int(r.mode)!=2 or r.replay
   var tag:Label=bank.get_node("Status");var sprite:Sprite2D=bank.get_node("Kit")
   var near:=is_instance_valid(local) and not local.map_open and local.global_position.distance_to(bank.global_position)<155.
   var own:bool=is_instance_valid(local) and sessions.has(local.player_index) and int(sessions[local.player_index].id)==int(id) and int(sessions[local.player_index].point)==j
   tag.visible=near and not own and bank.visible
   if int(r.mode)==1 and is_instance_valid(local):
    var other:Vector2=r.b if j==0 else r.a
    tag.visible=tag.visible and local.global_position.distance_squared_to(bank.global_position)<=local.global_position.distance_squared_to(other)
    var normal:=Vector2(r.a).direction_to(Vector2(r.b)).orthogonal()
    if normal.x<0.:normal=-normal
    tag.position=Vector2(-55,4)+normal*45.
   else:tag.position=Vector2(-55,9)
   var letter:="А" if j==0 else "Б"
   sprite.self_modulate=Color("#b2bc91") if int(r.checked[j])>0 else Color.WHITE
   tag.text=letter+" · "+("ГОТОВ" if int(r.checked[j])>0 else "СВЕРИТЬ") if int(r.mode)==0 else ("%dс · %d"%[ceili(float(r.ttl)),int(r.charges)] if int(r.mode)==1 else "ПЕРЕНОС")
func _update_prompt()->void:
 var p:=world._get_local_player();var a:=action_for(p)
 if a.is_empty():a=action_for(p,true)
 prompt.visible=not a.is_empty()
 if a.is_empty():return
 prompt.text=a.caption
 if is_instance_valid(p) and sessions.has(p.player_index):
  var s:Dictionary=sessions[p.player_index];prompt.text="%d%% · E ОТМЕНА"%roundi(100.*(1.-float(s.remaining)/maxf(.01,float(s.duration))))
 prompt.size=Vector2(200,18);prompt.global_position=Vector2(a.pos)+Vector2(-100,26)
func state()->PackedFloat32Array:
 var data:=PackedFloat32Array()
 for id in records:
  var r:Dictionary=records[id];var mask:=0
  for slot in r.users:mask|=1<<(int(slot)-1)
  data.append_array(PackedFloat32Array([id,r.a.x,r.a.y,r.b.x,r.b.y,r.center.x,r.center.y,r.level,int(r.branch=="b"),r.mode,r.ttl,r.charges,r.checked[0],r.checked[1],int(r.replay),mask]))
 return data
func session_state()->PackedFloat32Array:
 var data:=PackedFloat32Array()
 for slot in sessions:
  var s:Dictionary=sessions[slot];data.append_array(PackedFloat32Array([slot,s.id,s.point,s.pos.x,s.pos.y,s.duration,s.remaining]))
 return data
func apply_state(data:PackedFloat32Array,poses:PackedFloat32Array)->void:
 if not world._is_lan_client() or data.size()%16!=0 or poses.size()%7!=0:return
 replica=true;records.clear()
 for i in range(0,data.size(),16):
  var users:Dictionary={}
  for slot in range(1,5):
   if int(data[i+15])&(1<<(slot-1)):users[slot]=0
  records[int(data[i])]={"a":Vector2(data[i+1],data[i+2]),"b":Vector2(data[i+3],data[i+4]),"center":Vector2(data[i+5],data[i+6]),"level":int(data[i+7]),"branch":"b" if int(data[i+8]) else "a","mode":int(data[i+9]),"ttl":data[i+10],"charges":int(data[i+11]),"checked":[int(data[i+12]),int(data[i+13])],"replay":bool(data[i+14]),"users":users}
 var next:Dictionary={}
 for i in range(0,poses.size(),7):
  var slot:=int(poses[i]);var p:=world._get_player_by_index(slot)
  if not is_instance_valid(p):continue
  next[slot]={"id":int(poses[i+1]),"point":int(poses[i+2]),"pos":Vector2(poses[i+3],poses[i+4]),"duration":poses[i+5],"remaining":poses[i+6]};_pose(p,next[slot],1.-poses[i+6]/maxf(.01,poses[i+5]))
 for slot in sessions:
  if not next.has(slot):_clear_pose(world._get_player_by_index(slot))
 sessions=next;_apply_mobility();_sync_art()
