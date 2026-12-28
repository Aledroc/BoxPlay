extends Node2D
## Pure fictional game inventory. One mutable record per delivered pack;
## owner=0 means on the ground. Only authority changes ownership or stock.
const TYPES:Array[String]=["pack_supply","pack_medical"]
const REACH:=46.
var world:MissionWorld
var packs:Dictionary={}
var sessions:Dictionary={}
var art:Dictionary={}
var next_id:=1
var prompt:Label
var team_labels:Dictionary={}

func setup(w:MissionWorld)->void:
 world=w;y_sort_enabled=true
 prompt=Label.new();prompt.z_index=9;prompt.mouse_filter=Control.MOUSE_FILTER_IGNORE
 prompt.add_theme_font_override("font",VietnamTheme.FONT_BOLD);prompt.add_theme_font_size_override("font_size",12)
 prompt.add_theme_color_override("font_color",Color("#d9d4a0"));prompt.add_theme_color_override("font_outline_color",Color("#141b11"));prompt.add_theme_constant_override("outline_size",4)
 prompt.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER;add_child(prompt);prompt.hide()

func is_pack(id:String)->bool:return id in TYPES
func _name(id:String)->String:return "ТЫЛОВИК" if id=="pack_supply" else "ШОВ"
func _owned(slot:int)->int:
 for uid in packs:
  if int(packs[uid].owner)==slot:return int(uid)
 return 0
func _eligible(p:PlayerEntity)->bool:
 return not world._finished and world._rescue_claim_eligible(p) and not p.carrying_cargo and not p.is_diving and not p.is_stunned() and not p.is_healing and not p.stratagem_input_active and not p.stratagem_holding and not p.operation_grenade_selected and p.brush_clear_timer<=0. and not p.is_fitting_backwear() and not is_instance_valid(p.network_mech)
func _context(p:PlayerEntity)->bool:
 if not _eligible(p):return false
 if world.field_terminal_enabled() and not world._nearest_field_terminal_offer(p,50.).is_empty():return false
 if not world._nearest_medical_search(p,36.).is_empty() or not world._nearest_archive_action(p,48.,true).is_empty() or not world._nearest_rescue_prepare(p,34.,true).is_empty() or not world._nearest_capture_prepare(p,42.,true).is_empty() or not world._nearest_dispatch_action(p,42.,true).is_empty():return false
 if world._medical_stock_eligible(p) and not world._nearest_medical_stock(p,36.).is_empty():return false
 if not world._nearest_rescue_target(p).is_empty() or world._escort_near_obstacle(p):return false
 if world.phase=="extraction" and world.extraction_state=="idle" and world._near_extraction_terminal(p):return false
 return not (is_instance_valid(JeepM151.nearest_for(p)) or is_instance_valid(FurryMech.nearest_for(p)) or is_instance_valid(world._nearest_trophy_for(p)))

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
 packs[uid]={"kind":kind,"owner":0,"pos":pos,"charges":3+int(branch=="a" and level>=1),"level":level,"branch":branch,"cooldown":0.,"rebated":false}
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

func action_for(p:PlayerEntity,drop:bool=false)->Dictionary:
 if not is_instance_valid(p) or (packs.is_empty() and sessions.is_empty()):return {}
 var slot:=p.player_index
 if sessions.has(slot):return {"action":"cancel","pos":p.global_position,"caption":"[E] ОТМЕНА"}
 var held:=_owned(slot)
 if drop:return {"action":"drop","id":held} if held>0 and _eligible(p) else {}
 if not _context(p) or p.is_aiding_ally():return {}
 var near:=_near_ground(p)
 if near>0:
  var rec:Dictionary=packs[near]
  return {"action":"take","id":near,"pos":rec.pos,"caption":"[E] %s · %d ПОРЦ."%[_name(rec.kind),rec.charges]}
 if held<=0:return {}
 var rec:Dictionary=packs[held]
 var target:=_target(p,rec)
 if int(rec.charges)<=0 or not is_instance_valid(target) or float(rec.cooldown)>0.:
  return {"action":"none","pos":p.global_position,"caption":"%s · %d · [SHIFT+E] СНЯТЬ"%[_name(rec.kind),rec.charges]}
 return {"action":"use","id":held,"target":target.player_index,"pos":target.global_position,"caption":"[E] %s · %d · %s"%[_name(rec.kind),rec.charges,"СЕБЕ" if target==p else target.player_name]}

func interact(p:PlayerEntity,drop:bool=false)->bool:
 if world._is_lan_client() or not is_instance_valid(p):return false
 var a:=action_for(p,drop)
 var slot:=p.player_index
 match str(a.get("action","")):
  "cancel":_end(slot,false);return true
  "drop":drop_for(p);return true
  "take":
   drop_for(p)
   var rec:Dictionary=packs[int(a.id)]
   rec.owner=slot;rec.pos=p.global_position
   world._equip_operation_backwear(p,rec.kind)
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
   sessions[slot]={"id":int(a.id),"target":q.player_index,"remaining":duration,"duration":duration,"origin":p.global_position,"hp":p.health}
   world._update_ally_aid_pose(p,q,0.);return true
 return false

