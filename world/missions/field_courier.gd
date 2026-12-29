extends RefCounted
# Additional slot for a revealed search document or actual weather diary.
# The same mission object is carried, passed or delivered.
# No inventory copy, no new reward, and no shell/weapon cargo.
const REACH:=42.
const DROP_GUARD:=2.5
var manager:Node2D
var world:MissionWorld
var links:Dictionary={}
var drop_guard:Dictionary={}
func setup(m:Node2D,w:MissionWorld)->void:manager=m;world=w
func _tier(r:Dictionary,b:String,n:int)->bool:return str(r.get("branch",""))==b and int(r.get("level",0))>=n
func _record(id:int)->Dictionary:return manager.packs.get(id,{})
func _is_owned(p:PlayerEntity,id:int)->bool:
 var r:=_record(id)
 return is_instance_valid(p) and not r.is_empty() and r.kind=="pack_courier" and int(r.owner)==p.player_index
func _context(p:PlayerEntity)->bool:
 return is_instance_valid(p) and not p.carrying_shell and not p.is_aiding_ally() and manager._context(p,false,true)
func _free_recipient(q:PlayerEntity,p:PlayerEntity)->bool:
 if not is_instance_valid(q) or q==p or q.is_dead or q.is_aiding_ally() or q.carrying_cargo or q.input_locked or q.airlift_active or q.map_open or q.is_diving or q.is_healing or q.stratagem_holding or q.stratagem_input_active or not q.visible or is_instance_valid(q.network_mech):return false
 if is_instance_valid(JeepM151.nearest_for(q)) and q in JeepM151.nearest_for(q).riders:return false
 if manager.sessions.has(q.player_index):return false
 return not manager.sessions.values().any(func(s):return int(s.get("target",0))==q.player_index and int(s.get("id",0))!=manager._owned(p.player_index))
func _recipient(p:PlayerEntity,reach:float=REACH)->PlayerEntity:
 var best:PlayerEntity;var d:=reach
 for q in world.players:
  if not _free_recipient(q,p):continue
  var dist:=p.global_position.distance_to(q.global_position)
  if dist<d:d=dist;best=q
 return best
func _nearest_document(p:PlayerEntity)->Dictionary:
 var nearest:Dictionary={};var best:=REACH
 if world._is_lan_client():
  for n in world._get_network_props():
   if not is_instance_valid(n) or not n is Sprite2D or n.is_queued_for_deletion() or not n.visible or not bool(n.get_meta("courier_candidate",false)):continue
   var d:=p.global_position.distance_to(n.global_position)
   if d<best:best=d;nearest={"box":n}
 else:
  for task in world.objectives:
   if task.mode!="search" or task.done or task.failed or task.stage<task.route.size():continue
   for item in task.cargo:
    var box:Variant=item.get("box")
    if not is_instance_valid(box) or box.is_queued_for_deletion() or not box.visible or not bool(item.get("revealed",false)) or is_instance_valid(item.get("carrier")) or item.get("ignore_until_exit")==p:continue
    var dist:float=p.global_position.distance_to(box.global_position)
    if dist<best:best=dist;nearest={"task":task,"item":item,"box":box}
 for job in world.side_jobs:
  if job.id!="side_sam" or not job.courier_candidate(p):continue
  var dist:float=p.global_position.distance_to(job.book_pos)
  if dist<best:best=dist;nearest={"job":job,"box":job.book}
 return nearest
func action_for(p:PlayerEntity,id:int,shift:bool=false)->Dictionary:
 if not _is_owned(p,id):return {}
 var r:=_record(id)
 if shift:
  if not manager._eligible(p,true) or p.is_aiding_ally():return {}
  if int(r.charges)==0 and _tier(r,"a",2) and float(drop_guard.get(p.player_index,0.))<=0.:
   return {"action":"courier_confirm_drop","id":id,"pos":p.global_position,"caption":"[SHIFT+E] ПОДТВЕРДИТЬ СНЯТИЕ"}
  return {"action":"drop","id":id,"pos":p.global_position}
 if not _context(p):return {}
 if float(r.cooldown)>0.:return {"action":"none","pos":p.global_position,"caption":"СВЯЗКА · %d/1"%int(int(r.charges)==0)}
 if int(r.charges)>0 and p.carrying_cargo:
  var nearest:=_nearest_document(p)
  if not nearest.is_empty():return {"action":"courier_load","id":id,"pos":nearest.box.global_position,"caption":"[E] УПАКОВАТЬ ЖУРНАЛ" if nearest.has("job") else "[E] УПАКОВАТЬ ДОКУМЕНТ"}
 elif int(r.charges)==0:
  var q:=_recipient(p)
  if is_instance_valid(q):return {"action":"courier_transfer","id":id,"target":q.player_index,"pos":q.global_position,"caption":"[E] ПЕРЕДАТЬ · "+q.player_name}
 return {"action":"none","pos":p.global_position,"caption":"СВЯЗКА · %d/1 · [SHIFT+E] СНЯТЬ"%int(int(r.charges)==0)}
