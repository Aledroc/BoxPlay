extends Node2D
# Optional evacuation trolley on an existing rescue route. Never creates
# a survivor, grants XP, modifies HP, or overrides the mission outcome.
const EMPTY_PATH="res://assets/stratagems/field_stretcher_base.svg"
const PATIENT_PATH="res://assets/stratagems/field_stretcher_patient_body.svg"
const PATIENT_1_PATH="res://assets/stratagems/field_stretcher_patient_body_1.svg"
const FRONT_PATH="res://assets/stratagems/field_stretcher_foreground.svg"
const REACH=56.
var world:MissionWorld
var records:Dictionary={}
var art:Dictionary={}
var hidden_portraits:Dictionary={}
var serial:=1
var prompt:Label
var replica:=false
func setup(w:MissionWorld)->void:
 world=w;y_sort_enabled=true;replica=w._is_lan_client()
 prompt=_label(12);prompt.z_index=9;add_child(prompt)
func _label(size:int)->Label:
 var l:=Label.new();l.add_theme_font_override("font",VietnamTheme.FONT_BOLD);l.add_theme_font_size_override("font_size",size)
 l.add_theme_color_override("font_color",Color("#d4d7ae"));l.add_theme_color_override("font_outline_color",Color("#141811"));l.add_theme_constant_override("outline_size",3)
 l.mouse_filter=Control.MOUSE_FILTER_IGNORE;l.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER;l.hide();return l
func _tier(r:Dictionary,b:String,n:int)->bool:return r.branch==b and int(r.level)>=n
func deliver(pos:Vector2,mods:Dictionary)->int:
 if replica or world._is_lan_client() or not pos.is_finite():return 0
 for id in records.keys():
  if int(records[id].mode)==3:records.erase(id)
 if records.size()>=4:return 0
 pos=world._trophy_drop_anchor(pos)
 var id:=serial;serial+=1
 records[id]={"pos":pos,"mode":0,"owner":0,"helper":0,"kind":0,"index":-1,"sub":-1,"level":clampi(int(mods.get("pack_level",0)),0,3),"branch":str(mods.get("branch_id","a")),"remaining":0.,"cooldown":0.,"hp":1.,"face":1.,"owner_instance":0,"helper_instance":0}
 _sync_art(_targets())
 return id
func _available(p:PlayerEntity)->bool:
 return is_instance_valid(p) and not p.is_dead and not p.input_locked and not p.airlift_active and not world._finished and not p.carrying_cargo and not is_instance_valid(p.network_mech) and not (is_instance_valid(JeepM151.nearest_for(p)) and p in JeepM151.nearest_for(p).riders)
func _eligible(p:PlayerEntity)->bool:
 return _available(p) and world._rescue_claim_eligible(p) and not p.is_diving and not p.is_stunned() and not p.is_healing and not p.is_aiding_ally() and not p.stratagem_input_active and not p.stratagem_holding and not p.is_fitting_backwear()
func _context(p:PlayerEntity)->bool:
 return _eligible(p) and world.field_packs._context(p)
func _targets()->Array:
 var out:Array=[]
 if replica or world._is_lan_client():
  for n in world._get_network_props():
   if not is_instance_valid(n) or n.is_queued_for_deletion() or not n.visible or n.get_meta("mission_prop_kind","")!="prisoner":continue
   var owner:=int(n.get_meta("rescue_owner_slot",0))
   if owner>0:out.append({"kind":1,"index":int(n.get_meta("mission_prop_objective",-1)),"sub":int(n.get_meta("mission_prop_variant",0)),"node":n,"owner":owner,"hp":1.})
 else:
  for task in world.objectives:
   if task.mode!="rescue" or task.done or task.failed or not bool(task.state.get("cage_opened",false)):continue
   for record in task.state.get("prisoners",[]):
    if bool(record.get("rescued",false)) or bool(record.get("dead",false)):continue
    var n:Variant=record.get("node")
    if not is_instance_valid(n) or n.is_queued_for_deletion():continue
    var owner:=world.rescue_owner(int(record.get("owner",0)),int(record.get("owner_instance",0)))
    if is_instance_valid(owner):out.append({"kind":1,"index":task.index,"sub":int(n.get_meta("mission_prop_variant",0)),"node":n,"owner":owner.player_index,"record":record,"hp":float(record.hp)/maxf(1.,float(record.max_hp))})
 for i in world.side_jobs.size():
  var job:Variant=world.side_jobs[i]
  if job.get_script()!=preload("res://world/missions/mission_side_mia.gd") or job.done or job.stage!=2 or int(job.follow_owner)<=0 or not is_instance_valid(job.scout):continue
  out.append({"kind":2,"index":i,"sub":0,"node":job.scout,"owner":int(job.follow_owner),"job":job,"hp":-1.})
 return out
