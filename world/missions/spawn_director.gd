class_name SpawnDirector
extends RefCounted

## Tactical AI Spawn Director for MissionWorld.
## Manages:
## 1. Virtual-to-real bubble streaming (SPAWN_BUBBLE / HIBERNATE_BUBBLE / OFFSCREEN_HIDE_DIST).
## 2. Noise & Heat accumulation with quiet decay.
## 3. Squad Stress evaluation (wounded/dead players + nearby pressure).
## 4. 4-phase pacing loop (CALM -> BUILDUP -> PEAK -> RELAX).
## 5. 7 tactical encounter squads gated by difficulty, biome, night, and budget.

const SPAWN_BUBBLE: float = 1200.0
const SPAWN_BUBBLE_SQ: float = SPAWN_BUBBLE * SPAWN_BUBBLE
const HIBERNATE_BUBBLE: float = 1550.0
const HIBERNATE_BUBBLE_SQ: float = HIBERNATE_BUBBLE * HIBERNATE_BUBBLE
const OFFSCREEN_HIDE_DIST: float = 980.0
const OFFSCREEN_HIDE_DIST_SQ: float = OFFSCREEN_HIDE_DIST * OFFSCREEN_HIDE_DIST

const PHASE_CALM := "CALM"
const PHASE_BUILDUP := "BUILDUP"
const PHASE_PEAK := "PEAK"
const PHASE_RELAX := "RELAX"

const HEAT_QUIET_DELAY: float = 8.0
const HEAT_DECAY_PER_SEC: float = 6.0
const HEAT_CALM_TO_BUILDUP: float = 35.0
const HEAT_BUILDUP_TO_PEAK: float = 70.0
const STRESS_TICK_INTERVAL: float = 1.0
const PATROL_TICK_INTERVAL: float = 0.5
const BUBBLE_TICK_INTERVAL: float = 0.25
const VIRTUAL_PATROL_SPEED: float = 18.0
const NEARBY_ENEMY_RADIUS: float = 550.0
const NEARBY_ENEMY_RADIUS_SQ: float = NEARBY_ENEMY_RADIUS * NEARBY_ENEMY_RADIUS
const HIBERNATE_MERGE_DIST: float = 220.0
const HIBERNATE_MERGE_DIST_SQ: float = HIBERNATE_MERGE_DIST * HIBERNATE_MERGE_DIST
const TELEGRAPH_DURATION: float = 0.6
const PLAYERS_CACHE_INTERVAL: float = 0.25

# An occasional lull belongs to the fictional ambient pacing layer only.
const REST_PRESSURE_MIN:=95.0
const REST_PRESSURE_MAX:=145.0
const REST_STRESS_MIN:=65.0
const REST_DURATION_MIN:=15.0
const REST_DURATION_MAX:=25.0

const UNIT_COSTS: Dictionary = {
	"normal": 1,
	"zombie": 1,
	"runner": 1,
	"brute": 2,
	"devil": 2,
	"screamer": 2,
	"spitter": 2,
	"swamper": 2,
	"bomber": 2,
	"tank": 4,
	"queen": 6,
}

const UNIT_MIN_DIFF: Dictionary = {
	"normal": 0,
	"zombie": 0,
	"runner": 0,
	"devil": 0,
	"brute": 1,
	"screamer": 1,
	"spitter": 1,
	"swamper": 1,
	"bomber": 2,
	"tank": 4,
	"queen": 7,
}

var phase: String = PHASE_CALM
var phase_timer: float = 20.0
var heat: float = 0.0
var squad_stress: float = 0.0
var virtual_squads: Array[Dictionary] = []
var difficulty_index: int = 0
var is_night: bool = false
var biome: String = "jungle"

var _plan: Dictionary = {}
var _quiet_timer: float = 0.0
var _stress_timer: float = 0.0
var _patrol_timer: float = 0.0
var _bubble_timer: float = 0.0
var _wave_spawn_timer: float = 4.0
var _last_noise_pos: Vector2 = Vector2.ZERO
var _last_noise_radius: float = 450.0
var _next_group_id: int = 1000
var _rest_rng:=RandomNumberGenerator.new()
var _rest_pressure_elapsed:=0.0
var _rest_pressure_threshold:=REST_PRESSURE_MIN
var _players_cache_timer: float = 0.0
var _scratch_players: Array[Node2D] = []
var _scratch_living_positions: Array[Vector2] = []
var _scratch_real_enemies: Array[Node2D] = []
var _scratch_tracked_nodes: Dictionary = {}
var _scratch_squads_to_fold: Dictionary = {}
var _scratch_stray_hibernated: Array[Dictionary] = []


func setup(p_plan: Dictionary, p_difficulty_index: int) -> void:
	_plan = p_plan
	difficulty_index = maxi(0, p_difficulty_index)
	var raw_biome: String = str(p_plan.get("biome", "jungle")).strip_edges().to_lower()
	biome = raw_biome if not raw_biome.is_empty() else "jungle"
	is_night = _detect_night_from_plan(p_plan)
	phase = PHASE_CALM
	phase_timer = 20.0
	heat = 0.0
	squad_stress = 0.0
	virtual_squads.clear()
	_quiet_timer = 0.0
	_stress_timer = 0.0
	_patrol_timer = 0.0
	_bubble_timer = 0.0
	_players_cache_timer = 0.0
	_scratch_players.clear()
	_scratch_living_positions.clear()
	_scratch_real_enemies.clear()
	_wave_spawn_timer = 4.0
	_last_noise_pos = Vector2.ZERO
	_last_noise_radius = 450.0
	_next_group_id = 1000
	# Independent stream: no changes to the existing map or encounter RNG.
	_rest_rng.seed = int(_plan.get("seed",0)) ^ 0x7f4a1b93
	_rest_pressure_elapsed = 0.0
	_rest_pressure_threshold = _rest_rng.randf_range(REST_PRESSURE_MIN, REST_PRESSURE_MAX)