func load_document(p:PlayerEntity,id:int)->bool:
 if world._is_lan_client() or not _is_owned(p,id) or not _context(p) or not p.carrying_cargo or links.has(id):return false
 var r:=_record(id)
 if int(r.charges)<=0 or float(r.cooldown)>0.:return false
 var n:=_nearest_document(p)
 if n.is_empty():return false
 if n.has("job"):
  if not n.job.pack_for_courier(p,id):return false
  links[id]={"job":n.job,"box":n.box}
 elif n.has("item"):
  var item:Dictionary=n.item;var box:Sprite2D=n.box
  item.carrier=p;item.courier_slot=id;item["last_cargo_pos"]=box.global_position;item["last_carrier_pos"]=p.global_position;item.erase("ignore_until_exit")
  box.hide()
  links[id]={"task":n.task,"item":item,"box":box}
 else:return false
 r.charges=0;drop_guard.erase(p.player_index);sync_speed()
 p.play_action_sound("CLICK.wav",240.,.5);world._notify("СВЯЗКА · ДОКУМЕНТ УПАКОВАН")
 return true
func _link_valid(id:int)->bool:
 if not links.has(id) or not manager.packs.has(id):return false
 var link:Dictionary=links[id];var r:Dictionary=manager.packs[id]
 if link.has("job"):
  var job:Variant=link.job
  return is_instance_valid(job) and not job.done and job.stage==1 and job.courier_id==id and is_instance_valid(job.carrier) and not job.carrier.is_dead and world.rescue_owner(int(r.owner),job.carrier.get_instance_id())==job.carrier and job.book==link.box and is_instance_valid(link.box) and not link.box.is_queued_for_deletion()
 var task:Variant=link.task;var box:Variant=link.box
 if not is_instance_valid(task) or task.done or task.failed or not is_instance_valid(box) or box.is_queued_for_deletion():return false
 var item:Dictionary=link.item
 return int(item.get("courier_slot",0))==id and is_instance_valid(item.get("carrier")) and int(item.carrier.player_index)==int(r.owner) and task.cargo.any(func(c):return is_same(c,item))
func owns_item(id:int,item:Dictionary,carrier:PlayerEntity)->bool:
 return _link_valid(id) and is_instance_valid(carrier) and links[id].has("item") and is_same(links[id].item,item) and _is_owned(carrier,id)
func delivery_bonus(id:int)->float:return 12. if _tier(_record(id),"a",3) else 0.
func _clear_link(id:int)->void:
 links.erase(id)
 if manager.packs.has(id):
  var r:Dictionary=manager.packs[id];r.charges=1;r.cooldown=.35 if _tier(r,"b",3) else .75;drop_guard.erase(int(r.owner))
 sync_speed()
func clear_item(id:int,item:Dictionary)->void:
 if links.has(id) and links[id].has("item") and is_same(links[id].item,item):_clear_link(id)
 item.erase("courier_slot")
func owns_diary(id:int,job:RefCounted,p:PlayerEntity)->bool:
 return _link_valid(id) and links[id].get("job")==job and job.carrier==p and _is_owned(p,id)
func clear_diary(id:int,job:RefCounted)->void:
 if links.has(id) and links[id].get("job")==job:_clear_link(id)
 if is_instance_valid(job) and job.courier_id==id:job.courier_id=0
