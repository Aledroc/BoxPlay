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
 var sp:=Vector2(r.pos)+Vector2(115,0)
 var sid:int=m.deliver("field_stasis",sp,{"branch_id":"a","pack_level":3})
 var sr:Dictionary=m.devices[sid];sp=sr.pos;p.global_position=sp
 var q:=w._spawn_player_for_slot(2);q.set_physics_process(false);w._equip_operation_actor(q,p);q.global_position=sp+Vector2(10,0);q.input_locked=false
 var started:bool=m.interact(p);var confirmed:bool=m.interact(q);m.tick(.2)
 var qz:=w.spawn_zombie(sp+Vector2(24,0),"normal",false);qz.set_physics_process(false);var qhp:=qz.health
 m.tick(.6)
 var slow:bool=sr.active and int(sr.reserve)==5 and qz.has_status(DamageSystem.STATUS_SLOW) and qz.get_status_speed_mult()<1. and is_equal_approx(qz.health,qhp) and not q.has_status(DamageSystem.STATUS_SLOW)
 check(started and confirmed and slow and int(UpgradeManager.get_stratagem_modifiers("field_stasis",3,"a").pack_level)==3,"actual partner confirmation, virtual slow and no player status")
 if OS.get_cmdline_user_args().has("--capture") and DisplayServer.get_name()!="headless":
  p.global_position=sp+Vector2(-24,10);q.global_position=sp+Vector2(30,8);p.reset_physics_interpolation();q.reset_physics_interpolation()
  z.global_position=r.pos+Vector2(-20,-15);qz.global_position=sp+Vector2(15,-28);z.reset_physics_interpolation();qz.reset_physics_interpolation()
  w.camera.zoom=Vector2.ONE*2.35;w.camera.global_position=(Vector2(r.pos)+sp)*.5;w.camera.reset_smoothing();w.camera.force_update_scroll();w._hud.set_insertion_hud_alpha(1.);m.tick(.05)
  for i in 8:await get_tree().process_frame
  await RenderingServer.frame_post_draw;get_viewport().get_texture().get_image().save_png("/tmp/bl-field-wards.png")
 p.global_position=sp;var stopped:bool=m.interact(p);m.tick(1.)
 var no_drain:bool=not sr.active and int(sr.reserve)==5
 var restart:bool=m.interact(p);m.tick(1.3)
 for i in 5:
  var next:=w.spawn_zombie(sp+Vector2(20+i*3,0),"normal",false);next.set_physics_process(false)
 m.tick(.6)
 check(stopped and no_drain and restart and int(sr.reserve)==0 and not sr.active and m.art[sid].get_node("WardGround").charges==0 and m.state().size()==24,"shared controls, finite stock, replicated marks exhausted")
 print("FIELD_WARDS_RESULT failures=",failures);get_tree().quit(1 if failures else 0)
