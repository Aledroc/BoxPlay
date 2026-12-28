extends Node
const Prep=preload("res://scripts/squad_preparation.gd")
var failures:=0
func check(ok:bool,label:String)->void:
 print("COOP_BOOSTER ",label," ok=",ok)
 if not ok:failures+=1
func _ready()->void:run.call_deferred()
func run()->void:
 var nm:=get_node("/root/NetworkManager")
 var sd:=get_node("/root/SaveData")
 sd.progress=sd._default_progress()
 var rank_ok:=true
 for row in [["link_route",4],["buddy_med",5],["crew_logistics",6]]:
  var id:String=row[0];var rank:int=row[1]
  rank_ok=rank_ok and nm._sanitize_operation_profile({"rank":rank-1,"support":id}).support=="" and nm._sanitize_operation_profile({"rank":rank,"support":id}).support==id and id in ProgressionData.get_unlocks_up_to_rank(rank)
 var screen:=load("res://ui/loadout_screen.tscn").instantiate() as LoadoutScreen
 add_child(screen);screen.open_loadout({1:{"rank":1,"name":"QA"}},1);screen._open_support();screen._inspect("buddy_med")
 rank_ok=rank_ok and screen._drawer_pick.disabled
 sd.add_xp(int(ProgressionData.get_rank_entry(6).xp_required),false)
 screen._open_support();screen._inspect("buddy_med")
 for i in 12:await get_tree().process_frame
 rank_ok=rank_ok and not screen._drawer_pick.disabled and screen._drawer_icon.texture!=null
 if OS.get_cmdline_user_args().has("--capture") and DisplayServer.get_name()!="headless":
  await RenderingServer.frame_post_draw;get_viewport().get_texture().get_image().save_png("/tmp/bl-coop-boosters.png")
 screen.queue_free();await get_tree().process_frame
 check(rank_ok,"three new choices unlock by rank in profiles, progression and drawer")
 nm.operation_preparing=true;nm.operation_slot_layout=true
 nm.operation_profiles={1:{"rank":6,"support":"link_route","active_supports":["link_route","buddy_med","crew_logistics","medic"]}}
 var w:=load("res://world/missions/mission_world.tscn").instantiate() as MissionWorld
 w.mission_seed=22;w.difficulty_index=4;w.strict_operation_slots=true;add_child(w)
 for i in 12:await get_tree().physics_frame
 w.set_process(false);w.set_physics_process(false);w._end_intro();w.phase="station";w.station_index=0
 for i in 100:
  if w._field_stashes_ready:break
  await get_tree().process_frame
 var p:=w._get_local_player();p.set_physics_process(false)
 var solo:Dictionary=w._append_confirmed_ping(w.landing_pos,"ground",1)
 var q:=w._spawn_player_for_slot(2);q.set_physics_process(false);w._equip_operation_actor(q,p)
 p.global_position=w.landing_pos+Vector2(140,0);q.global_position=p.global_position+Vector2(28,0)
 q.health=q.max_health*.4;p.medkits=PlayerEntity.MAX_MEDKITS
 var started:=w._request_ally_aid(p)
 var duration:float=w._aid_sessions.get(p.player_index,{}).get("duration",0.)
 var paired:Dictionary=w._append_confirmed_ping(w.landing_pos,"ground",2)
 var enemy:Dictionary=w._append_confirmed_ping(w.landing_pos,"enemy",2)
 w._tick_ally_aid(1.03)
 var self_unchanged:=is_equal_approx(p.squad_medical_mult,.8)
 check(solo.ttl==8. and paired.ttl==14. and enemy.ttl==8. and started and is_equal_approx(duration,1.02) and is_equal_approx(q.health,q.max_health) and self_unchanged,"paired ground marks last longer; ally aid stacks within cap; enemies and solo unchanged")
 var caches:=w._field_stashes.filter(func(c):return is_instance_valid(c) and str(c.get_meta("field_cache_site",""))=="crew_logistics")
 var finite:=false
 if caches.size()==1:
  var crate:SupplyPickup=caches[0]
  var near:=crate.global_position.distance_to(w.landing_pos)<=196.1
  var duplicate:=w._spawn_crew_logistics_cache()
  q.medkits=0;crate._collect_by(q)
  var gained:=q.medkits
  crate._collect_by(p)
  finite=near and not duplicate and not crate.is_available and gained>0 and not w._spawn_crew_logistics_cache()
 check(finite,"one nearby finite shared satchel, granted once and never respawned")
 print("COOP_BOOSTER_RESULT failures=",failures)
 get_tree().quit(1 if failures else 0)
