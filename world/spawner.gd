class_name Spawner
extends Node2D

## Signals for wave progression and enemy spawning
signal wave_started(wave_number: int)
signal wave_completed(wave_number: int)
signal zombie_spawned(zombie_instance: CharacterBody2D)
signal devil_spawned(devil_instance: CharacterBody2D)
signal enemy_spawned(enemy_instance: CharacterBody2D)
signal all_waves_cleared()

@export var zombie_scene: PackedScene = preload("res://entities/zombie.tscn")
@export var devil_scene: PackedScene = preload("res://entities/devil.tscn")
@export var auto_start: bool = false
@export var base_spawn_interval: float = 1.0 # 25 frames at 25 TPS
@export var min_spawn_interval: float = 0.04 # 1 frame at 25 TPS
@export var wave_cooldown: float = 2.0 # pause between waves

# Wave formulas matching AS2 CUpgrades.as:
# Level 1: Zombie_TotalCount = 10, Zombie_Count (max alive) = 10, Zombie_SpawnRate = 25 ticks (1.0s)
# Each level: TotalCount += 5, Count = min(Count + 5, 60), SpawnRate = max(SpawnRate - 1, 1)
# SpeedUp = min(1 + level / 100 * 10, 5)
@export var base_fps: float = 25.0
@export var base_zombies: int = 5 # 5 + wave * 5 => Level 1 = 10, Level 2 = 15, ...
@export var zombies_per_wave_increase: int = 5
@export var max_alive_cap: int = 60 # AS2 CUpgrades.as cap is 60

# Devil spawn settings matching AS2 CUpgrades.as (active from Level 2 when devils_active != 0)
@export var devil_start_wave: int = 2
@export var base_devil_spawn_interval: float = 10.0 # 10 * 25 = 250 frames
@export var max_devil_alive_cap: int = 5
@export var use_camera_edge_spawn: bool = false
@export var elite_min_wave: int = CreatureBase.ELITE_MIN_LEVEL
@export var elite_chance: float = CreatureBase.ELITE_SPAWN_CHANCE

var walkable_validator: Callable = Callable()

var current_wave: int = 0
var zombies_to_spawn: int = 0
var zombies_alive: int = 0
var total_zombies_this_wave: int = 0
var brutes_spawned_this_wave: int = 0

var devils_to_spawn: int = 0
var devils_alive: int = 0
var total_devils_this_wave: int = 0

var is_wave_active: bool = false
var is_spawning: bool = false
var spawn_timer: float = 0.0
var devil_spawn_timer: float = 0.0
var wave_cooldown_timer: float = 0.0

var room_node: RoomBase = null
var spawn_positions: Array[Vector2] = []
var devil_spawn_positions: Array[Vector2] = []
var next_spawn_index: int = 0
var next_devil_spawn_index: int = 0

# Entities container where enemies are added
var entities_container: Node = null


func _ready() -> void:
	if not entities_container:
		entities_container = get_parent()
	if auto_start:
		start_spawner(_get_initial_wave_from_difficulty())


func _physics_process(delta: float) -> void:
	if wave_cooldown_timer > 0.0:
		wave_cooldown_timer -= delta
		if wave_cooldown_timer <= 0.0:
			_start_next_wave()
		return

	if not is_wave_active:
		return

	var alive_cap := get_max_zombies_alive(current_wave)

	# 1. Handle zombie spawning (AS2 CUpgrades.as: retry each tick if spawn point occupied)
	if zombies_to_spawn > 0 and zombies_alive < alive_cap:
		spawn_timer -= delta
		if spawn_timer <= 0.0:
			if _spawn_zombie() != null:
				spawn_timer = get_current_spawn_interval()
			else:
				spawn_timer = 0.0

	# 2. Handle devil spawning in parallel (10x faster countdown when no zombies left to spawn)
	var devil_cap := get_max_devils_alive(current_wave)
	if devils_to_spawn > 0 and devils_alive < devil_cap:
		var tick_mult := 10.0 if (zombies_to_spawn <= 0 and zombies_alive <= 0) else 1.0
		devil_spawn_timer -= delta * tick_mult
		if devil_spawn_timer <= 0.0:
			if _spawn_devil() != null:
				devil_spawn_timer = get_current_devil_spawn_interval()
			else:
				devil_spawn_timer = 0.0