func register_virtual_patrols(patrols: Array[Dictionary]) -> int:
	var added: int = 0
	for raw_patrol: Dictionary in patrols:
		var trail_val: Variant = raw_patrol.get("trail", PackedVector2Array())
		var trail: PackedVector2Array = trail_val if trail_val is PackedVector2Array else PackedVector2Array()
		var wp_idx: int = int(raw_patrol.get("wp_idx", 0))
		if trail.size() > 0:
			wp_idx = clampi(wp_idx, 0, trail.size() - 1)
		else:
			wp_idx = 0

		var pos: Vector2 = Vector2.ZERO
		if raw_patrol.has("pos") and raw_patrol["pos"] is Vector2:
			pos = raw_patrol["pos"] as Vector2
		elif trail.size() > 0:
			pos = trail[wp_idx]

		var members: Array[String] = []
		var raw_members: Variant = raw_patrol.get("members", [])
		if raw_members is Array:
			for m in (raw_members as Array):
				var m_id: String = str(m).strip_edges().to_lower()
				if not m_id.is_empty():
					members.append(m_id)
		if members.is_empty():
			members.append("normal")

		var group_id: int = int(raw_patrol.get("group_id", _next_group_id))
		_next_group_id = maxi(_next_group_id + 1, group_id + 1)

		var entry: Dictionary = {
			"trail": trail,
			"wp_idx": wp_idx,
			"wp_dir": 1,
			"pos": pos,
			"members": members,
			"group_id": group_id,
			"is_patrol": bool(raw_patrol.get("is_patrol", true)),
			"materialized": false,
			"nodes": [],
		}
		virtual_squads.append(entry)
		added += 1
	return added


func add_noise(pos: Vector2, amount: float, radius: float = 450.0) -> void:
	if amount <= 0.0:
		return
	heat = clampf(heat + amount, 0.0, 100.0)
	_quiet_timer = 0.0
	_last_noise_pos = pos
	_last_noise_radius = maxf(0.0, radius)

	if phase == PHASE_CALM and heat >= HEAT_CALM_TO_BUILDUP:
		phase = PHASE_BUILDUP
		phase_timer = randf_range(25.0, 40.0)
		_wave_spawn_timer = minf(_wave_spawn_timer, 3.0)
	elif phase == PHASE_BUILDUP and heat >= HEAT_BUILDUP_TO_PEAK:
		phase = PHASE_PEAK
		phase_timer = randf_range(20.0, 32.0)
		_wave_spawn_timer = minf(_wave_spawn_timer, 1.5)


func trigger_alarm_peak(pos: Vector2) -> void:
	phase = PHASE_PEAK
	heat = maxf(heat, 80.0)
	phase_timer = 25.0
	_quiet_timer = 0.0
	_last_noise_pos = pos
	_wave_spawn_timer = minf(_wave_spawn_timer, 1.0)


