extends RefCounted
## Fictional survey of the generated map's optional objectives and finds.
## Pending wire contains the scanner origin and optional teammate, never undiscovered finds.
const MARKER:=preload("res://assets/stratagems/visuals/survey_marker.svg")
var manager:Node2D
var world:MissionWorld
var pending:Dictionary={}
var memories:Dictionary={}
var seen_serial:=0
var serial:=0
var visual:Dictionary={}
func setup(m:Node2D,w:MissionWorld)->void:manager=m;world=w
func _is_survey(id:int,slot:int)->bool:
 return manager.packs.has(id) and manager.packs[id].kind=="pack_survey" and int(manager.packs[id].owner)==slot and int(manager.packs[id].charges)>0
# One scan reveals actual still-unexplored map records, not a ping.
# A distinct position of a consenting teammate extends the surveyed area.
const COOP_MIN:=180.
const COOP_MAX:=1100.
func _target_unknown(r:Dictionary)->bool:
 if r.kind=="side":
  var i:=int(r.index)
  return i>=0 and i<world.side_jobs.size() and not world._side_intel_is_known(i) and not world.side_jobs[i].done
 var t:TrophyPickup=r.get("node")
 return is_instance_valid(t) and not t.is_queued_for_deletion() and not t.is_collected and not t.map_discovered and not world.is_trophy_surveyed(t.global_position)
func _scan_radius(rec:Dictionary,partner:bool=false)->float:
 if partner:return 900. if rec.branch=="b" and int(rec.level)>=2 else 650.
 return 1050. if rec.branch=="a" and int(rec.level)>=2 else 800.
func _candidates(at:Vector2,radius:float)->Array[Dictionary]:
 var rows:Array[Dictionary]=[]
 for i in world.side_jobs.size():
  var job=world.side_jobs[i];var point:=Vector2(job.pin());var d:=at.distance_to(point)
  if d>radius:continue
  var row:Dictionary={"kind":"side","index":i,"target_pos":point,"score":d,"key":"side:%d"%i}
  if _target_unknown(row):rows.append(row)
 for t in world._trophies:
  if not is_instance_valid(t):continue
  var d:=at.distance_to(t.global_position)
  if d>radius:continue
  var row:Dictionary={"kind":"trophy","node":t,"index":-1,"target_pos":t.global_position,"score":d,"key":"trophy:"+str(t.trophy_id)}
  if _target_unknown(row):rows.append(row)
 rows.sort_custom(func(a,b):return float(a.score)<float(b.score))
 return rows
func _partner_eligible(p:PlayerEntity,owner:int,r:Dictionary)->bool:
 if not is_instance_valid(p) or p.player_index==owner or int(r.checker)>0 or not manager._context(p) or p.is_aiding_ally():return false
 var d:=p.global_position.distance_to(Vector2(r.origin))
 return d>=COOP_MIN and d<=COOP_MAX
func start(p:PlayerEntity,id:int)->bool:
 if world._is_lan_client() or not manager._context(p) or p.is_aiding_ally() or not _is_survey(id,p.player_index) or pending.has(p.player_index):return false
 var rec:Dictionary=manager.packs[id]
 if float(rec.cooldown)>0. or not world._trophy_drop_nav_available():return false
 world._refresh_side_intel()
 var origin:=p.global_position;var own:=_candidates(origin,_scan_radius(rec))
 var possible:=not own.is_empty()
 if not possible:
  for ally in world.get_alive_players():
   if ally==p or ally.airlift_active:continue
   var d:=ally.global_position.distance_to(origin)
   if d>=COOP_MIN and d<=COOP_MAX and not _candidates(ally.global_position,_scan_radius(rec,true)).is_empty():possible=true;break
 if not possible:
  rec.cooldown=1.2;world._notify("ФАРА · НЕТ НОВЫХ НАХОДОК В РАЙОНЕ");return false
 var duration:=3.6 if rec.branch=="b" and int(rec.level)>=1 else 4.8
 pending[p.player_index]={"id":id,"pos":origin,"origin":origin,"ttl":duration+.5,"wait":0.,"checker":0}
 manager.sessions[p.player_index]={"id":id,"target":0,"survey_owner":p.player_index,"pos":origin,"origin":origin,"hp":p.health,"remaining":duration,"duration":duration}
 manager._repair_pose(p,origin,0.)
 world._notify("ФАРА · ОБЗОР РАЙОНА · НАПАРНИК МОЖЕТ ДОБАВИТЬ СВОЙ СЕКТОР")
 return true
