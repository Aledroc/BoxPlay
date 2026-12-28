extends Node
var failures:=0
func check(ok:bool,msg:String)->void:
 print("FIELD_PACK ",msg," ok=",ok)
 if not ok:failures+=1
func _ready()->void:run.call_deferred()
func run()->void:
 var nm:=get_node("/root/NetworkManager")
 nm.operation_slot_layout=true
 var w:=load("res://world/missions/mission_world.tscn").instantiate() as MissionWorld
 w.mission_seed=22;w.difficulty_index=4;w.strict_operation_slots=true;w.local_stratagems=["pack_supply","pack_medical"];add_child(w)
 for i in 12:await get_tree().physics_frame
 w.set_process(false);w.set_physics_process(false);w._end_intro();w.phase="station";w.station_index=0
 var p:=w._get_local_player();p.set_physics_process(false)
 p.global_position=w.landing_pos+Vector2(140,0);p.input_locked=false
 var mgr:=w.field_packs
 # Call through actual dispatch, then pick up via mission input.
 w.spawn_equipment_drop("pack_supply",p.global_position,{"branch_id":"a","pack_level":3})
 var take:Dictionary=mgr.action_for(p)
 var key:=InputEventKey.new();key.keycode=KEY_E;key.pressed=true;w._input(key)
 var held:int=mgr._owned(p.player_index)
 p.set_meta("operation_backwear_animate",false)
 for i in 4:await get_tree().process_frame
 if p.visual_root.is_fitting_backwear():p.visual_root._backwear_age=-1.
 if held<=0:check(false,"delivery/pickup");get_tree().quit(1);return
 var full_refused:bool=not mgr.interact(p) and int(mgr.packs[held].charges)==4
 p.medkits=0
 var begin:bool=mgr.interact(p)
 mgr.tick(2.)
 var gained:=p.medkits>0 and int(mgr.packs[held].charges)==3
 check(take.get("action","")=="take" and held>0 and full_refused and begin and gained and str(p.get_meta("operation_backwear"))=="pack_supply","physical delivery, E pickup, 4-charge branch variant and finite solo use")
 var q:=w._spawn_player_for_slot(2);q.set_physics_process(false);w._equip_operation_actor(q,p);q.global_position=p.global_position+Vector2(24,0);q.medkits=0
 mgr.tick(1.);var ally:bool=mgr.interact(p);mgr.tick(2.)
 var before:int=mgr.packs[held].charges
 mgr.drop_for(p);q.global_position=Vector2(mgr.packs[held].pos);var passed:bool=mgr.interact(q)
 q.set_meta("operation_backwear_animate",false)
 for i in 4:await get_tree().process_frame
 if q.visual_root.is_fitting_backwear():q.visual_root._backwear_age=-1.
 mgr.drop_for(q)
 check(ally and q.medkits>0 and before==2 and passed and int(mgr.packs[held].owner)==0 and int(mgr.packs[held].charges)==before,"ally receives one portion; transfer/drop conserves exact stock")
 p.global_position+=Vector2(80,0);q.global_position=p.global_position+Vector2(26,0);q.health=q.max_health*.4
 w.spawn_equipment_drop("pack_medical",p.global_position,{"branch_id":"b","pack_level":3})
 var med_take:bool=mgr.interact(p);var medical:int=mgr._owned(p.player_index)
 p.set_meta("operation_backwear_animate",false)
 for i in 4:await get_tree().process_frame
 if p.visual_root.is_fitting_backwear():p.visual_root._backwear_age=-1.
 var med_begin:bool=mgr.interact(p);mgr.tick(2.)
 var med_ok:=medical>0 and int(mgr.packs[medical].charges)==2 and is_equal_approx(q.health,q.max_health)
 if OS.get_cmdline_user_args().has("--capture") and DisplayServer.get_name()!="headless":
  var ppos:=p.global_position
  q.global_position=Vector2(mgr.packs[held].pos);mgr.interact(q);q.set_meta("operation_backwear_animate",false)
  q.global_position=ppos+Vector2(52,0)
  p.facing_direction=Vector2(-1,-1);q.facing_direction=Vector2(1,-1);p.reset_physics_interpolation();q.reset_physics_interpolation()
  w._hud.set_insertion_hud_alpha(1.);w.camera.zoom=Vector2.ONE*3.4;w.camera.global_position=(p.global_position+q.global_position)*.5;w.camera.reset_smoothing();w.camera.force_update_scroll()
  for i in 15:await get_tree().process_frame
  await RenderingServer.frame_post_draw;get_viewport().get_texture().get_image().save_png("/tmp/bl-field-packs.png")
 p.die()
 check(med_take and med_begin and med_ok and int(mgr.packs[medical].owner)==0 and PrepCheck(),"medical restores teammate, leaves exact two portions, correct rank and branch")
 print("FIELD_PACK_RESULT failures=",failures)
 get_tree().quit(1 if failures else 0)
func PrepCheck()->bool:
 return StratagemData.unlocked_at_rank("pack_supply",2) and not StratagemData.unlocked_at_rank("pack_medical",2) and UpgradeManager.get_stratagem_modifiers("pack_medical",3,"b").pack_level==3