func pick_encounter_squad(diff_idx: int, p_biome: String, p_night: bool, budget: int) -> Array[String]:
	var clamped_diff: int = maxi(0, diff_idx)
	if budget <= 0:
		return []

	var norm_biome: String = p_biome.strip_edges().to_lower()
	var is_swamp: bool = (norm_biome == "swamp" or norm_biome.find("swamp") >= 0 or norm_biome.find("marsh") >= 0)
	var is_jungle: bool = (norm_biome == "jungle" or norm_biome.find("jungle") >= 0 or norm_biome.is_empty())

	# 7 tactical squads from docs/ZOMBIE_SPAWN_DESIGN.md:
	# 1. Разведпатруль (recon_patrol)
	# 2. Стая джунглей (jungle_pack)
	# 3. Болотная засада (swamp_ambush)
	# 4. Живая бомба (living_bomb)
	# 5. Щит и Кислота (shield_and_acid)
	# 6. Осадный таран (siege_ram)
	# 7. Выводок Королевы (queen_brood)
	var candidates: Array[Dictionary] = []

	# 1. Разведпатруль
	var recon_members: Array[String] = []
	if clamped_diff >= 1:
		recon_members.append("screamer")
	else:
		recon_members.append("normal")
	recon_members.append("normal")
	recon_members.append("normal")
	recon_members.append("runner")
	if budget >= 6:
		recon_members.append("normal")
	var recon_weight: float = 1.4
	if is_jungle or p_night:
		recon_weight += 0.9
	candidates.append({
		"id": "recon_patrol",
		"min_diff": 0,
		"min_budget": 1,
		"weight": recon_weight,
		"members": recon_members,
	})

	# 2. Стая джунглей (4-6 Runner)
	var pack_members: Array[String] = ["runner", "runner", "runner", "runner", "runner", "runner"]
	var pack_weight: float = 1.2
	if is_jungle:
		pack_weight += 1.4
	if p_night:
		pack_weight += 1.6
	candidates.append({
		"id": "jungle_pack",
		"min_diff": 0,
		"min_budget": 1,
		"weight": pack_weight,
		"members": pack_members,
	})

	# 3. Болотная засада (2-3 Swamper + 1 Spitter)
	if clamped_diff >= 1:
		var swamp_members: Array[String] = ["swamper", "spitter", "swamper", "swamper"]
		var swamp_weight: float = 1.0
		if is_swamp:
			swamp_weight += 3.5
		candidates.append({
			"id": "swamp_ambush",
			"min_diff": 1,
			"min_budget": 2,
			"weight": swamp_weight,
			"members": swamp_members,
		})

	# 4. Живая бомба (2 Bomber + 4 Normal)
	if clamped_diff >= 2:
		var bomb_members: Array[String] = ["bomber", "normal", "normal", "bomber", "normal", "normal"]
		candidates.append({
			"id": "living_bomb",
			"min_diff": 2,
			"min_budget": 2,
			"weight": 1.3,
			"members": bomb_members,
		})

	# 5. Щит и Кислота (1 Tank + 2 Spitter + 3 Normal)
	if clamped_diff >= 4:
		var shield_members: Array[String] = ["tank", "spitter", "normal", "spitter", "normal", "normal"]
		var shield_weight: float = 1.4 + (0.6 if is_swamp else 0.0)
		candidates.append({
			"id": "shield_and_acid",
			"min_diff": 4,
			"min_budget": 4,
			"weight": shield_weight,
			"members": shield_members,
		})

	# 6. Осадный таран (1 Tank + 1 Bomber + 1 Screamer + 4 Runner)
	if clamped_diff >= 6:
		var siege_members: Array[String] = ["tank", "bomber", "screamer", "runner", "runner", "runner", "runner"]
		var siege_weight: float = 1.3 + (0.5 if p_night else 0.0)
		candidates.append({
			"id": "siege_ram",
			"min_diff": 6,
			"min_budget": 6,
			"weight": siege_weight,
			"members": siege_members,
		})

	# 7. Выводок Королевы (1 Queen + 2 Spitter + 2 Runner)
	if clamped_diff >= 7:
		var brood_members: Array[String] = ["queen", "spitter", "runner", "spitter", "runner"]
		candidates.append({
			"id": "queen_brood",
			"min_diff": 7,
			"min_budget": 8,
			"weight": 0.65,
			"members": brood_members,
		})

	# Filter eligible templates by difficulty and budget.
	var eligible: Array[Dictionary] = []
	var total_weight: float = 0.0
	for cand: Dictionary in candidates:
		var min_d: int = int(cand.get("min_diff", 0))
		var min_b: int = int(cand.get("min_budget", 1))
		if clamped_diff >= min_d and budget >= min_b:
			var w: float = maxf(0.05, float(cand.get("weight", 1.0)))
			eligible.append(cand)
			total_weight += w

	if eligible.is_empty():
		var fallback: Array[String] = []
		var count: int = mini(budget, 4)
		for _i in range(count):
			fallback.append("normal")
		return fallback

	var roll: float = randf() * total_weight
	var cursor: float = 0.0
	var chosen: Dictionary = eligible[0]
	for cand: Dictionary in eligible:
		cursor += maxf(0.05, float(cand.get("weight", 1.0)))
		if roll <= cursor:
			chosen = cand
			break

	var template_members_var: Variant = chosen.get("members", [])
	var template_members: Array = template_members_var if template_members_var is Array else []
	var result: Array[String] = []
	var spent: int = 0

	for raw_m in template_members:
		var m_id: String = str(raw_m).strip_edges().to_lower()
		if not _is_unit_allowed(m_id, clamped_diff):
			m_id = "normal"
		var cost: int = _unit_cost(m_id)
		if spent + cost <= budget:
			result.append(m_id)
			spent += cost

	if result.is_empty():
		result.append("normal")
	return result


func tick(delta: float, world: Node) -> void:
	if delta <= 0.0 or world == null or not is_instance_valid(world):
		return

	# 1. Gather living player positions.
	_players_cache_timer -= delta
	var all_players: Array[Node2D] = _gather_players(world)
	_scratch_living_positions.clear()
	for p: Node2D in all_players:
		if _is_player_alive(p):
			_scratch_living_positions.append(p.global_position)
	var living_positions: Array[Vector2] = _scratch_living_positions
	if living_positions.is_empty():
		return

	# 2. Decay heat after 8s of quiet.
	_quiet_timer += delta
	if _quiet_timer >= HEAT_QUIET_DELAY and heat > 0.0:
		heat = maxf(0.0, heat - HEAT_DECAY_PER_SEC * delta)

	# 3. Update squad stress every 1.0s.
	_stress_timer += delta
	if _stress_timer >= STRESS_TICK_INTERVAL:
		_stress_timer = fmod(_stress_timer, STRESS_TICK_INTERVAL)
		_update_squad_stress(all_players, living_positions, world)

	# 4. Advance virtual patrol positions every 0.5s (zero scene nodes).
	_patrol_timer += delta
	if _patrol_timer >= PATROL_TICK_INTERVAL:
		var steps: int = maxi(1, int(floor(_patrol_timer / PATROL_TICK_INTERVAL)))
		_patrol_timer -= float(steps) * PATROL_TICK_INTERVAL
		_advance_virtual_patrols(float(steps) * PATROL_TICK_INTERVAL)

	# 5. Virtual Bubble Streaming (materialize, hibernate, offscreen culling) at 4 Hz.
	_bubble_timer += delta
	if _bubble_timer >= BUBBLE_TICK_INTERVAL:
		_bubble_timer = fmod(_bubble_timer, BUBBLE_TICK_INTERVAL)
		_tick_virtual_bubble(world, living_positions)

	# 6. Pacing Phase Machine (CALM -> BUILDUP -> PEAK -> RELAX).
	_tick_pacing(delta, world, living_positions)


# ---------------------------------------------------------------- internal: players & enemies

