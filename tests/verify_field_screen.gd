extends Node
var failures:=0
func check(ok:bool,msg:String)->void:
 print("FIELD_SCREEN ",msg," ok=",ok)
 if not ok:failures+=1
func _ready()->void:run.call_deferred()
func press(w:MissionWorld)->void:
 var key:=InputEventKey.new();key.keycode=KEY_E;key.pressed=true;w._input(key)
func run()->void:
 var w:=load("res://world/missions/mission_world.tscn").instantiate() as MissionWorld
 w.mission_seed=22;w.difficulty_index=4;add_child(w)
 for i in 12:await get_tree().physics_frame
 w.set_process(false);w.set_physics_process(false);w._end_intro();w.phase="station";w.station_index=0;w.field_terminals_enabled=false
 var p:=w._get_local_player();p.set_physics_process(false);p.input_locked=false
 p.global_position=w.landing_pos+Vector2(140,0)
 var m:=w.field_packs
 w.spawn_equipment_drop("pack_screen",p.global_position,{"branch_id":"a","pack_level":3})
 var uid:int=m.packs.keys()[0];p.global_position=m.packs[uid].pos;press(w)
 p.set_meta("operation_backwear_animate",false)
 for i in 4:await get_tree().process_frame
 if p.visual_root.is_fitting_backwear():p.visual_root._backwear_age=-1.
 press(w)
 check(m.screen.active.get(uid,0)==p.player_index and int(m.packs[uid].charges)==80 and is_equal_approx(p.cargo_speed_factor(),.84) and StratagemData.unlocked_at_rank("pack_screen",9) and not StratagemData.unlocked_at_rank("pack_screen",8) and UpgradeManager.get_stratagem_modifiers("pack_screen",3,"a").pack_level==3,"actual E equip/on, rank and branch")
 p.spawn_invulnerability_timer=1.;var hp:=p.health;p.take_damage(10.)
 check(p.health==hp and int(m.packs[uid].charges)==80,"invulnerability spends no reserve")
 p.spawn_invulnerability_timer=0.;p.lobby_invulnerable=false;p.take_damage(20.)
 check(is_equal_approx(hp-p.health,11.) and int(m.packs[uid].charges)==72,"real HP reduction and finite charge")
 var q:=w._spawn_player_for_slot(2);q.set_physics_process(false);w._equip_operation_actor(q,p);q.input_locked=false;q.global_position=p.global_position+Vector2(35,0)
 check(m.interact(q) and m.screen.active.get(uid,0)==2 and not p.has_meta("operation_screen_effect"),"explicit ally accepts, owner no longer protected")
 q.spawn_invulnerability_timer=0.;q.lobby_invulnerable=false
 var qhp:=q.health;q.take_damage(10.)
 check(is_equal_approx(qhp-q.health,5.5) and int(m.packs[uid].charges)==68,"only ally spends virtual reserve")
 if OS.get_cmdline_user_args().has("--capture") and DisplayServer.get_name()!="headless":
  p.facing_direction=Vector2(-1,-1);q.facing_direction=Vector2(1,-1);p.reset_physics_interpolation();q.reset_physics_interpolation()
  w._hud.set_insertion_hud_alpha(1.);w.camera.zoom=Vector2.ONE*2.7;w.camera.global_position=(p.global_position+q.global_position)*.5;w.camera.reset_smoothing();w.camera.force_update_scroll();m.tick(.1)
  for i in 10:await get_tree().process_frame
  await RenderingServer.frame_post_draw;get_viewport().get_texture().get_image().save_png("/tmp/bl-field-screen.png")
 q.global_position+=Vector2(150,0);m.tick(.1)
 check(m.screen.active.is_empty() and not p.has_meta("operation_screen_speed") and not q.has_meta("operation_screen_effect"),"distance breaks relationship")
 m.tick(2.);press(w);m.packs[uid].charges=2;hp=p.health;p.take_damage(10.)
 check(is_equal_approx(hp-p.health,7.5) and int(m.packs[uid].charges)==0 and m.screen.active.is_empty(),"last finite charge cannot make invulnerable")
 print("FIELD_SCREEN_RESULT failures=",failures);get_tree().quit(1 if failures else 0)
