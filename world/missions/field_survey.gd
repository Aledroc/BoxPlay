extends RefCounted
## Fictional survey of the generated map's optional objectives and finds.
## Unconfirmed wire data contains an intermediate landmark, NOT the find.
const APPROACH:=32.
const MAX_LINK:=300.
const TTL:=30.
const MARKER:=preload("res://assets/stratagems/visuals/survey_marker.svg")
var manager:Node2D
var world:MissionWorld
var pending:Dictionary={}
var memories:Dictionary={}
var seen_serial:=0
var serial:=0
var visual:Dictionary={}
var had_local_marker:=false
func setup(m:Node2D,w:MissionWorld)->void:manager=m;world=w
func _is_survey(id:int,slot:int)->bool:
 return manager.packs.has(id) and manager.packs[id].kind=="pack_survey" and int(manager.packs[id].owner)==slot and int(manager.packs[id].charges)>0
func _radius(kind:String)->float:
 return (MissionWorld.SIDE_INTEL_DISCOVERY+(100. if "survey" in world.squad_support_ids else 0.)) if kind=="side" else (420. if "survey" in world.squad_support_ids else 300.)
func _target_unknown(r:Dictionary)->bool:
 if r.kind=="side":
  var i:=int(r.index)
  return i>=0 and i<world.side_jobs.size() and not world._side_intel_is_known(i) and not world.side_jobs[i].done
 var t:TrophyPickup=r.get("node")
 return is_instance_valid(t) and not t.is_queued_for_deletion() and not t.is_collected and not t.map_discovered and not world.is_trophy_surveyed(t.global_position)
func _available_target(p:PlayerEntity,kind:String,at:Vector2,record:Dictionary)->bool:
 var radius:=_radius(kind)
 var distance:=p.global_position.distance_to(at)
 var reach:=1375. if record.branch=="a" and int(record.level)>=2 else 1100.
 if distance<radius+150. or distance>reach:return false
 for other in world.get_alive_players():
  if other.airlift_active:continue
  if other.global_position.distance_to(at)<=radius+15.:return false
 for r in pending.values():
  if r.kind==kind and Vector2(r.target_pos).distance_to(at)<2.:return false
 return true
func _mark_for(p:PlayerEntity,candidate:Dictionary)->Vector2:
 var from:=p.global_position;var at:=Vector2(candidate.target_pos)
 var direction:=from.direction_to(at);var radius:=_radius(candidate.kind)
 for distance in [116.,92.,145.,80.]:
  for offset in [0.,.26,-.26,.55,-.55]:
   var point:Vector2=from+direction.rotated(float(offset))*float(distance)
   if point.distance_to(at)<=radius+25.:continue
   if candidate.kind=="side" and point.distance_to(Vector2(world.side_jobs[int(candidate.index)].zone))<=radius+25.:continue
   if not world.is_spawn_pos_walkable(point,8.) or not world.archive_relay_reachable(from,point):continue
   return point
 return Vector2.INF
func start(p:PlayerEntity,id:int)->bool:
 if world._is_lan_client() or not manager._context(p) or not _is_survey(id,p.player_index) or pending.has(p.player_index):return false
 var record:Dictionary=manager.packs[id]
 if float(record.cooldown)>0. or not world._trophy_drop_nav_available():return false
 world._refresh_side_intel()
 var candidates:Array[Dictionary]=[]
 var prefer_finds:bool=record.branch=="b" and int(record.level)>=2
 for i in world.side_jobs.size():
  var job=world.side_jobs[i]
  if world._side_intel_is_known(i) or job.done:continue
  var at:=Vector2(job.pin())
  if not _available_target(p,"side",at,record):continue
  candidates.append({"kind":"side","index":i,"target_pos":at,"score":p.global_position.distance_to(at)+(1600. if prefer_finds else 0.)})
 for t in world._trophies:
  if not is_instance_valid(t) or t.is_collected or t.map_discovered or t.is_queued_for_deletion() or world.is_trophy_surveyed(t.global_position):continue
  if not _available_target(p,"trophy",t.global_position,record):continue
  candidates.append({"kind":"trophy","node":t,"target_pos":t.global_position,"index":-1,"score":p.global_position.distance_to(t.global_position)+(0. if prefer_finds else 1600.)})
 candidates.sort_custom(func(a,b):return float(a.score)<float(b.score))
 for i in mini(candidates.size(),6):
  var r:Dictionary=candidates[i];var point:=_mark_for(p,r)
  if not point.is_finite():continue
  r.id=id;r.pos=point;r.origin=p.global_position;r.ttl=TTL;r.wait=1. if world.get_alive_players().size()==1 else 8.;r.checker=0
  pending[p.player_index]=r
  world._notify("ФАРА · СВЕРЬТЕ ПОЛЕВОЙ ОРИЕНТИР")
  return true
 # Invalid/unreachable findings never consume a charge; short feedback cooldown.
 record.cooldown=1.2;world._notify("ФАРА · НЕТ ДОСТУПНОГО НОВОГО ОРИЕНТИРА");return false