func _gather_players(world: Node) -> Array[Node2D]:
	if _players_cache_timer > 0.0 and not _scratch_players.is_empty():
		for i in range(_scratch_players.size() - 1, -1, -1):
			if not is_instance_valid(_scratch_players[i]) or _scratch_players[i].is_queued_for_deletion():
				_scratch_players.remove_at(i)
		if not _scratch_players.is_empty():
			return _scratch_players
	_players_cache_timer = PLAYERS_CACHE_INTERVAL
	_scratch_players.clear()
	var raw_players: Variant = world.get("players")
	if raw_players is Array:
		for item in (raw_players as Array):
			if item is Node2D and is_instance_valid(item):
				_scratch_players.append(item as Node2D)
	if _scratch_players.is_empty() and world.is_inside_tree() and world.get_tree() != null:
		var group_nodes: Array[Node] = world.get_tree().get_nodes_in_group("players")
		for n: Node in group_nodes:
			if n is Node2D and is_instance_valid(n):
				_scratch_players.append(n as Node2D)
	return _scratch_players


func _is_player_alive(p: Node2D) -> bool:
	if not is_instance_valid(p) or p.is_queued_for_deletion():
		return false
	if p is CreatureBase:
		var cb: CreatureBase = p as CreatureBase
		return not cb.is_dead and cb.health > 0.0
	var dead_val: Variant = p.get("is_dead")
	if dead_val is bool and (dead_val as bool):
		return false
	var hp_val: Variant = p.get("health")
	if (hp_val is float or hp_val is int) and float(hp_val) <= 0.0:
		return false
	return true


func _gather_real_enemies(world: Node) -> Array[Node2D]:
	_scratch_real_enemies.clear()
	if world.has_method("enemies"):
		var res: Variant = world.call("enemies")
		if res is Array:
			for item in (res as Array):
				if item is Node2D and is_instance_valid(item) and not (item as Node).is_queued_for_deletion():
					_scratch_real_enemies.append(item as Node2D)
			return _scratch_real_enemies

	var entities_node: Variant = world.get("entities")
	if entities_node is Node and is_instance_valid(entities_node as Node):
		for child: Node in (entities_node as Node).get_children():
			if (child is ZombieEntity or child is Devil) and is_instance_valid(child) and not child.is_queued_for_deletion():
				_scratch_real_enemies.append(child as Node2D)
		return _scratch_real_enemies

	if world.is_inside_tree() and world.get_tree() != null:
		var group_nodes: Array[Node] = world.get_tree().get_nodes_in_group("enemies")
		for n: Node in group_nodes:
			if n is Node2D and is_instance_valid(n) and not n.is_queued_for_deletion():
				_scratch_real_enemies.append(n as Node2D)
	return _scratch_real_enemies


func _update_squad_stress(all_players: Array[Node2D], living_positions: Array[Vector2], world: Node) -> void:
	var stress: float = 0.0
	for p: Node2D in all_players:
		if not is_instance_valid(p):
			continue
		if not _is_player_alive(p):
			stress += 0.40
		else:
			var hp: float = 100.0
			var max_hp: float = 100.0
			if p is CreatureBase:
				var cb: CreatureBase = p as CreatureBase
				hp = cb.health
				max_hp = cb.max_health
			else:
				var hp_val: Variant = p.get("health")
				var max_hp_val: Variant = p.get("max_health")
				if hp_val is float or hp_val is int:
					hp = float(hp_val)
				if max_hp_val is float or max_hp_val is int:
					max_hp = float(max_hp_val)
			if max_hp > 0.0 and (hp / max_hp) < 0.45:
				stress += 0.25

	var nearby_enemies: int = 0
	var real_enemies: Array[Node2D] = _gather_real_enemies(world)
	for e: Node2D in real_enemies:
		if e is CreatureBase and (e as CreatureBase).is_dead:
			continue
		if _min_dist_sq_to_players(e.global_position, living_positions) <= NEARBY_ENEMY_RADIUS_SQ:
			nearby_enemies += 1

	if nearby_enemies > 15:
		stress += 0.20
	elif nearby_enemies > 8:
		stress += 0.10

	squad_stress = clampf(stress, 0.0, 1.0)


# ---------------------------------------------------------------- internal: virtual patrol & bubble streaming

func _advance_virtual_patrols(step_dt: float) -> void:
	var move_dist: float = VIRTUAL_PATROL_SPEED * step_dt
	for i in range(virtual_squads.size()):
		var sq: Dictionary = virtual_squads[i]
		if bool(sq.get("materialized", false)):
			continue
		if not bool(sq.get("is_patrol", false)):
			continue
		var trail_val: Variant = sq.get("trail", PackedVector2Array())
		if not (trail_val is PackedVector2Array):
			continue
		var trail: PackedVector2Array = trail_val as PackedVector2Array
		if trail.size() < 2:
			continue

		var wp_idx: int = clampi(int(sq.get("wp_idx", 0)), 0, trail.size() - 1)
		var wp_dir: int = int(sq.get("wp_dir", 1))
		if wp_dir == 0:
			wp_dir = 1
		var pos: Vector2 = sq.get("pos", trail[wp_idx]) as Vector2
		var target: Vector2 = trail[wp_idx]
		var to_target: Vector2 = target - pos
		var dist: float = to_target.length()
		if dist <= move_dist or dist < 0.01:
			pos = target
			var next_idx: int = wp_idx + wp_dir
			if next_idx >= trail.size() or next_idx < 0:
				wp_dir = -wp_dir
				next_idx = clampi(wp_idx + wp_dir, 0, trail.size() - 1)
			wp_idx = next_idx
		else:
			pos += to_target * (move_dist / dist)

		sq["pos"] = pos
		sq["wp_idx"] = wp_idx
		sq["wp_dir"] = wp_dir
		virtual_squads[i] = sq


