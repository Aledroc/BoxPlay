extends Node

const SPAWN_DIRECTOR_SCRIPT := preload("res://world/missions/spawn_director.gd")

var _failures: Array[String] = []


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


func _check(ok:bool,msg:String)->void:
	print("SPAWN_V2 ",msg," ok=",ok)
	if not ok:_failures.append(msg)
func _ready()->void:call_deferred("run")
func player_in(world:MockWorld,pos:Vector2)->MockPlayer:
	var p:=MockPlayer.new();world.add_child(p);p.global_position=pos;world.players.append(p);return p
func plan()->Dictionary:return {"seed":424242,"biome":"jungle","is_night":false,"trails":[]}
func run()->void:
	# 1. A distant second avatar receives local pressure instead of every
	# wave appearing near the first camera. Generic failed placement defers.
	var w:=MockWorld.new();w.difficulty_index=5;w.cap=30;add_child(w)
	var p1:=player_in(w,Vector2(1000,1000));var p2:=player_in(w,Vector2(3600,2400))
	var d:=SpawnDirector.new();d.setup(plan(),5)
	var positions:=w.player_positions()
	var base:=w.spawned_log.size()
	for i in 12:w.spawn_monster(p1.global_position+Vector2(200+15*i,30),"normal")
	base=w.spawned_log.size()
	d._spawn_pacing_wave(w,positions,true)
	var new:=w.spawned_log.slice(base)
	var fair:=not new.is_empty() and d.last_spawn_region.distance_to(p2.global_position)<1.
	var camera:=d._get_camera_world_rect(w,positions[0])
	var safe:=new.all(func(e):return d._safe_spawn(w,e.pos,positions,camera) and Vector2(e.pos).distance_to(p2.global_position)<Vector2(e.pos).distance_to(p1.global_position))
	w.allow_spawn=false;var before:=w.spawned_log.size()
	var deferred:=not d.spawn_queued_enemy(w,"normal",p1.global_position) and before==w.spawned_log.size()
	_check(fair and safe and deferred,"split groups balanced, all viewpoint exclusions, invalid terrain defers")
	w.queue_free();await get_tree().process_frame
	# 2. Streaming obeys one hard live ceiling, never materializes a
	# visible group, and preserves remaining members when avatars leave.
	w=MockWorld.new();w.difficulty_index=3;w.cap=2;add_child(w)
	p1=player_in(w,Vector2(1000,1000));d=SpawnDirector.new();d.setup(plan(),3)
	var start:=Vector2(1100,1000)
	d.register_virtual_patrols([{"pos":start,"members":["normal","normal","runner"],"is_patrol":false}])
	d._tick_virtual_bubble(w,w.player_positions())
	var held:=w.enemies().is_empty()
	p1.global_position=Vector2(1840,1000);d._tick_virtual_bubble(w,w.player_positions())
	var limited:=w.enemies().is_empty()
	w.cap=3;d._tick_virtual_bubble(w,w.player_positions())
	var live:=w.enemies();var spawned:=live.size()==3
	if not spawned:_check(false,"virtual group materialization");get_tree().quit(1);return
	var dead:=live[0] as MockEnemy;dead.is_dead=true;dead.alive=false
	p1.global_position=Vector2(4000,1000);d._tick_virtual_bubble(w,w.player_positions());await get_tree().process_frame
	var folded:=d.alive_count(w)==0
	p1.global_position=Vector2(1840,1000);d._tick_virtual_bubble(w,w.player_positions())
	_check(held and limited and spawned and folded and d.alive_count(w)==2,"one shared cap; no visible spawn; killed member stays absent")
	w.queue_free();await get_tree().process_frame
	# 3. Actual game scene and director queue use the same validated points.
	var mission:=load("res://world/missions/mission_world.tscn").instantiate() as MissionWorld
	mission.mission_seed=777;mission.difficulty_index=4;add_child(mission)
	mission.set_process(false);mission.set_physics_process(false);mission._end_intro();mission.phase="station"
	var actor:=mission._get_local_player();actor.set_physics_process(false)
	if actor.airlift_active:actor.finish_airlift()
	for enemy in mission.enemies():enemy.queue_free()
	await get_tree().process_frame
	mission.spawn_director.virtual_squads.clear()
	mission.spawn_director.phase=SpawnDirector.PHASE_CALM
	mission._wave_queue.clear()
	mission.queue_zombie_spawn_at("normal",actor.global_position)
	var director:SpawnDirector=mission.spawn_director
	var real_before:=director.alive_count(mission)
	mission._tick_ambient_spawner(.8)
	var real_after:=director.alive_count(mission)
	var queue_ok:=real_after==real_before+1 and mission._wave_queue.is_empty()
	print("ACTUAL_SPAWN phase=",mission.phase," actor=",actor.global_position," airlift=",actor.airlift_active," before=",real_before," after=",real_after," pending=",mission._wave_queue.size()," cam=",mission.get_camera_world_rect(actor.global_position.x,true)," last=",director.last_spawn_region)
	var valid:=true
	for enemy in mission.enemies():
		if director._enemy_alive(enemy):
			print("ACTUAL_POINT ",enemy.global_position," walkable=",mission.is_spawn_pos_walkable(enemy.global_position,16.)," view=",mission.get_camera_world_rect(actor.global_position.x,true).has_point(enemy.global_position))
			valid=valid and mission.is_spawn_pos_walkable(enemy.global_position,16.) and not mission.get_camera_world_rect(actor.global_position.x,true).has_point(enemy.global_position)
	# Move an actual operative away and back. The production virtual
	# bubble should keep a real actor's existing gameplay state, rather
	# than resurrect a full-health replacement.
	var current:Array[Node2D]=mission.enemies()
	var restored_ok:=false
	if not current.is_empty():
		var actual:=current[0] as CreatureBase
		actual.health=actual.max_health*.43
		var start_pos:=actor.global_position
		var enemy_pos:=actual.global_position
		var far:=Vector2.INF
		for i in 16:
			var candidate:=enemy_pos+Vector2.from_angle(float(i)*TAU/16.)*1750.
			if mission.is_spawn_pos_walkable(candidate,16.):far=candidate;break
		if far.is_finite():
			actor.global_position=far;mission.camera.global_position=far;mission.camera.reset_smoothing();mission.camera.force_update_scroll()
			director._tick_virtual_bubble(mission,[far])
			await get_tree().process_frame
			var folded_real:=director.alive_count(mission)==0 and not director.virtual_squads.is_empty()
			print("FOLD ",folded_real," far=",far," count=",director.alive_count(mission)," squads=",director.virtual_squads.size())
			actor.global_position=start_pos;mission.camera.global_position=start_pos;mission.camera.reset_smoothing();mission.camera.force_update_scroll()
			await get_tree().physics_frame
			await get_tree().process_frame
			print("RETURN VIEW ",director._get_camera_world_rect(mission,start_pos)," position=",start_pos," group=",director.virtual_squads)
			director._tick_virtual_bubble(mission,[start_pos])
			for enemy in mission.enemies():
				print("RETURN ENEMY ",enemy.global_position," hp=",enemy.health/enemy.max_health if enemy is CreatureBase else -1.)
				if director._enemy_alive(enemy) and enemy is CreatureBase and is_equal_approx(enemy.health/enemy.max_health,.43):
					restored_ok=folded_real
			if "--capture" in OS.get_cmdline_user_args() and DisplayServer.get_name()!="headless" and restored_ok:
				mission.camera.global_position=enemy_pos;mission.camera.reset_smoothing();mission.camera.force_update_scroll()
				await get_tree().process_frame;await RenderingServer.frame_post_draw
				get_viewport().get_texture().get_image().save_png("/tmp/lotus-fixes/spawn-v2-game.png")
	valid=valid and restored_ok
	_check(queue_ok and valid,"real mission queue, actual valid map point and retained virtual health")
	print("SPAWN_V2_RESULT failures=",_failures.size())
	get_tree().quit(1 if not _failures.is_empty() else 0)
