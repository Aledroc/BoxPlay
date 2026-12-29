extends Node
var failures:=0
func check(ok:bool,msg:String)->void:
 print("COOP_FINAL ",msg," ok=",ok)
 if not ok:failures+=1
func _ready()->void:run.call_deferred()
func frames(n:int=12)->void:
 for i in n:await get_tree().process_frame
func label_visible(label:Control)->bool:
 return label.is_visible_in_tree() and label.get_global_rect().size.x>0.
func run()->void:
 var sd:=get_node("/root/SaveData");var backup:Dictionary=sd.progress.duplicate(true)
 sd.progress=sd._default_progress();sd.add_xp(int(ProgressionData.get_rank_entry(12).xp_required),false)
 var loadout_scene:=preload("res://ui/loadout_screen.tscn")
 for dims in [Vector2i(800,600),Vector2i(1280,720)]:
  var vp:=SubViewport.new();vp.size=dims;vp.render_target_update_mode=SubViewport.UPDATE_ALWAYS;add_child(vp)
  var screen:=loadout_scene.instantiate() as LoadoutScreen;vp.add_child(screen)
  screen.current_stratagems.assign(["pack_supply","pack_medical","field_crossing","field_lantern"])
  var roster:Dictionary={1:{"name":"ЛОТОС","rank":12,"ready":true},2:{"name":"ШОВ","rank":2,"ready":true,"stratagems":["transport_evacuator","pack_supply","field_relay","prc25"],"weapons":["shotgun","pistol","grenade"]},3:{"name":"ФАРА","rank":12,"ready":true,"random":true,"stratagems":["transport_evacuator"]}}
  screen.open_loadout(roster,1);screen.set_all_ready(true);await frames()
  var safe:=Rect2(Vector2.ZERO,Vector2(dims)).grow(1.)
  check(safe.encloses(screen._content.get_global_rect()) and label_visible(screen._role_coverage) and screen._role_coverage.text.contains("4/5") and screen._role_coverage.text.contains("RANDOM 1") and not screen._start_button.disabled,"%s locked/mystery slots never fake coverage or block launch"%dims)
  var good:=true
  for st in screen._cards[0].stratagems:
   if st.role.visible:good=good and st.button.get_global_rect().grow(1.).encloses(st.role.get_global_rect())
   good=good and st.button.get_global_rect().grow(1.).encloses(st.sub.get_global_rect())
  check(good and screen._cards[0].stratagems[1].role.text=="МЕД" and not screen._cards[1].stratagems[0].role.visible and not screen._cards[2].stratagems[0].stack.visible,"%s native role labels, real rank and clipped-free slots"%dims)
  roster[2].rank=4;roster[2].stratagems=["jeep_m151","pack_supply","pack_repair","prc25"]
  roster.erase(3);screen.set_roster(roster);screen.set_all_ready(true);await frames()
  check(screen._role_coverage.text.contains("5/5") and screen._role_coverage.text.contains("ПОКРЫТЫ") and not screen._start_button.disabled,"%s actual transport completes role coverage"%dims)
  if OS.get_cmdline_user_args().has("--capture") and dims.x==1280 and DisplayServer.get_name()!="headless":
   await RenderingServer.frame_post_draw;vp.get_texture().get_image().save_png("/tmp/bl-coop-final.png")
  screen._open_stratagem(0);await frames()
  screen._inspect("transport_evacuator");await frames()
  check(screen._drawer_stats.text.contains("ТР") and safe.encloses(screen._drawer.get_global_rect()),"%s role browsable in existing compact drawer"%dims)
  screen.set_roster({1:roster[1]});await frames()
  check(not screen._role_coverage.visible,"%s solo no missing-role penalty or warning"%dims)
  vp.queue_free();await frames()
 # Actual completed help is counted, canceled/solo actions are not, XP is unchanged.
 var w:=load("res://world/missions/mission_world.tscn").instantiate() as MissionWorld
 w.mission_seed=22;w.difficulty_index=4;w.field_terminals_enabled=false;add_child(w)
 for i in 12:await get_tree().physics_frame
 w.set_process(false);w.set_physics_process(false);w._end_intro();w.phase="station";w.station_index=0
 var p:=w._get_local_player();p.set_physics_process(false);p.input_locked=false
 var q:=w._spawn_player_for_slot(2);q.set_physics_process(false);w._equip_operation_actor(q,p);q.input_locked=false
 var origin:=w.landing_pos+Vector2(140,0);p.global_position=origin;q.global_position=origin+Vector2(24,0)
 p.medkits=3;q.health=q.max_health*.4
 var start:=w._request_ally_aid(p);w._tick_ally_aid(2.)
 check(start and w.coop_actions==1 and int(w.coop_action_counts.get("aid",0))==1 and p.medkits==2 and q.health==q.max_health and w.shared_focus_ready==0.,"real cooperation counts without the booster")
 q.health=q.max_health*.5;w._request_ally_aid(p);w._request_ally_aid(p)
 check(w.coop_actions==1 and p.medkits==2 and q.health<q.max_health,"cancel does not count or spend")
 q.global_position=origin+Vector2(1600,0);q.player_name="QA-ПАРА";w.camera.global_position=p.global_position;w.camera.reset_smoothing();w.camera.force_update_scroll()
 w._update_minimap(1.)
 var no_arrow:=not w._hud.active_teammate_indicators.any(func(row):return row.name=="QA-ПАРА")
 var request:=w._confirm_quick_radio(q,0);w._update_minimap(1.)
 var arrow:=w._hud.active_teammate_indicators.any(func(row):return row.name=="QA-ПАРА")
 w._tick_radio_requests(15.);w._update_minimap(1.)
 check(no_arrow and request and arrow and not w._hud.active_teammate_indicators.any(func(row):return row.name=="QA-ПАРА"),"live teammate arrow only while a voluntary radio request exists")
 var result:=w.build_mission_summary(false,false)
 var expected:=ProgressionData.calculate_mission_xp({"difficulty_index":w.difficulty_index,"completed_objectives":result.completed_objectives,"rescued_count":result.rescued_count,"modifier_count":result.modifier_count,"deaths":result.deaths,"random_loadout":false,"side_bonus":0})
 check(int(result.coop_actions)==1 and result.xp_breakdown==expected,"real debrief summary has exact unchanged XP")
 w.hide()
 var debrief:Node=load("res://screens/screen_debrief.tscn").instantiate()
 add_child(debrief);debrief.setup_mission_debrief(result);await frames()
 check(debrief.find_children("*","Label",true,false).any(func(l):return l.text=="Совместные действия: 1 · без XP"),"actual report displays separate statistic")
 sd.progress=backup
 print("COOP_FINAL_RESULT failures=",failures);get_tree().quit(1 if failures else 0)
