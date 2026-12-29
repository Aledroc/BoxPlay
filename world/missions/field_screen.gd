extends RefCounted
## Fictional finite HP effect; no gameplay projectile, armor or targeting changes.
var manager:Node2D
var world:MissionWorld
# UID -> current recipient. An enabled pack has exactly one recipient.
var active:Dictionary={}
var marks:Dictionary={}
var effect_ref:WeakRef
const RANGE:=64.

func setup(m:Node2D,w:MissionWorld)->void:
 manager=m;world=w;effect_ref=weakref(self)

func _live(p:PlayerEntity)->bool:
 return is_instance_valid(p) and not p.is_dead and p.visible and not p.airlift_active and not p.input_locked and not is_instance_valid(p.network_mech)

func _recipient(slot:int,except:int=0)->int:
 for uid in active:
  if int(uid)!=except and int(active[uid])==slot:return int(uid)
 return 0

func _reach(rec:Dictionary)->float:
 return 64. if rec.branch=="b" and int(rec.level)>=2 else 46.

func _valid(uid:int)->bool:
 if world._finished or not manager.packs.has(uid) or not active.has(uid):return false
 var r:Dictionary=manager.packs[uid]
 if r.kind!="pack_screen" or int(r.charges)<=0 or int(r.owner)<=0:return false
 var p:=world._get_player_by_index(int(r.owner))
 var q:=world._get_player_by_index(int(active[uid]))
 return _live(p) and _live(q) and p.global_position.distance_to(q.global_position)<=RANGE and not _recipient(q.player_index,uid)

func action_for(p:PlayerEntity,held:int)->Dictionary:
 var slot:=p.player_index
 if held>0 and manager.packs[held].kind=="pack_screen":
  var r:Dictionary=manager.packs[held]
  if active.has(held):
   return {"action":"screen_off","id":held,"pos":p.global_position,"caption":"[E] ВЫКЛ. · %d"%r.charges}
  if int(r.charges)>0 and float(r.cooldown)<=0. and _recipient(slot)==0:
   return {"action":"screen_on","id":held,"pos":p.global_position,"caption":"[E] ЗАСЛОН · %d · ВКЛ."%r.charges}
  return {"action":"none","pos":p.global_position,"caption":"ЗАСЛОН · %d · [SHIFT+E] СНЯТЬ"%r.charges}
 var linked:=_recipient(slot)
 if linked>0:
  return {"action":"screen_leave","id":linked,"pos":p.global_position,"caption":"[E] ВЫЙТИ ИЗ СВЯЗИ"}
 var chosen:=0;var dist:=RANGE+1.
 for uid in active:
  if not _valid(int(uid)):continue
  var r:Dictionary=manager.packs[uid]
  if int(active[uid])!=int(r.owner) or float(r.cooldown)>0.:continue
  var owner:=world._get_player_by_index(int(r.owner))
  var d:=p.global_position.distance_to(owner.global_position)
  if d<=_reach(r) and d<dist:chosen=int(uid);dist=d
 if chosen>0:
  var r:Dictionary=manager.packs[chosen]
  var owner:=world._get_player_by_index(int(r.owner))
  return {"action":"screen_join","id":chosen,"pos":owner.global_position,"caption":"[E] ЗАСЛОН · %s"%owner.player_name}
 return {}

func interact(p:PlayerEntity,a:Dictionary)->bool:
 if world._is_lan_client():return false
 var uid:=int(a.id);var slot:=p.player_index
 if not manager.packs.has(uid):return false
 var r:Dictionary=manager.packs[uid]
 match str(a.action):
  "screen_on":
   if int(r.owner)!=slot or int(r.charges)<=0 or float(r.cooldown)>0. or _recipient(slot)>0:return false
   active[uid]=slot
  "screen_off":
   if int(r.owner)!=slot or not active.has(uid):return false
   _stop(uid)
  "screen_join":
   if not _valid(uid) or int(active[uid])!=int(r.owner) or _recipient(slot)>0:return false
   var owner:=world._get_player_by_index(int(r.owner))
   if p.global_position.distance_to(owner.global_position)>_reach(r) or float(r.cooldown)>0.:return false
   active[uid]=slot
   world.grant_shared_focus(owner,p)
  "screen_leave":
   if int(active.get(uid,0))!=slot or int(r.owner)==slot:return false
   _stop(uid)
  _:return false
 sync_roles();return true

func _stop(uid:int)->void:
 active.erase(uid)
 if manager.packs.has(uid):
  var r:Dictionary=manager.packs[uid]
  r.cooldown=.4 if r.branch=="b" and int(r.level)>=3 else 1.2

