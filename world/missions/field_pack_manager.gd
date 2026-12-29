extends Node2D
## Pure fictional game inventory. One mutable record per delivered pack;
## owner=0 means on the ground. Only authority changes ownership or stock.
const TYPES:Array[String]=["pack_supply","pack_medical","pack_repair","pack_survey","pack_courier","pack_screen"]
const REACH:=46.
const REPAIR_REACH:=67.
const REPAIR_REQUEST_SECONDS:=8.
const SURVEY_MANAGER=preload("res://world/missions/field_survey.gd")
var survey:RefCounted
const COURIER_MANAGER=preload("res://world/missions/field_courier.gd")
var courier:RefCounted
const SCREEN_MANAGER=preload("res://world/missions/field_screen.gd")
var screen:RefCounted
var world:MissionWorld
var packs:Dictionary={}
var sessions:Dictionary={}
var repair_requests:Dictionary={}
var repair_hint:Label
var art:Dictionary={}
var next_id:=1
var prompt:Label
var team_labels:Dictionary={}

func setup(w:MissionWorld)->void:
 world=w;y_sort_enabled=true;survey=SURVEY_MANAGER.new();survey.setup(self,w);courier=COURIER_MANAGER.new();courier.setup(self,w);screen=SCREEN_MANAGER.new();screen.setup(self,w)
 prompt=Label.new();prompt.z_index=9;prompt.mouse_filter=Control.MOUSE_FILTER_IGNORE
 prompt.add_theme_font_override("font",VietnamTheme.FONT_BOLD);prompt.add_theme_font_size_override("font_size",12)
 prompt.add_theme_color_override("font_color",Color("#d9d4a0"));prompt.add_theme_color_override("font_outline_color",Color("#141b11"));prompt.add_theme_constant_override("outline_size",4)
 prompt.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER;add_child(prompt);prompt.hide()

func is_pack(id:String)->bool:return id in TYPES
func _name(id:String)->String:return str({"pack_supply":"ТЫЛОВИК","pack_medical":"ШОВ","pack_repair":"КЛЁПКА","pack_survey":"ФАРА","pack_courier":"СВЯЗКА","pack_screen":"ЗАСЛОН"}.get(id,"РАНЕЦ"))
func _owned(slot:int)->int:
 for uid in packs:
  if int(packs[uid].owner)==slot:return int(uid)
 return 0
func _eligible(p:PlayerEntity,allow_cargo:bool=false)->bool:
 return not world._finished and world._rescue_claim_eligible(p) and (allow_cargo or not p.carrying_cargo) and not p.is_diving and not p.is_stunned() and not p.is_healing and not p.stratagem_input_active and not p.stratagem_holding and not p.operation_grenade_selected and p.brush_clear_timer<=0. and not p.is_fitting_backwear() and not is_instance_valid(p.network_mech)
func _context(p:PlayerEntity,allow_vehicle:bool=false,allow_cargo:bool=false)->bool:
 if not _eligible(p,allow_cargo):return false
 if world.field_terminal_enabled() and not world._nearest_field_terminal_offer(p,50.).is_empty():return false
 if not world._nearest_medical_search(p,36.).is_empty() or not world._nearest_archive_action(p,54.,true).is_empty() or not world._nearest_rescue_prepare(p,34.,true).is_empty() or not world._nearest_capture_prepare(p,42.,true).is_empty() or not world._nearest_dispatch_action(p,42.,true).is_empty():return false
 if world._medical_stock_eligible(p) and not world._nearest_medical_stock(p,36.).is_empty():return false
 if not world._nearest_rescue_target(p).is_empty() or world._escort_near_obstacle(p):return false
 if world.phase=="extraction" and world.extraction_state=="idle" and world._near_extraction_terminal(p):return false
 return not ((not allow_vehicle and (is_instance_valid(JeepM151.nearest_for(p)) or is_instance_valid(FurryMech.nearest_for(p)))) or is_instance_valid(world._nearest_trophy_for(p)))

