extends Node2D
# Mission-local fictional ambulance roster. The patient is the existing
# rescue record only. Neither spawning a new civilian nor awarding XP here.
const REACH:=70.
const REQUEST_TTL:=8.
var world:MissionWorld
var records:Dictionary={}
var prompt:Label
var status:Label
func setup(w:MissionWorld)->void:
 world=w;prompt=_label(11);status=_label(10);add_child(prompt);add_child(status)
func _label(size:int)->Label:
 var l:=Label.new();l.add_theme_font_override("font",VietnamTheme.FONT_BOLD);l.add_theme_font_size_override("font_size",size)
 l.add_theme_color_override("font_color",Color("#d9d4a0"));l.add_theme_color_override("font_outline_color",Color("#151b12"));l.add_theme_constant_override("outline_size",3)
 l.mouse_filter=Control.MOUSE_FILTER_IGNORE;l.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER;l.z_index=9;l.hide();return l
func _tier(car:JeepM151,b:String,n:int)->bool:return car.medical_branch==b and car.medical_level>=n
func placement_valid(pos:Vector2)->bool:
 # Check the game sprite's broad footprint, including mission props that
 # have illustration but no physical body. Never spawn through a cage.
 if not pos.is_finite():return false
 for offset in [Vector2.ZERO,Vector2(23,43),Vector2(-23,43),Vector2(23,-43),Vector2(-23,-43),Vector2(0,43),Vector2(0,-43)]:
  if not world.is_spawn_pos_walkable(pos+offset,8.):return false
 for prop in world._get_network_props():
  if not is_instance_valid(prop) or not prop is Node2D or not prop.visible:continue
  if str(prop.get_meta("mission_prop_kind","")) in ["cage","plane_wreck","demolition_target","barricade","artillery","jeep","nest"] and prop.global_position.distance_to(pos)<105.:return false
 return true
func placement_near(pos:Vector2)->Vector2:
 if not pos.is_finite():return Vector2.INF
 var anchor:=world._trophy_drop_anchor(pos)
 if placement_valid(anchor):return anchor
 for radius in [45.,80.,115.,150.]:
  for i in 12:
   var candidate:=anchor+Vector2.from_angle(TAU*float(i)/12.)*float(radius)
   if placement_valid(candidate):return candidate
 return Vector2.INF
func register_car(car:JeepM151)->void:
 if world._is_lan_client():return
 var id:=car.get_instance_id()
 records[id]={"car":car,"target":{},"pending":{},"last_safe":car.global_position,"last_probe":Vector2.INF}
 car.destroyed.connect(func(_car,_pos):_release_id(id))
 car.tree_exiting.connect(func():_release_id(id))
func _cars()->Array:
 return get_tree().get_nodes_in_group("vehicles").filter(func(car):return car is JeepM151 and car.medical_variant and not car.is_dead and not car.is_queued_for_deletion())
func _stopped(car:JeepM151)->bool:
 return is_instance_valid(car) and not car.is_dead and not car.is_queued_for_deletion() and car.velocity.length()<3. and absf(car._current_speed)<3.
func _present(p:PlayerEntity,car:JeepM151,radius:float=REACH)->bool:
 if not is_instance_valid(p) or p.is_dead or p.airlift_active or p.map_open or not is_instance_valid(car) or p.global_position.distance_to(car.global_position)>radius:return false
 if p in car.riders:return true
 return not p.input_locked and p.visible and not p.carrying_cargo and not p.is_diving and not p.is_stunned() and not p.is_healing and not p.is_aiding_ally() and not p.stratagem_input_active and not p.stratagem_holding and not p.operation_grenade_selected and not p.is_fitting_backwear() and not is_instance_valid(p.network_mech)
func nearby(p:PlayerEntity,radius:float=95.)->JeepM151:
 if not is_instance_valid(p):return null
 var chosen:JeepM151;var best:=radius+1.
 for car in _cars():
  if p in car.riders:return car
  var d:float=p.global_position.distance_to(car.global_position)
  if d<best:chosen=car;best=d
 return chosen
func _targets()->Array:
 # Only main rescue records here. SIDE_MIA retains its ordinary walker
 # or trolley; its distinct receipt state is not silently overridden.
 var result:Array=[]
 for t in world.field_stretchers._targets():
  if int(t.kind)!=1 or not t.node.visible or t.node.has_meta("medical_transport_car") or world.field_stretchers._assigned(t):continue
  result.append(t)
 return result
func _candidate(p:PlayerEntity,car:JeepM151)->Dictionary:
 var chosen:Dictionary={};var best:=REACH+1.
 for t in _targets():
  if int(t.owner)!=p.player_index:continue
  var d:float=t.node.global_position.distance_to(car.global_position)
  if d<best and t.node.global_position.distance_to(p.global_position)<=REACH:chosen=t;best=d
 return chosen