func action_for(p:PlayerEntity)->Dictionary:
 if not is_instance_valid(p):return {}
 for owner in pending:
  var r:Dictionary=pending[owner]
  if _partner_eligible(p,int(owner),r):return {"action":"survey_confirm","owner":int(owner),"pos":p.global_position,"caption":"[E] ФАРА · ДОБАВИТЬ СВОЙ СЕКТОР"}
 return {}
func begin_confirm(p:PlayerEntity,owner:int)->bool:
 if world._is_lan_client() or not pending.has(owner):return false
 var r:Dictionary=pending[owner]
 if not _partner_eligible(p,owner,r) or not _is_survey(int(r.id),owner):return false
 var rec:Dictionary=manager.packs[int(r.id)]
 var own:=_candidates(Vector2(r.origin),_scan_radius(rec))
 var keys:Dictionary={}
 for row in own.slice(0,3):keys[row.key]=true
 var extra:=_candidates(p.global_position,_scan_radius(rec,true))
 if not extra.any(func(row):return not keys.has(row.key)):
  world._notify("ФАРА · ЭТОТ СЕКТОР УЖЕ ПОКРЫТ");return false
 r.checker=p.player_index;r.assist_origin=p.global_position
 world._notify("ФАРА · ВТОРОЙ СЕКТОР ДОБАВЛЕН")
 return true
func valid_confirm(p:PlayerEntity,s:Dictionary)->bool:
 var owner:=int(s.survey_owner)
 if not pending.has(owner) or not manager._eligible(p) or p.player_index!=owner:return false
 var r:Dictionary=pending[owner]
 return _is_survey(int(r.id),owner) and p.global_position.distance_to(Vector2(s.origin))<=13. and p.health>=float(s.hp)-.01
func _reveal(row:Dictionary)->bool:
 if not _target_unknown(row):return false
 if row.kind=="side":world._side_intel_known[int(row.index)]=true
 else:
  var trophy:TrophyPickup=row.node;trophy.map_discovered=true
 return true
func end_confirm(slot:int,s:Dictionary,complete:bool)->void:
 if world._is_lan_client():return
 var owner:=int(s.survey_owner)
 if not pending.has(owner):return
 var r:Dictionary=pending[owner];var p:=world._get_player_by_index(slot)
 if not complete or not valid_confirm(p,s):pending.erase(owner);return
 var rec:Dictionary=manager.packs[int(r.id)]
 var own:=_candidates(Vector2(r.origin),_scan_radius(rec));var revealed:Array[Dictionary]=[]
 for row in own:
  if revealed.size()>=3:break
  if _reveal(row):revealed.append(row)
 var helper:=world._get_player_by_index(int(r.checker));var extra_count:=0
 if is_instance_valid(helper) and manager._eligible(helper) and r.has("assist_origin") and helper.global_position.distance_to(Vector2(r.origin))<=COOP_MAX and helper.global_position.distance_to(Vector2(r.assist_origin))<=120.:
  var extra:=_candidates(Vector2(r.assist_origin),_scan_radius(rec,true))
  var limit:=3 if rec.branch=="b" and int(rec.level)>=3 else 2
  for row in extra:
   if extra_count>=limit:break
   if _reveal(row):revealed.append(row);extra_count+=1
 pending.erase(owner)
 if revealed.is_empty():rec.cooldown=1.2;world._notify("ФАРА · НЕТ НОВЫХ ДАННЫХ · ЗАПАС СОХРАНЁН");return
 rec.charges=int(rec.charges)-1;rec.cooldown=.75
 world._apply_side_rows()
 if rec.branch=="a" and int(rec.level)>=3:
  var nearest:Dictionary=revealed[0];serial+=1;memories[owner]={"serial":serial,"kind":str(nearest.kind),"index":int(nearest.index),"pos":nearest.target_pos}
 if extra_count>0:world.grant_shared_focus(p,helper,"survey")
 world._notify("ФАРА · ОТКРЫТО %d · ИЗ НИХ НАПАРНИКОМ %d · %d СЕАНС."%[revealed.size(),extra_count,rec.charges])
func cancel_owner(owner:int)->void:
 if not pending.has(owner):return
 pending.erase(owner)
 if manager.sessions.has(owner):manager._end(owner,false)
func cancel_slot(slot:int)->void:
 cancel_owner(slot)
 for owner in pending.keys():
  if int(pending[owner].checker)==slot:pending[owner].checker=0;pending[owner].erase("assist_origin")
