extends Node2D
# Same large set of existing game actors and disconnected navigation islands.
# Reports target assignment counts, not full game FPS.
var failures:=0
func ck(ok:bool,label:String)->void:
 if not ok:failures+=1;push_error("NAV_BACKOFF FAIL "+label)
 else:print("NAV_BACKOFF PASS "+label)
func make_region(x:float)->void:
 var r:=NavigationRegion2D.new()
 var poly:=NavigationPolygon.new()
 poly.vertices=PackedVector2Array([Vector2(x,0),Vector2(x+100,0),Vector2(x+100,100),Vector2(x,100)])
 poly.add_polygon(PackedInt32Array([0,1,2,3]))
 r.navigation_polygon=poly;add_child(r)
func _ready()->void:run.call_deferred()
func run()->void:
 make_region(0.);make_region(300.)
 var goal:=Node2D.new();goal.position=Vector2(350,50);add_child(goal)
 var actors:Array[ZombieEntity]=[]
 for i in 200:
  var z:=preload("res://entities/zombie.tscn").instantiate() as ZombieEntity
  z.position=Vector2(95.,40.+float(i%20));add_child(z)
  z.set_physics_process(false);z.visual_root.set_process(false);z.current_target=goal
  actors.append(z)
 for i in 3:await get_tree().physics_frame
 var map:RID=actors[0].navigation_agent.get_navigation_map()
 ck(CreatureBase.cached_navigation_iteration(map)>0,"synced actual map")
 var baseline_requests:=0
 var t0:=Time.get_ticks_usec()
 for tick in 9:
  for z in actors:
   var nav:=z.navigation_agent
   # Old stationary-target policy exactly, once every .35 game seconds.
   if goal.global_position.distance_squared_to(z._last_nav_target_pos)>576. or nav.is_navigation_finished():
    z._last_nav_target_pos=goal.global_position
    nav.target_position=goal.global_position
    baseline_requests+=1
   nav.get_next_path_position()
  await get_tree().physics_frame
 var base_us:=Time.get_ticks_usec()-t0
 for z in actors:
  z._last_nav_target_pos=Vector2(INF,INF);z._nav_retry_left=0.;z._nav_last_iteration=0;z._nav_request_count=0
 var t1:=Time.get_ticks_usec()
 for tick in 9:
  for z in actors:
   z._nav_retry_left=maxf(0.,z._nav_retry_left-.35)
   z._update_navigation_path()
   z.navigation_agent.get_next_path_position()
  await get_tree().physics_frame
 var opt_us:=Time.get_ticks_usec()-t1
 var optimized:=0
 for z in actors:optimized+=z._nav_request_count
 ck(baseline_requests>=800 and optimized<baseline_requests*.7,"bounded repeated assignments when target unreachable")
 goal.global_position=Vector2(35,50)
 var before:=actors[0]._nav_request_count
 actors[0]._update_navigation_path()
 ck(actors[0]._nav_request_count==before+1,"moved target immediate retry")
 var path:=NavigationServer2D.map_get_path(map,actors[0].global_position,goal.global_position,true)
 ck(path.size()>=2 and path[path.size()-1].distance_to(goal.global_position)<1.,"connected target still reachable")
 print("NAV_BACKOFF_RESULT agents=",actors.size()," baseline_sets=",baseline_requests," optimized_sets=",optimized," baseline_elapsed_us=",base_us," optimized_elapsed_us=",opt_us," failures=",failures)
 get_tree().quit(0 if failures==0 else 1)