func _aid_radius(car:JeepM151)->float:return 94. if _tier(car,"a",2) else 65.
func _aid_available(p:PlayerEntity,car:JeepM151)->bool:
 if not _present(p,car,_aid_radius(car)) or car.medical_charges<=0:return false
 if car.medical_patient>0 and car.medical_patient_hp<100:return true
 for q in car.riders:
  if is_instance_valid(q) and not q.is_dead and q.health<q.max_health-.01:return true
 return p.health<p.max_health-.01
func action_for(p:PlayerEntity,aid:bool=false)->Dictionary:
 if not is_instance_valid(p) or world._finished or world.phase not in ["station","extraction"]:return {}
 var car:=nearby(p)
 if not _stopped(car):return {}
 if aid:
  if _aid_available(p,car):return {"action":"aid","car":car,"caption":"[ALT+E] ПОМОЩЬ · %d"%car.medical_charges}
  return {}
 if not _present(p,car):return {}
 if car.medical_request_slot>0:
  if car.medical_loading>=0 and (p.player_index==car.medical_request_slot or p==car.driver):return {"action":"cancel","car":car,"caption":"[SHIFT+E] %d%% · ОТМЕНА"%car.medical_loading}
  if car.medical_loading<0:
   if p==car.driver:return {"action":"approve","car":car,"caption":"[SHIFT+E] СОГЛАСОВАТЬ"}
   if p.player_index==car.medical_request_slot:return {"action":"cancel","car":car,"caption":"[SHIFT+E] ОТМЕНИТЬ ЗАПРОС"}
  return {}
 if car.medical_patient>0:
  if p.player_index==car.medical_owner_slot or p==car.driver:return {"action":"unload","car":car,"caption":"[SHIFT+E] ВЫСАДИТЬ"}
  return {}
 var t:=_candidate(p,car)
 if not t.is_empty():return {"action":"load","car":car,"target":t,"caption":"[SHIFT+E] ПОСАДИТЬ"}
 return {}
func _clear_pending(r:Dictionary)->void:
 r.pending={}
 var car:JeepM151=r.car
 if is_instance_valid(car):car.medical_request_slot=0;car.medical_loading=-1
func _request(p:PlayerEntity,car:JeepM151,t:Dictionary)->bool:
 var id:=car.get_instance_id()
 if not records.has(id):return false
 var r:Dictionary=records[id]
 if not r.pending.is_empty() or not r.target.is_empty():return false
 var driver:=car.driver
 r.pending={"target":t,"slot":p.player_index,"identity":p.get_instance_id(),"driver":driver.player_index if is_instance_valid(driver) else 0,"driver_identity":driver.get_instance_id() if is_instance_valid(driver) else 0,"wait":REQUEST_TTL,"duration":0.,"remaining":0.,"origin":p.global_position,"hp":p.health}
 car.medical_request_slot=p.player_index;car.medical_loading=-1
 if not is_instance_valid(driver) or driver==p:return _start(r,p,null)
 world._notify("САНИТАРНЫЙ ТРАНСПОРТ · ЗАПРОС ВОДИТЕЛЮ");return true
func _pending_valid(r:Dictionary)->bool:
 var car:JeepM151=r.car
 if not _stopped(car) or r.pending.is_empty():return false
 var s:Dictionary=r.pending;var p:=world.rescue_owner(int(s.slot),int(s.identity));var t:Dictionary=s.target
 if not _present(p,car) or not is_instance_valid(t.node) or t.node.is_queued_for_deletion() or not t.node.visible or bool(t.record.get("dead",false)) or bool(t.record.get("rescued",false)) or int(t.record.get("owner",0))!=p.player_index or int(t.record.get("owner_instance",0))!=int(s.identity) or world.field_stretchers._assigned(t):return false
 if int(s.driver)>0 and car.driver!=world.rescue_owner(int(s.driver),int(s.driver_identity)):return false
 return t.node.global_position.distance_to(car.global_position)<=REACH and t.node.global_position.distance_to(p.global_position)<=REACH and p.health>=float(s.hp)-.01 and p.global_position.distance_to(Vector2(s.origin))<=13.
func _start(r:Dictionary,p:PlayerEntity,driver:PlayerEntity)->bool:
 if not _pending_valid(r):_clear_pending(r);return false
 var car:JeepM151=r.car;var pair:=is_instance_valid(driver) and driver!=p
 var d:=1.6 if not pair else (.65 if _tier(car,"b",3) else 1.15)
 if pair:d*=world.take_shared_focus(p,driver)
 r.pending.duration=d;r.pending.remaining=d;car.medical_loading=0;return true