func deliver(kind:String,pos:Vector2,mods:Dictionary)->int:
 if world._is_lan_client() or not is_pack(kind) or not pos.is_finite():return 0
 # If a marker landed against a prop, prefer the nearby reachable tile.
 if not world.is_spawn_pos_walkable(pos,12.):
  for i in 12:
   var candidate:=pos+Vector2.from_angle(TAU*i/12.)*28.
   if world.is_spawn_pos_walkable(candidate,12.):pos=candidate;break
 # Unclaimed empty packs may be discarded, never an unspent resource.
 for uid in packs.keys():
  if int(packs[uid].owner)==0 and int(packs[uid].charges)==0:packs.erase(uid)
 var uid:=next_id;next_id+=1
 var branch:=str(mods.get("branch_id","a"));var level:=clampi(int(mods.get("pack_level",0)),0,3)
 packs[uid]={"kind":kind,"owner":0,"pos":pos,"charges":1 if kind=="pack_courier" else (60+20*int(branch=="a" and level>=1) if kind=="pack_screen" else 3+int(branch=="a" and level>=1)),"level":level,"branch":branch,"cooldown":0.,"rebated":false}
 _sync_art();return uid

func _near_ground(p:PlayerEntity)->int:
 var best:=0;var dist:=REACH
 for uid in packs:
  var record:Dictionary=packs[uid]
  if int(record.owner)!=0:continue
  var d:=p.global_position.distance_to(Vector2(record.pos))
  if d<dist:dist=d;best=int(uid)
 return best

func _needs(p:PlayerEntity,kind:String,record:Dictionary)->bool:
 if not is_instance_valid(p) or p.is_dead or p.input_locked or p.airlift_active or p.is_healing or not p.visible:return false
 if kind=="pack_supply":return p.field_supply_available()
 if kind in ["pack_repair","pack_survey","pack_courier","pack_screen"]:return false
 return p.health<p.max_health-.01 or (str(record.branch)=="a" and int(record.level)>=3 and (p.is_burning() or p.is_poisoned()))

func _target(p:PlayerEntity,record:Dictionary)->PlayerEntity:
 var best:PlayerEntity;var d:=REACH
 for q in world.players:
  if q==p or not _needs(q,record.kind,record) or q.is_aiding_ally():continue
  if sessions.values().any(func(s):return int(s.target)==q.player_index):continue
  var distance:=p.global_position.distance_to(q.global_position)
  if distance<d:d=distance;best=q
 if is_instance_valid(best):return best
 return p if _needs(p,record.kind,record) else null

# Vehicle service is an abstract game-HP transaction. Never touches ammo,
# acceleration, steering, weapon handling, or real components.
func _is_service_vehicle(car:Variant)->bool:
 return is_instance_valid(car) and (car is JeepM151 or car is FurryMech)
func _repairable(car:Variant,p:PlayerEntity)->bool:
 if not _is_service_vehicle(car) or car.is_dead or car.is_queued_for_deletion() or not is_instance_valid(p):return false
 if (car is JeepM151 and p in car.riders) or car.driver==p:return false
 return car.health<car.max_health-.01 and car.velocity.length()<3. and car.global_position.distance_to(p.global_position)<=REPAIR_REACH
func _near_repair(p:PlayerEntity)->CharacterBody2D:
 if not is_instance_valid(p):return null
 var best:CharacterBody2D;var distance:=REPAIR_REACH+1.
 for car in get_tree().get_nodes_in_group("vehicles"):
  if not _repairable(car,p):continue
  var d:float=p.global_position.distance_to(car.global_position)
  if d<distance:distance=d;best=car
 return best
func _driver_slot(car:Variant)->int:
 return car.driver.player_index if _is_service_vehicle(car) and is_instance_valid(car.driver) and not car.driver.is_dead else 0
func _request_for_driver(slot:int)->int:
 for helper in repair_requests:
  if int(repair_requests[helper].driver)==slot:return int(helper)
 return 0
func _repair_busy(car:Variant)->bool:
 for s in sessions.values():
  if s.get("vehicle")==car or (s.has("pos") and Vector2(s.pos).distance_to(car.global_position)<8.):return true
 for r in repair_requests.values():
  if r.get("vehicle")==car or Vector2(r.pos).distance_to(car.global_position)<8.:return true
 return false
func _repair_pose(p:PlayerEntity,point:Vector2,progress:float)->void:
 if not is_instance_valid(p):return
 var direction:=p.global_position.direction_to(point)
 if direction.length_squared()<.01:direction=p.facing_direction
 p.set_meta("ally_aid_active",true);p.set_meta("ally_aid_direction",direction);p.set_meta("ally_aid_progress",clampf(progress,0.,1.))