func _tick_virtual_bubble(world: Node, living_positions: Array[Vector2]) -> void:
	var cam_rect: Rect2 = _get_camera_world_rect(world, living_positions[0])
	var hold_zones: Array[Dictionary] = _gather_active_hold_zones(world)
	_scratch_tracked_nodes.clear()
	var tracked_nodes: Dictionary = _scratch_tracked_nodes

	# 1. Materialize unmaterialized squads within SPAWN_BUBBLE; prune dead materialized squads.
	for i in range(virtual_squads.size() - 1, -1, -1):
		var sq: Dictionary = virtual_squads[i]
		if bool(sq.get("materialized", false)):
			var raw_nodes: Variant = sq.get("nodes", [])
			var alive_nodes: Array[Node2D] = []
			if raw_nodes is Array:
				for item in (raw_nodes as Array):
					if item is Node2D and is_instance_valid(item) and not (item as Node).is_queued_for_deletion():
						var n2d: Node2D = item as Node2D
						if n2d is CreatureBase and (n2d as CreatureBase).is_dead:
							continue
						alive_nodes.append(n2d)
			sq["nodes"] = alive_nodes
			if alive_nodes.is_empty():
				virtual_squads.remove_at(i)
			else:
				# Keep squad position synced to first living member.
				sq["pos"] = alive_nodes[0].global_position
				virtual_squads[i] = sq
			continue

		var raw_members: Variant = sq.get("members", [])
		var members: Array = raw_members if raw_members is Array else []
		if members.is_empty():
			virtual_squads.remove_at(i)
			continue

		var sq_pos: Vector2 = sq.get("pos", Vector2.ZERO) as Vector2
		if _min_dist_sq_to_players(sq_pos, living_positions) <= SPAWN_BUBBLE_SQ:
			var spawned_nodes: Array[Node2D] = _materialize_squad(world, sq, cam_rect)
			if not spawned_nodes.is_empty():
				sq["materialized"] = true
				sq["nodes"] = spawned_nodes
				virtual_squads[i] = sq

	# Build stable node -> squad index map after pruning/materializing.
	for i in range(virtual_squads.size()):
		var sq: Dictionary = virtual_squads[i]
		if not bool(sq.get("materialized", false)):
			continue
		var raw_nodes: Variant = sq.get("nodes", [])
		if raw_nodes is Array:
			for item in (raw_nodes as Array):
				if item is Node2D and is_instance_valid(item):
					tracked_nodes[(item as Node2D).get_instance_id()] = i

	# 2. Check all real enemies for offscreen culling & hibernation.
	var real_enemies: Array[Node2D] = _gather_real_enemies(world)
	_scratch_squads_to_fold.clear()
	var squads_to_fold: Dictionary = _scratch_squads_to_fold
	_scratch_stray_hibernated.clear()
	var stray_hibernated: Array[Dictionary] = _scratch_stray_hibernated

	for e: Node2D in real_enemies:
		if not is_instance_valid(e) or e.is_queued_for_deletion():
			continue
		if e is CreatureBase and (e as CreatureBase).is_dead:
			continue

		var dist_sq: float = _min_dist_sq_to_players(e.global_position, living_positions)

		# Visibility culling between OFFSCREEN_HIDE_DIST and HIBERNATE_BUBBLE.
		if dist_sq > OFFSCREEN_HIDE_DIST_SQ and dist_sq <= HIBERNATE_BUBBLE_SQ:
			if e.visible:
				e.visible = false
		elif dist_sq <= OFFSCREEN_HIDE_DIST_SQ:
			if not e.visible:
				e.visible = true

		# Hibernation beyond HIBERNATE_BUBBLE (never hibernate bosses or active hold-zone defenders).
		if dist_sq > HIBERNATE_BUBBLE_SQ:
			if e is QueenEntity:
				continue
			if _is_in_active_hold_zone(e.global_position, hold_zones):
				continue

			var variant: String = _get_enemy_variant(e)
			var pos: Vector2 = e.global_position
			var eid: int = e.get_instance_id()
			if tracked_nodes.has(eid):
				var sq_idx: int = int(tracked_nodes[eid])
				if not squads_to_fold.has(sq_idx):
					squads_to_fold[sq_idx] = []
				var fold_list: Array = squads_to_fold[sq_idx] as Array
				fold_list.append({"node": e, "variant": variant, "pos": pos})
			else:
				stray_hibernated.append({"variant": variant, "pos": pos})
				e.queue_free()

	# Fold hibernated members that belonged to materialized virtual squads.
	for sq_idx_var in squads_to_fold.keys():
		var sq_idx: int = int(sq_idx_var)
		if sq_idx < 0 or sq_idx >= virtual_squads.size():
			continue
		var sq: Dictionary = virtual_squads[sq_idx]
		var fold_entries: Array = squads_to_fold[sq_idx] as Array
		var raw_nodes: Variant = sq.get("nodes", [])
		var remaining_nodes: Array[Node2D] = []
		var folded_ids: Dictionary = {}
		var folded_members: Array[String] = []
		var avg_pos: Vector2 = Vector2.ZERO

		for entry_var in fold_entries:
			var entry: Dictionary = entry_var as Dictionary
			var n2d: Node2D = entry["node"] as Node2D
			folded_ids[n2d.get_instance_id()] = true
			folded_members.append(str(entry["variant"]))
			avg_pos += entry["pos"] as Vector2
			n2d.queue_free()

		if not fold_entries.is_empty():
			avg_pos /= float(fold_entries.size())

		if raw_nodes is Array:
			for item in (raw_nodes as Array):
				if item is Node2D and is_instance_valid(item) and not folded_ids.has((item as Node2D).get_instance_id()):
					remaining_nodes.append(item as Node2D)

		if remaining_nodes.is_empty():
			# Entire squad left the bubble -> fold cleanly back into the same virtual squad.
			sq["materialized"] = false
			sq["nodes"] = []
			sq["members"] = folded_members
			sq["pos"] = avg_pos
			virtual_squads[sq_idx] = sq
		else:
			# Squad split: keep closer nodes active, store far nodes in a new virtual squad.
			sq["nodes"] = remaining_nodes
			virtual_squads[sq_idx] = sq
			_append_hibernated_virtual_squad(avg_pos, folded_members, sq)

	# Fold stray ambient enemies into nearby unmaterialized non-patrol squads or new ones.
	for item_dict: Dictionary in stray_hibernated:
		var variant: String = str(item_dict.get("variant", "normal"))
		var pos: Vector2 = item_dict.get("pos", Vector2.ZERO) as Vector2
		_merge_or_create_virtual_squad(pos, variant)


