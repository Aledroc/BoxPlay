extends Node
var failures:=0
func check(ok:bool,msg:String)->void:
 print("TROPHY_TERRAIN ",msg," ok=",ok)
 if not ok:failures+=1
func _ready()->void:run.call_deferred()
func run()->void:
 var w:=load("res://world/missions/mission_world.tscn").instantiate() as MissionWorld
 w.mission_seed=22;w.difficulty_index=4;add_child(w)
 await get_tree().process_frame
 for i in 12:await get_tree().physics_frame
 w.set_process(false);w.set_physics_process(false);w._end_intro();w.phase="station";w.station_index=0
 var p:=w._get_local_player();p.set_physics_process(false)
 var carrier:=w._spawn_player_for_slot(2);carrier.set_physics_process(false)
 var at:=Vector2.ZERO;var max_blocked:=0
 # Select a real generated terrain edge, not a made-up collision polygon.
 for ob in w.plan.get("obstacles",[]):
  var center:=Vector2(ob.get("pos",Vector2.ZERO))
  var radius:=float(ob.get("radius",30.))
  for pad in [16.,22.,32.,42.]:
   for i in 12:
    var point:Vector2=center+Vector2.from_angle(float(i)*TAU/12.)*(radius+float(pad))
    if not w.is_spawn_pos_walkable(point,0.) or not w.rescue_point_walkable(point):continue
    if w._trophies.any(func(t):return is_instance_valid(t) and t.global_position.distance_to(point)<100.):continue
    var blocked:=0
    for j in 24:
     if not w.is_spawn_pos_walkable(point+Vector2.from_angle(float(j)*TAU/24.)*30.,0.):blocked+=1
    if blocked>max_blocked:at=point;max_blocked=blocked
   if max_blocked>=9:break
  if max_blocked>=9:break
 if at==Vector2.ZERO or max_blocked<3:check(false,"real blocked scatter terrain");get_tree().quit(1);return
 carrier.global_position=at
 carrier.add_carried_trophy("dogtag",8);carrier.add_carried_trophy("intel",6)
 var drops:=w.drop_player_trophies(carrier)
 var blocked:=0
 for t in drops:
  if not w.is_spawn_pos_walkable(t.global_position,0.) or not w.archive_relay_reachable(at,t.global_position):blocked+=1
 print("TROPHY_TERRAIN_FIXTURE at=",at," blocked_angles=",max_blocked," actual_blocked=",blocked," total=",drops.size())
 check(blocked==0 and drops.size()==14 and not carrier.has_carried_trophies(),"actual drop remains on accessible terrain and counts unchanged")
 # A real local second operative follows navigable terrain with collision.
 carrier.die()
 await get_tree().physics_frame;await get_tree().physics_frame
 var nav:=w.current_room.nav_region.get_navigation_map()
 var path:=PackedVector2Array()
 var start:=at
 for radius in [90.,110.,135.]:
  for i in 16:
   var candidate:=at+Vector2.from_angle(TAU*float(i)/16.)*float(radius)
   if not w.is_spawn_pos_walkable(candidate,0.) or not w.rescue_point_walkable(candidate):continue
   path=NavigationServer2D.map_get_path(nav,candidate,at,true)
   if path.size()>=2 and path[-1].distance_to(at)<2.:start=candidate;break
  if start!=at:break
 if start==at:check(false,"real approach path");get_tree().quit(1);return
 p.global_position=start
 for waypoint in path:
  for i in 30:
   var direction:=waypoint-p.global_position
   if direction.length()<2.:break
   p.move_and_collide(direction.limit_length(8.))
   await get_tree().physics_frame
 var arrived:=p.global_position.distance_to(at)<8.
 w._hud.set_insertion_hud_alpha(1.)
 w._update_minimap(1.)
 var one_hint:bool=drops.filter(func(t):return is_instance_valid(t) and t._mission_hint_focus).size()==1
 w.camera.global_position=at;w.camera.reset_smoothing();w.camera.force_update_scroll();p.reset_physics_interpolation()
 for i in 12:await get_tree().process_frame
 if OS.get_cmdline_user_args().has("--capture"):
  await RenderingServer.frame_post_draw;get_viewport().get_texture().get_image().save_png("/tmp/lotus-fixes/trophy-recovery.png")
 var key:=InputEventKey.new();key.keycode=KEY_E;key.pressed=true
 for i in drops.size():w._input(key)
 var carried:=p.get_carried_trophies()
 check(arrived and one_hint and int(carried.get("dogtag",0))==8 and int(carried.get("intel",0))==6 and drops.all(func(t):return not is_instance_valid(t) or t.is_collected),"walking actor can recover every real drop using E")
 # Extraction still credits only a physically evacuated actor, no duplicate pickup.
 w._input(key)
 var sd:=get_node("/root/SaveData")
 var old:Dictionary=sd.progress.duplicate(true)
 w._evacuated_slots=[];var not_evacuated:=w._credit_extracted_trophies(false)
 w._evacuated_slots=[p.player_index];var credit:=w._credit_extracted_trophies(false)
 sd.progress=old
 check(int(not_evacuated.dogtag)==0 and int(not_evacuated.intel)==0 and int(credit.dogtag)==8 and int(credit.intel)==6 and int(credit.blackbox)==0,"only extracted carrier earns real recovered counts, no duplicate")
 print("TROPHY_TERRAIN_RESULT failures=",failures)
 get_tree().quit(1 if failures else 0)