## Setup with room reference for spawn points
func setup(p_room: RoomBase, p_entities_container: Node = null) -> void:
	room_node = p_room
	if p_entities_container:
		entities_container = p_entities_container
	elif get_parent():
		entities_container = get_parent()

	refresh_spawn_positions()

	# WorldScene calls setup() and connects signals afterwards without calling start_spawner().
	# Defer auto-start so WorldScene signals are connected first, while synchronous test callers
	# that call start_spawner() immediately are not overridden.
	if get_parent() != null and get_parent().has_signal("game_over"):
		call_deferred("_auto_start_if_needed")


func _auto_start_if_needed() -> void:
	if not is_inside_tree():
		return
	if current_wave == 0 and not is_wave_active and wave_cooldown_timer <= 0.0:
		start_spawner(_get_initial_wave_from_difficulty())


func _get_initial_wave_from_difficulty() -> int:
	if is_inside_tree() and has_node("/root/SaveData"):
		var sd = get_node("/root/SaveData")
		if "difficulty" in sd:
			match int(sd.difficulty):
				1: return 10
				2: return 20
				3: return 35
				_: return 1
	return 1


func _are_devils_enabled() -> bool:
	if is_inside_tree() and has_node("/root/SaveData"):
		var sd = get_node("/root/SaveData")
		if "devils_active" in sd:
			return int(sd.devils_active) != 0
	return true


func refresh_spawn_positions() -> void:
	spawn_positions.clear()
	devil_spawn_positions.clear()

	if room_node and room_node.has_method("get_zombie_spawn_positions"):
		spawn_positions = room_node.get_zombie_spawn_positions()

	if room_node and room_node.has_method("get_devil_spawn_positions"):
		devil_spawn_positions = room_node.get_devil_spawn_positions()

	if spawn_positions.is_empty():
		spawn_positions = [
			global_position + Vector2(-150, -100),
			global_position + Vector2(150, -100),
			global_position + Vector2(-150, 100),
			global_position + Vector2(150, 100)
		]

	if devil_spawn_positions.is_empty():
		devil_spawn_positions = spawn_positions.duplicate()


## Start spawner from Wave 1 (or configured start wave)
func start_spawner(start_at_wave: int = 1) -> void:
	current_wave = maxi(0, start_at_wave - 1)
	_start_next_wave()


func stop_spawner() -> void:
	is_wave_active = false
	is_spawning = false
	wave_cooldown_timer = 0.0


func get_zombies_for_wave(wave: int) -> int:
	# AS2 CUpgrades.as: Level 1 = 10, +5 per level, table capped at level 100
	var clamped_wave := clampi(wave, 1, 100)
	return base_zombies + clamped_wave * zombies_per_wave_increase


func get_max_zombies_alive(wave: int) -> int:
	var clamped_wave := clampi(wave, 1, 100)
	var cap := mini(base_zombies + clamped_wave * zombies_per_wave_increase, max_alive_cap)
	return maxi(1, cap)


func get_devils_for_wave(wave: int) -> int:
	# AS2 CUpgrades.as: Wave 1 = 0; Wave 2..100: floor(1 + (wave - 2) * 0.25)
	if not _are_devils_enabled():
		return 0
	var clamped_wave := clampi(wave, 1, 100)
	if clamped_wave < devil_start_wave:
		return 0
	return int(floor(1.0 + float(clamped_wave - devil_start_wave) * 0.25))


func get_max_devils_alive(wave: int) -> int:
	var clamped_wave := clampi(wave, 1, 100)
	if not _are_devils_enabled() or clamped_wave < devil_start_wave:
		return 0
	return mini(int(floor(1.0 + float(clamped_wave - devil_start_wave) * 0.3)), max_devil_alive_cap)


func get_current_spawn_interval() -> float:
	# AS2 CUpgrades.as: Zombie_SpawnRate = max(FPS - (wave - 1), 1) frames
	var clamped_wave := clampi(current_wave, 1, 100)
	var frames: float = maxf(base_fps - float(clamped_wave - 1), 1.0)
	return frames / base_fps


func get_current_devil_spawn_interval() -> float:
	# AS2 CUpgrades.as: Devil_SpawnRate = max(10 * FPS - (wave - 1), FPS) frames
	var clamped_wave := clampi(current_wave, 1, 100)
	var start_frames := base_devil_spawn_interval * base_fps
	var frames: float = maxf(start_frames - float(clamped_wave - 1), base_fps)
	return frames / base_fps