func tick(dt:float)->void:
 if not world._is_lan_client():
  for owner in pending.keys():
   var r:Dictionary=pending[owner];r.ttl=maxf(0.,float(r.ttl)-dt)
   var p:=world._get_player_by_index(int(owner))
   if float(r.ttl)<=0. or not is_instance_valid(p) or p.is_dead or not _is_survey(int(r.id),int(owner)):cancel_owner(int(owner))
 _sync_visual()
func _visible_to(p:PlayerEntity,owner:int,r:Dictionary)->bool:
 return is_instance_valid(p) and not p.is_dead and (p.player_index==owner or p.global_position.distance_to(Vector2(r.pos))<=200.)
func _sync_visual()->void:
 var local:=world._get_local_player()
 for owner in visual.keys():
  if not pending.has(owner) or not _visible_to(local,int(owner),pending[owner]):
   if is_instance_valid(visual[owner]):visual[owner].queue_free()
   visual.erase(owner)
 for owner in pending:
  var r:Dictionary=pending[owner]
  if not _visible_to(local,int(owner),r):continue
  if not visual.has(owner):
   var node:=Node2D.new();node.name="SurveyLandmark_%d"%owner;manager.add_child(node)
   var spr:=Sprite2D.new();spr.texture=MARKER;spr.scale=Vector2.ONE*.28;spr.position.y=-13.;spr.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS;node.add_child(spr);GameGroundShadow.attach(node,spr,"supplies",-2)
   var label:=Label.new();label.name="Caption";label.text="ОБЗОР РАЙОНА";label.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER;label.size=Vector2(90,16);label.position=Vector2(-45,-41);label.z_index=9;label.mouse_filter=Control.MOUSE_FILTER_IGNORE;label.add_theme_font_override("font",VietnamTheme.FONT_BOLD);label.add_theme_font_size_override("font_size",10);label.add_theme_color_override("font_color",Color("#d9d4a0"));label.add_theme_color_override("font_outline_color",Color("#141b11"));label.add_theme_constant_override("outline_size",3);node.add_child(label);visual[owner]=node
  visual[owner].global_position=Vector2(r.pos)
  var label:Label=visual[owner].get_node_or_null("Caption")
  if is_instance_valid(label):label.visible=true;label.text="ДВА СЕКТОРА" if int(r.checker)>0 else "ОБЗОР РАЙОНА"
# No synthetic map ping: permanent discoveries are published by the world.
# A3 may select the nearest newly discovered objective or find.
func apply_map()->void:
 var p:=world._get_local_player()
 if not is_instance_valid(p) or not is_instance_valid(world._hud):return
 var memory:Dictionary=memories.get(p.player_index,{})
 if memory.is_empty() or int(memory.serial)<=seen_serial:return
 if memory.kind=="side":
  if not world._side_intel_is_known(int(memory.index)):return
  world._hud.set_tracked_side(int(memory.index));seen_serial=int(memory.serial)
 else:
  for tr in world._hud.tactical_map.trophies:
   if Vector2(tr.pos).distance_to(Vector2(memory.pos))<4. and bool(tr.get("discovered",false)):
    world._hud.set_tracked_find(str(tr.find_id));seen_serial=int(memory.serial);break
func pending_state()->PackedFloat32Array:
 var wire:=PackedFloat32Array()
 for owner in pending:
  var r:Dictionary=pending[owner];wire.append_array(PackedFloat32Array([owner,r.id,r.pos.x,r.pos.y,r.origin.x,r.origin.y,r.ttl,r.wait,r.checker]))
 return wire
func memory_state()->PackedFloat32Array:
 var wire:=PackedFloat32Array()
 for owner in memories:
  var r:Dictionary=memories[owner];wire.append_array(PackedFloat32Array([owner,r.serial,int(r.kind=="trophy"),r.index,r.pos.x,r.pos.y]))
 return wire
func apply_state(wire:PackedFloat32Array,mem:PackedFloat32Array)->void:
 if not world._is_lan_client() or wire.size()%9!=0 or mem.size()%6!=0:return
 pending.clear()
 for i in range(0,wire.size(),9):pending[int(wire[i])]={"id":int(wire[i+1]),"pos":Vector2(wire[i+2],wire[i+3]),"origin":Vector2(wire[i+4],wire[i+5]),"ttl":wire[i+6],"wait":wire[i+7],"checker":int(wire[i+8])}
 memories.clear()
 for i in range(0,mem.size(),6):memories[int(mem[i])]={"serial":int(mem[i+1]),"kind":"trophy" if int(mem[i+2]) else "side","index":int(mem[i+3]),"pos":Vector2(mem[i+4],mem[i+5])}
 _sync_visual()