func _materialize_squad(world: Node, sq: Dictionary, cam_rect: Rect2) -> Array[Node2D]:
	var spawned: Array[Node2D] = []
	if not world.has_method("spawn_monster"):
		return spawned

	var base_pos: Vector2 = sq.get("pos", Vector2.ZERO) as Vector2
	var raw_members: Variant = sq.get("members", [])
	var members: Array = raw_members if raw_members is Array else []
	var is_patrol: bool = bool(sq.get("is_patrol", false))
	var trail_val: Variant = sq.get("trail", PackedVector2Array())
	var trail: PackedVector2Array = trail_val if trail_val is PackedVector2Array else PackedVector2Array()
	var wp_idx: int = int(sq.get("wp_idx", 0))
	var group_id: int = int(sq.get("group_id", -1))
	var can_check_walkable: bool = world.has_method("is_spawn_pos_walkable")
	var has_patrol_hook: bool = world.has_method("_connect_patrol_member")

	for idx in range(members.size()):
		var m_id: String = str(members[idx]).strip_edges().to_lower()
		if m_id.is_empty():
			m_id = "normal"

		var pt: Vector2 = _find_walkable_offset(world, base_pos, idx, can_check_walkable)
		var res: Variant = world.call("spawn_monster", pt, m_id)
		if not (res is Node2D) or not is_instance_valid(res as Node2D):
			continue
		var z: Node2D = res as Node2D
		spawned.append(z)

		if is_patrol and trail.size() >= 2:
			var is_leader: bool = (idx == 0)
			if has_patrol_hook:
				world.call("_connect_patrol_member", z, trail, wp_idx, is_leader, group_id)
			elif z is ZombieEntity:
				(z as ZombieEntity).setup_patrol(trail, wp_idx, is_leader, group_id)

		if cam_rect.has_point(pt):
			_spawn_telegraph_puff(world, pt, m_id)

	return spawned


func _find_walkable_offset(world: Node, base_pos: Vector2, idx: int, can_check_walkable: bool) -> Vector2:
	var initial_offset: Vector2 = Vector2(float(idx - 1) * 28.0, float((idx % 2) * 20 - 10))
	var candidate: Vector2 = base_pos + initial_offset
	if not can_check_walkable:
		return candidate
	if bool(world.call("is_spawn_pos_walkable", candidate, 16.0)):
		return candidate
	for ring in range(1, 6):
		var radius: float = 28.0 * float(ring)
		for step in range(12):
			var angle: float = (float(step) * TAU / 12.0) + float(idx) * 0.55
			var pt: Vector2 = base_pos + Vector2.from_angle(angle) * radius
			if bool(world.call("is_spawn_pos_walkable", pt, 16.0)):
				return pt
	return base_pos


func _append_hibernated_virtual_squad(pos: Vector2, members: Array[String], source_sq: Dictionary) -> void:
	var trail_val: Variant = source_sq.get("trail", PackedVector2Array())
	var trail: PackedVector2Array = trail_val if trail_val is PackedVector2Array else PackedVector2Array()
	var entry: Dictionary = {
		"trail": trail,
		"wp_idx": int(source_sq.get("wp_idx", 0)),
		"wp_dir": int(source_sq.get("wp_dir", 1)),
		"pos": pos,
		"members": members,
		"group_id": int(source_sq.get("group_id", _next_group_id)),
		"is_patrol": bool(source_sq.get("is_patrol", false)),
		"materialized": false,
		"nodes": [],
	}
	_next_group_id += 1
	virtual_squads.append(entry)


func _merge_or_create_virtual_squad(pos: Vector2, variant: String) -> void:
	for i in range(virtual_squads.size()):
		var sq: Dictionary = virtual_squads[i]
		if bool(sq.get("materialized", false)) or bool(sq.get("is_patrol", false)):
			continue
		var sq_pos: Vector2 = sq.get("pos", Vector2.ZERO) as Vector2
		if sq_pos.distance_squared_to(pos) <= HIBERNATE_MERGE_DIST_SQ:
			var raw_members: Variant = sq.get("members", [])
			var members: Array[String] = []
			if raw_members is Array:
				for m in (raw_members as Array):
					members.append(str(m))
			if members.size() < 6:
				members.append(variant)
				sq["members"] = members
				virtual_squads[i] = sq
				return

	var new_members: Array[String] = [variant]
	var entry: Dictionary = {
		"trail": PackedVector2Array(),
		"wp_idx": 0,
		"wp_dir": 1,
		"pos": pos,
		"members": new_members,
		"group_id": _next_group_id,
		"is_patrol": false,
		"materialized": false,
		"nodes": [],
	}
	_next_group_id += 1
	virtual_squads.append(entry)


# ---------------------------------------------------------------- internal: pacing phase machine

func ambient_rest_active() -> bool:
	return phase == PHASE_RELAX


func _rest_due() -> bool:
	return _rest_pressure_elapsed >= _rest_pressure_threshold or (squad_stress > 0.65 and _rest_pressure_elapsed >= REST_STRESS_MIN)