func get_zombie_speed_multiplier(wave: int) -> float:
	# AS2 CUpgrades.as: min(1 + wave / 100 * 10, 5) -> min(1 + wave / 10, 5)
	return minf(1.0 + float(maxi(1, wave)) / 10.0, 5.0)


func get_devil_speed_multiplier(wave: int) -> float:
	return minf(1.0 + float(maxi(1, wave)) / 10.0, 5.0)


func _start_next_wave() -> void:
	current_wave += 1
	total_zombies_this_wave = get_zombies_for_wave(current_wave)
	zombies_to_spawn = total_zombies_this_wave
	brutes_spawned_this_wave = 0

	total_devils_this_wave = get_devils_for_wave(current_wave)
	devils_to_spawn = total_devils_this_wave

	is_wave_active = true
	is_spawning = true
	# AS2 CUpgrades.as (__set__mLevel): mSpawnCount_Zombie = Zombie_SpawnRate (1.0s on Wave 1)
	spawn_timer = get_current_spawn_interval()
	devil_spawn_timer = get_current_devil_spawn_interval()

	wave_started.emit(current_wave)


func _pick_valid_spawn_position(candidates: Array[Vector2], radius: float, strict: bool) -> Dictionary:
	if use_camera_edge_spawn and is_inside_tree():
		var edge_resolved := _pick_camera_edge_spawn_position(radius, strict)
		if edge_resolved.get("ok", false):
			return edge_resolved

	if candidates.is_empty():
		return {"ok": true, "pos": global_position}

	var count := candidates.size()
	var start_idx := randi() % count
	for i in range(count):
		var idx := (start_idx + i) % count
		var candidate := candidates[idx]
		var resolved := _validate_or_nudge_spawn_pos(candidate, radius, strict)
		if resolved["ok"]:
			return resolved

	# Fallback for non-strict (e.g. devil): allow if walls+creatures clear
	if not strict:
		for i in range(count):
			var idx := (start_idx + i) % count
			var candidate := candidates[idx]
			var resolved := _validate_or_nudge_spawn_pos(candidate, radius, false, true)
			if resolved["ok"]:
				return resolved

	return {"ok": false, "pos": Vector2.ZERO}


func _pick_camera_edge_spawn_position(radius: float, strict: bool) -> Dictionary:
	var vp := get_viewport()
	if vp == null:
		return {"ok": false, "pos": Vector2.ZERO}
	var cam := vp.get_camera_2d()
	if cam == null:
		return {"ok": false, "pos": Vector2.ZERO}
	var vp_size := vp.get_visible_rect().size
	if vp_size.x <= 0.0 or vp_size.y <= 0.0:
		return {"ok": false, "pos": Vector2.ZERO}
	var vis_size := vp_size / Vector2(maxf(cam.zoom.x, 0.01), maxf(cam.zoom.y, 0.01))
	var cam_rect := Rect2(cam.global_position - vis_size * 0.5, vis_size)
	for _i in range(24):
		var margin := randf_range(64.0, 160.0)
		var pt := Vector2.ZERO
		match randi() % 4:
			0: pt = Vector2(cam_rect.position.x - margin, randf_range(cam_rect.position.y - margin, cam_rect.end.y + margin))
			1: pt = Vector2(cam_rect.end.x + margin, randf_range(cam_rect.position.y - margin, cam_rect.end.y + margin))
			2: pt = Vector2(randf_range(cam_rect.position.x - margin, cam_rect.end.x + margin), cam_rect.position.y - margin)
			_: pt = Vector2(randf_range(cam_rect.position.x - margin, cam_rect.end.x + margin), cam_rect.end.y + margin)
		if cam_rect.has_point(pt):
			continue
		if walkable_validator.is_valid() and not bool(walkable_validator.call(pt)):
			continue
		var resolved := _validate_or_nudge_spawn_pos(pt, radius, strict)
		if resolved.get("ok", false):
			return resolved
	return {"ok": false, "pos": Vector2.ZERO}


