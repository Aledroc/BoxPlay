extends Node2D
# Mission-local shared route confirmation. Only published game map
# landmarks are used. No enemy lookup and no new objective or rewards.
const REACH=38.
const TTL=75.
const STATION_ART="res://assets/stratagems/field_relay.svg"
const POST_ART="res://assets/stratagems/visuals/relay_marker.svg"
var world:MissionWorld
var replica:=false
var records:Dictionary={}
var sessions:Dictionary={}
var visual:Dictionary={}
var posts:Dictionary={}
var serial:=1
var prompt:Label
func setup(w:MissionWorld)->void:
 world=w;replica=w._is_lan_client();y_sort_enabled=true
 prompt=_label(12);prompt.z_index=9;add_child(prompt)
func _label(size:int)->Label:
 var l:=Label.new();l.add_theme_font_override("font",VietnamTheme.FONT_BOLD);l.add_theme_font_size_override("font_size",size)
 l.add_theme_color_override("font_color",Color("#d3d5a5"));l.add_theme_color_override("font_outline_color",Color("#151b12"));l.add_theme_constant_override("outline_size",3)
 l.mouse_filter=Control.MOUSE_FILTER_IGNORE;l.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER;l.hide();return l
func _tier(r:Dictionary,b:String,n:int)->bool:return r.branch==b and int(r.level)>=n
func deliver(pos:Vector2,mods:Dictionary)->int:
 if replica or world._is_lan_client() or not pos.is_finite():return 0
 for id in records.keys():
  if int(records[id].charges)<=0 and not records[id].replay:records.erase(id)
 if records.size()>=4:return 0
 pos=world._trophy_drop_anchor(pos)
 var id:=serial;serial+=1
 var r:Dictionary={"pos":pos,"branch":str(mods.get("branch_id","a")),"level":clampi(int(mods.get("pack_level",0)),0,3),"charges":2,"active":false,"ttl":0.,"points":[Vector2.ZERO,Vector2.ZERO],"targets":[Vector2.ZERO,Vector2.ZERO],"checked":[0,0],"last":[Vector2.ZERO,Vector2.ZERO],"replay":false}
 if _tier(r,"a",1):r.charges=3
 records[id]=r;_sync_art();return id
func _eligible(p:PlayerEntity)->bool:return is_instance_valid(p) and not p.is_aiding_ally() and world.field_packs._context(p)
func _candidates(from:Vector2)->Array[Vector2]:
 var out:Array[Vector2]=[]
 # Main map positions are already public to the squad. Only explicitly
 # known side objectives may participate; never query hidden finds.
 for task in world.objectives:
  if task.done or task.failed:continue
  var point:=Vector2(world._station_entry_position(task))
  if world._valid_ping_point(point) and not out.any(func(v):return v.distance_to(point)<45.):out.append(point)
 for i in world.side_jobs.size():
  if not world._side_intel_is_known(i) or world.side_jobs[i].done:continue
  var point:=Vector2(world.side_jobs[i].pin())
  if world._valid_ping_point(point) and not out.any(func(v):return v.distance_to(point)<45.):out.append(point)
 var fallback:=world.extract_pos if world.phase=="extraction" else world.landing_pos
 if world._valid_ping_point(fallback) and not out.any(func(v):return v.distance_to(fallback)<45.):out.append(fallback)
 out.sort_custom(func(a,b):return a.distance_squared_to(from)<b.distance_squared_to(from))
 return out
func _marker(origin:Vector2,target:Vector2,other:Vector2)->Vector2:
 var direction:=origin.direction_to(target)
 if direction.length_squared()<.01:direction=Vector2.RIGHT
 for radius in [102.,132.,78.,160.]:
  for angle in [0.,.55,-.55,1.1,-1.1,1.65,-1.65,PI]:
   var point:=origin+direction.rotated(float(angle))*float(radius)
   if other.is_finite() and other.distance_to(point)<70.:continue
   if point.distance_to(target)<52.:continue
   if world.is_spawn_pos_walkable(point,10.) and world.archive_relay_reachable(origin,point):return point
 return Vector2.INF
func _route_for(origin:Vector2)->Dictionary:
 var options:=_candidates(origin)
 if options.size()<2:return {}
 for i in mini(options.size(),4):
  var first:=_marker(origin,options[i],Vector2.INF)
  if not first.is_finite():continue
  for j in mini(options.size(),4):
   if i==j:continue
   var second:=_marker(origin,options[j],first)
   if second.is_finite():return {"points":[first,second],"targets":[options[i],options[j]]}
 return {}
