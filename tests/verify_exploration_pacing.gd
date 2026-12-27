extends Node
## Fictional ambient NPC pacing after main objectives; no real combat.
class ProbeDirector extends SpawnDirector:
	var budgets:Array[int]=[]
	func pick_encounter_squad(diff_idx:int,p_biome:String,p_night:bool,budget:int)->Array[String]:
		budgets.append(budget)
		var members:Array[String]=["normal"]
		return members

class MockPlayer extends Node2D:
	var alive: bool = true
	var is_dead: bool = false
	var hp: float = 100.0
	var max_hp: float = 100.0

	func is_alive() -> bool:
		return alive and not is_dead


class MockEnemy extends Node2D:
	var monster_id: String = "zombie"
	var enemy_type: String = "zombie"
	var is_boss: bool = false
	var is_dead: bool = false
	var alive: bool = true
	var hp: float = 100.0
	var max_hp: float = 100.0
	var patrol_id: int = -1
	var director_patrol_id: int = -1
	var spawned_by_director: bool = true

	func is_alive() -> bool:
		return alive and not is_dead and not is_queued_for_deletion()


class MockWorld extends Node2D:
	var players: Array = []
	var difficulty_index: int = 3
	var phase: String = "station"
	var plan: Dictionary = {}
	var _enemies: Array[Node2D] = []
	var spawned_log: Array[Dictionary] = []
	var allow_spawn:=true
	var cap:=30
	var extract_pos:=Vector2(6000.,2400.)

	func spawn_monster(pos: Vector2, m_id: String, force_elite: int = -1,new_birth:bool=true) -> Node2D:
		var enemy := MockEnemy.new()
		enemy.name = "MockEnemy_%s_%d" % [m_id, spawned_log.size()]
		enemy.monster_id = m_id
		enemy.enemy_type = m_id
		enemy.is_boss = (m_id == "queen" or m_id == "devil")
		enemy.set_meta("monster_id", m_id)
		enemy.set_meta("force_elite", force_elite)
		enemy.set_meta("new_birth",new_birth)
		add_child(enemy)
		enemy.global_position = pos
		_enemies.append(enemy)
		spawned_log.append({
			"pos": pos,
			"id": m_id,
			"force_elite": force_elite,
		})
		return enemy

	func is_spawn_pos_walkable(_pos: Vector2, _pad: float = 24.0) -> bool:
		return allow_spawn

	func get_horde_spawn_multipliers()->Dictionary:
		return {"max_alive_mult":float(cap)/float(MissionTypes.difficulty_by_index(difficulty_index).max_alive),"interval_mult":1.}

	func get_edge_spawn_pos(fallback_x: float = 0.0) -> Vector2:
		if not players.is_empty() and is_instance_valid(players[0]):
			return (players[0] as Node2D).global_position + Vector2(650.0, 0.0)
		return Vector2(fallback_x + 650.0, 2000.0)

	func enemies() -> Array[Node2D]:
		var alive_list: Array[Node2D] = []
		for e in _enemies:
			if is_instance_valid(e) and not e.is_queued_for_deletion():
				alive_list.append(e)
		_enemies = alive_list
		return alive_list

	func get_alive_players() -> Array:
		var alive_list: Array = []
		for p in players:
			if is_instance_valid(p) and (not p.has_method("is_alive") or p.is_alive()):
				alive_list.append(p)
		return alive_list

	func alive_players() -> Array:
		return get_alive_players()

	func player_positions() -> Array[Vector2]:
		var out: Array[Vector2] = []
		for p in get_alive_players():
			out.append((p as Node2D).global_position)
		return out

	func is_pos_in_water(_pos: Vector2, _pad: float = 0.0) -> bool:
		return false

	func biome_at(_pos: Vector2) -> String:
		return "jungle"

	func get_biome_at(_pos: Vector2) -> String:
		return "jungle"



func _ready()->void:_run.call_deferred()
func make_world()->MockWorld:
	var w:=MockWorld.new();w.difficulty_index=4;w.cap=40;add_child(w);return w
func player_in(world:MockWorld,pos:Vector2)->MockPlayer:
	var p:=MockPlayer.new();world.add_child(p);p.global_position=pos;world.players.append(p);return p
