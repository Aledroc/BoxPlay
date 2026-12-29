extends Node
var failures:=0
func check(ok:bool,msg:String)->void:
 print("FIELD_CROSSING ",msg," ok=",ok)
 if not ok:failures+=1
func _ready()->void:run.call_deferred()
func frames(n:int=5)->void:
 for i in n:await get_tree().physics_frame
 await get_tree().process_frame
func press(w:MissionWorld,shift:bool=false)->void:
 var key:=InputEventKey.new();key.keycode=KEY_E;key.pressed=true;key.shift_pressed=shift;w._input(key)
func origin_for(w:MissionWorld)->Vector2:
 for river in w.plan.rivers:
  var ps:PackedVector2Array=river.points
  for i in range(2,ps.size()-2,3):
   var a:=ps[i]+(ps[i+1]-ps[i-1]).normalized().orthogonal()*(RiverGenerator.width_at(river,i)*.65+25.)
   if not w.field_crossings._route_for(a).is_empty():return a
 return Vector2.INF
func run()->void:
 var w:=load("res://world/missions/mission_world.tscn").instantiate() as MissionWorld
 w.mission_seed=777;w.difficulty_index=1;w.field_terminals_enabled=false;add_child(w)
 await frames(15);w.set_process(false);w.set_physics_process(false);w._end_intro();w.phase="station";w.station_index=0
 var p:=w._get_local_player();p.set_physics_process(false);p.input_locked=false
 for z in w.enemies():z.set_physics_process(false);z.global_position+=Vector2(650,650)
 var m:=w.field_crossings;var origin:=origin_for(w)
 if not origin.is_finite():check(false,"generated usable river");get_tree().quit(1);return
 w.spawn_equipment_drop("field_crossing",origin,{"branch_id":"a","pack_level":3})
 if m.records.is_empty():check(false,"actual delivery");get_tree().quit(1);return
 var id:int=m.records.keys()[0];var r:Dictionary=m.records[id];var a:Vector2=r.a;var b:Vector2=r.b
 p.global_position=a;await frames();var dry:=is_equal_approx(p.terrain_mobility_mult(),1.)
 var hit:=p.move_and_collide(Vector2(r.center)-p.global_position);await frames()
 var baseline:=is_equal_approx(p.terrain_mobility_mult(),.25) and bool(p.get_meta("in_deep_water",false)) and hit==null
 p.global_position=a;await frames();press(w);p.global_position+=Vector2(17,0);m.tick(.2)
 var cancel:bool=m.sessions.is_empty() and int(r.checked[0])==0
 p.global_position=a;press(w);m.tick(3.)
 p.global_position=b;await frames();press(w);m.tick(3.)
 var active:bool=int(r.mode)==1 and int(r.charges)==9 and is_equal_approx(float(r.ttl),60.)
 check(dry and baseline and cancel and active and StratagemData.required_rank("field_crossing")==6 and UpgradeManager.get_stratagem_modifiers("field_crossing",3,"a").pack_level==3,"actual dry and deep water, solo two banks, cancel, rank and A branch")
 if not active:print("CROSS_DIAG ",m.action_for(p)," checked=",r.checked," sessions=",m.sessions," a=",a," b=",b);get_tree().quit(1);return
 p.global_position=a;await frames();var h:=p.move_and_collide(Vector2(r.center)-p.global_position);await frames();m.tick(.1)
 var improved:=is_equal_approx(p.terrain_mobility_mult(),.78) and int(r.charges)==8 and h==null
 var before:=p.global_position;p.is_remote_controlled=true;p.remote_move_vec=a.direction_to(b);p.move_velocity=Vector2.ZERO
 for i in 3:p._handle_movement(.1)
 p.is_remote_controlled=false
 var motion:=p.global_position.distance_to(before)>2. and p.move_velocity.length()>p.speed*.25
 m.tick(.1);var conserved:bool=int(r.charges)==8
 check(improved and motion and conserved,"real movement on active strip consumes once; no collision change")
 if OS.get_cmdline_user_args().has("--capture") and DisplayServer.get_name()!="headless":
  p.global_position=Vector2(r.center)+a.direction_to(b)*12.;p.facing_direction=a.direction_to(b);p.reset_physics_interpolation()
  w.camera.zoom=Vector2.ONE*1.65;w.camera.global_position=(a+b)*.5;w.camera.reset_smoothing();w.camera.force_update_scroll();w._hud.set_insertion_hud_alpha(1.);m.tick(.1)
  for i in 10:await get_tree().process_frame
  await RenderingServer.frame_post_draw;get_viewport().get_texture().get_image().save_png("/tmp/bl-field-crossing.png")
 m.tick(65.)
 var expired:=int(r.mode)==2 and is_equal_approx(p.terrain_mobility_mult(),.25) and not p.has_meta("operation_crossing_speed")
 var exit_hit:=p.move_and_collide(b-p.global_position);await frames()
 var exited:=exit_hit==null and p.global_position.distance_to(b)<2. and not bool(p.get_meta("in_deep_water",false))
 var other:Dictionary=m._route_for(p.global_position,r.center)
 var moved:bool=false
 if not other.is_empty():press(w,true);moved=int(r.mode)==0 and not r.replay and Vector2(r.center).distance_to((a+b)*.5)>90.
 check(expired and exited and moved,"expiry restores wading and safe exit; one actual relocation")
 print("FIELD_CROSSING_RESULT failures=",failures);get_tree().quit(1 if failures else 0)
