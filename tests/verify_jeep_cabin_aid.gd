extends Node
var failures:=0
func ck(ok:bool,msg:String)->void:
 print("CABIN_AID ",msg," ok=",ok)
 if not ok:failures+=1
func press(w:MissionWorld,alt:bool=true,car:JeepM151=null)->void:
 var e:=InputEventKey.new();e.keycode=KEY_E;e.physical_keycode=KEY_E;e.pressed=true;e.alt_pressed=alt
 w._input(e)
 # Explicitly exercise the actual ordinary vehicle input handler as a
 # regression check; a modifier must never toggle a seat.
 if is_instance_valid(car):car._unhandled_input(e)
func _ready()->void:run.call_deferred()
func run()->void:
 var w:=load("res://world/missions/mission_world.tscn").instantiate() as MissionWorld
 w.mission_seed=27;w.difficulty_index=2;add_child(w)
 for i in 12:await get_tree().physics_frame
 w.set_process(false);w.set_physics_process(false);w._end_intro();w.phase="station"
 for z in w.enemies():z.set_physics_process(false);z.global_position+=Vector2(700,700)
 var p:=w._get_local_player();var q:=w._spawn_player_for_slot(2);var r:=w._spawn_player_for_slot(3)
 for a in [p,q,r]:a.set_physics_process(false);a.input_locked=false
 var at:=w.landing_pos
 for i in 16:
  var c:=w.landing_pos+Vector2.from_angle(TAU*i/16.)*170.
  if w.is_spawn_pos_walkable(c,20.):at=c;break
 var car:=w.spawn_equipment_drop("jeep_m151",at) as JeepM151;car.set_physics_process(false)
 for a in [p,q,r]:a.global_position=car.global_position;ck(car.enter(a),"real occupied seat "+str(a.player_index))
 p.medkits=3;q.health=q.max_health*.4;r.health=r.max_health*.75
 q.apply_status(DamageSystem.STATUS_POISON,8.)
 var hp:=r.health
 w._update_ally_aid_prompt(p)
 ck(w._aid_prompt!=null and w._aid_prompt.visible and w._aid_prompt.text.contains("ALT+E") and w._nearest_cabin_ally_patient(p,car)==q,"stopped cabin offers the most injured teammate")
 press(w,true,car);w._tick_ally_aid(.35)
 ck(p.is_aiding_ally() and p in car.riders and q in car.riders and p.medkits==3 and q.health<q.max_health,"actual Alt+E starts aid while both seated and no kit spent yet")
 w._tick_ally_aid(2.)
 ck(q.health==q.max_health and not q.is_poisoned() and p.medkits==2 and r.health==hp and p in car.riders and q in car.riders and not p.is_aiding_ally(),"completion spends one helper kit, clears existing game status, and leaves seats intact")
 # Move before completion: no consumption or HP result.
 q.health=q.max_health*.3
 press(w,true,car);car.velocity=Vector2(50,0);w._tick_ally_aid(.2)
 ck(not p.is_aiding_ally() and p.medkits==2 and q.health<q.max_health,"motion cancels incomplete cabin aid")
 press(w,true,car)
 ck(not p.is_aiding_ally() and p in car.riders,"moving cabin refuses modifier without kicking player out")
 car.velocity=Vector2.ZERO;car._current_speed=0.
 press(w,true,car);press(w,true,car)
 ck(not p.is_aiding_ally() and p.medkits==2 and p in car.riders,"second Alt+E cancels without spending")
 press(w,true,car)
 press(w,false,car)
 w._tick_ally_aid(.2)
 ck(not p in car.riders and not p.is_aiding_ally() and p.medkits==2,"ordinary E exits and cancels")
 car.leave(q,true);car.leave(r,true)
 var med:=w.spawn_equipment_drop("transport_evacuator",at+Vector2(180,0)) as JeepM151
 med.set_physics_process(false);p.global_position=med.global_position;q.global_position=med.global_position
 ck(med.enter(p) and med.enter(q),"actual sanitary seats")
 ck(not w._request_ally_aid(p,true) and not p.is_aiding_ally() and p.medkits==2 and med.medical_charges>0,"sanitary car retains its separate aid resource")
 print("CABIN_AID_RESULT failures=",failures)
 get_tree().quit(1 if failures else 0)
