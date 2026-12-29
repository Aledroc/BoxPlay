extends Node
var failures:=0
func check(ok:bool,msg:String)->void:
 print("FIELD_SIGNAL_MIST ",msg," ok=",ok)
 if not ok:failures+=1
func _ready()->void:run.call_deferred()
func press(w:MissionWorld)->void:
 var key:=InputEventKey.new();key.keycode=KEY_E;key.pressed=true;w._input(key)
func run()->void:
 var w:=load("res://world/missions/mission_world.tscn").instantiate() as MissionWorld
 w.mission_seed=22;w.difficulty_index=4;w.field_terminals_enabled=false;add_child(w)
 for i in 15:await get_tree().physics_frame
 w.set_process(false);w.set_physics_process(false);w._end_intro();w.phase="station";w.station_index=0
 var p:=w._get_local_player();p.set_physics_process(false);p.input_locked=false;p.spawn_invulnerability_timer=0.;p.lobby_invulnerable=false
 var origin:=w.landing_pos+Vector2(140,0)
 p.global_position=origin
 var victim:CreatureBase
 for z in w.enemies():
  z.set_physics_process(false)
  if not is_instance_valid(victim):victim=z;z.global_position=origin+Vector2(40,0)
  else:z.global_position+=Vector2(650,650)
 if not is_instance_valid(victim):victim=w.spawn_zombie(origin+Vector2(40,0),"normal",false);victim.set_physics_process(false)
 var m:=w.field_signal_mists;var ctrl:=w.stratagem_controller
 ctrl.configure(["support_smoke"],{"support_smoke":3},true,{"support_smoke":"b"})
 ctrl.armed_stratagem_id="support_smoke"
 var hp:=p.health;var enemy_hp:float=victim.health if is_instance_valid(victim) else 0.
 var thrown:bool=ctrl.throw_beacon(origin,p,w)
 var delay:float=ctrl.active_beacons[0].timer if thrown else -1.
 ctrl.tick(2.,w);m.tick(.8)
 if m.records.is_empty():check(false,"real beacon delivery");get_tree().quit(1);return
 var id:int=m.records.keys()[0];var r:Dictionary=m.records[id];p.global_position=r.pos;m.tick(.05)
 w._update_minimap(1.)
 var visible:bool=w._hud.tactical_map.objective_data.any(func(row):return bool(row.get("signal_area",false)))
 check(thrown and is_equal_approx(delay,1.875) and hp==p.health and (not is_instance_valid(victim) or enemy_hp==victim.health) and p.has_meta("operation_signal_mist") and visible and StratagemData.required_rank("support_smoke")==8,"actual B2 delivery, no HP effect, B1 visible map")
 press(w);press(w)
 check(r.marked and w.active_pings.size()==1 and w.active_pings[0].kind=="signal" and is_equal_approx(float(w.active_pings[0].ttl),24.),"solo E publishes one finite B3 ground mark, no duplicate")
 p.global_position=Vector2(r.pos)+Vector2(170,0);m.tick(.1)
 var left:=not p.has_meta("operation_signal_mist")
 m.tick(40.);w._tick_pings(40.)
 var expired:bool=m.records.is_empty() and m.art.is_empty()
 var scenic:=origin+Vector2(260,100)
 if w.is_spawn_pos_walkable(scenic,16.):origin=scenic
 p.global_position=origin
 w.spawn_equipment_drop("support_smoke",origin,{"branch_id":"a","pack_level":3})
 if m.records.is_empty():check(false,"second A branch");get_tree().quit(1);return
 id=int(m.records.keys()[0]);r=m.records[id];p.global_position=Vector2(r.pos)+Vector2(-20,8);m.tick(.7)
 var a_style:bool=is_equal_approx(float(r.ttl),37.3) and is_equal_approx(float(m.art[id].get_node("Veil").material.get_shader_parameter("edge_softness")),.42)
 if OS.get_cmdline_user_args().has("--capture") and DisplayServer.get_name()!="headless":
  p.facing_direction=Vector2(1,-1);p.reset_physics_interpolation()
  if is_instance_valid(victim):victim.global_position=Vector2(r.pos)+Vector2(36,8);victim.reset_physics_interpolation()
  w.camera.zoom=Vector2.ONE*1.7;w.camera.global_position=Vector2(r.pos);w.camera.reset_smoothing();w.camera.force_update_scroll();w._hud.set_insertion_hud_alpha(1.)
  for i in 10:await get_tree().process_frame
  await RenderingServer.frame_post_draw;get_viewport().get_texture().get_image().save_png("/tmp/bl-field-signal-mist.png")
 m.tick(33.)
 check(left and expired and a_style and r.warned and p.has_meta("operation_signal_mist"),"leaving clears state, A duration/edge and one warning")
 m.tick(6.)
 check(m.records.is_empty() and not p.has_meta("operation_signal_mist"),"expiry clears actor state and art")
 print("FIELD_SIGNAL_MIST_RESULT failures=",failures);get_tree().quit(1 if failures else 0)
