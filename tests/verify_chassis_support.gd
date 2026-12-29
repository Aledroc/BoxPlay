extends Node
const PREP=preload("res://scripts/squad_preparation.gd")
var failures:=0
func check(ok:bool,msg:String)->void:
 print("CHASSIS_SUPPORT ",msg," ok=",ok)
 if not ok:failures+=1
func _ready()->void:run.call_deferred()
func run()->void:
 var nm:=get_node("/root/NetworkManager");nm.operation_slot_layout=true
 var w:=load("res://world/missions/mission_world.tscn").instantiate() as MissionWorld
 w.mission_seed=22;w.difficulty_index=4;w.strict_operation_slots=true;w.local_stratagems=["pack_repair"];add_child(w)
 for i in 12:await get_tree().physics_frame
 w.set_process(false);w.set_physics_process(false);w._end_intro();w.phase="station";w.station_index=0
 var p:=w._get_local_player();p.set_physics_process(false);p.input_locked=false;p.global_position=w.landing_pos+Vector2(140,0)
 var car:=w.spawn_equipment_drop("furry_mech",p.global_position+Vector2(52,0)) as FurryMech
 car.set_physics_process(false);car.health=car.max_health*.25;car.velocity=Vector2.ZERO
 var mgr:=w.field_packs
 w.spawn_equipment_drop("pack_repair",p.global_position,{"branch_id":"a","pack_level":3})
 var e:=InputEventKey.new();e.keycode=KEY_E;e.pressed=true;w._input(e)
 var uid:int=mgr._owned(p.player_index)
 p.set_meta("operation_backwear_animate",false)
 for i in 4:await get_tree().process_frame
 if p.visual_root.is_fitting_backwear():p.visual_root._backwear_age=-1.
 if uid==0:check(false,"E priority beside fictional chassis");get_tree().quit(1);return
 var initial:=car.health
 w._input(e);var started:bool=mgr.sessions.has(p.player_index)
 car.velocity=Vector2(10,0);mgr.tick(.2)
 var canceled:bool=not mgr.sessions.has(p.player_index) and car.health==initial and int(mgr.packs[uid].charges)==4
 car.velocity=Vector2.ZERO;w._input(e);mgr.tick(3.3)
 check(started and canceled and is_equal_approx(car.health,initial+car.max_health*.32) and int(mgr.packs[uid].charges)==3,"solo via E: movement cancels free, actual 32% game HP only")
 mgr.tick(1.);car.health=car.max_health
 var no_spend:bool=not mgr.interact(p) and int(mgr.packs[uid].charges)==3
 car.health=car.max_health*.6;car.velocity=Vector2.ZERO;w._input(e);p.health-=1.;mgr.tick(.2)
 check(not mgr.sessions.has(p.player_index) and is_equal_approx(car.health,car.max_health*.6) and int(mgr.packs[uid].charges)==3,"helper damage cancels without spending")
 p.health=p.max_health
 mgr.packs[uid].charges=0;p.refill_medkits();var crate:=w.spawn_supply(p.global_position+Vector2(15,0));crate.set_meta("field_cache",true);crate._collect_by(p)
 var finite:bool=int(mgr.packs[uid].charges)==1 and not crate.is_available
 check(no_spend and finite and not mgr.try_refill_repair(p) and PREP.required_rank("crew_vehicle")==10 and not PREP.unlocked_at_rank("crew_vehicle",9),"full HP does not spend, finite field cache refills empty A3 and booster rank 10")
 # Actual crew approval: ordinary E queues; driver Shift+E confirms.
 mgr.drop_for(p);p.global_position+=Vector2(-30,0);w.spawn_equipment_drop("pack_repair",p.global_position,{"branch_id":"b","pack_level":3})
 mgr.interact(p);uid=mgr._owned(p.player_index);p.set_meta("operation_backwear_animate",false)
 for i in 4:await get_tree().process_frame
 if p.visual_root.is_fitting_backwear():p.visual_root._backwear_age=-1.
 var q:=w._spawn_player_for_slot(2);q.set_physics_process(false);w._equip_operation_actor(q,p);q.global_position=car.global_position;car.enter(q)
 p.global_position=car.global_position+Vector2(55,0);car.health=car.max_health*.2;car.velocity=Vector2.ZERO;w.squad_support_ids.assign(["crew_vehicle"])
 var request:bool=mgr.interact(p);var waits:bool=mgr.repair_requests.has(p.player_index) and not mgr.sessions.has(p.player_index)
 var consent:bool=mgr.interact(q,true);var duration:float=mgr.sessions.get(p.player_index,{}).get("duration",0.)
 mgr.tick(2.);var group_ok:bool=request and waits and consent and is_equal_approx(duration,2.2*.75*.85) and is_equal_approx(car.health,car.max_health*.45) and int(mgr.packs[uid].charges)==3 and bool(mgr.packs[uid].rebated)
 if OS.get_cmdline_user_args().has("--capture") and DisplayServer.get_name()!="headless":
  p.facing_direction=Vector2(-1,-1);p.reset_physics_interpolation();w.camera.zoom=Vector2.ONE*2.7;w.camera.global_position=(p.global_position+car.global_position)*.5;w.camera.reset_smoothing();w.camera.force_update_scroll();w._hud.set_insertion_hud_alpha(1.)
  mgr.tick(.1)
  for i in 12:await get_tree().process_frame
  await RenderingServer.frame_post_draw;get_viewport().get_texture().get_image().save_png("/tmp/bl-repair-pack.png")
 check(group_ok,"crew approval, booster affects only pair, one-time rebate and finite stock")
 mgr.tick(1.);car.health=car.max_health*.4
 var second_request:bool=mgr.interact(p)
 car.exit();mgr.tick(.2)
 check(second_request and not mgr.repair_requests.has(p.player_index) and int(mgr.packs[uid].charges)==3,"pilot leaves before approval, no phantom service")
 print("CHASSIS_SUPPORT_RESULT failures=",failures);get_tree().quit(1 if failures else 0)
