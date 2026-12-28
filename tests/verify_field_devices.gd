extends Node
var failures:=0
func check(ok:bool,msg:String)->void:
 print("FIELD_DEVICES ",msg," ok=",ok)
 if not ok:failures+=1
func _ready()->void:run.call_deferred()
func run()->void:
 var nm:=get_node("/root/NetworkManager");nm.operation_slot_layout=true
 var w:=load("res://world/missions/mission_world.tscn").instantiate() as MissionWorld
 w.mission_seed=22;w.difficulty_index=7;w.strict_operation_slots=true;w.local_stratagems=["field_lantern","field_lure"];add_child(w)
 for i in 12:await get_tree().physics_frame
 w.set_process(false);w.set_physics_process(false);w._end_intro();w.phase="station";w.station_index=0
 var p:=w._get_local_player();p.set_physics_process(false);p.input_locked=false
 for z in w.enemies():z.set_physics_process(false)
 var origin:=p.global_position+Vector2(70,0)
 for i in 12:
  var point:=p.global_position+Vector2.from_angle(TAU*i/12.)*130.
  if w.is_spawn_pos_walkable(point,16.):origin=point;break
 p.global_position=origin
 var m:=w.field_devices
 w.spawn_equipment_drop("field_lantern",origin,{"branch_id":"b","pack_level":3})
 var id:int=m.devices.keys()[0];var r:Dictionary=m.devices[id]
 var e:=InputEventKey.new();e.keycode=KEY_E;e.pressed=true
 w._input(e);m.tick(.5);m.tick(1.0)
 var lit:bool=r.active and is_instance_valid(m.art[id].get_node_or_null("WarmLight")) and is_equal_approx(float(r.remaining),74.)
 w._input(e);m.tick(10.)
 var paused:bool=not r.active and is_equal_approx(float(r.remaining),74.) and not is_instance_valid(m.art[id].get_node_or_null("WarmLight"))
 var carried:bool=m.interact(p,true);p.global_position+=Vector2(20,0);m.tick(.1);var placed:bool=m.interact(p)
 check(lit and paused and carried and placed and r.carrier==0 and r.pos==p.global_position and StratagemData.required_rank("field_lantern")==3 and int(UpgradeManager.get_stratagem_modifiers("field_lantern",3,"b").pack_level)==3,"actual E lamp, pause, carry, rank and branch")
 var lure_pos:=p.global_position+Vector2(90,0)
 var lid:int=m.deliver("field_lure",lure_pos,{"branch_id":"a","pack_level":3})
 var lr:Dictionary=m.devices[lid];lure_pos=lr.pos;p.global_position=lure_pos
 var started:bool=m.interact(p);m.tick(1.3);p.global_position=lure_pos+Vector2(0,120)
 var z:=w.spawn_zombie(lure_pos+Vector2(22,0),"normal",false);z.set_physics_process(false)
 var special:=w.spawn_zombie(lure_pos+Vector2(-20,0),"brute",false);special.set_physics_process(false)
 m.tick(.6);z._find_nearest_target();special._find_nearest_target()
 var picked:bool=z.current_target==m.art[lid] and special.current_target!=m.art[lid] and lr.active
 p.global_position=z.global_position+Vector2(0,10);z._find_nearest_target()
 var near:bool=z.current_target==p
 p.global_position=lure_pos;m.interact(p);m.tick(.6)
 z._find_nearest_target()
 check(started and picked and near and z.current_target!=m.art[lid] and not lr.active and float(lr.remaining)>0.,"finite ordinary NPC effect, near player and special retained, manual stop")
 p.global_position=r.pos;m.interact(p);m.tick(.6)
 if OS.get_cmdline_user_args().has("--capture") and DisplayServer.get_name()!="headless":
  w.current_room.set_day_night(450.,true)
  p.global_position=r.pos+Vector2(-25,7);p.reset_physics_interpolation();w.camera.zoom=Vector2.ONE*2.7;w.camera.global_position=(Vector2(r.pos)+lure_pos)*.5;w.camera.reset_smoothing();w.camera.force_update_scroll();w._hud.set_insertion_hud_alpha(1.)
  for i in 10:await get_tree().process_frame
  await RenderingServer.frame_post_draw;get_viewport().get_texture().get_image().save_png("/tmp/bl-field-devices.png")
 m.tick(80.)
 check(not r.active and float(r.remaining)==0. and not is_instance_valid(m.art[id].get_node_or_null("WarmLight")) and m.state().size()==24,"device exhausts exactly and light removed; compact replication")
 print("FIELD_DEVICES_RESULT failures=",failures);get_tree().quit(1 if failures else 0)