func plan()->Dictionary:return {"seed":4242,"biome":"jungle","is_night":false,"trails":[]}
func _run()->void:
	# 1. Before completion the normal ambient peak remains; after that,
	# distant players receive a lower-cost patrol, not repeated peaks.
	var w:=make_world()
	var p:=player_in(w,Vector2(1000,1000))
	var d:=ProbeDirector.new();d.setup(plan(),4)
	d._spawn_pacing_wave(w,w.player_positions(),true)
	var normal_peak:bool=d.budgets==[10] and w.spawned_log.size()==1
	for e in w.enemies():e.queue_free()
	await get_tree().process_frame
	w.phase="extraction"
	d._spawn_pacing_wave(w,w.player_positions(),true)
	var after_budget:=d.budgets[-1]
	var before_again:=w.spawned_log.size()
	d._spawn_pacing_wave(w,w.player_positions(),true)
	var cooldown:bool=w.spawned_log.size()==before_again
	d.phase=SpawnDirector.PHASE_RELAX;d.phase_timer=30.
	d._tick_pacing(24.,w,w.player_positions())
	var still_rest:bool=w.spawned_log.size()==before_again
	d._spawn_pacing_wave(w,w.player_positions(),true)
	var resumed:bool=w.spawned_log.size()==before_again+1 and d.budgets[-1]==5
	var a:=normal_peak and after_budget==5 and cooldown and still_rest and resumed
	print("PACE normal=",normal_peak," far_budget=",after_budget," cooldown=",cooldown," rest=",still_rest," resumed=",resumed)
	w.queue_free();await get_tree().process_frame
	# 2. Split avatars: near the extraction point, a peak stays a peak;
	# a crowded region cannot steal every cycle from explorers.
	w=make_world();w.phase="extraction"
	var far:=player_in(w,Vector2(1000,1000))
	var near:=player_in(w,w.extract_pos+Vector2(-150,0))
	d=ProbeDirector.new();d.setup(plan(),4)
	w.spawn_monster(near.global_position+Vector2(200,20),"normal")
	d._spawn_pacing_wave(w,w.player_positions(),true)
	var focused:bool=d.last_spawn_region.distance_to(near.global_position)<1. and d.budgets[-1]==10
	for i in 18:w.spawn_monster(near.global_position+Vector2(40+12*i,20),"normal")
	d._spawn_pacing_wave(w,w.player_positions(),true)
	var fallback:bool=d.last_spawn_region.distance_to(far.global_position)<1. and d.budgets[-1]==5
	var b:=focused and fallback
	print("PACE split_focus=",focused," fallback=",fallback)
	w.queue_free();await get_tree().process_frame
	# 3. In the actual generated game world, compare the ordinary ambient
	# wave to the post-objective wave and confirm explicit NPC queues remain.
	var mission:=load("res://world/missions/mission_world.tscn").instantiate() as MissionWorld
	mission.mission_seed=19;mission.difficulty_index=0;add_child(mission)
	await get_tree().process_frame;await get_tree().physics_frame
	mission.set_process(false);mission.set_physics_process(false);mission._end_intro()
	var actor:=mission._get_local_player();actor.set_physics_process(false)
	for enemy in mission.enemies():enemy.queue_free()
	await get_tree().process_frame
	mission.spawn_director.virtual_squads.clear()
	mission._wave_queue.clear()
	mission.phase="extraction";mission._open_extraction()
	var director:SpawnDirector=mission.spawn_director
	var far_pos:Vector2=actor.global_position
	if far_pos.distance_to(mission.extract_pos)<720.:
		print("PACE actual map unsuitable");get_tree().quit(1);return
	director._spawn_pacing_wave(mission,[far_pos],true)
	var initial:int=director.alive_count(mission)
	director._spawn_pacing_wave(mission,[far_pos],true)
	var held:bool=initial>0 and director.alive_count(mission)==initial
	var safe:=true
	for enemy in mission.enemies():
		if director._enemy_alive(enemy):safe=safe and mission.is_spawn_pos_walkable(enemy.global_position,16.)
	mission.queue_zombie_spawn_at("normal",far_pos)
	director.phase=SpawnDirector.PHASE_RELAX;director.phase_timer=20.
	mission._tick_ambient_spawner(.8)
	var queue_ok:bool=director.alive_count(mission)==initial+1 and mission._wave_queue.is_empty()
	var c:bool=held and safe and queue_ok
	print("PACE actual initial=",initial," held=",held," queue=",queue_ok," safe=",safe)
	print("EXPLORATION_PACING_RESULT ordinary_and_far=",a," split=",b," actual=",c)
	get_tree().quit(0 if a and b and c else 1)