func _target(r:Dictionary,targets:Array)->Dictionary:
 for t in targets:
  if t.kind==r.kind and t.index==r.index and t.sub==r.sub:return t
 return {}
func _assigned(t:Dictionary)->bool:
 return records.values().any(func(r):return int(r.mode) in [1,2] and r.kind==t.kind and r.index==t.index and r.sub==t.sub)
func _role(slot:int)->int:
 for id in records:
  var r:Dictionary=records[id]
  if int(r.mode) in [1,2] and (int(r.owner)==slot or int(r.helper)==slot):return int(id)
 return 0
func _proposal(p:PlayerEntity,targets:Array)->Dictionary:
 var nearest:Dictionary={};var best:=REACH+1.
 for id in records:
  var r:Dictionary=records[id]
  if int(r.mode)!=0 or float(r.cooldown)>0.:continue
  var d:=p.global_position.distance_to(Vector2(r.pos))
  if d>=best:continue
  for t in targets:
   if int(t.owner)!=p.player_index or t.node.has_meta("medical_transport_car") or _assigned(t) or p.global_position.distance_to(t.node.global_position)>REACH or Vector2(r.pos).distance_to(t.node.global_position)>REACH:continue
   nearest={"id":id,"action":"prepare","target":t,"caption":"[E] ПОДГОТОВИТЬ НОСИЛКИ"};best=d
 return nearest
func action_for(p:PlayerEntity)->Dictionary:
 if records.is_empty() or not _context(p):return {}
 var own:=_role(p.player_index)
 if own>0:
  var r:Dictionary=records[own]
  if p.global_position.distance_to(Vector2(r.pos))>85.:return {}
  if int(r.mode)==1:return {"id":own,"action":"cancel","caption":"[E] ОТМЕНИТЬ"}
  if int(r.helper)==p.player_index:return {"id":own,"action":"leave","caption":"[E] ОТПУСТИТЬ"}
  if int(r.owner)==p.player_index:return {"id":own,"action":"release","caption":"[E] ПЕРЕДАТЬ ВЕДЕНИЕ" if int(r.helper)>0 and _tier(r,"a",3) else "[E] ОСТАНОВИТЬ НОСИЛКИ"}
 var best:=REACH;var selected:Dictionary={}
 for id in records:
  var r:Dictionary=records[id]
  if int(r.mode)!=2 or int(r.helper)>0 or float(r.cooldown)>0.:continue
  var d:=p.global_position.distance_to(Vector2(r.pos))
  if d<best:best=d;selected={"id":id,"action":"join","caption":"[E] ПОМОЧЬ С НОСИЛКАМИ"}
 if not selected.is_empty():return selected
 return _proposal(p,_targets())