func _begin_rare_rest() -> void:
	phase = PHASE_RELAX
	phase_timer = _rest_rng.randf_range(REST_DURATION_MIN, REST_DURATION_MAX)
	_rest_pressure_elapsed = 0.0
	_rest_pressure_threshold = _rest_rng.randf_range(REST_PRESSURE_MIN, REST_PRESSURE_MAX)


func _resume_buildup() -> void:
	phase = PHASE_BUILDUP
	phase_timer = randf_range(25.0, 42.0)
	_wave_spawn_timer = randf_range(3.0, 5.0)


func _tick_pacing(delta: float, world: Node, living_positions: Array[Vector2]) -> void:
	var world_phase_val: Variant = world.get("phase")
	if world_phase_val is String:
		var wp: String = (world_phase_val as String).strip_edges().to_lower()
		if wp == "landing" or wp == "briefing" or wp == "victory" or wp == "defeat":
			return

	var timer_scale: float = 1.0
	if phase == PHASE_CALM and squad_stress < 0.25:
		timer_scale = 1.25
	phase_timer -= delta * timer_scale
	if phase == PHASE_BUILDUP or phase == PHASE_PEAK:
		_rest_pressure_elapsed += delta

	match phase:
		PHASE_CALM:
			# Zero ambient spawning during CALM.
			if phase_timer <= 0.0:
				_resume_buildup()
		PHASE_BUILDUP:
			_wave_spawn_timer -= delta
			if _wave_spawn_timer <= 0.0:
				_wave_spawn_timer = randf_range(10.0, 14.0)
				_spawn_pacing_wave(world, living_positions, false)
			if phase_timer <= 0.0:
				if _rest_due():
					_begin_rare_rest()
				elif heat >= 40.0 or squad_stress < 0.55:
					phase = PHASE_PEAK
					phase_timer = randf_range(20.0, 32.0)
					_wave_spawn_timer = 1.5
				else:
					_resume_buildup()
		PHASE_PEAK:
			_wave_spawn_timer -= delta
			if _wave_spawn_timer <= 0.0:
				_wave_spawn_timer = randf_range(6.0, 9.0)
				_spawn_pacing_wave(world, living_positions, true)
			if phase_timer <= 0.0:
				if _rest_due():
					_begin_rare_rest()
				else:
					_resume_buildup()
		PHASE_RELAX:
			# Only new ambient director waves pause. Existing world actors,
			# objectives, patrol streaming and explicit mission queues remain.
			if phase_timer <= 0.0:
				_resume_buildup()


func _spawn_pacing_wave(world: Node, living_positions: Array[Vector2], is_peak: bool) -> void:
	if not world.has_method("spawn_monster"):
		return

	var max_alive: int = _get_max_alive(world)
	var current_alive: int = _gather_real_enemies(world).size()
	if current_alive >= max_alive:
		return

	var player_count: int = maxi(1, living_positions.size())
	var coop_mult: float = 1.0 + 0.4 * float(player_count - 1)
	var base_budget: int = (6 + difficulty_index) if is_peak else (3 + (difficulty_index >> 1))
	var budget: int = maxi(2, int(round(float(base_budget) * coop_mult)))

	var squad: Array[String] = pick_encounter_squad(difficulty_index, biome, is_night, budget)
	if squad.is_empty():
		return

	var directions: int = 1
	if is_peak:
		directions = 2 if player_count <= 1 else 3

	var anchor_points: Array[Vector2] = []
	var fallback_x: float = living_positions[0].x
	var cam_floor_val: Variant = world.get("_camera_floor")
	if cam_floor_val is float or cam_floor_val is int:
		fallback_x = float(cam_floor_val)

	for _d in range(directions):
		if world.has_method("get_edge_spawn_pos"):
			var edge_pt: Variant = world.call("get_edge_spawn_pos", fallback_x)
			if edge_pt is Vector2:
				anchor_points.append(edge_pt as Vector2)
		else:
			var angle: float = randf() * TAU
			anchor_points.append(living_positions[0] + Vector2.from_angle(angle) * 650.0)

	if anchor_points.is_empty():
		return

	var can_check_walkable: bool = world.has_method("is_spawn_pos_walkable")
	var cam_rect: Rect2 = _get_camera_world_rect(world, living_positions[0])

	for i in range(squad.size()):
		if current_alive >= max_alive:
			break
		var m_id: String = squad[i]
		var base_pt: Vector2 = anchor_points[i % anchor_points.size()]
		var pt: Vector2 = _find_walkable_offset(world, base_pt, i, can_check_walkable)
		var spawned: Variant = world.call("spawn_monster", pt, m_id)
		if spawned is Node2D and is_instance_valid(spawned as Node2D):
			current_alive += 1
			if cam_rect.has_point(pt):
				_spawn_telegraph_puff(world, pt, m_id)


# ---------------------------------------------------------------- internal: helpers

func _get_max_alive(world: Node) -> int:
	var diff: Dictionary = MissionTypes.difficulty_by_index(difficulty_index)
	var max_alive: int = int(diff.get("max_alive", 40))
	if world.has_method("get_horde_spawn_multipliers"):
		var mults_val: Variant = world.call("get_horde_spawn_multipliers")
		if mults_val is Dictionary:
			var mults: Dictionary = mults_val as Dictionary
			max_alive = maxi(1, int(round(float(max_alive) * float(mults.get("max_alive_mult", 1.0)))))
	return max_alive


