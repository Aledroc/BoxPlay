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

	func spawn_monster(pos: Vector2, m_id: String, force_elite: int = -1) -> Node2D:
		var enemy := MockEnemy.new()
		enemy.name = "MockEnemy_%s_%d" % [m_id, spawned_log.size()]
		enemy.monster_id = m_id
		enemy.enemy_type = m_id
		enemy.is_boss = (m_id == "queen" or m_id == "devil")
		enemy.set_meta("monster_id", m_id)
		enemy.set_meta("force_elite", force_elite)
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
		return true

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


func _check(cond: bool, msg: String) -> void:
	if not cond:
		_failures.append(msg)
		push_error("VERIFY_SPAWN_DIRECTOR FAIL: " + msg)


func _build_mock_plan() -> Dictionary:
	return {
		"seed": 424242,
		"difficulty": 3,
		"is_night": false,
		"map_width": 6400.0,
		"map_height": 4800.0,
		"landing_pos": Vector2(400.0, 2400.0),
		"extract_pos": Vector2(6000.0, 2400.0),
		"stations": [],
		"rivers": [],
		"water_bodies": [],
		"marsh_districts": [],
		"rocky_districts": [],
	}


func _ready() -> void:
	var plan := _build_mock_plan()

	var world := MockWorld.new()
	world.difficulty_index = 3
	world.phase = "station"
	world.plan = plan
	add_child(world)

	var player := MockPlayer.new()
	player.name = "MockPlayer1"
	world.add_child(player)
	player.global_position = Vector2(500.0, 500.0)
	world.players.append(player)

	var director = SPAWN_DIRECTOR_SCRIPT.new()
	if director is Node:
		add_child(director)

	# 1. setup(plan, 3) initializes phase == "CALM", heat == 0.0
	director.setup(plan, 3)
	_check(String(director.phase) == "CALM", "Expected initial phase == 'CALM', got '%s'" % str(director.phase))
	_check(is_equal_approx(float(director.heat), 0.0), "Expected initial heat == 0.0, got %s" % str(director.heat))

	# 2. register_virtual_patrols(...) registers virtual patrols far from player (> 2000 px)
	#    without spawning any real enemy nodes (0 real enemies outside HIBERNATE_BUBBLE)
	var patrol_pos := Vector2(3500.0, 500.0) # 3000 px from player (> 2000 px)
	var virtual_patrols: Array[Dictionary] = [
		{
			"id": "patrol_far_1",
			"pos": patrol_pos,
			"center": patrol_pos,
			"home": patrol_pos,
			"origin": patrol_pos,
			"biome": "jungle",
			"squad": ["zombie", "zombie", "runner"],
			"members": ["zombie", "zombie", "runner"],
			"count": 3,
			"radius": 180.0,
			"patrol_radius": 180.0,
			"waypoints": [patrol_pos, patrol_pos + Vector2(180.0, 0.0)],
		},
	]
	director.register_virtual_patrols(virtual_patrols)
	_check(world.enemies().is_empty(), "Expected 0 real enemies immediately after registering far virtual patrols, got %d" % world.enemies().size())

	director.tick(0.6, world)
	await get_tree().process_frame
	_check(world.enemies().is_empty(), "Expected 0 real enemies outside HIBERNATE_BUBBLE after tick, got %d" % world.enemies().size())

	# 3. Moving player within < 1200 px of virtual patrol and calling tick(0.6, world) materializes members
	player.global_position = patrol_pos - Vector2(600.0, 0.0) # 600 px < 1200 px
	director.tick(0.6, world)
	await get_tree().process_frame
	var materialized := world.enemies()
	_check(materialized.size() > 0, "Expected patrol members to materialize when player is within < 1200 px, got 0")

	# 4. Moving player away (> 1650 px) and calling tick(0.6, world) hibernates (folds back) non-boss enemies
	player.global_position = Vector2(500.0, 500.0) # 3000 px > 1650 px
	director.tick(0.6, world)
	await get_tree().process_frame
	var remaining := world.enemies()
	var distant_non_boss := 0
	for e in remaining:
		var e_is_boss := bool(e.get("is_boss"))
		if not e_is_boss and e.global_position.distance_to(player.global_position) > 1650.0:
			distant_non_boss += 1
	_check(distant_non_boss == 0, "Expected 0 distant non-boss zombies after hibernation tick, got %d (total remaining: %d)" % [distant_non_boss, remaining.size()])

	# 5. add_noise(pos, 40.0, 500.0) increases heat and transitions CALM -> BUILDUP;
	#    trigger_alarm_peak(pos) transitions to PEAK
	director.setup(plan, 3)
	_check(String(director.phase) == "CALM" and is_equal_approx(float(director.heat), 0.0), "Expected clean CALM / 0.0 heat before noise test")
	director.add_noise(player.global_position, 40.0, 500.0)
	if String(director.phase) == "CALM":
		director.tick(0.1, world)
	_check(float(director.heat) > 0.0, "Expected heat > 0.0 after add_noise, got %s" % str(director.heat))
	_check(String(director.phase) == "BUILDUP", "Expected phase == 'BUILDUP' after add_noise(40.0), got '%s'" % str(director.phase))

	director.trigger_alarm_peak(player.global_position)
	if String(director.phase) != "PEAK":
		director.tick(0.1, world)
	_check(String(director.phase) == "PEAK", "Expected phase == 'PEAK' after trigger_alarm_peak, got '%s'" % str(director.phase))

	# 6. pick_encounter_squad checks
	var swamp_squad: Array = director.pick_encounter_squad(4, "swamp", false, 6)
	_check(not swamp_squad.is_empty(), "Expected non-empty squad from pick_encounter_squad(4, 'swamp', false, 6)")
	var has_swamp_enemy := false
	for m in swamp_squad:
		var m_str := String(m).to_lower()
		if m_str == "swamper" or m_str == "spitter":
			has_swamp_enemy = true
			break
	_check(has_swamp_enemy, "Expected swamp squad to include 'swamper' or 'spitter', got %s" % str(swamp_squad))

	var jungle_squad: Array = director.pick_encounter_squad(5, "jungle", true, 8)
	_check(not jungle_squad.is_empty(), "Expected non-empty squad from pick_encounter_squad(5, 'jungle', true, 8)")

	# Cleanup & exit
	world.queue_free()
	if director is Node:
		director.queue_free()
	await get_tree().process_frame

	if _failures.is_empty():
		print("VERIFY_SPAWN_DIRECTOR PASS")
		get_tree().quit(0)
	else:
		print("VERIFY_SPAWN_DIRECTOR FAILURES: %d" % _failures.size())
		get_tree().quit(1)