func _validate_or_nudge_spawn_pos(pos: Vector2, radius: float, strict: bool, ignore_objects: bool = false) -> Dictionary:
	if _is_spawn_position_clear(pos, radius, strict, ignore_objects):
		return {"ok": true, "pos": pos}

	# Check if marker overlaps static wall; if so, nudge slightly toward nearest navmesh point
	if _overlaps_static_wall(pos, radius) and is_inside_tree() and room_node and room_node.nav_region:
		var nav_map := room_node.nav_region.get_navigation_map()
		if nav_map.is_valid() and NavigationServer2D.map_get_iteration_id(nav_map) > 0:
			var nav_pt := NavigationServer2D.map_get_closest_point(nav_map, pos)
			if pos.distance_to(nav_pt) <= 24.0 and _is_spawn_position_clear(nav_pt, radius, strict, ignore_objects):
				return {"ok": true, "pos": nav_pt}

	return {"ok": false, "pos": pos}


func _overlaps_static_wall(pos: Vector2, radius: float) -> bool:
	if not is_inside_tree() or not get_world_2d() or not get_world_2d().direct_space_state:
		return false
	var space_state := get_world_2d().direct_space_state
	var query := PhysicsShapeQueryParameters2D.new()
	var circle := CircleShape2D.new()
	circle.radius = radius
	query.shape = circle
	query.transform = Transform2D(0.0, pos)
	query.collision_mask = 1
	var hits := space_state.intersect_shape(query, 8)
	for h in hits:
		var c = h.get("collider")
		if c and not (c is Node and ((c as Node).is_in_group("barrels") or (c as Node).is_in_group("fake_walls"))):
			return true
	return false


func _is_spawn_position_clear(pos: Vector2, radius: float, strict: bool, ignore_objects: bool = false) -> bool:
	# 1. Physics overlap check (walls, barrels, fake_walls, players, enemies)
	if is_inside_tree() and get_world_2d() and get_world_2d().direct_space_state:
		var space_state := get_world_2d().direct_space_state
		var query := PhysicsShapeQueryParameters2D.new()
		var circle := CircleShape2D.new()
		circle.radius = radius
		query.shape = circle
		query.transform = Transform2D(0.0, pos)
		query.collision_mask = 7
		var hits := space_state.intersect_shape(query, 16)
		for h in hits:
			var collider = h.get("collider")
			if not collider:
				continue
			if collider is Node and (collider as Node).is_in_group("objects") and ignore_objects:
				continue
			return false

	# 2. Group distance check (handles same-frame spawns before physics sync)
	if is_inside_tree() and get_tree():
		var min_dist := radius * 2.0 + 2.0
		var groups_to_check := ["enemies", "players"]
		if strict or not ignore_objects:
			groups_to_check.append("barrels")
			groups_to_check.append("fake_walls")
		for grp in groups_to_check:
			for node in get_tree().get_nodes_in_group(grp):
				if not (node is Node2D) or not is_instance_valid(node):
					continue
				if node is CreatureBase and (node as CreatureBase).is_dead:
					continue
				if pos.distance_to((node as Node2D).global_position) < min_dist:
					return false

	return true


func pick_zombie_variant(wave: int, remaining_slots: int, brutes_spawned: int) -> String:
	if wave < 3:
		return "normal"

	# Wave 4+: Brute spawns (costs 2 slots, guarantees 1-2 on wave 4 when budget allows, up to 15% on later waves)
	if wave >= 4 and remaining_slots >= 2:
		if wave == 4 and brutes_spawned == 0 and remaining_slots <= 6:
			return "brute"
		var brute_chance: float = clampf(0.08 + float(wave - 4) * 0.015, 0.08, 0.15)
		if wave == 4 and brutes_spawned >= 2:
			brute_chance = 0.0
		if randf() < brute_chance:
			return "brute"

	# Wave 3+: Runner spawns (~15% at wave 3 scaling up to 30% on later waves, costs 1 slot)
	var runner_chance: float = clampf(0.15 + float(wave - 3) * 0.02, 0.15, 0.30)
	if randf() < runner_chance:
		return "runner"

	return "normal"


func should_spawn_elite(level: int, roll: float = -1.0) -> bool:
	if level < elite_min_wave:
		return false
	var r: float = roll if roll >= 0.0 else randf()
	return r < elite_chance