func _can_service(p:PlayerEntity,car:Variant,id:int,driver:int)->bool:
 if not _eligible(p) or not _repairable(car,p) or not packs.has(id) or _driver_slot(car)!=driver:return false
 var r:Dictionary=packs[id]
 return int(r.owner)==p.player_index and r.kind=="pack_repair" and int(r.charges)>0 and float(r.cooldown)<=0.
func _begin_service(p:PlayerEntity,car:Variant,id:int,driver:int)->bool:
 if not _can_service(p,car,id,driver) or p.is_aiding_ally():return false
 var r:Dictionary=packs[id];var duration:=2.2 if driver>0 else 3.2
 if r.branch=="b" and int(r.level)>=1:duration*=.75
 if driver>0 and "crew_vehicle" in world.squad_support_ids:duration*=.85
 if driver>0:duration*=world.take_shared_focus(p,world._get_player_by_index(driver))
 sessions[p.player_index]={"id":id,"target":0,"vehicle":car,"driver":driver,"pos":car.global_position,"remaining":duration,"duration":duration,"origin":p.global_position,"hp":p.health}
 _repair_pose(p,car.global_position,0.);return true
func _approve_service(driver:PlayerEntity)->bool:
 if world._is_lan_client() or not is_instance_valid(driver) or driver.is_dead or driver.map_open:return false
 var slot:=_request_for_driver(driver.player_index)
 if slot<=0:return false
 var r:Dictionary=repair_requests[slot];repair_requests.erase(slot)
 var helper:=world._get_player_by_index(slot);var car:Variant=r.get("vehicle")
 if not is_instance_valid(car) or car.driver!=driver:return false
 return _begin_service(helper,car,int(r.id),driver.player_index)
func _ask_service(p:PlayerEntity,car:Variant,id:int)->bool:
 if _repair_busy(car) or not _can_service(p,car,id,_driver_slot(car)):return false
 var slot:=_driver_slot(car)
 if slot==0:return _begin_service(p,car,id,0)
 if _request_for_driver(slot)>0:return false
 repair_requests[p.player_index]={"id":id,"vehicle":car,"driver":slot,"pos":car.global_position,"ttl":REPAIR_REQUEST_SECONDS}
 world._notify("КЛЁПКА · ЗАПРОС ЭКИПАЖУ");return true
func try_refill_repair(p:PlayerEntity)->bool:
 if world._is_lan_client() or not is_instance_valid(p) or p.is_dead:return false
 var id:=_owned(p.player_index)
 if id<=0:return false
 var r:Dictionary=packs[id]
 if r.kind!="pack_repair" or r.branch!="a" or int(r.level)<3 or int(r.charges)!=0:return false
 r.charges=1;world._notify("КЛЁПКА · +1 ПОРЦИЯ ИЗ ПОДСУМКА");return true