func _begin(p:PlayerEntity,id:int)->bool:
 var r:Dictionary=records[id]
 if int(r.charges)<=0 or r.active or not world._trophy_drop_nav_available():return false
 var route:=_route_for(r.pos)
 if route.is_empty():
  world._notify("РЕТРАНСЛЯТОР · НЕТ ДВУХ ДОСТУПНЫХ ПОСТОВ");return false
 r.points=route.points;r.targets=route.targets;r.checked=[0,0];r.checked_identity=[0,0];r.active=true;r.ttl=TTL
 world._notify("РЕТРАНСЛЯТОР · СВЕРЬТЕ ДВА ПУНКТА А И Б")
 _sync_art();return true
func _reserved(id:int,point:int)->bool:
 return sessions.values().any(func(s):return int(s.id)==id and int(s.point)==point)
func action_for(p:PlayerEntity,shift:bool=false)->Dictionary:
 if not is_instance_valid(p) or records.is_empty():return {}
 if sessions.has(p.player_index):return {"action":"cancel","id":sessions[p.player_index].id,"pos":sessions[p.player_index].pos,"caption":"[E] ПРЕРВАТЬ"} if not shift else {}
 if not _eligible(p):return {}
 var nearest:Dictionary={};var best:=REACH+1.
 for id in records:
  var r:Dictionary=records[id]
  if shift:
   var d:=p.global_position.distance_to(Vector2(r.pos))
   if d<best and not r.active and r.replay:
    nearest={"id":id,"action":"recall","pos":r.pos,"caption":"[SHIFT+E] ПОВТОРИТЬ КУРС"};best=d
   continue
  if r.active:
   for j in 2:
    var d:=p.global_position.distance_to(Vector2(r.points[j]))
    if d<best and int(r.checked[j])==0 and not _reserved(id,j):
     nearest={"id":id,"point":j,"action":"check","pos":r.points[j],"caption":"[E] СВЕРИТЬ "+("А" if j==0 else "Б")};best=d
  elif int(r.charges)>0:
   var d:=p.global_position.distance_to(Vector2(r.pos))
   if d<best:nearest={"id":id,"action":"start","pos":r.pos,"caption":"[E] СОБРАТЬ МАРШРУТ"};best=d
 return nearest
func _partner(r:Dictionary,id:int,slot:int)->PlayerEntity:
 for other in r.checked:
  if int(other)>0 and int(other)!=slot:
   var i:int=r.checked.find(other)
   var p:=world.rescue_owner(int(other),int(r.checked_identity[i]) if r.has("checked_identity") and i>=0 else 0)
   if is_instance_valid(p):return p
 for other in sessions:
  if int(other)!=slot and int(sessions[other].id)==id:
   var p:=world.rescue_owner(int(other))
   if is_instance_valid(p):return p
 return null
func interact(p:PlayerEntity,shift:bool=false)->bool:
 if replica or world._is_lan_client():return false
 var a:=action_for(p,shift)
 if a.is_empty():return false
 var id:=int(a.id);var r:Dictionary=records[id]
 match a.action:
  "start":return _begin(p,id)
  "cancel":_end(p.player_index,false);return true
  "recall":
   r.replay=false
   _publish_route(r,p.player_index,true)
   return true
  "check":
   var partner:=_partner(r,id,p.player_index)
   var duration:=1.5 if is_instance_valid(partner) else 2.
   if _tier(r,"b",1):duration*=.75
   if is_instance_valid(partner):duration*=world.take_shared_focus(p,partner)
   sessions[p.player_index]={"id":id,"point":int(a.point),"pos":a.pos,"origin":p.global_position,"hp":p.health,"remaining":duration,"duration":duration,"identity":p.get_instance_id()}
   _set_pose(p,sessions[p.player_index],0.)
   return true
 return false
func _set_pose(p:PlayerEntity,s:Dictionary,progress:float)->void:
 if not is_instance_valid(p):return
 p.set_meta("operation_relay_pose",true)
 world.field_packs._repair_pose(p,s.pos,progress)
func _clear_pose(p:PlayerEntity)->void:
 if not is_instance_valid(p) or not p.has_meta("operation_relay_pose"):return
 p.remove_meta("operation_relay_pose");world._clear_ally_aid_pose(p)