func _ready_to_confirm(p:PlayerEntity,owner:int,r:Dictionary)->bool:
 if not is_instance_valid(p) or not manager._context(p) or p.is_aiding_ally() or int(r.checker)>0:return false
 if p.global_position.distance_to(Vector2(r.pos))>APPROACH:return false
 var sender:=world._get_player_by_index(owner)
 if not is_instance_valid(sender) or sender.is_dead or sender.airlift_active or sender.global_position.distance_to(Vector2(r.pos))>MAX_LINK:return false
 if p.player_index==owner and float(r.wait)>0. and world.get_alive_players().size()>1:return false
 return _is_survey(int(r.id),owner)
func action_for(p:PlayerEntity)->Dictionary:
 if not is_instance_valid(p):return {}
 var slot:=p.player_index
 if not manager._context(p) or p.is_aiding_ally():return {}
 for owner in pending:
  var r:Dictionary=pending[owner]
  if _ready_to_confirm(p,int(owner),r):return {"action":"survey_confirm","owner":int(owner),"pos":r.pos,"caption":"[E] СВЕРИТЬ ОРИЕНТИР"}
 if pending.has(slot):
  var r:Dictionary=pending[slot]
  if int(r.checker)>0:return {"action":"none","pos":p.global_position,"caption":"ФАРА · НАПАРНИК СВЕРЯЕТ"}
  if p.global_position.distance_to(Vector2(r.origin))<26.:return {"action":"survey_cancel","pos":p.global_position,"caption":"ФАРА · К ОРИЕНТИРУ %d · [E] ОТМЕНА"%roundi(p.global_position.distance_to(Vector2(r.pos)))}
  return {"action":"none","pos":p.global_position,"caption":"ФАРА · ОРИЕНТИР %d"%roundi(p.global_position.distance_to(Vector2(r.pos)))}
 return {}
func begin_confirm(p:PlayerEntity,owner:int)->bool:
 if world._is_lan_client() or not pending.has(owner):return false
 var r:Dictionary=pending[owner]
 if not _ready_to_confirm(p,owner,r) or not _target_unknown(r):return false
 var record:Dictionary=manager.packs[int(r.id)]
 var duration:=2.0 if p.player_index==owner else 1.25
 if record.branch=="b" and int(record.level)>=1:duration*=.75
 if p.player_index!=owner:duration*=world.take_shared_focus(p,world._get_player_by_index(owner))
 r.checker=p.player_index
 manager.sessions[p.player_index]={"id":int(r.id),"target":0,"survey_owner":owner,"pos":r.pos,"origin":p.global_position,"hp":p.health,"remaining":duration,"duration":duration}
 manager._repair_pose(p,r.pos,0.);return true
func valid_confirm(p:PlayerEntity,s:Dictionary)->bool:
 var owner:=int(s.survey_owner)
 if not pending.has(owner) or not manager._eligible(p):return false
 var r:Dictionary=pending[owner];var sender:=world._get_player_by_index(owner)
 return int(r.checker)==p.player_index and _is_survey(int(r.id),owner) and _target_unknown(r) and is_instance_valid(sender) and not sender.is_dead and sender.global_position.distance_to(Vector2(r.pos))<=MAX_LINK and p.global_position.distance_to(Vector2(r.pos))<=APPROACH+5. and p.global_position.distance_to(Vector2(s.origin))<=13. and p.health>=float(s.hp)-.01
