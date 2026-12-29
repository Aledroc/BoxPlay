extends Node
const Prep=preload("res://scripts/squad_preparation.gd")
var failures:=0
func check(ok:bool,msg:String)->void:
 print("FIELD_RELAY ",msg," ok=",ok)
 if not ok:failures+=1
func _ready()->void:run.call_deferred()
func press(w:MissionWorld,shift:bool=false)->void:
 var e:=InputEventKey.new();e.keycode=KEY_E;e.pressed=true;e.shift_pressed=shift;w._input(e)
func run()->void:
 var nm:=get_node("/root/NetworkManager");nm.operation_slot_layout=true
 var w:=load("res://world/missions/mission_world.tscn").instantiate() as MissionWorld
 w.mission_seed=22;w.difficulty_index=7;w.strict_operation_slots=true;w.local_stratagems=["field_relay"];add_child(w)
 for i in 12:await get_tree().physics_frame
 w.set_process(false);w.set_physics_process(false);w._end_intro();w.phase="station";w.station_index=0
 var p:=w._get_local_player();p.set_physics_process(false);p.input_locked=false
 for z in w.enemies():z.set_physics_process(false);z.global_position+=Vector2(650,650)
 var m:=w.field_relays
 var origin:=Vector2.INF
 for radius in [330.,480.,260.]:
  for i in 12:
   var point:Vector2=p.global_position+Vector2.from_angle(TAU*i/12.)*float(radius)
   if w.is_spawn_pos_walkable(point,20.) and w.archive_relay_reachable(p.global_position,point) and not m._route_for(point).is_empty():origin=point;break
  if origin.is_finite():break
 if not origin.is_finite():check(false,"reachable actual relay route");get_tree().quit(1);return
 p.global_position=origin
 w.spawn_equipment_drop("field_relay",origin,{"branch_id":"a","pack_level":3})
 var id:int=m.records.keys()[0];var r:Dictionary=m.records[id];p.global_position=r.pos
 var before:=w._side_intel_mask();press(w)
 if not r.active:
  print("RELAY_DIAG pos=",r.pos," action=",m.action_for(p)," candidates=",m._candidates(r.pos)," nav=",w._trophy_drop_nav_available())
  check(false,"actual two accessible marks");get_tree().quit(1);return
 var first:Vector2=r.points[0];var second:Vector2=r.points[1]
 w._update_minimap(1.)
 var visible:bool=w._hud.tactical_map.objective_data.any(func(row):return str(row.get("codename",""))=="СВЕРКА А")
 p.global_position=first;press(w);p.global_position+=Vector2(17,0);m.tick(.2)
 var cancelled:bool=int(r.charges)==3 and m.sessions.is_empty() and int(r.checked[0])==0
 p.global_position=first;press(w);m.tick(2.2);p.global_position=second;press(w);m.tick(2.2)
 var ping_ok:bool=w.active_pings.size()==2 and w.active_pings.all(func(pg):return pg.kind=="ground" and float(pg.ttl)==40.)
 p.global_position=r.pos;press(w,true)
 check(visible and cancelled and not r.active and int(r.charges)==2 and not r.replay and ping_ok and w._side_intel_mask()==before and w.shared_focus_ready==0. and StratagemData.required_rank("field_relay")==8 and UpgradeManager.get_stratagem_modifiers("field_relay",3,"a").pack_level==3,"solo route, cancellation, map and one record; recall and no hidden discovery")
 # Real cooperative route on the same station (different slot confirms B).
 w.squad_support_ids.append("shared_focus")
 p.global_position=r.pos;press(w)
 if not r.active:check(false,"second route");get_tree().quit(1);return
 first=r.points[0];second=r.points[1]
 var q:=w._spawn_player_for_slot(2);q.set_physics_process(false);w._equip_operation_actor(q,p);q.input_locked=false
 p.global_position=first+Vector2(-14,4);q.global_position=second+Vector2(14,4);press(w);var started:bool=m.interact(q)
 if OS.get_cmdline_user_args().has("--capture") and DisplayServer.get_name()!="headless":
  m.tick(.35);p.reset_physics_interpolation();q.reset_physics_interpolation();w.camera.zoom=Vector2.ONE*1.85;w.camera.global_position=(first+second+Vector2(r.pos))/3.;w.camera.reset_smoothing();w.camera.force_update_scroll();w._hud.set_insertion_hud_alpha(1.)
  for i in 8:await get_tree().process_frame
  await RenderingServer.frame_post_draw;get_viewport().get_texture().get_image().save_png("/tmp/bl-field-relay.png")
 m.tick(2.2)
 var shared:bool=started and not r.active and int(r.charges)==1 and int(r.checked[0])==p.player_index and int(r.checked[1])==q.player_index and w.shared_focus_ready==20. and Prep.required_rank("shared_focus")==12
 check(shared,"two independent real operators confirm and earn a single shared focus charge")
 # Actual ordinary E help, not a call to the multiplier by itself.
 p.global_position=first+Vector2(30,0);q.global_position=p.global_position+Vector2(10,0);p.medkits=2;q.health=q.max_health*.55
 var aid:bool=w._request_ally_aid(p);var duration:float=w._aid_sessions.get(p.player_index,{}).get("duration",0.)
 var speed:bool=aid and is_equal_approx(duration,w._squad_ally_aid_duration()*.85) and w.shared_focus_ready==0.
 w._tick_ally_aid(4.)
 check(speed and q.health==q.max_health and p.medkits==1 and w.shared_focus_ready==0. and w.shared_focus_cooldown>0. and not w.grant_shared_focus(p,q),"actual reciprocal aid uses boost once; no immediate stacking")
 print("FIELD_RELAY_RESULT failures=",failures);get_tree().quit(1 if failures else 0)