func action_for(p:PlayerEntity,drop:bool=false)->Dictionary:
 if not is_instance_valid(p) or (packs.is_empty() and sessions.is_empty()):return {}
 var slot:=p.player_index
 if sessions.has(slot):return {"action":"cancel","pos":p.global_position,"caption":"[E] ОТМЕНА"}
 var held:=_owned(slot)
 var request:=_request_for_driver(slot)
 if drop and request>0:return {"action":"approve","pos":p.global_position}
 if held>0 and packs[held].kind=="pack_courier" and (drop or p.carrying_cargo or int(packs[held].charges)==0):
  var courier_action:Dictionary=courier.action_for(p,held,drop)
  if not courier_action.is_empty():return courier_action
 if repair_requests.has(slot):return {"action":"cancel_request","pos":p.global_position,"caption":"ОЖИДАНИЕ · [E] ОТМЕНА"}
 if drop:return {"action":"drop","id":held} if held>0 and _eligible(p) else {}
 var surveying:Dictionary=survey.action_for(p) if not survey.pending.is_empty() else {}
 if not surveying.is_empty():return surveying
 var fixing:bool=held>0 and packs[held].kind=="pack_repair"
 var near:=_near_ground(p)
 var near_repair:bool=near>0 and packs[near].kind=="pack_repair"
 if not _context(p,fixing or near_repair) or p.is_aiding_ally():return {}
 if near>0:
  var rec:Dictionary=packs[near]
  return {"action":"take","id":near,"pos":rec.pos,"caption":("[E] СВЯЗКА · РАНЕЦ" if rec.kind=="pack_courier" else "[E] ЗАСЛОН · %d"%rec.charges if rec.kind=="pack_screen" else "[E] %s · %d ПОРЦ."%[_name(rec.kind),rec.charges])}
 var screen_action:Dictionary=screen.action_for(p,held)
 if not screen_action.is_empty():return screen_action
 if held<=0:return {}
 var rec:Dictionary=packs[held]
 if fixing:
  var car:=_near_repair(p)
  if is_instance_valid(car) and int(rec.charges)>0 and float(rec.cooldown)<=0. and not _repair_busy(car):
   return {"action":"repair","id":held,"vehicle":car,"pos":car.global_position,"caption":"[E] КЛЁПКА · %d · %s"%[rec.charges,"ЗАПРОС" if _driver_slot(car)>0 else "ПОМОЩЬ"]}
  return {"action":"none","pos":p.global_position,"caption":"КЛЁПКА · %d · [SHIFT+E] СНЯТЬ"%rec.charges}
 if rec.kind=="pack_courier":return courier.action_for(p,held)
 if rec.kind=="pack_survey":
  if int(rec.charges)>0 and float(rec.cooldown)<=0.:return {"action":"survey_start","id":held,"pos":p.global_position,"caption":"[E] ФАРА · %d · ПОИСК"%rec.charges}
  return {"action":"none","pos":p.global_position,"caption":"ФАРА · %d · [SHIFT+E] СНЯТЬ"%rec.charges}
 var target:=_target(p,rec)
 if int(rec.charges)<=0 or not is_instance_valid(target) or float(rec.cooldown)>0.:
  return {"action":"none","pos":p.global_position,"caption":"%s · %d · [SHIFT+E] СНЯТЬ"%[_name(rec.kind),rec.charges]}
 return {"action":"use","id":held,"target":target.player_index,"pos":target.global_position,"caption":"[E] %s · %d · %s"%[_name(rec.kind),rec.charges,"СЕБЕ" if target==p else target.player_name]}

func interact(p:PlayerEntity,drop:bool=false)->bool:
 if world._is_lan_client() or not is_instance_valid(p):return false
 var a:=action_for(p,drop)
 var slot:=p.player_index
 match str(a.get("action","")):
  "screen_on","screen_off","screen_join","screen_leave":return screen.interact(p,a)
  "courier_load":return courier.load_document(p,int(a.id))
  "courier_transfer":return courier.begin_transfer(p,int(a.id),int(a.target))
  "courier_confirm_drop":return courier.confirm_drop(p)
  "survey_start":return survey.start(p,int(a.id))
  "survey_confirm":return survey.begin_confirm(p,int(a.owner))
  "survey_cancel":survey.cancel_owner(slot);return true
  "approve":return _approve_service(p)
  "cancel_request":repair_requests.erase(slot);return true
  "repair":return _ask_service(p,a.vehicle,int(a.id))
  "cancel":_end(slot,false);return true
  "drop":drop_for(p);return true
  "take":
   drop_for(p)
   var rec:Dictionary=packs[int(a.id)]
   rec.owner=slot;rec.pos=p.global_position
   world._equip_operation_backwear(p,rec.kind)
   # A confirmed take starts the cosmetic gesture even for the host's
   # remote-controlled actor. The timestamp is local presentation state.
   _mark_fit(p,true)
   _sync_art();return true
  "use":
   var rec:Dictionary=packs[int(a.id)];var q:=world._get_player_by_index(int(a.target))
   if not _needs(q,rec.kind,rec):return false
   var ally:=q!=p;var duration:=.9 if rec.kind=="pack_supply" else 1.25
   if not ally:duration*=1.5
   var lvl:=int(rec.level);var branch:=str(rec.branch)
   if branch=="a" and lvl>=2:duration*=.8
   if branch=="b" and lvl>=1 and ally:duration*=.75
   if branch=="b" and lvl>=2 and rec.kind=="pack_medical" and ally:duration*=.85
   if ally:duration*=world.take_shared_focus(p,q)
   sessions[slot]={"id":int(a.id),"target":q.player_index,"remaining":duration,"duration":duration,"origin":p.global_position,"hp":p.health}
   world._update_ally_aid_pose(p,q,0.);return true
 return false

