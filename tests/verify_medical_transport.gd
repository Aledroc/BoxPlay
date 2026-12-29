extends Node
const WORLD:=preload("res://world/missions/mission_world.tscn")
var failures:=0
func check(ok:bool,msg:String)->void:
 print("MEDICAL_TRANSPORT ",msg," ok=",ok)
 if not ok:failures+=1
func _ready()->void:run.call_deferred()
func press(w:MissionWorld,shift:bool=false,alt:bool=false)->void:
 var e:=InputEventKey.new();e.keycode=KEY_E;e.pressed=true;e.shift_pressed=shift;e.alt_pressed=alt;w._input(e)
func run()->void:
 var seed_value:=-1
 for seed in range(1,81):
  if MissionGenerator.generate_summary(seed,2).stations.any(func(st):return st.objective.mode=="rescue"):seed_value=seed;break
 var w:=WORLD.instantiate() as MissionWorld
 w.mission_seed=seed_value;w.difficulty_index=2;w.field_terminals_enabled=false;add_child(w)
 for i in 15:await get_tree().physics_frame
 w.set_process(false);w.set_physics_process(false);w._end_intro();w.phase="station"
 for n in w.enemies():n.queue_free()
 await get_tree().process_frame
 var obj:MissionObjective
 for o in w.objectives:
  if o.mode=="rescue":obj=o;break
 if not obj:check(false,"real rescue");get_tree().quit(1);return
 w.station_index=obj.index
 var p:=w._get_local_player();p.set_physics_process(false);p.input_locked=false
 p.global_position=obj.zone;w._tick_station(0.)
 for i in 5:
  if obj.stage>=obj.route.size():break
  p.global_position=obj.checkpoint;obj.tick(float(obj.route[obj.stage][3])+.1)
  for enemy in w.enemies():enemy.set_physics_process(false);enemy.global_position+=Vector2(700,700)
  if obj.stage<obj.route.size():p.global_position=obj.checkpoint;obj.tick(.1)
 p.global_position=obj.zone;obj.tick(2.1)
 if not obj.state.has("prisoners") or obj.state.prisoners.is_empty():check(false,"real prisoners");get_tree().quit(1);return
 var a:Dictionary=obj.state.prisoners[0];var n:Node2D=a.node
 for k in range(1,obj.state.prisoners.size()):obj.state.prisoners[k].node.global_position+=Vector2(180,180)
 p.global_position=n.global_position;press(w)
 var origin:=Vector2.INF;var safe_patient:=Vector2.INF
 for base in [w.landing_pos+Vector2(240,160),w.landing_pos+Vector2(180,-160),w.landing_pos+Vector2(140,0),n.global_position]:
  var near:=w._trophy_drop_anchor(Vector2(base))
  if not w.is_spawn_pos_walkable(near,8.):continue
  for i in 16:
   var c:=near+Vector2.from_angle(TAU*float(i)/16.)*56.
   if w.field_medical_transport.placement_valid(c):
    origin=c;safe_patient=near;break
  if origin.is_finite():break
 if not origin.is_finite():check(false,"dry vehicle delivery site");get_tree().quit(1);return
 n.global_position=safe_patient;p.global_position=safe_patient
 var ctrl:=w.stratagem_controller;ctrl.configure(["transport_evacuator"],{"transport_evacuator":3},true,{"transport_evacuator":"a"})
 ctrl.armed_stratagem_id="transport_evacuator";var thrown:=ctrl.throw_beacon(origin,p,w)
 var payload_ok:=false
 if thrown and not ctrl.active_beacons.is_empty():
  var visual:Node=ctrl.active_beacons[0].visual
  payload_ok=is_instance_valid(visual) and visual.payload.resource_path.ends_with("transport_evacuator.svg") and visual.payload.get_width()==288
 check(payload_ok,"actual delivery visual uses complete medical cargo")
 ctrl.tick(5.1,w)
 var m:=w.field_medical_transport
 if m.records.is_empty():check(false,"real controller delivery");get_tree().quit(1);return
 var r:Dictionary=m.records.values()[0];var car:JeepM151=r.car;car.set_physics_process(false)
 a.hp=30.
 press(w,true);m.tick(1.7)
 var atlas:=JeepM151.MEDICAL_SEAT_ART.get_image();var all_cells:=true
 for row in 3:
  for oct in 8:
   var rect:=atlas.get_region(Rect2i(oct*64,row*64,64,64)).get_used_rect()
   all_cells=all_cells and rect.has_area() and rect.position.x>=1 and rect.position.y>=1 and rect.end.x<=63 and rect.end.y<=63
 check(all_cells,"all twenty-four native medical-seat views fit the actual atlas cells")
 var loaded:bool=car.medical_patient>0 and not n.visible and n.has_meta("medical_transport_car") and int(a.owner)==1 and car.medical_charges==4
 check(thrown and int(ctrl.uses_left["transport_evacuator"])==1 and loaded and car.medical_variant and car.first_free_seat()==0 and StratagemData.required_rank("transport_evacuator")==11,"real call, rank, reserved patient slot and actual rescue record")
 if not loaded:print("MED_TRANS_DIAG ",m.action_for(p)," pos ",p.global_position," car ",car.global_position," npc ",n.global_position," aowner=",a.owner," pending=",r.pending);get_tree().quit(1);return
 p.global_position=car.global_position+Vector2(80,0);press(w,false,true);var first:bool=is_equal_approx(float(a.hp),58.) and car.medical_charges==3
 p.global_position=car.global_position+Vector2(30,0)
 var boarded:=car.enter(p)
 var before:=car.global_position;var travel:=Vector2.ZERO
 for i in 8:
  var v:=Vector2.from_angle(TAU*float(i)/8.)*36.
  if not car.test_move(car.global_transform,v):travel=v;break
 if travel!=Vector2.ZERO:car.move_and_collide(travel);car._sync_riders()
 obj.tick(.1);m.tick(.1)
 check(boarded and car.driver==p and car.global_position.distance_to(before)>10. and n.global_position.distance_to(car.global_position)<1.,"actual vehicle movement carries same rescue NPC")
 # Stop and restore real game HP, never grant ammunition or duplicate patient.
 press(w,false,true);var second:bool=is_equal_approx(float(a.hp),80.) and car.medical_charges==2
 press(w,false,true);var refused:bool=car.medical_charges==2
 if OS.get_cmdline_user_args().has("--capture") and DisplayServer.get_name()!="headless":
  car.rotation=PI*.25;car._view.rotation=-car.rotation;car._art.drive(Vector2.from_angle(car.rotation),0.);car._sync_riders();m.tick(.1)
  w.camera.zoom=Vector2.ONE*2.7;w.camera.global_position=car.global_position;w.camera.reset_smoothing();w.camera.force_update_scroll();w._hud.set_insertion_hud_alpha(1.)
  for i in 10:await get_tree().process_frame
  await RenderingServer.frame_post_draw;get_viewport().get_texture().get_image().save_png("/tmp/bl-medical-transport.png")
 var extract:=w.extract_pos
 var target:=extract
 for i in 8:
  var c:=extract+Vector2.from_angle(TAU*float(i)/8.)*25.
  if w.is_spawn_pos_walkable(c,12.):target=c;break
 car.global_position=target;car._sync_riders();obj.tick(.1);m.tick(.1)
 var no_auto:bool=not bool(a.rescued) and car.medical_patient>0
 press(w,true);var dropped:bool=car.medical_patient==0 and n.visible and not n.has_meta("medical_transport_car") and w.mission_cargo_ground_valid(n.global_position)
 obj.tick(.1);m.tick(.1)
 print("MED_RECEIPT_DIAG first=",first," second=",second," refused=",refused," no_auto=",no_auto," dropped=",dropped," rescued=",a.rescued," count=",obj.state.rescued," pos=",n.global_position if is_instance_valid(n) else Vector2.ZERO," extract=",extract)
 check(first and second and refused and no_auto and dropped and bool(a.rescued) and int(obj.state.rescued)>=1,"finite aid, no automatic credit, safe unload and original mission receipt")
 if obj.state.prisoners.size()>1 and not bool(obj.state.prisoners[1].get("rescued",false)) and is_instance_valid(obj.state.prisoners[1].node):
  var other:Dictionary=obj.state.prisoners[1];var second_n:Node2D=other.node
  car.leave(p,true);car.global_position=origin;second_n.global_position=safe_patient;p.global_position=safe_patient
  press(w);press(w,true);m.tick(2.)
  var was_loaded:bool=car.medical_patient>0 and not second_n.visible
  p.spawn_invulnerability_timer=3.;car.die();m.tick(.1)
  check(was_loaded and second_n.visible and not second_n.has_meta("medical_transport_car") and w.mission_cargo_ground_valid(second_n.global_position),"destroyed carrier restores actual other civilian to dry ground")
 await get_tree().create_timer(.7).timeout
 print("MEDICAL_TRANSPORT_RESULT failures=",failures);get_tree().quit(1 if failures else 0)
