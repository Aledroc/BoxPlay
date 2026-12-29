extends Node
var failures:=0
func ck(ok:bool,msg:String)->void:
 print("SHARED_SUPPLY ",msg," ok=",ok)
 if not ok:failures+=1
func _ready()->void:run.call_deferred()
func finish()->void:print("SHARED_SUPPLY_RESULT failures=",failures);get_tree().quit(1 if failures else 0)
func box(w:MissionWorld)->SupplyPickup:
 for n in w.entities.get_children():
  if n is SupplyPickup and n.shared_stock>0 and not n.is_queued_for_deletion():return n
 return null
func press(w:MissionWorld,share:bool=false)->void:
 var e:=InputEventKey.new();e.keycode=KEY_E;e.physical_keycode=KEY_E;e.pressed=true;e.alt_pressed=share;w._input(e)
func move(p:PlayerEntity,at:Vector2)->void:
 p.global_position=at;p.input_locked=false;p.set_physics_process(false)
func origin(w:MissionWorld,p:PlayerEntity)->Vector2:
 for i in 16:
  var at:=w.landing_pos+Vector2.from_angle(TAU*i/16.)*170.
  if not w.is_spawn_pos_walkable(at,12.):continue
  move(p,at+Vector2(35,0))
  if w.field_packs._context(p):return at
 return Vector2.INF
func run()->void:
 var w:=load("res://world/missions/mission_world.tscn").instantiate() as MissionWorld
 w.mission_seed=22;w.difficulty_index=4;w.strict_operation_slots=true;add_child(w)
 for i in 12:await get_tree().physics_frame
 w.set_process(false);w.set_physics_process(false);w._end_intro();w.phase="station";w.station_index=0
 var p:=w._get_local_player();var at:=origin(w,p)
 if not at.is_finite():ck(false,"safe position");finish();return
 ck(w.spawn_resupply_crate(at)==4,"one actual physical crate with four portions")
 var depot:=box(w);if not is_instance_valid(depot):ck(false,"physical box");finish();return
 move(p,depot.global_position+Vector2(30,0));p.medkits=0
 depot._collect_by(p)
 var manual_only:=p.medkits==0 and depot.shared_stock==4 and depot.sprite.texture==SupplyPickup.SHARED_ART
 for i in 4:
  p.medkits=0;press(w)
  if depot.shared_stock!=3-i:manual_only=false
 ck(manual_only and depot.shared_stock==0 and p.medkits==p.MAX_MEDKITS,"solo all four portions available, no automatic overlap or waste")
 await get_tree().process_frame
 var q:=w._spawn_player_for_slot(2);var r:=w._spawn_player_for_slot(3);var t:=w._spawn_player_for_slot(4)
 for a in [q,r,t]:w._equip_operation_actor(a,p);move(a,at+Vector2(350+50*a.player_index,0))
 w.spawn_resupply_crate(at);depot=box(w);move(p,depot.global_position+Vector2(28,0));move(q,depot.global_position+Vector2(55,0));p.medkits=0;q.medkits=0
 press(w);p.medkits=0;press(w)
 var saved:=depot.shared_stock==3 and p.medkits==0 and depot.shared_unclaimed(w._supply_live_mask())==14
 press(w,true)
 var handed:=depot.shared_stock==2 and q.medkits==q.MAX_MEDKITS and p.medkits==0 and bool(depot.shared_claimed&2)
 depot._physics_process(26.);press(w)
 ck(saved and handed and depot.shared_stock==1 and p.medkits==p.MAX_MEDKITS,"reserved shares, explicit Alt+E handoff, unused reservations release after timeout")
 press(w);ck(depot.shared_stock==1,"full actor cannot waste a remaining portion")
 depot.queue_free();await get_tree().process_frame
 var mods:=UpgradeManager.get_stratagem_modifiers("resupply",2,"a");w.spawn_resupply_crate(at,int(mods.resupply_bonus),mods);depot=box(w)
 p.medkits=0;p.health=p.max_health*.6;press(w)
 var healing:=depot.shared_total==6 and depot.shared_stock==5 and p.medkits==p.MAX_MEDKITS and is_equal_approx(p.health,p.max_health)
 depot.queue_free();await get_tree().process_frame
 mods=UpgradeManager.get_stratagem_modifiers("resupply",2,"b");w.spawn_resupply_crate(at,int(mods.resupply_bonus),mods);depot=box(w)
 move(q,depot.global_position+Vector2(120,0));q.medkits=0;press(w,true)
 ck(healing and depot.shared_total==5 and depot.shared_stock==4 and q.medkits==q.MAX_MEDKITS and depot.shared_share_radius==140.,"both real branches: six medical portions or five and extended transfer")
 finish()