func drop_for(p:PlayerEntity)->void:
 if not is_instance_valid(p) or world._is_lan_client():return
 var slot:=p.player_index;_end(slot,false);survey.cancel_slot(slot);repair_requests.erase(slot)
 for helper in repair_requests.keys():
  if int(repair_requests[helper].driver)==slot:repair_requests.erase(helper)
 var uid:=_owned(slot)
 screen.release_for(p,uid)
 if uid==0:return
 if packs[uid].kind=="pack_courier":courier.release_for(p,uid)
 var rec:Dictionary=packs[uid];rec.owner=0;rec.pos=p.global_position
 if is_pack(str(p.get_meta("operation_backwear",""))):
  world._equip_operation_backwear(p,"");_mark_fit(p,false)
 _sync_art()

func _end(slot:int,complete:bool)->void:
 if not sessions.has(slot):return
 var s:Dictionary=sessions[slot];sessions.erase(slot)
 var p:=world._get_player_by_index(slot);var q:=world._get_player_by_index(int(s.target))
 world._clear_ally_aid_pose(p)
 if s.has("courier_transfer"):
  courier.finish_transfer(p,q,s,complete);return
 if s.has("survey_owner"):
  survey.end_confirm(slot,s,complete);return
 if not complete or world._is_lan_client() or not packs.has(int(s.id)):return
 var rec:Dictionary=packs[int(s.id)]
 if int(rec.owner)!=slot or int(rec.charges)<=0:return
 if rec.kind=="pack_repair":
  var car:Variant=s.get("vehicle")
  if not _can_service(p,car,int(s.id),int(s.driver)):return
  car.health=minf(car.max_health,car.health+car.max_health*(.32 if rec.branch=="a" and int(rec.level)>=2 else .25))
  if car is JeepM151:car._bar.queue_redraw()
  else:car.queue_redraw()
  rec.charges=int(rec.charges)-1
  if int(s.driver)>0 and rec.branch=="b" and int(rec.level)>=3 and not bool(rec.rebated):rec.rebated=true;rec.charges=int(rec.charges)+1
  rec.cooldown=.75;world._notify("КЛЁПКА · ТРАНСПОРТ · %d"%rec.charges)
  if int(s.driver)>0:world.grant_shared_focus(p,world._get_player_by_index(int(s.driver)),"repair")
  return
 if not _needs(q,rec.kind,rec):return
 var used:=false
 if rec.kind=="pack_supply":used=bool(q.apply_field_supply().get("applied",false))
 else:
  q.health=q.max_health
  if str(rec.branch)=="a" and int(rec.level)>=3:
   if q.is_burning():q.clear_status(DamageSystem.STATUS_BURN)
   elif q.is_poisoned():q.clear_status(DamageSystem.STATUS_POISON)
  q.health_changed.emit(q.health,q.max_health);used=true
 if not used:return
 rec.charges=int(rec.charges)-1
 # A single bonus portion per delivered pack, never repeated endlessly.
 if rec.kind=="pack_supply" and p!=q and rec.branch=="b" and int(rec.level)>=3 and not bool(rec.rebated):rec.rebated=true;rec.charges=int(rec.charges)+1
 rec.cooldown=.35 if rec.branch=="b" and int(rec.level)>=2 else .75
 world._notify("%s · %s → %s · %d"%[_name(rec.kind),p.player_name,q.player_name,rec.charges])
 if p!=q:world.grant_shared_focus(p,q,"supply" if rec.kind=="pack_supply" else "aid")