func drop_for(p:PlayerEntity)->void:
 if not is_instance_valid(p) or world._is_lan_client():return
 var slot:=p.player_index;_end(slot,false)
 var uid:=_owned(slot)
 if uid==0:return
 var rec:Dictionary=packs[uid];rec.owner=0;rec.pos=p.global_position
 if is_pack(str(p.get_meta("operation_backwear",""))):world._equip_operation_backwear(p,"")
 _sync_art()

func _end(slot:int,complete:bool)->void:
 if not sessions.has(slot):return
 var s:Dictionary=sessions[slot];sessions.erase(slot)
 var p:=world._get_player_by_index(slot);var q:=world._get_player_by_index(int(s.target))
 world._clear_ally_aid_pose(p)
 if not complete or world._is_lan_client() or not packs.has(int(s.id)):return
 var rec:Dictionary=packs[int(s.id)]
 if int(rec.owner)!=slot or int(rec.charges)<=0 or not _needs(q,rec.kind,rec):return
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

func tick(dt:float)->void:
 if not world._is_lan_client():
  for rec in packs.values():rec.cooldown=maxf(0.,float(rec.cooldown)-dt)
  for slot in sessions.keys():
   var s:Dictionary=sessions[slot];var p:=world._get_player_by_index(int(slot));var q:=world._get_player_by_index(int(s.target))
   if not _eligible(p) or not is_instance_valid(q) or not packs.has(int(s.id)) or int(packs[int(s.id)].owner)!=int(slot) or not _needs(q,packs[int(s.id)].kind,packs[int(s.id)]) or p.health<float(s.hp)-.01 or p.global_position.distance_to(Vector2(s.origin))>13. or p.global_position.distance_to(q.global_position)>REACH+5.:
    _end(int(slot),false);continue
   s.remaining=maxf(0.,float(s.remaining)-dt);world._update_ally_aid_pose(p,q,1.-float(s.remaining)/float(s.duration))
   if float(s.remaining)<=0.:_end(int(slot),true)
 _update_prompt()
 _update_team_labels()

func _update_prompt()->void:
 prompt.hide()
 var p:=world._get_local_player()
 if not is_instance_valid(p):return
 var a:=action_for(p)
 if a.is_empty():return
 var caption:=str(a.get("caption",""))
 if sessions.has(p.player_index):
  var s:Dictionary=sessions[p.player_index];caption="ПЕРЕДАЧА · %d%% · [E] ОТМЕНА"%roundi(100.*(1.-float(s.remaining)/float(s.duration)))
 prompt.text=caption;prompt.size=Vector2(280,20);prompt.global_position=Vector2(a.get("pos",p.global_position))+Vector2(-140,11 if str(a.action)=="none" else -65 if str(a.action)!="take" else -38);prompt.show()

# Tier-three assistance is visible to nearby squadmates only. No hidden
# enemies, no permanent HUD overlays, no per-frame node allocation.
func _update_team_labels()->void:
 var local:=world._get_local_player()
 for label in team_labels.values():label.hide()
 if not is_instance_valid(local) or local.is_dead or local.map_open:return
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
   var sprite:=Sprite2D.new();sprite.texture=StratagemData.load_icon(rec.kind);sprite.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS;sprite.scale=Vector2.ONE*.28;sprite.position.y=-7.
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
  var r:Dictionary=sessions[slot];wire.append_array(PackedFloat32Array([slot,r.id,r.target,r.remaining,r.duration]))
 return wire
func apply_state(wire:PackedFloat32Array,poses:PackedFloat32Array)->void:
 if not world._is_lan_client() or wire.size()%9!=0 or poses.size()%5!=0:return
 packs.clear()
 for i in range(0,wire.size(),9):
  var kind:=int(wire[i+1])
  if kind<0 or kind>=TYPES.size():continue
  packs[int(wire[i])]={"kind":TYPES[kind],"owner":int(wire[i+2]),"pos":Vector2(wire[i+3],wire[i+4]),"charges":int(wire[i+5]),"level":int(wire[i+6]),"branch":"b" if int(wire[i+7]) else "a","cooldown":wire[i+8]}
 for p in world.players:
  if not is_instance_valid(p):continue
  var id:=_owned(p.player_index);var old:=str(p.get_meta("operation_backwear",""))
  if id>0 and old!=str(packs[id].kind):p.set_meta("operation_backwear",packs[id].kind);p.set_meta("operation_backwear_animate",false)
  elif id==0 and is_pack(old):p.set_meta("operation_backwear","");p.set_meta("operation_backwear_animate",false)
 var next:Dictionary={}
 for i in range(0,poses.size(),5):
  var slot:=int(poses[i]);var p:=world._get_player_by_index(slot);var q:=world._get_player_by_index(int(poses[i+2]))
  if not is_instance_valid(p) or not is_instance_valid(q):continue
  next[slot]={"id":int(poses[i+1]),"target":int(poses[i+2]),"remaining":poses[i+3],"duration":poses[i+4]}
  world._update_ally_aid_pose(p,q,1.-poses[i+3]/maxf(.01,poses[i+4]))
 for slot in sessions:
  if not next.has(slot):world._clear_ally_aid_pose(world._get_player_by_index(int(slot)))
 sessions=next;_sync_art()