func release_for(p:PlayerEntity,id:int)->void:
 if not links.has(id):return
 var link:Dictionary=links[id]
 if link.has("job"):
  var job:Variant=link.job
  if is_instance_valid(job):job.release_courier(id,p)
  else:_clear_link(id)
  return
 var task:Variant=link.task;var item:Dictionary=link.item;var box:Variant=link.box
 if is_instance_valid(task) and is_instance_valid(box) and not box.is_queued_for_deletion() and not task.done and not task.failed and task.cargo.any(func(c):return is_same(c,item)):
  var point:Vector2=p.global_position if is_instance_valid(p) else Vector2(item.get("last_carrier_pos",item.get("last_cargo_pos",box.global_position)))
  task._release_cargo(item,point)
  if is_instance_valid(p):item.ignore_until_exit=p
 else:clear_item(id,item)
func confirm_drop(p:PlayerEntity)->bool:
 drop_guard[p.player_index]=DROP_GUARD
 world._notify("СВЯЗКА · ЗАГРУЖЕНА · SHIFT+E ЕЩЁ РАЗ ДЛЯ СНЯТИЯ")
 return true
func begin_transfer(p:PlayerEntity,id:int,target:int)->bool:
 if world._is_lan_client() or not _context(p) or not _is_owned(p,id) or not _link_valid(id):return false
 var q:=world._get_player_by_index(target);var r:=_record(id)
 if not _free_recipient(q,p) or p.global_position.distance_to(q.global_position)>REACH or float(r.cooldown)>0.:return false
 var duration:=.9 if _tier(r,"b",1) else 1.2
 duration*=world.take_shared_focus(p,q)
 manager.sessions[p.player_index]={"id":id,"target":target,"courier_transfer":true,"origin":p.global_position,"hp":p.health,"remaining":duration,"duration":duration,"target_identity":q.get_instance_id()}
 world._update_ally_aid_pose(p,q,0.)
 return true
func valid_transfer(p:PlayerEntity,q:PlayerEntity,s:Dictionary)->bool:
 return is_instance_valid(p) and manager._eligible(p,true) and not p.carrying_shell and _is_owned(p,int(s.id)) and _link_valid(int(s.id)) and _free_recipient(q,p) and q.get_instance_id()==int(s.target_identity) and p.global_position.distance_to(Vector2(s.origin))<=13. and p.global_position.distance_to(q.global_position)<=REACH+5. and p.health>=float(s.hp)-.01
func finish_transfer(p:PlayerEntity,q:PlayerEntity,s:Dictionary,complete:bool)->void:
 if not complete or world._is_lan_client() or not valid_transfer(p,q,s):return
 var id:=int(s.id);var link:Dictionary=links[id];var box:Sprite2D=link.box
 # Same object becomes the other player's ordinary hand cargo.
 if link.has("job"):
  if not link.job.transfer_courier(id,q):return
 else:
  var item:Dictionary=link.item
  item.carrier=q;item["last_carrier_pos"]=q.global_position
  clear_item(id,item)
  world.set_carrying(q,true);q.carrying_shell=false;q.cargo_texture=box.texture
 world._notify("СВЯЗКА · %s → %s"%[p.player_name,q.player_name]);world.grant_shared_focus(p,q,"cargo",str(box.get_instance_id()))
func tick(dt:float)->void:
 if not world._is_lan_client():
  for slot in drop_guard.keys():
   drop_guard[slot]=float(drop_guard[slot])-dt
   if float(drop_guard[slot])<=0.:drop_guard.erase(slot)
  for id in links.keys():
   if not _link_valid(id):
    var link:Dictionary=links[id]
    release_for(null,int(id))
 sync_speed()
func sync_speed()->void:
 for p in world.players:
  if not is_instance_valid(p):continue
  var id:int=manager._owned(p.player_index);var r:=_record(id)
  if not r.is_empty() and r.kind=="pack_courier" and int(r.charges)==0:
   p.set_meta("operation_courier_speed",.94 if _tier(r,"a",1) else .85)
   p.set_meta("operation_courier_loaded",true)
  else:
   if p.has_meta("operation_courier_speed"):p.remove_meta("operation_courier_speed")
   if p.has_meta("operation_courier_loaded"):p.remove_meta("operation_courier_loaded")
func team_hint(p:PlayerEntity)->void:
 var id:int=manager._owned(p.player_index);var r:=_record(id)
 if r.is_empty() or r.kind!="pack_courier" or int(r.charges)>0 or not _tier(r,"b",2):return
 var q:=_recipient(p,140.)
 if is_instance_valid(q):manager._team_label(q,"СВОБОДНЫЕ РУКИ")