func tick(dt:float)->void:
 if not world._is_lan_client():
  for rec in packs.values():rec.cooldown=maxf(0.,float(rec.cooldown)-dt)
  for slot in repair_requests.keys():
   var r:Dictionary=repair_requests[slot];r.ttl=maxf(0.,float(r.ttl)-dt)
   var p:=world._get_player_by_index(int(slot));var car:Variant=r.get("vehicle")
   if float(r.ttl)<=0. or not _can_service(p,car,int(r.id),int(r.driver)):repair_requests.erase(slot)
  for slot in sessions.keys():
   var s:Dictionary=sessions[slot];var p:=world._get_player_by_index(int(slot));var q:=world._get_player_by_index(int(s.target))
   if s.has("courier_transfer"):
    if not courier.valid_transfer(p,q,s):_end(int(slot),false);continue
    s.remaining=maxf(0.,float(s.remaining)-dt);world._update_ally_aid_pose(p,q,1.-float(s.remaining)/float(s.duration))
    if float(s.remaining)<=0.:_end(int(slot),true)
    continue
   if s.has("survey_owner"):
    if not survey.valid_confirm(p,s):_end(int(slot),false);continue
    s.remaining=maxf(0.,float(s.remaining)-dt);_repair_pose(p,s.pos,1.-float(s.remaining)/float(s.duration))
    if float(s.remaining)<=0.:_end(int(slot),true)
    continue
   if s.has("vehicle"):
    var car:Variant=s.get("vehicle")
    if not _can_service(p,car,int(s.id),int(s.driver)) or p.health<float(s.hp)-.01 or p.global_position.distance_to(Vector2(s.origin))>13. or car.global_position.distance_to(Vector2(s.pos))>8.:
     _end(int(slot),false);continue
    s.remaining=maxf(0.,float(s.remaining)-dt);_repair_pose(p,car.global_position,1.-float(s.remaining)/float(s.duration))
    if float(s.remaining)<=0.:_end(int(slot),true)
    continue
   if not _eligible(p) or not is_instance_valid(q) or not packs.has(int(s.id)) or int(packs[int(s.id)].owner)!=int(slot) or not _needs(q,packs[int(s.id)].kind,packs[int(s.id)]) or p.health<float(s.hp)-.01 or p.global_position.distance_to(Vector2(s.origin))>13. or p.global_position.distance_to(q.global_position)>REACH+5.:
    _end(int(slot),false);continue
   s.remaining=maxf(0.,float(s.remaining)-dt);world._update_ally_aid_pose(p,q,1.-float(s.remaining)/float(s.duration))
   if float(s.remaining)<=0.:_end(int(slot),true)
 survey.tick(dt)
 courier.tick(dt)
 _update_prompt()
 _update_team_labels()
 screen.tick()

func _update_prompt()->void:
 prompt.hide()
 var p:=world._get_local_player()
 if not is_instance_valid(p):return
 var request:=_request_for_driver(p.player_index)
 if request>0 and not p.map_open and not p.is_dead:
  prompt.text="[SHIFT+E] СОГЛАСОВАТЬ · [E] ВЫЙТИ";prompt.size=Vector2(280,20);prompt.global_position=p.global_position+Vector2(-140,-65);prompt.show();return
 var a:=action_for(p)
 if a.is_empty():return
 if not sessions.has(p.player_index) and str(a.get("action",""))!="repair" and is_instance_valid(world.field_crossings) and not world.field_crossings.action_for(p).is_empty():return
 if not sessions.has(p.player_index) and str(a.get("action",""))!="repair" and is_instance_valid(world.field_signal_mists) and not world.field_signal_mists.action_for(p).is_empty():return
 if not sessions.has(p.player_index) and str(a.get("action",""))!="repair" and is_instance_valid(world.field_relays) and not world.field_relays.action_for(p).is_empty():return
 if not sessions.has(p.player_index) and str(a.get("action",""))!="repair" and is_instance_valid(world.field_stretchers) and not world.field_stretchers.action_for(p).is_empty():return
 if not sessions.has(p.player_index) and str(a.get("action",""))!="repair" and is_instance_valid(world.field_devices) and not world.field_devices.action_for(p).is_empty():return
 var caption:=str(a.get("caption",""))
 if sessions.has(p.player_index):
  var s:Dictionary=sessions[p.player_index];caption=("СВЕРКА · %d%% · [E] ОТМЕНА" if s.has("survey_owner") else "ОБСЛУЖИВАНИЕ · %d%% · [E] ОТМЕНА" if s.has("pos") else "ПЕРЕДАЧА · %d%% · [E] ОТМЕНА")%roundi(100.*(1.-float(s.remaining)/float(s.duration)))
 prompt.text=caption;prompt.size=Vector2(280,20);prompt.global_position=Vector2(a.get("pos",p.global_position))+Vector2(-140,11 if str(a.action)=="none" else -65 if str(a.action)!="take" else -38);prompt.show()