func _load(r:Dictionary)->void:
 if not _pending_valid(r):_clear_pending(r);return
 var car:JeepM151=r.car;var s:Dictionary=r.pending;var t:Dictionary=s.target
 var p:=world.rescue_owner(int(s.slot),int(s.identity));var driver:=world.rescue_owner(int(s.driver),int(s.driver_identity))
 r.target=t;r.last_safe=t.node.global_position;r.last_probe=car.global_position
 t.node.set_meta("medical_transport_car",car.get_instance_id());t.node.hide();t.node.global_position=car.global_position
 t.record.running=false;t.record.follow_speed=0.;t.record.nav_refresh=0.
 car.medical_patient=int(t.sub)%2+1;car.medical_owner_slot=p.player_index;car.medical_patient_hp=roundi(float(t.record.hp)*100./maxf(1.,float(t.record.max_hp)))
 _clear_pending(r);car._update_medical_art()
 if is_instance_valid(driver) and driver!=p:world.grant_shared_focus(p,driver,"rescue",str(t.node.get_instance_id()))
 world._notify("САНИТАРНЫЙ ТРАНСПОРТ · ВЫЖИВШИЙ В САЛОНЕ")
func _safe_near(car:JeepM151,last_safe:Vector2)->Vector2:
 if not is_instance_valid(car):return last_safe
 for radius in [62.,78.,96.,120.]:
  for i in 8:
   var point:=car.global_position+Vector2.from_angle(TAU*float(i)/8.)*float(radius)
   if world.mission_cargo_ground_valid(point):return point
 return last_safe
func _release(r:Dictionary)->void:
 var car:JeepM151=r.car;var t:Dictionary=r.target
 if not t.is_empty() and is_instance_valid(t.node) and not t.node.is_queued_for_deletion() and not bool(t.record.get("rescued",false)) and not bool(t.record.get("dead",false)):
  var safe:=_safe_near(car,Vector2(r.last_safe))
  if not world.mission_cargo_ground_valid(safe):safe=world.rescue_spawn_point(safe,Vector2(r.last_safe),[])
  t.node.global_position=safe;t.node.remove_meta("medical_transport_car");t.node.show()
  t.record.running=false;t.record.follow_speed=0.;t.record.nav_refresh=0.
  var owner:=world.rescue_owner(int(t.record.get("owner",0)),int(t.record.get("owner_instance",0)))
  if not is_instance_valid(owner):t.record.owner=0;t.record.owner_instance=0;t.node.set_meta("rescue_owner_slot",0)
 r.target={};_clear_pending(r)
 if is_instance_valid(car):
  car.medical_patient=0;car.medical_owner_slot=0;car.medical_patient_hp=0;car._update_medical_art()
func _release_id(id:int)->void:
 if not records.has(id):return
 var r:Dictionary=records[id]
 if is_instance_valid(world) and world.is_inside_tree() and not world.is_queued_for_deletion():_release(r)
 records.erase(id)
func release_for_player(p:PlayerEntity)->void:
 if world._is_lan_client() or not is_instance_valid(p):return
 for r in records.values():
  if not r.target.is_empty() and int(r.target.record.get("owner_instance",0))==p.get_instance_id():_release(r)
  elif not r.pending.is_empty() and (int(r.pending.identity)==p.get_instance_id() or int(r.pending.driver_identity)==p.get_instance_id()):_clear_pending(r)
func _aid(p:PlayerEntity,car:JeepM151)->bool:
 if not _aid_available(p,car) or not records.has(car.get_instance_id()):return false
 var r:Dictionary=records[car.get_instance_id()]
 var t:Dictionary=r.target
 if not t.is_empty() and is_instance_valid(t.node) and not t.node.is_queued_for_deletion() and float(t.record.hp)<float(t.record.max_hp)-.01:
  t.record.hp=minf(float(t.record.max_hp),float(t.record.hp)+float(t.record.max_hp)*.35)
  car.medical_patient_hp=roundi(float(t.record.hp)*100./maxf(1.,float(t.record.max_hp)))
  world.record_coop_action(p,world.rescue_owner(int(t.record.get("owner",0)),int(t.record.get("owner_instance",0))),"aid")
 else:
  var selected:PlayerEntity
  for q in car.riders:
   if is_instance_valid(q) and not q.is_dead and q.health<q.max_health-.01 and (not is_instance_valid(selected) or q.health/q.max_health<selected.health/selected.max_health):selected=q
  if not is_instance_valid(selected) and p.health<p.max_health-.01:selected=p
  if not is_instance_valid(selected):return false
  selected.health=minf(selected.max_health,selected.health+selected.max_health*.35);selected.health_changed.emit(selected.health,selected.max_health)
  if selected!=p:world.grant_shared_focus(p,selected,"aid")
 car.medical_charges-=1;world._notify("САНИТАРНЫЙ ТРАНСПОРТ · ПОМОЩЬ · %d ПОРЦ."%car.medical_charges)
 return true