func _gather_active_hold_zones(world: Node) -> Array[Dictionary]:
	var zones: Array[Dictionary] = []
	var objs_val: Variant = world.get("objectives")
	if objs_val is Array:
		for raw_obj in (objs_val as Array):
			if raw_obj == null:
				continue
			if raw_obj is MissionObjective:
				var obj: MissionObjective = raw_obj as MissionObjective
				if obj.done or obj.failed:
					continue
				if obj.zone != Vector2.ZERO:
					var rad: float = maxf(260.0, float(obj.definition.get("radius", 0.0)) + 120.0)
					zones.append({"pos": obj.zone, "radius": rad})
			elif raw_obj is Dictionary:
				var d: Dictionary = raw_obj as Dictionary
				if bool(d.get("done", false)) or bool(d.get("failed", false)):
					continue
				if d.has("zone") and d["zone"] is Vector2:
					zones.append({"pos": d["zone"] as Vector2, "radius": float(d.get("radius", 260.0))})

	var world_phase_val: Variant = world.get("phase")
	if world_phase_val is String and (world_phase_val as String) == "extraction":
		var ext_val: Variant = world.get("extraction_pos")
		if ext_val is Vector2 and (ext_val as Vector2) != Vector2.ZERO:
			zones.append({"pos": ext_val as Vector2, "radius": 380.0})
	return zones


func _is_in_active_hold_zone(pos: Vector2, hold_zones: Array[Dictionary]) -> bool:
	for z: Dictionary in hold_zones:
		var center: Vector2 = z.get("pos", Vector2.ZERO) as Vector2
		var radius: float = float(z.get("radius", 260.0))
		if pos.distance_squared_to(center) <= radius * radius:
			return true
	return false


func _get_camera_world_rect(world: Node, fallback_center: Vector2) -> Rect2:
	if world.has_method("get_camera_world_rect"):
		var r: Variant = world.call("get_camera_world_rect", fallback_center.x)
		if r is Rect2:
			return r as Rect2
	return Rect2(fallback_center - Vector2(540.0, 340.0), Vector2(1080.0, 680.0))


func _get_enemy_variant(e: Node2D) -> String:
	if e is QueenEntity:
		return "queen"
	if e is TankEntity:
		return "tank"
	if e is BomberEntity:
		return "bomber"
	if e is SwamperEntity:
		return "swamper"
	if e is SpitterEntity:
		return "spitter"
	if e is ScreamerEntity:
		return "screamer"
	if e is RunnerEntity:
		return "runner"
	if e is Devil:
		return "devil"
	if e is CreatureBase:
		var mid: String = (e as CreatureBase).monster_id.strip_edges().to_lower()
		if not mid.is_empty():
			return mid
	if e is ZombieEntity:
		var zv: String = (e as ZombieEntity).zombie_variant.strip_edges().to_lower()
		if not zv.is_empty():
			return zv
	return "normal"


func _min_dist_sq_to_players(pos: Vector2, living_positions: Array[Vector2]) -> float:
	var best: float = INF
	for p_pos: Vector2 in living_positions:
		var d_sq: float = pos.distance_squared_to(p_pos)
		if d_sq < best:
			best = d_sq
	return best


func _min_dist_to_players(pos: Vector2, living_positions: Array[Vector2]) -> float:
	var best_sq: float = _min_dist_sq_to_players(pos, living_positions)
	return INF if is_inf(best_sq) else sqrt(best_sq)


func _unit_cost(m_id: String) -> int:
	return int(UNIT_COSTS.get(m_id, 1))


func _is_unit_allowed(m_id: String, diff_idx: int) -> bool:
	var min_d: int = int(UNIT_MIN_DIFF.get(m_id, 0))
	return diff_idx >= min_d


func _detect_night_from_plan(p_plan: Dictionary) -> bool:
	if bool(p_plan.get("is_night", false)):
		return true
	if str(p_plan.get("time_of_day", "")).strip_edges().to_lower() == "night":
		return true
	var mods_val: Variant = p_plan.get("modifiers", [])
	if mods_val is Array:
		for m in (mods_val as Array):
			if str(m).strip_edges().to_lower() == "night":
				return true
	return false


func _spawn_telegraph_puff(world: Node, pos: Vector2, m_id: String) -> void:
	var parent_node: Node = world
	var entities_val: Variant = world.get("entities")
	if entities_val is Node and is_instance_valid(entities_val as Node):
		parent_node = entities_val as Node
	if not is_instance_valid(parent_node):
		return

	var puff := _TelegraphPuff.new()
	puff.global_position = pos
	puff.duration = TELEGRAPH_DURATION
	if m_id == "swamper" or m_id == "spitter" or biome == "swamp":
		puff.tint = Color(0.32, 0.72, 0.58, 0.75)
	elif m_id == "bomber" or m_id == "tank":
		puff.tint = Color(0.88, 0.56, 0.28, 0.80)
	else:
		puff.tint = Color(0.38, 0.68, 0.30, 0.75)
	parent_node.add_child(puff)


class _TelegraphPuff extends Node2D:
	var duration: float = 0.6
	var elapsed: float = 0.0
	var tint: Color = Color(0.38, 0.68, 0.30, 0.75)

	func _process(delta: float) -> void:
		elapsed += delta
		if elapsed >= duration:
			queue_free()
			return
		queue_redraw()

	func _draw() -> void:
		var t: float = clampf(elapsed / maxf(0.01, duration), 0.0, 1.0)
		var alpha: float = (1.0 - t) * tint.a
		var radius: float = lerpf(8.0, 34.0, t)
		var ring_col: Color = Color(tint.r, tint.g, tint.b, alpha)
		var fill_col: Color = Color(tint.r, tint.g, tint.b, alpha * 0.25)
		draw_circle(Vector2.ZERO, radius * 0.65, fill_col)
		draw_arc(Vector2.ZERO, radius, 0.0, TAU, 20, ring_col, 2.2)