# Tier-three assistance is visible to nearby squadmates only. No hidden
# enemies, no permanent HUD overlays, no per-frame node allocation.
func _update_team_labels()->void:
 var local:=world._get_local_player()
 for label in team_labels.values():label.hide()
 if is_instance_valid(repair_hint):repair_hint.hide()
 if not is_instance_valid(local) or local.is_dead or local.map_open:return
 var rid:=_owned(local.player_index)
 if rid>0 and packs[rid].kind=="pack_courier":courier.team_hint(local)
 if rid>0 and packs[rid].kind=="pack_repair" and packs[rid].branch=="b" and int(packs[rid].level)>=2:
  var nearest:CharacterBody2D;var dist:=140.
  for car in get_tree().get_nodes_in_group("vehicles"):
   if not _is_service_vehicle(car) or car.is_dead or car.health>=car.max_health-.01:continue
   var d:float=local.global_position.distance_to(car.global_position)
   if d<dist:dist=d;nearest=car
  if is_instance_valid(nearest):
   if not is_instance_valid(repair_hint):
    repair_hint=Label.new();repair_hint.z_index=9;repair_hint.mouse_filter=Control.MOUSE_FILTER_IGNORE;repair_hint.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER;repair_hint.add_theme_font_override("font",VietnamTheme.FONT_BOLD);repair_hint.add_theme_font_size_override("font_size",10);repair_hint.add_theme_color_override("font_color",Color("#d9d4a0"));repair_hint.add_theme_color_override("font_outline_color",Color("#141b11"));repair_hint.add_theme_constant_override("outline_size",3);add_child(repair_hint)
   repair_hint.text=("РЫСЬ · %d%%" if nearest is FurryMech else "ТРАНСПОРТ · %d%%")%roundi(nearest.health/maxf(1.,nearest.max_health)*100.);repair_hint.size=Vector2(130,16);repair_hint.global_position=nearest.global_position+Vector2(-65,-85);repair_hint.show()
 for uid in packs:
  var record:Dictionary=packs[uid]
  if int(record.owner)<=0 or int(record.level)<3:continue
  var carrier:=world._get_player_by_index(int(record.owner))
  if not is_instance_valid(carrier) or carrier.is_dead or carrier.global_position.distance_to(local.global_position)>160.:continue
  if record.kind=="pack_supply" and record.branch=="a" and carrier!=local:
   _team_label(carrier,"ТЫЛ · %d"%record.charges)
  elif record.kind=="pack_medical" and record.branch=="b" and int(record.charges)>0:
   for q in world.players:
    if is_instance_valid(q) and q!=carrier and q.visible and not q.is_dead and q.health<q.max_health-.01 and q.global_position.distance_to(carrier.global_position)<140. and q.global_position.distance_to(local.global_position)<160.:
     _team_label(q,"НУЖНА ПОМОЩЬ")

func _team_label(p:PlayerEntity,caption:String)->void:
 var key:=p.player_index
 if not team_labels.has(key):
  var label:=Label.new();label.z_index=9;label.mouse_filter=Control.MOUSE_FILTER_IGNORE
  label.add_theme_font_override("font",VietnamTheme.FONT_BOLD);label.add_theme_font_size_override("font_size",10)
  label.add_theme_color_override("font_color",Color("#d9d4a0"));label.add_theme_color_override("font_outline_color",Color("#141b11"));label.add_theme_constant_override("outline_size",3)
  label.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER;add_child(label);team_labels[key]=label
 var label:Label=team_labels[key];label.text=caption;label.size=Vector2(130,16);label.global_position=p.global_position+Vector2(-65,-82);label.show()

func _sync_art()->void:
 for uid in art.keys():
  if not packs.has(uid) or int(packs[uid].owner)>0:
   if is_instance_valid(art[uid]):art[uid].queue_free()
   art.erase(uid)
 for uid in packs:
  var rec:Dictionary=packs[uid]
  if int(rec.owner)>0:continue
  if not art.has(uid):
   var root:=Node2D.new();root.name="FieldPackGround_%d"%uid;add_child(root)
   var sprite:=Sprite2D.new();sprite.texture=StratagemData.load_field_art(rec.kind);sprite.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS;sprite.scale=Vector2.ONE*.28;sprite.position.y=-7.
   root.add_child(sprite);GameGroundShadow.attach(root,sprite,"supplies",-2);art[uid]=root
  art[uid].global_position=Vector2(rec.pos)

# Snapshot is a complete compact list of field items, plus active transfer poses.
func pack_state()->PackedFloat32Array:
 var wire:=PackedFloat32Array()
 for uid in packs:
  var r:Dictionary=packs[uid];wire.append_array(PackedFloat32Array([uid,TYPES.find(r.kind),r.owner,r.pos.x,r.pos.y,r.charges,r.level,int(r.branch=="b"),r.cooldown]))
 return wire
