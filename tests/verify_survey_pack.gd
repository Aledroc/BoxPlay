extends Node
const Fixture=preload("res://tests/survey_fixture.gd")
var failures:=0
func check(ok:bool,msg:String)->void:
 print("SURVEY_PACK ",msg," ok=",ok)
 if not ok:failures+=1
func _ready()->void:run.call_deferred()
func finish()->void:print("SURVEY_PACK_RESULT failures=",failures);get_tree().quit(1 if failures else 0)
func count_known(w:MissionWorld)->int:
 var count:=0
 for i in w.side_jobs.size():count+=int(w._side_intel_is_known(i))
 for t in w._trophies:
  if is_instance_valid(t):count+=int(t.map_discovered)
 return count
func run()->void:
 var nm:=get_node("/root/NetworkManager");nm.operation_slot_layout=true
 var w:=load("res://world/missions/mission_world.tscn").instantiate() as MissionWorld
 w.mission_seed=22;w.difficulty_index=7;w.strict_operation_slots=true;w.local_stratagems=["pack_survey"];add_child(w)
 for i in 12:await get_tree().physics_frame
 w.set_process(false);w.set_physics_process(false);w._end_intro();w.phase="station";w.station_index=0
 var p:=w._get_local_player();p.set_physics_process(false);p.input_locked=false
 var mgr:=w.field_packs;var survey=mgr.survey;var origin:Vector2=Fixture.origin(w,p)
 if not origin.is_finite():check(false,"reachable actual hidden multiple records");finish();return
 p.global_position=origin;w._refresh_side_intel();w.spawn_equipment_drop("pack_survey",origin,{"branch_id":"a","pack_level":3})
 var e:=InputEventKey.new();e.keycode=KEY_E;e.pressed=true;w._input(e)
 var uid:int=mgr._owned(p.player_index);p.set_meta("operation_backwear_animate",false)
 for i in 4:await get_tree().process_frame
 if p.visual_root.is_fitting_backwear():p.visual_root._backwear_age=-1.
 if uid==0:check(false,"physical E pickup");finish();return
 var before:=count_known(w);w._input(e)
 var started:bool=mgr.sessions.has(p.player_index)
 var hidden:bool=survey.pending_state().size()==9 and count_known(w)==before and int(mgr.packs[uid].charges)==4
 if not started:check(false,"one E starts scan");finish();return
 p.global_position+=Vector2(20,0);mgr.tick(.2)
 check(hidden and not mgr.sessions.has(p.player_index) and survey.pending.is_empty() and int(mgr.packs[uid].charges)==4,"one E starts actual scan; movement cancels free")
 p.global_position=origin;var again:bool=mgr.interact(p);mgr.tick(5.);w._update_minimap(1.)
 var delta:=count_known(w)-before
 check(again and delta>=2 and delta<=3 and int(mgr.packs[uid].charges)==3 and survey.memories.has(p.player_index) and w.active_pings.is_empty(),"one charge reveals multiple permanent records without ping; A3 tracks true find")
 mgr.tick(1.);mgr.drop_for(p)
 var q:=w._spawn_player_for_slot(2);q.set_physics_process(false);w._equip_operation_actor(q,p);q.input_locked=false
 var pair:=Fixture.pair(w,p,q)
 if pair.is_empty():check(false,"two actual distinct survey sectors");finish();return
 p.global_position=pair[0];q.global_position=pair[1];w._refresh_side_intel()
 w.spawn_equipment_drop("pack_survey",p.global_position,{"branch_id":"b","pack_level":3});mgr.interact(p);uid=mgr._owned(p.player_index);p.set_meta("operation_backwear_animate",false)
 for i in 4:await get_tree().process_frame
 if p.visual_root.is_fitting_backwear():p.visual_root._backwear_age=-1.
 before=count_known(w);var own:Array=survey._candidates(p.global_position,800.);var own_keys:Array=own.slice(0,3).map(func(r):return r.key);var helper:Array=survey._candidates(q.global_position,900.).filter(func(r):return r.key not in own_keys)
 var launch:bool=mgr.interact(p);var join:bool=mgr.interact(q);var duration:float=mgr.sessions.get(p.player_index,{}).get("duration",0.)
 mgr.tick(4.);var extra:bool=helper.any(func(r):return not survey._target_unknown(r))
 check(launch and join and extra and is_equal_approx(duration,3.6) and count_known(w)>before and int(mgr.packs[uid].charges)==2 and not survey.pending.has(p.player_index),"partner adds separate real sector, no second charge, faster B1")
 mgr.tick(1.)
 for t in w._trophies:t.map_discovered=true
 for i in w.side_jobs.size():w._side_intel_known[i]=true
 check(not mgr.interact(p) and int(mgr.packs[uid].charges)==2 and StratagemData.required_rank("pack_survey")==5,"exhausted map costs nothing; rank preserved")
 finish()