func _cooldown(r:Dictionary)->float:return .25 if _tier(r,"b",3) else 1.
func interact(p:PlayerEntity)->bool:
 if replica or world._is_lan_client():return false
 var a:=action_for(p)
 if a.is_empty():return false
 var r:Dictionary=records[a.id]
 match a.action:
  "prepare":
   var t:Dictionary=a.target
   r.mode=1;r.owner=p.player_index;r.owner_instance=p.get_instance_id();r.kind=t.kind;r.index=t.index;r.sub=t.sub;r.remaining=.6 if _tier(r,"b",1) else 1.4;r.origin=p.global_position;r.hp_start=p.health
  "cancel":_detach(r,false)
  "join":
   r.helper=p.player_index;r.helper_instance=p.get_instance_id()
   world._notify("НОСИЛКИ · ЭВАКУАЦИОННАЯ ПАРА")
  "leave":
   r.helper=0;r.helper_instance=0;r.cooldown=_cooldown(r)
  "release":
   var t:=_target(r,_targets());var helper:=world.rescue_owner(int(r.helper),int(r.helper_instance))
   if _tier(r,"a",3) and not t.is_empty() and _eligible(helper) and helper.global_position.distance_to(Vector2(r.pos))<=85.:
    _change_owner(t,helper)
    r.owner=helper.player_index;r.owner_instance=helper.get_instance_id();r.helper=0;r.helper_instance=0;r.cooldown=_cooldown(r)
   else:_detach(r,false)
 _sync_roles();_sync_art(_targets())
 return true
func _change_owner(t:Dictionary,p:PlayerEntity)->void:
 if t.has("record"):
  t.record.owner=p.player_index;t.record.owner_instance=p.get_instance_id();t.record.nav_refresh=0.
 elif t.has("job"):
  t.job.follow_owner=p.player_index;t.job.follow_owner_instance=p.get_instance_id();t.job.follow_state.clear()
 t.node.set_meta("rescue_owner_slot",p.player_index)
func _detach(r:Dictionary,spent:bool)->void:
 r.mode=3 if spent else 0;r.owner=0;r.helper=0;r.owner_instance=0;r.helper_instance=0;r.kind=0;r.index=-1;r.sub=-1;r.remaining=0.;r.cooldown=_cooldown(r)
func _subject_done(r:Dictionary)->bool:
 if int(r.kind)==1 and int(r.index)>=0 and int(r.index)<world.objectives.size():
  var task:MissionObjective=world.objectives[int(r.index)]
  var rows:Array=task.state.get("prisoners",[])
  if int(r.sub)>=0 and int(r.sub)<rows.size():
   var rec:Dictionary=rows[int(r.sub)]
   if bool(rec.get("rescued",false)) or bool(rec.get("dead",false)):return true
  return task.done or task.failed
 if int(r.kind)==2 and int(r.index)>=0 and int(r.index)<world.side_jobs.size():
  return int(world.side_jobs[int(r.index)].stage)>=3
 return false
func tick(dt:float)->void:
 if not is_inside_tree() or not is_instance_valid(world) or not world.is_inside_tree():return
 if records.is_empty():_sync_art();return
 var targets:=_targets() if records.values().any(func(r):return int(r.mode) in [1,2]) else []
 if not replica and not world._is_lan_client():
  for id in records:
   var r:Dictionary=records[id];r.cooldown=maxf(0.,float(r.cooldown)-dt)
   if int(r.mode) not in [1,2]:continue
   var t:=_target(r,targets)
   var owner:=world.rescue_owner(int(r.owner),int(r.owner_instance))
   if t.is_empty() or not _available(owner) or int(t.owner)!=int(r.owner):
    _detach(r,_subject_done(r));continue
   var n:Node2D=t.node
   if int(r.mode)==1:
    if not _eligible(owner) or owner.health<float(r.hp_start)-.01 or owner.global_position.distance_to(Vector2(r.origin))>13. or owner.global_position.distance_to(n.global_position)>REACH or Vector2(r.pos).distance_to(n.global_position)>REACH:
     _detach(r,false);continue
    r.remaining=maxf(0.,float(r.remaining)-dt)
    if float(r.remaining)<=0.:
     r.mode=2;r.pos=n.global_position;owner.play_action_sound("CLICK.wav",240.,.5)
   else:
    var moved:bool=n.global_position.distance_squared_to(Vector2(r.pos))>.25
    var dx:=n.global_position.x-Vector2(r.pos).x
    if absf(dx)>.15:r.face=signf(dx)
    r.pos=n.global_position
    var helper:=world.rescue_owner(int(r.helper),int(r.helper_instance))
    if int(r.helper)>0 and (not _available(helper) or helper.global_position.distance_to(n.global_position)>85.):
     r.helper=0;r.helper_instance=0;r.cooldown=_cooldown(r)
    elif moved and int(r.helper)>0 and _available(helper):world.record_coop_action(owner,helper,"rescue","trolley:"+str(n.get_instance_id()))
   r.hp=float(t.hp)
 _sync_roles();_sync_art(targets);_update_prompt()
