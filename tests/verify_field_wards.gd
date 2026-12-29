extends Node
var failures:=0
func check(ok:bool,msg:String)->void:
 print("FIELD_WARDS ",msg," ok=",ok)
 if not ok:failures+=1
func _ready()->void:run.call_deferred()
func run()->void:
 var nm:=get_node("/root/NetworkManager");nm.operation_slot_layout=true
 var w:=load("res://world/missions/mission_world.tscn").instantiate() as MissionWorld
 w.mission_seed=22;w.difficulty_index=7;w.strict_operation_slots=true;w.local_stratagems=["field_lotus","field_stasis"];add_child(w)
 for i in 12:await get_tree().physics_frame
 w.set_process(false);w.set_physics_process(false);w._end_intro();w.phase="station";w.station_index=0
 var p:=w._get_local_player();p.set_physics_process(false);p.input_locked=false
 for z in w.enemies():z.set_physics_process(false);z.global_position+=Vector2(650,650)
 var origin:=p.global_position+Vector2(330,0)
 for i in 12:
  var point:=p.global_position+Vector2.from_angle(TAU*i/12.)*330.
  if w.is_spawn_pos_walkable(point,20.) and w.is_spawn_pos_walkable(point+Vector2(115,45),35.):origin=point;break
 p.global_position=origin
 var m:=w.field_devices
 w.spawn_equipment_drop("field_lotus",origin,{"branch_id":"a","pack_level":3})
 var id:int=m.devices.keys()[0];var r:Dictionary=m.devices[id];p.global_position=r.pos
 var e:=InputEventKey.new();e.keycode=KEY_E;e.pressed=true
 w._input(e);m.tick(1.3)
 var z:=w.spawn_zombie(Vector2(r.pos)+Vector2(20,0),"normal",false);z.set_physics_process(false);var hp:=z.health
 m.tick(.6)
 var once:bool=r.active and int(r.reserve)==3 and z.has_status(DamageSystem.STATUS_STUN) and is_equal_approx(z.health,hp) and not p.is_stunned()
 z.clear_status(DamageSystem.STATUS_STUN);m.tick(.6)
 check(once and int(r.reserve)==3 and not z.has_status(DamageSystem.STATUS_STUN) and StratagemData.required_rank("field_lotus")==5 and int(UpgradeManager.get_stratagem_modifiers("field_lotus",3,"a").pack_level)==3,"actual E, finite one-shot imaginary status, no harm and rank/branch")
 var sp:=Vector2(r.pos)+Vector2(190,0)
 var sid:int=m.deliver("field_stasis",sp,{"branch_id":"b","pack_level":3})
 var sr:Dictionary=m.devices[sid];sp=sr.pos;p.global_position=sp
 var q:=w._spawn_player_for_slot(2);q.set_physics_process(false);w._equip_operation_actor(q,p);q.global_position=sp+Vector2(10,0);q.input_locked=false
 var started:bool=m.interact(p);var confirmed:bool=m.interact(q);m.tick(.2)
 var qz:=w.spawn_zombie(sp+Vector2(74,0),"normal",false);qz.set_physics_process(false);var qhp:=qz.health
 var outside:=w.spawn_zombie(sp+Vector2(24,38),"normal",false);outside.set_physics_process(false);var outhp:=outside.health
 var php:=p.health;var allyhp:=q.health
 m.tick(.6)
 var slow:bool=sr.active and int(sr.reserve)==15 and qz.has_status(DamageSystem.STATUS_SLOW) and qz.get_status_speed_mult()<1. and qz.health<qhp and is_equal_approx(outside.health,outhp) and not outside.has_status(DamageSystem.STATUS_SLOW) and not q.has_status(DamageSystem.STATUS_SLOW) and q.health==allyhp and p.health==php
 var after:=qz.health;qz.clear_status(DamageSystem.STATUS_SLOW);m.tick(.6)
 check(started and confirmed and slow and qz.health==after and int(sr.reserve)==15 and not qz.has_status(DamageSystem.STATUS_SLOW),"actual partner deployment adds four finite contacts; contact strip only, HP effect and slow, no repeat or player effect")
 var cross:=w.spawn_zombie(sp+Vector2(-20,-38),"normal",false);cross.set_physics_process(false);var cross_hp:=cross.health
 m.tick(.6);cross.global_position=sp+Vector2(-20,38);m.tick(.6)
 check(cross.health<cross_hp and cross.has_status(DamageSystem.STATUS_SLOW) and int(sr.reserve)==14,"fast virtual actor crossing between scans contacts the illustrated strip")
 p.global_position=sp;var stopped:bool=m.interact(p);m.tick(1.)
 var no_drain:bool=not sr.active and int(sr.reserve)==14
 var restart:bool=m.interact(p);m.tick(.6)
 var no_rebate:bool=int(sr.reserve)==14
 for i in 14:
  var next:=w.spawn_zombie(sp+Vector2(-55+i*6,0),"normal",false);next.set_physics_process(false)
 m.tick(.6)
 check(stopped and no_drain and restart and no_rebate and int(sr.reserve)==0 and not sr.active and m.art[sid].get_node("WardGround").charges==0 and m.state().size()==24,"shared fold/unfold, no duplicate bonus, finite stock and wire state exhausted")
 var aid:int=m.deliver("field_stasis",sp+Vector2(190,0),{"branch_id":"a","pack_level":3})
 var ar:Dictionary=m.devices[aid]
 check(int(ar.reserve)==16 and is_equal_approx(float(ar.remaining),121.5) and StratagemData.required_rank("field_stasis")==7 and not StratagemData.unlocked_at_rank("field_stasis",6),"rank and separate durability branch")
 print("FIELD_WARDS_RESULT failures=",failures);get_tree().quit(1 if failures else 0)
