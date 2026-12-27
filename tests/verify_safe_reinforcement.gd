extends Node
var failures:=0
func check(ok:bool,label:String)->void:
 print("SAFE_REVIVE ",label," ok=",ok)
 if not ok:failures+=1
func _ready()->void:call_deferred("run")
func run()->void:
 var w:=load("res://world/missions/mission_world.tscn").instantiate() as MissionWorld
 w.mission_seed=777;add_child(w);w.set_process(false);w.set_physics_process(false);w.phase="station"
 var p:PlayerEntity=w.players[0]
 if p.airlift_active:p.finish_airlift()
 p.set_physics_process(false)
 # Choose an actual dry walkable tile distant from the starting area.
 var death:=w.landing_pos
 for i in 12:
  var q:=w.landing_pos+Vector2.from_angle(i*TAU/12.)*420.
  if w.is_spawn_pos_walkable(q,16.):death=q;break
 p.global_position=death;p.die();await get_tree().process_frame
 var e:=load("res://entities/zombie.tscn").instantiate() as ZombieEntity
 w.entities.add_child(e);e.set_physics_process(false);e.global_position=death
 var before:=w.reinforcements_left
 var n:=w.revive_dead_players_at(w.landing_pos)
 var spot:Vector2=w._reinforcement_flight.spots.get(p.player_index,Vector2.INF)
 check(n==1 and spot.is_finite() and spot.distance_to(death)<=w.REINFORCE_SEARCH_RADIUS+.1 and spot.distance_to(e.global_position)>=w.REINFORCE_CLEAR_RADIUS and w.reinforcements_left==before-1,"closest safe spot near death ignores original spawn")
 # An infected walks into the initially safe spot before touchdown.
 e.global_position=spot
 w._tick_reinforcement_flight(10.)
 await get_tree().physics_frame
 check(not p.is_dead and p.global_position.distance_to(e.global_position)>=w.REINFORCE_CLEAR_RADIUS and p.global_position.distance_to(death)<=w.REINFORCE_SEARCH_RADIUS+.1 and w.reinforcements_left==before-1,"touchdown reselects safe ground, one token")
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