func motion(subject:Node2D,owner:PlayerEntity)->Dictionary:
 if not is_instance_valid(subject):return {}
 for r in records.values():
  if int(r.mode)!=2 or int(r.owner)!=owner.player_index:continue
  # The actual assigned node, not an arbitrary other civilian following p.
  var kind:int=1 if subject.get_meta("mission_prop_kind","")=="prisoner" else 2
  if kind!=int(r.kind):continue
  if kind==1:
   if int(subject.get_meta("mission_prop_objective",-1))!=int(r.index) or int(subject.get_meta("mission_prop_variant",-1))!=int(r.sub):continue
  elif int(r.index)<0 or int(r.index)>=world.side_jobs.size() or world.side_jobs[int(r.index)].scout!=subject:continue
  var helper:=world.rescue_owner(int(r.helper),int(r.helper_instance))
  var pair:bool=_available(helper) and helper.global_position.distance_to(subject.global_position)<=85.
  var pace:float=(140. if pair else 88.)*(1.12 if _tier(r,"a",1) else 1.)
  if pair and "recovery_team" in world.squad_support_ids:pace*=1.1
  return {"speed":pace,"acceleration":520. if _tier(r,"a",2) else 360.,"paired":pair}
 return {}
func _sync_roles()->void:
 for p in world.players:
  if not is_instance_valid(p):continue
  var v:=1.
  for r in records.values():
   if int(r.mode)!=2:continue
   if int(r.owner)==p.player_index or int(r.helper)==p.player_index:
    var paired:bool=int(r.helper)>0
    v= (.93 if paired else .78) + (.07 if _tier(r,"a",1) else 0.)
  if v<1.:p.set_meta("operation_stretcher_speed",v)
  elif p.has_meta("operation_stretcher_speed"):p.remove_meta("operation_stretcher_speed")
func _exit_tree()->void:
 for root in art.values():
  if is_instance_valid(root) and not root.is_queued_for_deletion():root.queue_free()
 art.clear()