func session_state()->PackedFloat32Array:
 var wire:=PackedFloat32Array()
 for slot in sessions:
  var r:Dictionary=sessions[slot];var pos:Vector2=r.get("pos",Vector2.ZERO);wire.append_array(PackedFloat32Array([slot,r.id,r.target,r.remaining,r.duration,2 if r.has("survey_owner") else int(r.has("pos")),pos.x,pos.y]))
 return wire
func request_state()->PackedFloat32Array:
 var wire:=PackedFloat32Array()
 for slot in repair_requests:
  var r:Dictionary=repair_requests[slot];wire.append_array(PackedFloat32Array([slot,r.id,r.driver,r.ttl,r.pos.x,r.pos.y]))
 return wire
func _mark_fit(p:PlayerEntity,animate:bool)->void:
 p.set_meta("operation_backwear_animate",animate)
 if animate:p.set_meta("operation_backwear_fit_at_ms",Time.get_ticks_msec())
 elif p.has_meta("operation_backwear_fit_at_ms"):p.remove_meta("operation_backwear_fit_at_ms")

func apply_state(wire:PackedFloat32Array,poses:PackedFloat32Array,requests:PackedFloat32Array=PackedFloat32Array(),surveys:PackedFloat32Array=PackedFloat32Array(),memories:PackedFloat32Array=PackedFloat32Array(),screens:PackedInt32Array=PackedInt32Array())->void:
 if not world._is_lan_client() or wire.size()%9!=0 or poses.size()%8!=0 or requests.size()%6!=0:return
 repair_requests.clear()
 for i in range(0,requests.size(),6):repair_requests[int(requests[i])]={"id":int(requests[i+1]),"driver":int(requests[i+2]),"ttl":requests[i+3],"pos":Vector2(requests[i+4],requests[i+5])}
 # Only a previously observed ground record becoming owned is a new
 # pickup on a replica. A first/late snapshot already wearing the item
 # restores the fitted drawing without playing the past gesture.
 var previous_owners:Dictionary={}
 for uid in packs:previous_owners[uid]=int(packs[uid].owner)
 packs.clear()
 for i in range(0,wire.size(),9):
  var kind:=int(wire[i+1])
  if kind<0 or kind>=TYPES.size():continue
  packs[int(wire[i])]={"kind":TYPES[kind],"owner":int(wire[i+2]),"pos":Vector2(wire[i+3],wire[i+4]),"charges":int(wire[i+5]),"level":int(wire[i+6]),"branch":"b" if int(wire[i+7]) else "a","cooldown":wire[i+8]}
 for p in world.players:
  if not is_instance_valid(p):continue
  var id:=_owned(p.player_index);var old:=str(p.get_meta("operation_backwear",""))
  if id>0:
   var picked:bool=previous_owners.get(id,-1)==0 and not p.is_dead and not p.airlift_active
   if old!=str(packs[id].kind) or picked:
    p.set_meta("operation_backwear",packs[id].kind)
    _mark_fit(p,picked)
  elif is_pack(old):
   p.set_meta("operation_backwear","");_mark_fit(p,false)
 var next:Dictionary={}
 for i in range(0,poses.size(),8):
  var slot:=int(poses[i]);var p:=world._get_player_by_index(slot);var q:=world._get_player_by_index(int(poses[i+2]))
  var mode:=int(poses[i+5]);var repair:=mode>0
  if not is_instance_valid(p) or (not repair and not is_instance_valid(q)):continue
  next[slot]={"id":int(poses[i+1]),"target":int(poses[i+2]),"remaining":poses[i+3],"duration":poses[i+4]}
  if repair:
   var pos:=Vector2(poses[i+6],poses[i+7]);next[slot].pos=pos
   if mode==2:next[slot].survey_owner=0
   _repair_pose(p,pos,1.-poses[i+3]/maxf(.01,poses[i+4]))
  else:world._update_ally_aid_pose(p,q,1.-poses[i+3]/maxf(.01,poses[i+4]))
 for slot in sessions:
  if not next.has(slot):world._clear_ally_aid_pose(world._get_player_by_index(int(slot)))
 sessions=next;_sync_art();survey.apply_state(surveys,memories);courier.sync_speed();screen.apply_state(screens)