func release_for(p:PlayerEntity,uid:int)->void:
 for key in active.keys():
  if int(key)==uid or int(active[key])==p.player_index:_stop(int(key))
 sync_roles()

func absorb(p:PlayerEntity,amount:float)->float:
 if world._is_lan_client() or p.is_network_puppet or p.is_dead or p.is_invulnerable() or not is_finite(amount) or amount<=0.:return amount
 var uid:=_recipient(p.player_index)
 if uid==0:return amount
 if not _valid(uid):_stop(uid);sync_roles();return amount
 var r:Dictionary=manager.packs[uid]
 var cost:=.8 if r.branch=="a" and int(r.level)>=2 else 1.
 var paid:=minf(amount*.45,float(r.charges)/cost)
 r.charges=maxi(0,int(r.charges)-ceili(paid*cost))
 if paid>0. and int(r.owner)!=p.player_index:
  world.record_coop_action(world._get_player_by_index(int(r.owner)),p,"shield","%d:%d"%[uid,p.get_instance_id()])
 if int(r.charges)==0:_stop(uid);sync_roles()
 return amount-paid

func tick()->void:
 if not world._is_lan_client():
  for uid in active.keys():
   if not _valid(int(uid)):_stop(int(uid))
 sync_roles()

func sync_roles()->void:
 if active.is_empty() and marks.is_empty():return
 for mark in marks.values():mark.hide()
 for p in world.players:
  if not is_instance_valid(p):continue
  var slot:=p.player_index
  var uid:int=manager._owned(slot)
  var enabled:bool=uid>0 and active.has(uid)
  if enabled:
   var r:Dictionary=manager.packs[uid]
   p.set_meta("operation_screen_speed",.93 if r.branch=="b" and int(r.level)>=1 else .84)
  elif p.has_meta("operation_screen_speed"):p.remove_meta("operation_screen_speed")
  var link:=_recipient(slot)
  if link>0 and not world._is_lan_client():p.set_meta("operation_screen_effect",effect_ref)
  elif p.has_meta("operation_screen_effect"):p.remove_meta("operation_screen_effect")
  if link==0:
   if marks.has(slot):marks[slot].hide()
   continue
  if not marks.has(slot):
   var mark:=Line2D.new();mark.width=1.3;mark.default_color=Color("#b9bd82");mark.z_index=1
   # Deliberately open brackets at the feet; never cover body or held art.
   mark.points=PackedVector2Array([Vector2(-13,-3),Vector2(-16,1),Vector2(-12,5),Vector2(-8,6)])
   var right:=Line2D.new();right.width=1.3;right.default_color=mark.default_color;right.points=PackedVector2Array([Vector2(8,6),Vector2(12,5),Vector2(16,1),Vector2(13,-3)])
   mark.add_child(right)
   var status:=Label.new();status.name="Reserve";status.mouse_filter=Control.MOUSE_FILTER_IGNORE;status.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
   status.add_theme_font_override("font",VietnamTheme.FONT_BOLD);status.add_theme_font_size_override("font_size",9);status.add_theme_color_override("font_color",Color("#d9d4a0"));status.add_theme_color_override("font_outline_color",Color("#141b11"));status.add_theme_constant_override("outline_size",3)
   status.position=Vector2(-45,10);status.size=Vector2(90,14);status.z_index=8;mark.add_child(status)
   manager.add_child(mark);marks[slot]=mark
  marks[slot].global_position=p.global_position;marks[slot].visible=p.visible and not p.is_dead
  var status:Label=marks[slot].get_node("Reserve");status.hide()
  if manager.packs.has(link):
   var r:Dictionary=manager.packs[link];var local:=world._get_local_player()
   if is_instance_valid(local) and not local.map_open and local.global_position.distance_to(p.global_position)<=140. and (local==p or r.branch=="a" and int(r.level)>=3):
    status.text="ЗАСЛОН · %d"%r.charges;status.show()

func state()->PackedInt32Array:
 var data:=PackedInt32Array()
 for uid in active:data.append_array(PackedInt32Array([uid,active[uid]]))
 return data

func apply_state(data:PackedInt32Array)->void:
 if not world._is_lan_client() or data.size()%2!=0:return
 active.clear()
 for i in range(0,data.size(),2):
  if manager.packs.has(data[i]) and manager.packs[data[i]].kind=="pack_screen" and data[i+1]>0:active[data[i]]=data[i+1]
 sync_roles()
