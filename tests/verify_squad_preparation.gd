extends Node
const Prep=preload("res://scripts/squad_preparation.gd")
var failures:=0
func check(ok:bool,msg:String)->void:
 print("SQUAD_PREP ",msg," ok=",ok)
 if not ok:failures+=1
func _ready()->void:run.call_deferred()
func run()->void:
 var nm:=get_node("/root/NetworkManager")
 nm.operation_preparing=true;nm.operation_slot_layout=true
 nm.players_info={1:{"slot":1,"name":"ХОЗЯИН"},2:{"slot":2,"name":"РЯБЬ"},3:{"slot":3,"name":"ШОВ"},4:{"slot":4,"name":"КЛЁПКА"}}
 nm.operation_profiles.clear()
 nm.operation_profiles[2]=nm._sanitize_operation_profile({"support":"medic"})
 var roster:Dictionary={}
 for entry in nm.get_sorted_roster():
  roster[entry.slot]={"name":entry.name,"skin":entry.skin,"ready":false,"support":"medic" if entry.slot==2 else ""}
 var screen:=load("res://ui/loadout_screen.tscn").instantiate() as LoadoutScreen
 add_child(screen);screen.open_loadout(roster,1)
 screen.loadout_changed.connect(func(a:Array,b:Array):nm.report_loadout_ready(1,false,a,b,screen.random_active,screen.current_support))
 screen._open_support();screen._inspect("medic")
 var taken:=screen._drawer_pick.disabled and not screen.set_support("medic")
 screen._inspect("march");screen._pick_preview()
 screen._open_support();screen._inspect("march")
 var duplicate:Dictionary=nm._sanitize_operation_profile({"support":"march","active_supports":["logistics"]})
 var blocked:bool=not nm._claim_operation_support(3,duplicate) and duplicate.support=="" and duplicate.support_denied and not duplicate.has("active_supports")
 check(taken and blocked and screen.current_support=="march" and nm.operation_profiles[1].support=="march" and not nm.operation_ready[1],"actual loadout UI, duplicate rejection and untrusted manifest discarded")
 for i in 12:await get_tree().process_frame
 if OS.get_cmdline_user_args().has("--capture"):
  await RenderingServer.frame_post_draw;get_viewport().get_texture().get_image().save_png("/tmp/lotus-fixes/squad-prep.png")
  for id in ["medic","survey","logistics"]:
   screen._inspect(id)
   for i in 4:await get_tree().process_frame
   await RenderingServer.frame_post_draw;get_viewport().get_texture().get_image().save_png("/tmp/lotus-fixes/prep-"+id+".png")
 screen.queue_free();await get_tree().process_frame
 for slot in [3,4]:
  var profile:Dictionary=nm._sanitize_operation_profile({"rank":3,"support":"survey" if slot==3 else "logistics"})
  nm._claim_operation_support(slot,profile);nm.operation_profiles[slot]=profile
 nm._freeze_operation_support()
 var w:=load("res://world/missions/mission_world.tscn").instantiate() as MissionWorld
 w.mission_seed=22;w.difficulty_index=4;w.strict_operation_slots=true;add_child(w)
 for i in 12:await get_tree().physics_frame
 w.set_process(false);w.set_physics_process(false);w._end_intro();w.phase="station";w.station_index=0
 for i in 60:
  if w._field_stashes_ready:break
  await get_tree().process_frame
 var p:=w._get_local_player();p.set_physics_process(false)
 var q:=w._spawn_player_for_slot(2);q.set_physics_process(false);w._equip_operation_actor(q,p)
 p.health=p.max_health*.5
 var own:=p.try_use_medkit() and is_equal_approx(p.heal_timer,PlayerEntity.MEDKIT_USE_DURATION*.8)
 p._update_medkit(1.21)
 var expected:bool=w.squad_support_ids.size()==4 and is_equal_approx(p.max_stamina,115.) and is_equal_approx(q.max_stamina,115.) and w._hud.tactical_map.trophy_radar_radius==420. and w._field_stashes.size()==4
 print("SQUAD_FIXTURE active=",w.squad_support_ids," q_stamina=",q.max_stamina," own=",own," hp=",p.health," max=",p.max_health)
 var healthy:=is_equal_approx(p.health,p.max_health)
 if OS.get_cmdline_user_args().has("--capture") and not w._field_stashes.is_empty():
  var spot:Vector2=w._field_stashes[0].global_position
  p.global_position=spot+Vector2(45,0);p.reset_physics_interpolation()
  w._hud.set_insertion_hud_alpha(1.);w._update_minimap(1.)
  w.camera.global_position=spot;w.camera.reset_smoothing();w.camera.force_update_scroll()
  for i in 8:await get_tree().process_frame
  await RenderingServer.frame_post_draw;get_viewport().get_texture().get_image().save_png("/tmp/lotus-fixes/style-world-cache.png")
  w._hud.toggle_tactical_map();w._update_minimap(1.)
  for i in 20:await get_tree().process_frame
  print("STYLE_MAP rect=",w._hud._tactical_panel.get_global_rect()," map=",w._hud.tactical_map.get_global_rect()," support=",w._hud._support_map_label.get_global_rect())
  await RenderingServer.frame_post_draw;get_viewport().get_texture().get_image().save_png("/tmp/lotus-fixes/style-map.png")
  w._hud.toggle_tactical_map()
 p.global_position=w.landing_pos+Vector2(140,0);q.global_position=p.global_position+Vector2(28,0)
 q.health=q.max_health*.4
 var aid:=w._request_ally_aid(p)
 var aid_duration:=float(w._aid_sessions.get(p.player_index,{}).get("duration",0.))
 w._tick_ally_aid(.60)
 if OS.get_cmdline_user_args().has("--capture"):
  w.camera.global_position=(p.global_position+q.global_position)*.5;w.camera.reset_smoothing();w.camera.force_update_scroll()
  p.reset_physics_interpolation();q.reset_physics_interpolation()
  w._update_ally_aid_prompt(p)
  for i in 8:await get_tree().process_frame
  await RenderingServer.frame_post_draw;get_viewport().get_texture().get_image().save_png("/tmp/lotus-fixes/style-aid.png")
 w._tick_ally_aid(.61)
 print("SQUAD_AID started=",aid," duration=",aid_duration," patient_hp=",q.health," max=",q.max_health)
 check(expected and own and healthy and aid and is_equal_approx(aid_duration,1.2) and is_equal_approx(q.health,q.max_health),"real mission applies four distinct effects; caches=%d stamina=%.1f radar=%.1f"%[w._field_stashes.size(),p.max_stamina,w._hud.tactical_map.trophy_radar_radius])
 nm.operation_profiles[2]["support"]="";nm.operation_profiles[3]["support"]="march"
 p.stamina=57.5;p.apply_squad_preparation(w.squad_support_ids);p.apply_squad_preparation(w.squad_support_ids)
 var unchanged:=is_equal_approx(p.stamina,57.5) and Prep.active_from_profiles(nm.operation_profiles).size()==4 and w.squad_support_ids.size()==4
 p.apply_squad_preparation([])
 check(unchanged and is_equal_approx(p.stamina,50.) and p.max_stamina==100. and p.squad_medical_mult==1. and Prep.active_from_profiles({1:{"support":"march"}}).is_empty(),"frozen effects persist, no stacking, legacy defaults unchanged")
 print("SQUAD_PREP_RESULT failures=",failures)
 get_tree().quit(1 if failures else 0)
