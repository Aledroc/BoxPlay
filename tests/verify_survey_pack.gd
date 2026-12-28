extends Node
const Fixture=preload("res://tests/survey_fixture.gd")
var failures:=0
func check(ok:bool,msg:String)->void:
 print("SURVEY_PACK ",msg," ok=",ok)
 if not ok:failures+=1
func _ready()->void:run.call_deferred()
func run()->void:
 var nm:=get_node("/root/NetworkManager");nm.operation_slot_layout=true
 var w:=load("res://world/missions/mission_world.tscn").instantiate() as MissionWorld
 w.mission_seed=22;w.difficulty_index=7;w.strict_operation_slots=true;w.local_stratagems=["pack_survey"];add_child(w)
 for i in 12:await get_tree().physics_frame
 w.set_process(false);w.set_physics_process(false);w._end_intro();w.phase="station";w.station_index=0
 var p:=w._get_local_player();p.set_physics_process(false);p.input_locked=false
 var mgr:=w.field_packs;var survey=mgr.survey;var origin:Vector2=Fixture.origin(w,p)
 if not origin.is_finite():check(false,"reachable actual hidden side job");get_tree().quit(1);return
 p.global_position=origin;w._refresh_side_intel();w.spawn_equipment_drop("pack_survey",origin,{"branch_id":"a","pack_level":3})
 var e:=InputEventKey.new();e.keycode=KEY_E;e.pressed=true;w._input(e)
 var uid:int=mgr._owned(p.player_index);p.set_meta("operation_backwear_animate",false)
 for i in 4:await get_tree().process_frame
 if p.visual_root.is_fitting_backwear():p.visual_root._backwear_age=-1.
 if uid==0:check(false,"physical E pickup");get_tree().quit(1);return
 var mask:=w._side_intel_mask();w._input(e)
 var r:Dictionary=survey.pending.get(p.player_index,{})
 if r.is_empty():check(false,"survey selects actual hidden candidate");get_tree().quit(1);return
 var wire:PackedFloat32Array=survey.pending_state()
 var hidden:bool=mask==w._side_intel_mask() and int(mgr.packs[uid].charges)==4 and wire.size()==9 and Vector2(wire[2],wire[3]).distance_to(Vector2(r.target_pos))>300.
 p.global_position=Vector2(r.pos)+Vector2(26.,0.);p.reset_physics_interpolation();var started:bool=mgr.interact(p)
 if OS.get_cmdline_user_args().has("--capture") and DisplayServer.get_name()!="headless":
  p.facing_direction=Vector2(-1,-1);w.camera.zoom=Vector2.ONE*2.7;w.camera.global_position=(p.global_position+Vector2(r.pos))*.5;w.camera.reset_smoothing();w.camera.force_update_scroll();w._hud.set_insertion_hud_alpha(1.)
  mgr.tick(.1)
  for i in 10:await get_tree().process_frame
  await RenderingServer.frame_post_draw;get_viewport().get_texture().get_image().save_png("/tmp/bl-survey-pack.png")
 mgr.tick(2.1);w._update_minimap(1.)
 var known:bool=w._side_intel_is_known(int(r.index)) if r.kind=="side" else r.node.map_discovered
 var marked:bool=w._hud.tracked_side_index==int(r.index) if r.kind=="side" else not w._hud.tracked_find_id.is_empty()
 check(hidden and started and known and marked and int(mgr.packs[uid].charges)==3 and survey.pending.is_empty(),"one actual hidden finding confirmed after moving; stock and auto course correct; no target in pending wire")
 mgr.tick(1.);mgr.drop_for(p);origin=Fixture.origin(w,p)
 if not origin.is_finite():check(false,"second accessible district");get_tree().quit(1);return
 p.global_position=origin;w.spawn_equipment_drop("pack_survey",origin,{"branch_id":"b","pack_level":3});mgr.interact(p);uid=mgr._owned(p.player_index);p.set_meta("operation_backwear_animate",false)
 for i in 4:await get_tree().process_frame
 if p.visual_root.is_fitting_backwear():p.visual_root._backwear_age=-1.
 var q:=w._spawn_player_for_slot(2);q.set_physics_process(false);w._equip_operation_actor(q,p);q.global_position=p.global_position+Vector2(12,0)
 w._refresh_side_intel();var scan:bool=mgr.interact(p);r=survey.pending.get(p.player_index,{})
 if r.is_empty():check(false,"second actual hidden candidate");get_tree().quit(1);return
 var keep:bool=scan and int(mgr.packs[uid].charges)==3
 p.global_position=r.pos;var owner_blocked:bool=not mgr.interact(p);p.global_position=r.origin
 q.global_position=r.pos;var partner:bool=mgr.interact(q)
 var duration:float=mgr.sessions.get(q.player_index,{}).get("duration",0.)
 q.global_position+=Vector2(20,0);mgr.tick(.2)
 var refused:bool=keep and owner_blocked and partner and int(mgr.packs[uid].charges)==3 and not mgr.sessions.has(q.player_index)
 q.global_position=r.pos;var again:bool=mgr.interact(q);mgr.tick(2.)
 check(refused and again and r.kind=="trophy" and is_equal_approx(duration,1.25*.75) and int(mgr.packs[uid].charges)==2 and not survey.pending.has(p.player_index) and w.active_pings.any(func(pg):return float(pg.ttl)==24.),"partner speed bonus, moving cancels without spending, B3 confirmed ping lasts 24s")
 mgr.tick(1.)
 for t in w._trophies:t.map_discovered=true
 for i in w.side_jobs.size():w._side_intel_known[i]=true
 var no_candidate:bool=not mgr.interact(p) and int(mgr.packs[uid].charges)==2
 check(no_candidate and StratagemData.required_rank("pack_survey")==5 and not StratagemData.unlocked_at_rank("pack_survey",4) and UpgradeManager.get_stratagem_modifiers("pack_survey",3,"b").pack_level==3,"no target cannot consume stock; rank and real upgrade branch available")
 print("SURVEY_PACK_RESULT failures=",failures);get_tree().quit(1 if failures else 0)
