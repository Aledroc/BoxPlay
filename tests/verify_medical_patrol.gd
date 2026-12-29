extends Node
const INSPECT:=preload("res://tests/inspect_puzzle_driver.gd")
const AUDIT:=preload("res://tests/audit_puzzle_driver.gd")
const WORLD:=preload("res://world/missions/mission_world.tscn")
var failures:=0
func check(ok:bool,msg:String)->void:
 print("MEDICAL_PATROL ",msg," ok=",ok)
 if not ok:failures+=1
func _ready()->void:run.call_deferred()
func press(w:MissionWorld,shift:bool=false,alt:bool=false)->void:
 var e:=InputEventKey.new();e.keycode=KEY_E;e.pressed=true;e.shift_pressed=shift;e.alt_pressed=alt;w._input(e)
func run()->void:
 var seed_value:=-1
 for seed in range(1,81):
  if "side_mia" in MissionGenerator.generate_summary(seed,2).side_types:seed_value=seed;break
 var w:=WORLD.instantiate() as MissionWorld
 w.mission_seed=seed_value;w.difficulty_index=2;w.field_terminals_enabled=true;add_child(w)
 for i in 15:await get_tree().physics_frame
 w.set_process(false);w.set_physics_process(false);w._end_intro();w.phase="station"
 for z in w.enemies():z.queue_free()
 await get_tree().process_frame
 var job:RefCounted
 for j in w.side_jobs:
  if j.id=="side_mia":job=j;break
 if not is_instance_valid(job):check(false,"generated optional patrol");get_tree().quit(1);return
 var p:=w._get_local_player();p.set_physics_process(false);p.input_locked=false
 job.tick(.5)
 if not job.ready:check(false,"actual patrol layout");get_tree().quit(1);return
 p.global_position=job.trace
 if not w._open_field_terminal(p) or not INSPECT.solve(w._field_terminal,true):check(false,"actual patrol inspection");get_tree().quit(1);return
 job.tick(3.1)
 p.global_position=job.scout.global_position;press(w)
 check(job.stage==2 and job.follow_owner==1,"original clue and explicit escort claim")
 var origin:=Vector2.INF;var safe_patient:=Vector2.INF
 for base in [job.scout.global_position,w.landing_pos+Vector2(240,160),w.landing_pos+Vector2(180,-160),w.landing_pos+Vector2(140,0)]:
  var near:=w._trophy_drop_anchor(Vector2(base))
  if not w.is_spawn_pos_walkable(near,8.):continue
  for i in 16:
   var c:=near+Vector2.from_angle(TAU*float(i)/16.)*56.
   if w.field_medical_transport.placement_valid(c):origin=c;safe_patient=near;break
  if origin.is_finite():break
 if not origin.is_finite():check(false,"safe vehicle site");get_tree().quit(1);return
 var n:Node2D=job.scout;n.global_position=safe_patient;p.global_position=safe_patient
 var car:=w.spawn_equipment_drop("transport_evacuator",origin,{"branch_id":"a","pack_level":3}) as JeepM151
 if not is_instance_valid(car):check(false,"delivery");get_tree().quit(1);return
 car.set_physics_process(false)
 var m:=w.field_medical_transport
 press(w,true);m.tick(1.7);job.tick(.1)
 var boarded:bool=car.medical_patient==2 and car.medical_patient_hp==-1 and not n.visible and n.has_meta("medical_transport_car")
 check(boarded and job.rings().size()==1 and job.status().contains("САЛОНЕ"),"same scout hidden; only meeting marker, no fabricated HP")
 if not boarded:print("DIAG ",m.action_for(p)," ",p.global_position," ",car.global_position," ",n.global_position);get_tree().quit(1);return
 var packet:PackedByteArray=job.pack()
 check(packet.size()==18 and bool(packet[0]&64) and (packet[0]&3)==2,"compact side payload flags cabin independently of receipt")
 var stock:=car.medical_charges;p.health=p.max_health
 press(w,false,true)
 check(car.medical_charges==stock,"no fake treatment on patrol without HP")
 # Drive a short physical movement before controlled arrival at the meeting.
 p.global_position=car.global_position+Vector2(0,20);check(car.enter(p),"solo driver")
 var before:=car.global_position
 for i in 8:
  var v:=Vector2.from_angle(TAU*float(i)/8.)*36.
  if not car.test_move(car.global_transform,v):car.move_and_collide(v);break
 car._sync_riders();job.tick(.1);m.tick(.1)
 check(car.global_position.distance_to(before)>10. and n.global_position.distance_to(car.global_position)<1. and not n.visible,"actual drive carries original scout")
 car.global_position=job.meeting;car._sync_riders();job.tick(.1);m.tick(.1)
 check(job.stage==2 and not job.done and n==job.scout,"arrival in vehicle never completes objective")
 # Unload at nearby walkable ground, then complete ordinary walk.
 press(w,true)
 check(car.medical_patient==0 and n.visible and not n.has_meta("medical_transport_car") and w.mission_cargo_ground_valid(n.global_position) and job.stage==2,"safe unload without automatic receipt")
 car.leave(p,true);p.global_position=job.meeting
 for i in 200:
  job.tick(.1)
  if job.stage==3:break
 check(job.stage==3 and not job.done and w._side_bonus()==0,"arrival after unload still requires original receipt")
 if not w._open_field_terminal(p) or not AUDIT.solve(w._field_terminal):check(false,"original receipt terminal");get_tree().quit(1);return
 job.tick(.1)
 check(job.done and job.stage==3 and n==job.scout and w._completed_side_ids().has(job.id),"existing optional objective completes after receipt")
 w._evacuated_slots.append(1)
 var report:=w.build_mission_summary(true,false)
 check(int(report.xp_breakdown.side_bonus)==job.bonus_xp,"ordinary reward only")
 print("MEDICAL_PATROL_RESULT failures=",failures);get_tree().quit(1 if failures else 0)