func _spawn_zombie() -> CharacterBody2D:
	if not zombie_scene:
		push_error("Spawner: No zombie_scene assigned!")
		return null

	if spawn_positions.is_empty():
		refresh_spawn_positions()

	var variant: String = pick_zombie_variant(current_wave, zombies_to_spawn, brutes_spawned_this_wave)
	var spawn_radius: float = 13.0 if variant != "brute" else 16.0
	var picked := _pick_valid_spawn_position(spawn_positions, spawn_radius, true)
	if not picked["ok"] and variant == "brute":
		picked = _pick_valid_spawn_position(spawn_positions, 13.0, true)
	if not picked["ok"]:
		return null
	var spawn_pos: Vector2 = picked["pos"]

	var zombie: CharacterBody2D = zombie_scene.instantiate() as CharacterBody2D
	if not zombie:
		return null

	zombie.global_position = spawn_pos

	if entities_container and is_instance_valid(entities_container):
		entities_container.add_child(zombie)
	else:
		add_child(zombie)

	if zombie.has_method("apply_variant"):
		zombie.apply_variant(variant)

	# Apply wave speed multiplier AFTER _ready() and apply_variant() set base variant speed
	if "speed" in zombie:
		var speed_mult: float = get_zombie_speed_multiplier(current_wave)
		zombie.speed = zombie.speed * speed_mult

	if should_spawn_elite(current_wave) and zombie.has_method("apply_elite"):
		zombie.apply_elite()

	if zombie.has_signal("died"):
		zombie.died.connect(_on_zombie_died)

	if zombie.has_method("start_emerge"):
		zombie.start_emerge("ground")

	var slot_cost: int = 2 if variant == "brute" else 1
	zombies_to_spawn = maxi(0, zombies_to_spawn - slot_cost)
	if variant == "brute":
		brutes_spawned_this_wave += 1
	zombies_alive += 1
	_update_sound_manager_zombies()

	zombie_spawned.emit(zombie)
	enemy_spawned.emit(zombie)
	return zombie


func _spawn_devil() -> CharacterBody2D:
	if not devil_scene:
		push_error("Spawner: No devil_scene assigned!")
		return null

	if devil_spawn_positions.is_empty():
		refresh_spawn_positions()

	var candidates := devil_spawn_positions if not devil_spawn_positions.is_empty() else spawn_positions
	var picked := _pick_valid_spawn_position(candidates, 14.0, false)
	if not picked["ok"]:
		return null
	var spawn_pos: Vector2 = picked["pos"]

	var devil: CharacterBody2D = devil_scene.instantiate() as CharacterBody2D
	if not devil:
		return null

	devil.global_position = spawn_pos

	if entities_container and is_instance_valid(entities_container):
		entities_container.add_child(devil)
	else:
		add_child(devil)

	# Apply wave speed multiplier AFTER _ready() sets base speed = 32.0
	if "speed" in devil:
		var speed_mult: float = get_devil_speed_multiplier(current_wave)
		devil.speed = devil.speed * speed_mult

	if should_spawn_elite(current_wave) and devil.has_method("apply_elite"):
		devil.apply_elite()

	if devil.has_signal("died"):
		devil.died.connect(_on_devil_died)

	if devil.has_method("start_emerge"):
		devil.start_emerge("ground")

	devils_to_spawn -= 1
	devils_alive += 1

	devil_spawned.emit(devil)
	enemy_spawned.emit(devil)
	return devil


func _on_zombie_died(_zombie: Node) -> void:
	zombies_alive = maxi(0, zombies_alive - 1)
	_update_sound_manager_zombies()
	_check_wave_completion()


func _on_devil_died(_devil: Node) -> void:
	devils_alive = maxi(0, devils_alive - 1)
	_check_wave_completion()


func _update_sound_manager_zombies() -> void:
	if is_inside_tree() and has_node("/root/SoundManager"):
		get_node("/root/SoundManager").update_zombie_count(zombies_alive)


func _check_wave_completion() -> void:
	if zombies_to_spawn <= 0 and zombies_alive <= 0 and devils_to_spawn <= 0 and devils_alive <= 0 and is_wave_active:
		is_wave_active = false
		is_spawning = false
		wave_completed.emit(current_wave)
		if is_inside_tree() and has_node("/root/SoundManager"):
			var sm = get_node("/root/SoundManager")
			# AS2 CUpgrades.as:51 calls CSound.mSamples.Click (registered as World.End.wav in CSound.as:48)
			if "SOUND_WORLD_END" in sm:
				sm.play_sound(sm.SOUND_WORLD_END, 1.0)
		wave_cooldown_timer = wave_cooldown