func _sync_art(targets:Array=[])->void:
 for id in art.keys():
  if not records.has(id):
   if is_instance_valid(art[id]):art[id].queue_free()
   art.erase(id)
 var keep:Dictionary={}
 for id in records:
  var r:Dictionary=records[id]
  if not art.has(id):
   # All three surfaces share a single depth-sorted item in Entities.
   # Order inside the cart is explicit, never determined by another
   # actor's limb z-index or the facing flip.
   var root:=Node2D.new();root.name="FieldStretcher_%d"%id;root.z_index=0;world.entities.add_child(root)
   var sprite:=Sprite2D.new();sprite.name="Cart";sprite.texture=load(EMPTY_PATH);sprite.scale=Vector2.ONE*.44;sprite.position.y=-13.;root.add_child(sprite);GameGroundShadow.attach(root,sprite,"supplies",-2)
   var patient:=Sprite2D.new();patient.name="Patient";patient.scale=sprite.scale;patient.position=sprite.position;patient.hide();root.add_child(patient)
   var front:=Sprite2D.new();front.name="FrontRail";front.texture=load(FRONT_PATH);front.scale=sprite.scale;front.position=sprite.position;root.add_child(front)
   var caption:=_label(10);caption.name="Status";caption.z_index=9;caption.position=Vector2(-85,20);caption.size=Vector2(170,16);root.add_child(caption);art[id]=root
  var root:Node2D=art[id];var sprite:Sprite2D=root.get_node("Cart");var t:=_target(r,targets) if int(r.mode)==2 else {}
  var occupied:bool=not t.is_empty() and is_instance_valid(t.node)
  root.global_position=t.node.global_position if occupied else Vector2(r.pos)
  root.visible=int(r.mode)!=3 and (int(r.mode)!=2 or occupied and t.node.visible)
  var patient:Sprite2D=root.get_node("Patient");var front:Sprite2D=root.get_node("FrontRail")
  patient.visible=occupied;front.visible=true
  if occupied:
   var walker:Node=t.node.get_node_or_null("RescueWalkerVisual")
   var path:=PATIENT_1_PATH if is_instance_valid(walker) and int(walker.get("variant"))==1 else PATIENT_PATH
   if not patient.texture or patient.texture.resource_path!=path:patient.texture=load(path)
  sprite.flip_h=float(r.face)<0.;patient.flip_h=sprite.flip_h;front.flip_h=sprite.flip_h
  if occupied:
   var n:Node2D=t.node
   var portrait:=n.get_node_or_null("Portrait") as Sprite2D
   if is_instance_valid(portrait):portrait.hide();keep[n.get_instance_id()]=portrait
  var caption:Label=root.get_node("Status");var local:=world._get_local_player()
  caption.visible=root.visible and is_instance_valid(local) and not local.map_open and local.global_position.distance_to(root.global_position)<90.
  if caption.visible:
   caption.text="НОСИЛКИ · "+("ПАРА" if int(r.helper)>0 else "ОДИН") if int(r.mode)==2 else ("ПОДГОТОВКА" if int(r.mode)==1 else "НОСИЛКИ · СВОБОДНЫ")
   if int(r.mode)==2 and _tier(r,"b",2):caption.text+=(" · СТАБИЛЕН" if float(r.hp)<0. else " · %d%%"%roundi(float(r.hp)*100.))
 for ident in hidden_portraits:
  if not keep.has(ident) and is_instance_valid(hidden_portraits[ident]):hidden_portraits[ident].show()
 hidden_portraits=keep
func _update_prompt()->void:
 var p:=world._get_local_player()
 if is_instance_valid(world.field_crossings) and not world.field_crossings.action_for(p).is_empty():prompt.hide();return
 if is_instance_valid(world.field_relays) and not world.field_relays.action_for(p).is_empty():prompt.hide();return
 var a:=action_for(p)
 prompt.visible=not a.is_empty()
 if a.is_empty():return
 prompt.text=a.caption;prompt.size=Vector2(260,18);prompt.global_position=Vector2(records[a.id].pos)+Vector2(-130,36)
func state()->PackedFloat32Array:
 var wire:=PackedFloat32Array()
 for id in records:
  var r:Dictionary=records[id]
  wire.append_array(PackedFloat32Array([id,r.pos.x,r.pos.y,r.mode,r.owner,r.helper,r.kind,r.index,r.sub,r.level,int(r.branch=="b"),r.remaining,r.cooldown,r.hp,r.face]))
 return wire
func apply_state(wire:PackedFloat32Array)->void:
 if not world._is_lan_client() or wire.size()%15!=0:return
 replica=true;records.clear()
 for i in range(0,wire.size(),15):
  records[int(wire[i])]={"pos":Vector2(wire[i+1],wire[i+2]),"mode":int(wire[i+3]),"owner":int(wire[i+4]),"helper":int(wire[i+5]),"kind":int(wire[i+6]),"index":int(wire[i+7]),"sub":int(wire[i+8]),"level":int(wire[i+9]),"branch":"b" if int(wire[i+10]) else "a","remaining":wire[i+11],"cooldown":wire[i+12],"hp":wire[i+13],"face":wire[i+14]}
 _sync_roles();_sync_art(_targets())