func _end(slot:int,complete:bool)->void:
 if not sessions.has(slot):return
 var s:Dictionary=sessions[slot];sessions.erase(slot)
 _clear_pose(world._get_player_by_index(slot))
 if not complete or replica or not records.has(int(s.id)):return
 var r:Dictionary=records[int(s.id)]
 if not r.active or int(r.checked[int(s.point)])>0:return
 r.checked[int(s.point)]=slot;r.checked_identity[int(s.point)]=int(s.identity)
 if int(r.checked[0])>0 and int(r.checked[1])>0:
  r.active=false;r.ttl=0.;r.charges=int(r.charges)-1;r.last=r.targets.duplicate();r.replay=_tier(r,"a",3) or _tier(r,"b",2)
  _publish_route(r,slot,false)
  if int(r.checked[0])!=int(r.checked[1]):world.grant_shared_focus(world.rescue_owner(int(r.checked[0]),int(r.checked_identity[0])),world.rescue_owner(int(r.checked[1]),int(r.checked_identity[1])),"survey")
  world._notify("РЕТРАНСЛЯТОР · МАРШРУТ СВЕРЕН · %d СЕАНС."%r.charges)
 elif _tier(r,"b",3):world._notify("РЕТРАНСЛЯТОР · ПУНКТ "+("А" if int(s.point)==0 else "Б")+" ПОДТВЕРЖДЁН")
func _publish_route(r:Dictionary,slot:int,recall:bool)->void:
 var pts:Array=r.last
 var duration:=40. if _tier(r,"a",2) else 24.
 if recall and _tier(r,"b",2):pts=[pts[0]]
 for point in pts:
  var pg:=world._append_confirmed_ping(Vector2(point),"ground",slot)
  if not pg.is_empty():pg.ttl=duration
 if recall:world._notify("РЕТРАНСЛЯТОР · ЗАПИСАННЫЙ КУРС ПОВТОРЁН")
func tick(dt:float)->void:
 if not is_inside_tree() or not is_instance_valid(world) or not world.is_inside_tree():return
 if not replica and not world._is_lan_client():
  for id in records:
   var r:Dictionary=records[id]
   if r.active:
    r.ttl=maxf(0.,float(r.ttl)-dt)
    if float(r.ttl)<=0.:
     r.active=false;r.checked=[0,0]
     for slot in sessions.keys():
      if int(sessions[slot].id)==id:_end(int(slot),false)
  for slot in sessions.keys():
   var s:Dictionary=sessions[slot];var p:=world.rescue_owner(int(slot),int(s.identity))
   if not is_instance_valid(p) or not world.field_packs._eligible(p) or not p.has_meta("operation_relay_pose") or p.health<float(s.hp)-.01 or p.global_position.distance_to(Vector2(s.origin))>13. or not records.has(int(s.id)) or not records[int(s.id)].active:
    _end(int(slot),false);continue
   s.remaining=maxf(0.,float(s.remaining)-dt)
   _set_pose(p,s,1.-float(s.remaining)/maxf(.01,float(s.duration)))
   if float(s.remaining)<=0.:_end(int(slot),true)
 _sync_art();_update_prompt()
func map_rows()->Array[Dictionary]:
 var rows:Array[Dictionary]=[]
 for r in records.values():
  if not r.active:continue
  for i in 2:
   rows.append({"pos":r.points[i],"codename":"СВЕРКА "+("А" if i==0 else "Б"),"done":int(r.checked[i])>0,"active":true,"coop":true,"mod_revealed":false,"mod_badges":[]})
 return rows
func _prop(name:String,tex:String,scale_value:float)->Node2D:
 var root:=Node2D.new();root.name=name;add_child(root)
 var sprite:=Sprite2D.new();sprite.name="Sprite";sprite.texture=load(tex);sprite.scale=Vector2.ONE*scale_value;sprite.position.y=-13.;root.add_child(sprite);GameGroundShadow.attach(root,sprite,"supplies",-2)
 var label:=_label(10);label.name="Status";label.z_index=9;label.position=Vector2(-80,10);label.size=Vector2(160,16);root.add_child(label);return root