func interact(p:PlayerEntity,aid:bool=false)->bool:
 if world._is_lan_client():return false
 var a:=action_for(p,aid)
 if a.is_empty():return false
 var car:JeepM151=a.car
 if not records.has(car.get_instance_id()):return false
 var r:Dictionary=records[car.get_instance_id()]
 match str(a.action):
  "aid":return _aid(p,car)
  "load":return _request(p,car,a.target)
  "approve":
   if not _pending_valid(r):_clear_pending(r);return false
   return _start(r,world.rescue_owner(int(r.pending.slot),int(r.pending.identity)),p)
  "cancel":_clear_pending(r);return true
  "unload":_release(r);world._notify("САНИТАРНЫЙ ТРАНСПОРТ · ВЫЖИВШИЙ ВЫСАЖЕН");return true
 return false
func transport_position(subject:Node2D,owner:PlayerEntity)->Vector2:
 if not is_instance_valid(subject) or not subject.has_meta("medical_transport_car"):return Vector2.INF
 var uid:=int(subject.get_meta("medical_transport_car",0))
 if not records.has(uid):return Vector2.INF
 var r:Dictionary=records[uid];var car:JeepM151=r.car
 if not r.target.is_empty() and r.target.node==subject and is_instance_valid(car) and not car.is_dead and int(r.target.record.owner)==owner.player_index:return car.global_position
 return Vector2.INF
func tick(dt:float)->void:
 if not world._is_lan_client():
  for id in records.keys():
   var r:Dictionary=records[id];var car:JeepM151=r.car
   if not is_instance_valid(car) or car.is_dead or car.is_queued_for_deletion():_release_id(int(id));continue
   if not r.pending.is_empty():
    if not _pending_valid(r):_clear_pending(r)
    elif car.medical_loading<0:
     r.pending.wait=maxf(0.,float(r.pending.wait)-dt)
     if float(r.pending.wait)<=0.:_clear_pending(r)
    else:
     r.pending.remaining=maxf(0.,float(r.pending.remaining)-dt)
     car.medical_loading=roundi(100.*(1.-float(r.pending.remaining)/maxf(.01,float(r.pending.duration))))
     if float(r.pending.remaining)<=0.:_load(r)
   if not r.target.is_empty():
    var t:Dictionary=r.target
    if not is_instance_valid(t.node) or t.node.is_queued_for_deletion() or bool(t.record.get("rescued",false)) or bool(t.record.get("dead",false)) or not is_instance_valid(world.rescue_owner(int(t.record.get("owner",0)),int(t.record.get("owner_instance",0)))):_release(r);continue
    t.node.global_position=car.global_position
    car.medical_patient_hp=roundi(float(t.record.hp)*100./maxf(1.,float(t.record.max_hp)))
    if not Vector2(r.last_probe).is_finite() or Vector2(r.last_probe).distance_to(car.global_position)>70.:
     r.last_safe=_safe_near(car,Vector2(r.last_safe));r.last_probe=car.global_position
 _update_prompt()
func _update_prompt()->void:
 prompt.hide();status.hide()
 if records.is_empty() and not world._is_lan_client():return
 var p:=world._get_local_player();var car:=nearby(p,130.)
 if not is_instance_valid(car) or not is_instance_valid(p) or p.is_dead or p.map_open:return
 var a:=action_for(p);var help:=action_for(p,true)
 if not a.is_empty() or not help.is_empty():
  var caption:=str(a.get("caption",""))
  if not help.is_empty():caption+=("\n" if not caption.is_empty() else "")+str(help.caption)
  prompt.text=caption;prompt.size=Vector2(220,36);prompt.global_position=car.global_position+Vector2(-110,32);prompt.show()
 var can_read:bool=p in car.riders or p.global_position.distance_to(car.global_position)<=REACH or _tier(car,"a",3) or _tier(car,"b",2)
 if can_read:
  status.text="САН. ТРАНСПОРТ · "+("%d%%"%car.medical_patient_hp if car.medical_patient>0 else "СВОБОДНО")
  if _tier(car,"a",3) or p in car.riders:status.text+=" · %d ПОРЦ."%car.medical_charges
  if _tier(car,"b",2):status.text+=" · %d/3"%car.riders.filter(func(q):return is_instance_valid(q)).size()
  status.size=Vector2(230,18);status.global_position=car.global_position+Vector2(-115,-82);status.show()
