extends Node
var failures:=0
func check(ok:bool,label:String)->void:
 print("SAFE_REVIVE ",label," ok=",ok)
 if not ok:failures+=1
func _ready()->void:call_deferred("run")
func run()->void:
 var w:=load("res://world/missions/mission_world.tscn").instantiate() as MissionWorld
 w.mission_seed=777;w.difficulty_index=3;add_child(w);w.set_process(false);w.set_physics_process(false);w._end_intro();w.phase="station"
 var p:PlayerEntity=w.players[0]
 if p.airlift_active:p.finish_airlift()
 p.set_physics_process(false)
 # The previous sampler returned this recorded point on the generated
 # seed 777, 4.2 units outside the actual navigation mesh and inside the
 # 120-unit enemy gap after rounding. Keep the real terrain fixture.
 for i in 12:await get_tree().physics_frame
 var death:=Vector2(1061.559,1418.85)
 var previous:=Vector2(1181.5,1418.75)
 var nav:=w.current_room.nav_region.get_navigation_map()
 var gap:=NavigationServer2D.map_get_closest_point(nav,previous).distance_to(previous)
 var fixture:bool=w.is_spawn_pos_walkable(previous,16.) and w.rescue_point_walkable(death) and gap>2. and not w._reinforcement_route_clear(death,previous)
 print("SAFE_REVIVE fixture old_point=",previous," nav_gap=",gap," enemy_gap=",death.distance_to(previous)," reproduced=",fixture)
 p.global_position=death;p.die();await get_tree().process_frame
 var e:=load("res://entities/zombie.tscn").instantiate() as ZombieEntity
 w.entities.add_child(e);e.set_physics_process(false);e.global_position=death
 var before:=w.reinforcements_left
 var n:=w.revive_dead_players_at(w.landing_pos)
 var spot:Vector2=w._reinforcement_flight.spots.get(p.player_index,Vector2.INF)
 check(fixture and n==1 and spot.is_finite() and spot!=previous and w._reinforcement_route_clear(death,spot) and spot.distance_to(death)<=w.REINFORCE_SEARCH_RADIUS+.1 and spot.distance_to(e.global_position)>=w.REINFORCE_CLEAR_RADIUS and w.reinforcements_left==before-1,"reject actual off-nav point, nearest reachable safe spot, one token")
 # An infected walks into the initially safe spot before touchdown.
 e.global_position=spot
 w._tick_reinforcement_flight(10.)
 await get_tree().physics_frame
 check(not p.is_dead and w._reinforcement_route_clear(death,p.global_position) and p.global_position.distance_to(e.global_position)>=w.REINFORCE_CLEAR_RADIUS and p.global_position.distance_to(death)<=w.REINFORCE_SEARCH_RADIUS+.1 and w.reinforcements_left==before-1,"touchdown reselects reachable safe ground, one token")
 var old_death:=p.global_position
 p.die();await get_tree().process_frame
 # Fill every candidate region with living enemies, no unsafe teleport.
 var placed:Array[ZombieEntity]=[]
 for ring in range(0,5):
  for i in (1 if ring==0 else ring*8):
   var enemy:=load("res://entities/zombie.tscn").instantiate() as ZombieEntity
   w.entities.add_child(enemy);enemy.set_physics_process(false);enemy.global_position=old_death+Vector2.from_angle(float(i)*TAU/maxf(1.,ring*8.))*float(ring)*80.;placed.append(enemy)
 before=w.reinforcements_left
 n=w.revive_dead_players_at(w.landing_pos)
 check(n==0 and p.is_dead and w.reinforcements_left==before and not w.reinforcement_in_flight(),"surrounded casualty waits, reserve not consumed")
 print("SAFE_REVIVE_RESULT failures=",failures)
 get_tree().quit(1 if failures else 0)