func _sync_art()->void:
 for id in visual.keys():
  if not records.has(id):
   visual[id].queue_free();visual.erase(id)
 for key in posts.keys():
  var id:=int(key/2)
  if not records.has(id) or not records[id].active:posts[key].queue_free();posts.erase(key)
 var local:=world._get_local_player()
 for id in records:
  var r:Dictionary=records[id]
  if not visual.has(id):visual[id]=_prop("Relay_%d"%id,STATION_ART,.32)
  var root:Node2D=visual[id];root.global_position=r.pos
  var label:Label=root.get_node("Status");label.position.y=-44. if r.active else 10.;label.visible=is_instance_valid(local) and not local.map_open and local.global_position.distance_to(root.global_position)<(165. if r.active else 100.)
  if label.visible:
   label.text="РЕТРАНСЛЯТОР · %d"%(int(r.charges))
   if r.active:label.text="СВЕРКА · %d/2 · %dс"%[int(int(r.checked[0])>0)+int(int(r.checked[1])>0),ceili(float(r.ttl))]
   elif r.replay:label.text+=" · SHIFT+E КУРС"
  if not r.active:continue
  for j in 2:
   var key:=int(id)*2+j
   if not posts.has(key):posts[key]=_prop("RelayPost_%d"%key,POST_ART,.30)
   var post:Node2D=posts[key];post.global_position=r.points[j]
   var tag:Label=post.get_node("Status");var own_check:bool=is_instance_valid(local) and sessions.has(local.player_index) and int(sessions[local.player_index].id)==int(id) and int(sessions[local.player_index].point)==j
   tag.visible=not own_check and is_instance_valid(local) and not local.map_open and local.global_position.distance_to(post.global_position)<180.
   tag.text=("А" if j==0 else "Б")+" · "+("СВЕРЕНО" if int(r.checked[j])>0 else ("СВЕРЯЮТ" if _reserved(id,j) else "СВЕРИТЬ"))
   post.get_node("Sprite").self_modulate=Color("#adc49b") if int(r.checked[j])>0 else Color.WHITE
func _update_prompt()->void:
 var p:=world._get_local_player();var a:=action_for(p)
 if a.is_empty():a=action_for(p,true)
 prompt.visible=not a.is_empty()
 if a.is_empty():return
 prompt.text=a.caption
 if is_instance_valid(p) and sessions.has(p.player_index):
  var s:Dictionary=sessions[p.player_index];prompt.text="%s · %d%% · E ОТМЕНА"%[("А" if int(s.point)==0 else "Б"),roundi(100.*(1.-float(s.remaining)/maxf(.01,float(s.duration))))]
 prompt.size=Vector2(250,18);prompt.global_position=Vector2(a.pos)+Vector2(-125,27)
func state()->PackedFloat32Array:
 var wire:=PackedFloat32Array()
 for id in records:
  var r:Dictionary=records[id]
  wire.append_array(PackedFloat32Array([id,r.pos.x,r.pos.y,r.level,int(r.branch=="b"),r.charges,int(r.active),r.ttl,r.points[0].x,r.points[0].y,r.points[1].x,r.points[1].y,r.targets[0].x,r.targets[0].y,r.targets[1].x,r.targets[1].y,r.checked[0],r.checked[1],r.last[0].x,r.last[0].y,r.last[1].x,r.last[1].y,int(r.replay)]))
 return wire
func session_state()->PackedFloat32Array:
 var wire:=PackedFloat32Array()
 for slot in sessions:
  var s:Dictionary=sessions[slot];wire.append_array(PackedFloat32Array([slot,s.id,s.point,s.pos.x,s.pos.y,s.duration,s.remaining]))
 return wire
func apply_state(wire:PackedFloat32Array,poses:PackedFloat32Array)->void:
 if not world._is_lan_client() or wire.size()%23!=0 or poses.size()%7!=0:return
 replica=true;records.clear()
 for i in range(0,wire.size(),23):
  records[int(wire[i])]={"pos":Vector2(wire[i+1],wire[i+2]),"level":int(wire[i+3]),"branch":"b" if int(wire[i+4]) else "a","charges":int(wire[i+5]),"active":bool(wire[i+6]),"ttl":wire[i+7],"points":[Vector2(wire[i+8],wire[i+9]),Vector2(wire[i+10],wire[i+11])],"targets":[Vector2(wire[i+12],wire[i+13]),Vector2(wire[i+14],wire[i+15])],"checked":[int(wire[i+16]),int(wire[i+17])],"last":[Vector2(wire[i+18],wire[i+19]),Vector2(wire[i+20],wire[i+21])],"replay":bool(wire[i+22])}
 var next:Dictionary={}
 for i in range(0,poses.size(),7):
  var slot:=int(poses[i]);var p:=world._get_player_by_index(slot)
  if not is_instance_valid(p):continue
  next[slot]={"id":int(poses[i+1]),"point":int(poses[i+2]),"pos":Vector2(poses[i+3],poses[i+4]),"duration":poses[i+5],"remaining":poses[i+6]}
  _set_pose(p,next[slot],1.-poses[i+6]/maxf(.01,poses[i+5]))
 for slot in sessions:
  if not next.has(slot):_clear_pose(world._get_player_by_index(int(slot)))
 sessions=next;_sync_art()