func end_confirm(slot:int,s:Dictionary,complete:bool)->void:
 if world._is_lan_client():return
 var owner:=int(s.survey_owner)
 if not pending.has(owner):return
 var r:Dictionary=pending[owner]
 var p:=world._get_player_by_index(slot)
 if not complete or not valid_confirm(p,s):r.checker=0;return
 var rec:Dictionary=manager.packs[int(r.id)]
 if not _target_unknown(r):pending.erase(owner);return
 if r.kind=="side":world._side_intel_known[int(r.index)]=true;world._apply_side_rows()
 else:
  var t:TrophyPickup=r.node;t.map_discovered=true
 rec.charges=int(rec.charges)-1;rec.cooldown=.75
 var ping:=world._append_confirmed_ping(r.target_pos,"ground" if r.kind=="side" else "trophy",owner)
 if rec.branch=="b" and int(rec.level)>=3 and not ping.is_empty():ping.ttl=24.
 if rec.branch=="a" and int(rec.level)>=3:
  serial+=1;memories[owner]={"serial":serial,"kind":str(r.kind),"index":int(r.index),"pos":r.target_pos}
 pending.erase(owner)
 world._notify("ФАРА · ОРИЕНТИР ПОДТВЕРЖДЁН · %d СЕАНС."%rec.charges)
 if slot!=owner:world.grant_shared_focus(p,world._get_player_by_index(owner),"survey")
func cancel_owner(owner:int)->void:
 if not pending.has(owner):return
 var checker:=int(pending[owner].checker);pending.erase(owner)
 if checker>0 and manager.sessions.has(checker):manager._end(checker,false)
func cancel_slot(slot:int)->void:
 cancel_owner(slot)
 for owner in pending.keys():
  if int(pending[owner].checker)==slot:pending[owner].checker=0
func tick(dt:float)->void:
 if not world._is_lan_client():
  for owner in pending.keys():
   var r:Dictionary=pending[owner];r.ttl=maxf(0.,float(r.ttl)-dt);r.wait=maxf(0.,float(r.wait)-dt)
   var p:=world._get_player_by_index(int(owner))
   if float(r.ttl)<=0. or not is_instance_valid(p) or p.is_dead or not _is_survey(int(r.id),int(owner)) or not _target_unknown(r) or p.global_position.distance_to(Vector2(r.pos))>MAX_LINK:cancel_owner(int(owner))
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
   var label:=Label.new();label.name="Caption";label.text="ОРИЕНТИР";label.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER;label.size=Vector2(90,16);label.position=Vector2(-45,-41);label.z_index=9;label.mouse_filter=Control.MOUSE_FILTER_IGNORE;label.add_theme_font_override("font",VietnamTheme.FONT_BOLD);label.add_theme_font_size_override("font_size",10);label.add_theme_color_override("font_color",Color("#d9d4a0"));label.add_theme_color_override("font_outline_color",Color("#141b11"));label.add_theme_constant_override("outline_size",3);node.add_child(label);visual[owner]=node
  visual[owner].global_position=Vector2(r.pos)
  var label:Label=visual[owner].get_node_or_null("Caption")
  if is_instance_valid(label):label.visible=int(r.checker)==0
# Only an approximate local landmark is added to the tablet; exact
# coordinates appear through the existing confirmed discovery and ping.
func apply_map()->void:
 var p:=world._get_local_player()
 if not is_instance_valid(p) or not is_instance_valid(world._hud):return
 var local:Array=world.active_pings.duplicate()
 var count:=0
 for owner in pending:
  var r:Dictionary=pending[owner]
  if _visible_to(p,int(owner),r):local.append({"pos":r.pos,"kind":"ground","player_index":int(owner),"ttl":r.ttl});count+=1
 if count>0 or had_local_marker:world._hud.set_pings(local)
 had_local_marker=count>0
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
