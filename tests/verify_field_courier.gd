extends Node
const WORLD:=preload("res://world/missions/mission_world.tscn")
var failures:=0
func check(ok:bool,msg:String)->void:
 print("FIELD_COURIER ",msg," ok=",ok)
 if not ok:failures+=1
func _ready()->void:run.call_deferred()
func press(w:MissionWorld,shift:bool=false)->void:
 var e:=InputEventKey.new();e.keycode=KEY_E;e.physical_keycode=KEY_E;e.pressed=true;e.shift_pressed=shift;w._input(e)
func run()->void:
 var seed_value:=-1
 for seed in range(1,81):
  if MissionGenerator.generate_summary(seed,2).stations.any(func(st):return st.objective.mode=="search"):seed_value=seed;break
 var w:=WORLD.instantiate() as MissionWorld
 w.mission_seed=seed_value;w.difficulty_index=2;w.field_terminals_enabled=false;add_child(w)
 for i in 12:await get_tree().physics_frame
 w.set_process(false);w.set_physics_process(false);w._end_intro();w.phase="station"
 for n in w.enemies():n.queue_free()
 await get_tree().process_frame
 var obj:MissionObjective
 for o in w.objectives:
  if o.mode=="search":obj=o;break
 if not obj:check(false,"generated search");get_tree().quit(1);return
 var p:=w._get_local_player();p.set_physics_process(false);p.input_locked=false;w.station_index=obj.index
 p.global_position=obj.zone;w._tick_station(0.)
 for i in 6:
  if obj.stage>=obj.route.size():break
  p.global_position=obj.checkpoint;obj.tick(float(obj.route[obj.stage][3])+.1)
  for enemy in w.enemies():enemy.set_physics_process(false);enemy.global_position+=Vector2(700,700)
  if obj.stage<obj.route.size():p.global_position=obj.checkpoint;obj.tick(.1)
 if obj.cargo.size()<2 or obj.stage<obj.route.size():check(false,"actual search cargo stage");get_tree().quit(1);return
 var items:=obj.cargo.duplicate();var a:Dictionary=items[0];var b:Dictionary=items[1]
 var m:=w.field_packs;var c:RefCounted=m.courier
 # Deliver and wear the actual pack before picking up hand cargo.
 var origin:Vector2=a.box.global_position+Vector2(62,0)
 for i in 12:
  var candidate:Vector2=a.box.global_position+Vector2.from_angle(TAU*i/12.)*62.
  if w.is_spawn_pos_walkable(candidate,12.):origin=candidate;break
 p.global_position=origin
 w.spawn_equipment_drop("pack_courier",origin,{"branch_id":"a","pack_level":3})
 var id:int=m.packs.keys()[0];p.global_position=m.packs[id].pos;press(w)
 var worn:bool=m._owned(p.player_index)==id
 p.set_meta("operation_backwear_animate",false)
 for i in 4:await get_tree().process_frame
 if p.visual_root.is_fitting_backwear():p.visual_root._backwear_age=-1.
 p.global_position=a.box.global_position;obj.tick(.1)
 p.global_position=b.box.global_position;obj.tick(.1)
 var previous_found:=int(obj.state.found)
 var hand:bool=p.carrying_cargo and a.carrier==p
 press(w)
 var loaded:bool=worn and hand and b.carrier==p and int(b.get("courier_slot",0))==id and not b.box.visible and int(m.packs[id].charges)==0 and p.carrying_cargo and p.has_meta("operation_courier_loaded")
 check(loaded and is_equal_approx(p.cargo_speed_factor(),.72*.94) and int(obj.state.found)==previous_found and StratagemData.required_rank("pack_courier")==6 and UpgradeManager.get_stratagem_modifiers("pack_courier",3,"a").pack_level==3,"ordinary hand and real second revealed document, speed/rank/branch, no duplicate")
 if not loaded:print("COURIER_DIAG worn=",worn," hand=",hand," cargo=",p.carrying_cargo," action=",m.action_for(p)," second_revealed=",b.get("revealed",false)," second_visible=",b.box.visible);get_tree().quit(1);return
 if OS.get_cmdline_user_args().has("--capture") and DisplayServer.get_name()!="headless":
  p.facing_direction=Vector2(-1,-1);p.reset_physics_interpolation();w.camera.zoom=Vector2.ONE*2.7;w.camera.global_position=p.global_position;w.camera.reset_smoothing();w.camera.force_update_scroll();w._hud.set_insertion_hud_alpha(1.);m.tick(.1)
  for i in 8:await get_tree().process_frame
  await RenderingServer.frame_post_draw;get_viewport().get_texture().get_image().save_png("/tmp/bl-field-courier.png")
 press(w,true);var first_guard:bool=m._owned(p.player_index)==id and int(b.get("courier_slot",0))==id
 press(w,true)
 var safe_release:bool=m._owned(p.player_index)==0 and b.carrier==null and b.box.visible and a.carrier==p and p.carrying_cargo and w.mission_cargo_ground_valid(b.box.global_position)
 # Re-wear the same delivered pack and recover the same two documents.
 obj.put_down(p);var pack_pos:Vector2=m.packs[id].pos
 p.global_position=pack_pos+Vector2(75,0);obj.tick(.1);p.global_position=pack_pos;press(w)
 p.set_meta("operation_backwear_animate",false)
 for i in 4:await get_tree().process_frame
 if p.visual_root.is_fitting_backwear():p.visual_root._backwear_age=-1.
 p.global_position=a.box.global_position;obj.tick(.1)
 p.global_position=b.box.global_position;obj.tick(.1);m.tick(.8);press(w)
 var recovered:bool=m._owned(p.player_index)==id and a.carrier==p and b.carrier==p and int(b.get("courier_slot",0))==id and p.carrying_cargo
 if not recovered:
  print("COURIER_RECOVER_DIAG ",m._owned(p.player_index)," hand=",p.carrying_cargo," a=",a.carrier," b=",b.carrier," action=",m.action_for(p)," guard=",first_guard," release=",safe_release)
  check(false,"actual recovery of released item");get_tree().quit(1);return
 # Actual extra slot delivery at the expanded A3 receipt radius; hand stays.
 var receive:Vector2=obj.dropoff+Vector2(49,0)
 for i in 12:
  var candidate:=obj.dropoff+Vector2.from_angle(TAU*i/12.)*49.
  if w.is_spawn_pos_walkable(candidate,0.):receive=candidate;break
 p.global_position=receive;obj.tick(.1);m.tick(.8)
 var extra_only:bool=int(obj.state.delivered)==1 and p.carrying_cargo and a.carrier==p and not c.links.has(id) and int(m.packs[id].charges)==1
 p.global_position=obj.dropoff;obj.tick(.1);m.tick(.8)
 check(first_guard and safe_release and recovered and extra_only and int(obj.state.delivered)==2 and not p.carrying_cargo and is_equal_approx(p.cargo_speed_factor(),1.),"actual separate receipt credits second and restores normal hand state")
 # Use another real document, if present, with primary from the ordinary
 # slot. To avoid fabricating extra quest items, reuse the fixture's remaining
 # existing documents, starting from the third and fourth cache.
 if items.size()>=4 and obj.cargo.size()>=2:
  var third:Dictionary=items[2];var fourth:Dictionary=items[3]
  p.global_position=third.box.global_position;obj.tick(.1)
  p.global_position=fourth.box.global_position;obj.tick(.1);press(w)
  var had:bool=int(fourth.get("courier_slot",0))==id
  press(w,true);var guarded:bool=m._owned(p.player_index)==id and had
  press(w,true);var dropped:bool=m._owned(p.player_index)==0 and fourth.carrier==null and fourth.box.visible and p.carrying_cargo and third.carrier==p
  check(had and guarded and dropped and w.mission_cargo_ground_valid(fourth.box.global_position),"loaded shift+E guard and same physical document safe release")
 else:
  check(not c.links.has(id) and int(m.packs[id].charges)==1,"finite storage remains clear after actual receipt")
 print("FIELD_COURIER_RESULT failures=",failures);get_tree().quit(1 if failures else 0)
