extends Node
## Controlled game-only pressure benchmark. Stationary, endlessly restored
## avatars are measuring instruments; this does not estimate human win rate.
const WORLD:=preload("res://world/missions/mission_world.tscn")
const SECONDS:=150.0
const STEP:=.25
var failures:=0
func _ready()->void:run.call_deferred()
func run()->void:
 for profile in [[0,1,777],[4,2,22],[9,4,431]]:
  await sample_profile(int(profile[0]),int(profile[1]),int(profile[2]))
 print("SOV_BALANCE_RESULT scenarios=3 failures=",failures)
 get_tree().quit(0 if failures==0 else 1)

func sample_profile(level:int,count:int,seed_value:int)->void:
 seed(seed_value)
 var w:=WORLD.instantiate() as MissionWorld
 w.mission_seed=SovietFaction.mark_seed(seed_value,true);w.difficulty_index=level;add_child(w)
 for i in 8:await get_tree().process_frame
 w.set_process(false);w.set_physics_process(false);w._end_intro();w.phase="station"
 var local:=w._get_local_player()
 var anchor:Vector2=w.plan.stations[0].pos
 for slot in range(1,count+1):
  var actor:=w._spawn_player_for_slot(slot)
  if not is_instance_valid(actor):
   failures+=1;push_error("balance actor missing");continue
  actor.set_physics_process(false);actor.use_mouse_aim=false
  if actor.airlift_active:actor.finish_airlift()
  var offset:=Vector2.from_angle(float(slot-1)*TAU/float(count))*38. if count>1 else Vector2.ZERO
  var point:=anchor+offset
  actor.global_position=point if w.is_spawn_pos_walkable(point,12.) else anchor
  actor.lobby_invulnerable=false;actor.spawn_invulnerability_timer=0.;actor.health=actor.max_health
 var losses:Array[float]=[]
 var hits:Array[int]=[]
 losses.resize(count);losses.fill(0.)
 hits.resize(count);hits.fill(0)
 for actor in w.players:
  var slot:=actor.player_index-1
  if slot<0 or slot>=count:continue
  actor.damaged.connect(func(amount:float,_attacker:Node):
   losses[slot]+=amount;hits[slot]+=1
   actor.health=actor.max_health
  )
 w._wave_queue.clear()
 for enemy in w.enemies():enemy.queue_free()
 await get_tree().process_frame
 # The real game director retains the seeded patrol population. For this
 # controlled run, reset materialized references while preserving membership.
 for squad in w.spawn_director.virtual_squads:
  squad.materialized=false;squad.nodes=[]
 var director:SpawnDirector=w.spawn_director
 var role_counts:Dictionary={}
 var seen:Dictionary={}
 var max_alive:=0
 var max_heavy:=0
 var alive_sum:=0.
 var pressure_sum:=0.
 var phase_secs:Dictionary={}
 var over_cap:=0
 var rounds:=roundi(SECONDS/STEP)
 var cap:=director._get_max_alive(w)
 var start_usec:=Time.get_ticks_msec()
 Engine.time_scale=3.
 for tick in rounds:
  w._tick_ambient_spawner(STEP)
  for frame in 5:await get_tree().process_frame
  var alive:=0
  var heavies:=0
  for enemy in w.enemies():
   if not director._enemy_alive(enemy):continue
   alive+=1
   if not enemy is SovietUnit:
    failures+=1;continue
   var unit:=enemy as SovietUnit
   if unit.role_id in ["sov_tank","sov_air"]:heavies+=1
   if not seen.has(unit.get_instance_id()):
    seen[unit.get_instance_id()]=true
    role_counts[unit.role_id]=int(role_counts.get(unit.role_id,0))+1
    if not SovietFaction.allowed(unit.role_id,level+1):failures+=1
  max_alive=maxi(max_alive,alive);max_heavy=maxi(max_heavy,heavies)
  if alive>cap:over_cap+=1
  alive_sum+=alive
  var regions:=director.pressure_regions(w.player_positions(),w)
  for region in regions:pressure_sum+=float(region.pressure)
  phase_secs[director.phase]=float(phase_secs.get(director.phase,0.))+STEP
  for actor in w.players:
   if actor.is_dead:failures+=1
   actor.health=actor.max_health
   actor.spawn_invulnerability_timer=0.
 Engine.time_scale=1.
 var total_loss:=0.
 for value in losses:total_loss+=value
 var output:Dictionary={"level":level+1,"players":count,"seed":seed_value,"biome":w.plan.biome,"sim_seconds":SECONDS,"live_cap":cap,"peak_live":max_alive,"mean_live":snappedf(alive_sum/float(rounds),.01),"mean_pressure":snappedf(pressure_sum/float(rounds),.01),"peak_heavies":max_heavy,"materialized_roles":role_counts,"phase_seconds":phase_secs,"damage_per_avatar_per_min":snappedf(total_loss/float(count)/(SECONDS/60.),.01),"damage_by_avatar":losses,"hit_events_by_avatar":hits,"over_cap_samples":over_cap,"runtime_ms":Time.get_ticks_msec()-start_usec}
 print("SOV_BALANCE_METRICS ",JSON.stringify(output))
 if max_alive<=0 or over_cap>0 or count!=w.players.size():failures+=1
 if float(phase_secs.get("RELAX",0.))<=0.:failures+=1;push_error("no ambient rest in 150 game seconds")
 if level>=8 and int(role_counts.get("sov_air",0))==0:failures+=1;push_error("missing rare separate air event")
 w.queue_free();await get_tree().process_frame;await get_tree().process_frame
