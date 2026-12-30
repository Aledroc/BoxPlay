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
# Virtual-game encounter regions: groups of nearby player avatars share
# one pressure budget. Separated groups share the same global ceiling.
const REGION_LINK:=760.
const PRESSURE_RANGE:=950.
const SPAWN_CLEARANCE:=260.
const VIEW_MARGIN:=75.
const SAFE_RADIUS_STEPS:=[680.,820.,980.,1140.,1290.,1420.]

# An occasional lull belongs to the fictional ambient pacing layer only.
const REST_PRESSURE_MIN:=95.0
const REST_PRESSURE_MAX:=145.0
const REST_STRESS_MIN:=65.0
const SOVIET_REST_PRESSURE_MIN:=55.0
const SOVIET_REST_PRESSURE_MAX:=85.0
const REST_DURATION_MIN:=15.0
const REST_DURATION_MAX:=25.0
# After the main goals, explorers can choose an optional detour. The
# local extraction region keeps its normal pressure; distant ambient
# encounters remain patrol-sized and cannot arrive back-to-back.
const EXPLORATION_WAVE_GAP:=18.0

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
var _encounter_rng:=RandomNumberGenerator.new()
var last_spawn_region:=Vector2.INF
var _rest_pressure_elapsed:=0.0
var _rest_pressure_threshold:=REST_PRESSURE_MIN
var _exploration_wave_cooldown:=0.0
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
	_encounter_rng.seed=int(_plan.get("seed",0))^0x4ca5613b
	last_spawn_region=Vector2.INF
	_rest_pressure_elapsed = 0.0
	_exploration_wave_cooldown=0.0
	_rest_pressure_threshold = _roll_rest_threshold()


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
	if str(_plan.get("faction",""))==VietnamFaction.ID:
		return VietnamFaction.squad(clamped_diff+1,budget,_encounter_rng,p_biome)
	if str(_plan.get("faction",""))==SovietFaction.SOVIET:
		return SovietFaction.squad(clamped_diff+1,budget,_encounter_rng,p_biome)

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

	var roll: float = _encounter_rng.randf() * total_weight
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
	var current_roster:Variant=world.get("players")
	if _players_cache_timer>0. and not _scratch_players.is_empty() and (not current_roster is Array or current_roster.size()==_scratch_players.size()):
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
	if p is PlayerEntity and p.airlift_active:return false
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


func _enemy_alive(e:Node2D)->bool:
	if not is_instance_valid(e) or e.is_queued_for_deletion():return false
	if e is CreatureBase:return not e.is_dead and e.health>0.
	if e.has_method("is_alive"):return bool(e.call("is_alive"))
	return true

func alive_count(world:Node)->int:
	var count:=0
	for e in _gather_real_enemies(world):
		if _enemy_alive(e):count+=1
	return count

func _active_positions(world:Node)->Array[Vector2]:
	var positions:Array[Vector2]=[]
	for p in _gather_players(world):
		if _is_player_alive(p):positions.append(p.global_position)
	return positions

func pressure_regions(positions:Array[Vector2],world:Node)->Array[Dictionary]:
	var groups:Array[Dictionary]=[]
	# Connected components, including a bridge player linking two nearby
	# groups. With at most four avatars this stays tiny.
	for pos in positions:
		var joined:Array[Vector2]=[pos]
		for i in range(groups.size()-1,-1,-1):
			var member_positions:Array=groups[i].positions
			if member_positions.any(func(q):return joined.any(func(j):return Vector2(q).distance_squared_to(j)<=REGION_LINK*REGION_LINK)):
				joined.append_array(member_positions);groups.remove_at(i)
		groups.append({"positions":joined})
	var enemies_now:=_gather_real_enemies(world)
	var extraction:bool=str(world.get("phase"))=="extraction"
	var raw_extract:Variant=world.get("extract_pos")
	var evac:Vector2=raw_extract if raw_extract is Vector2 else Vector2.INF
	for group in groups:
		var members:Array=group.positions
		var center:=Vector2.ZERO
		for point in members:center+=Vector2(point)
		center/=float(members.size())
		var pressure:=0.
		var nearby:=0
		for enemy in enemies_now:
			if not _enemy_alive(enemy):continue
			var distance:=INF
			for point in members:distance=minf(distance,enemy.global_position.distance_squared_to(point))
			if distance>PRESSURE_RANGE*PRESSURE_RANGE:continue
			nearby+=1
			pressure+=lerpf(1.,.12,smoothstep(220.,PRESSURE_RANGE,sqrt(distance)))
		var evac_focus:=extraction and evac.is_finite() and center.distance_to(evac)<720.
		group["center"]=center;group["nearby"]=nearby
		group["pressure"]=pressure/(1.+.55*float(members.size()-1))
		group["evac_focus"]=evac_focus
		# Extraction increases pressure only around the extraction destination.
		group["score"]=float(group.pressure)/(1.35 if evac_focus else 1.)
	return groups

func _choose_region(groups:Array[Dictionary],origin:=Vector2.INF)->Dictionary:
	if groups.is_empty():return {}
	if origin.is_finite():
		var nearest:=groups[0]
		for group in groups:
			if Vector2(group.center).distance_squared_to(origin)<Vector2(nearest.center).distance_squared_to(origin):nearest=group
		return nearest
	var chosen:=groups[0]
	for group in groups:
		if float(group.score)<float(chosen.score)-.001:chosen=group
		elif is_equal_approx(float(group.score),float(chosen.score)) and _encounter_rng.randf()<.5:chosen=group
	return chosen

func _safe_spawn(world:Node,point:Vector2,positions:Array[Vector2],camera_rect:Rect2,visual_air_event:bool=false)->bool:
	if not point.is_finite() or positions.is_empty():return false
	# The real host view plus conservative per-avatar views protect local
	# and separated remote players without changing the network packet.
	if camera_rect.grow(VIEW_MARGIN).has_point(point):return false
	var envelope:=camera_rect.size.max(Vector2(1020.,660.))
	for pos in positions:
		if point.distance_squared_to(pos)<SPAWN_CLEARANCE*SPAWN_CLEARANCE:return false
		if Rect2(pos-envelope*.5,envelope).grow(VIEW_MARGIN).has_point(point):return false
	if _min_dist_sq_to_players(point,positions)>HIBERNATE_BUBBLE_SQ:return false
	# The noncolliding fictional aerial event is not a ground actor. Keep
	# the same screen exclusion and map bounds without requiring dry ground.
	if visual_air_event:
		var bounds:=Rect2(Vector2(60.,60.),Vector2(float(_plan.get("map_width",4800.))-120.,float(_plan.get("map_height",4800.))-120.))
		return bounds.has_point(point)
	return not world.has_method("is_spawn_pos_walkable") or bool(world.call("is_spawn_pos_walkable",point,16.))

func _safe_anchor(world:Node,region:Dictionary,positions:Array[Vector2],camera_rect:Rect2,visual_air_event:bool=false)->Vector2:
	if region.is_empty():return Vector2.INF
	var members:Array=region.positions
	var center:=Vector2(region.center)
	var angle:=_encounter_rng.randf()*TAU
	for radius in SAFE_RADIUS_STEPS:
		for i in 12:
			var candidate:=center+Vector2.from_angle(angle+float(i)*TAU/12.)*float(radius)
			# Avoid placements that would immediately be streamed out.
			if not members.any(func(p):return candidate.distance_squared_to(Vector2(p))<SPAWN_BUBBLE_SQ+180000.):continue
			if _safe_spawn(world,candidate,positions,camera_rect,visual_air_event):return candidate
	return Vector2.INF

# One existing mission-queued fictional enemy. Failure leaves the queue
# untouched; no unsafe grid fallback and no dead-body budget consumption.
func spawn_queued_enemy(world:Node,variant:String,origin:=Vector2.INF)->bool:
	var positions:=_active_positions(world)
	var visual_air_event:=variant=="sov_air" and str(_plan.get("faction",""))==SovietFaction.SOVIET
	var cap:=_get_max_alive(world) if visual_air_event else _get_ground_capacity(world)
	if positions.is_empty() or alive_count(world)>=cap:return false
	var groups:=pressure_regions(positions,world)
	var region:=_choose_region(groups,origin)
	var camera:=_get_camera_world_rect(world,positions[0])
	var point:=_safe_anchor(world,region,positions,camera,visual_air_event)
	if not point.is_finite():return false
	var spawned:Variant=world.call("spawn_monster",point,variant)
	if not spawned is Node2D or not is_instance_valid(spawned):return false
	last_spawn_region=Vector2(region.center)
	return true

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
		if not _enemy_alive(e):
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
	var available:=maxi(0,_get_ground_capacity(world)-alive_count(world))
	_scratch_tracked_nodes.clear()
	var tracked_nodes: Dictionary = _scratch_tracked_nodes

	# 1. Prune finished virtual groups, then admit eligible patrols on a
	# shared budget. Sort by the nearest region's pressure before trying
	# positions; a busy host no longer consumes all materialization slots.
	for i in range(virtual_squads.size()-1,-1,-1):
		var sq:Dictionary=virtual_squads[i]
		if bool(sq.get("materialized",false)):
			var nodes:Array[Node2D]=[]
			for enemy in sq.get("nodes",[]):
				if enemy is Node2D and _enemy_alive(enemy):nodes.append(enemy)
			sq["nodes"]=nodes
			if nodes.is_empty():virtual_squads.remove_at(i)
			else:sq["pos"]=nodes[0].global_position
		elif sq.get("members",[]).is_empty():virtual_squads.remove_at(i)
	if available>0:
		var regions:=pressure_regions(living_positions,world)
		var candidates:Array[Dictionary]=[]
		for sq in virtual_squads:
			if bool(sq.get("materialized",false)):continue
			var distance:=_min_dist_sq_to_players(Vector2(sq.pos),living_positions)
			if distance>SPAWN_BUBBLE_SQ:continue
			var region:=_choose_region(regions,Vector2(sq.pos))
			if region.is_empty():continue
			candidates.append({"squad":sq,"region":region,"distance":distance})
		candidates.sort_custom(func(a,b):
			var x:=float(a.region.score);var y:=float(b.region.score)
			return float(a.distance)<float(b.distance) if is_equal_approx(x,y) else x<y)
		for candidate in candidates:
			var sq:Dictionary=candidate.squad
			var count:int=sq.members.size()
			if count>available:continue
			var region:Dictionary=candidate.region
			var quota:=maxi(count,floori(float(_get_max_alive(world))*float(region.positions.size())/float(living_positions.size())))
			# Preserve room for another separated region when possible.
			if regions.size()>1 and int(region.nearby)+count>quota and regions.any(func(g):return g!=region and int(g.nearby)<maxi(1,floori(float(_get_max_alive(world))*float(g.positions.size())/float(living_positions.size())))):continue
			var spawned:=_materialize_squad(world,sq,cam_rect,living_positions)
			if spawned.is_empty():continue
			available-=spawned.size();region["nearby"]=int(region.nearby)+spawned.size()
			region["score"]=float(region.score)+float(spawned.size())/(1.+.55*float(region.positions.size()-1))
			sq["materialized"]=true;sq["nodes"]=spawned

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
		if not _enemy_alive(e):
			continue

		var dist_sq: float = _min_dist_sq_to_players(e.global_position, living_positions)

		# The actor renderer already owns camera LOD. The global director
		# must never hide an active enemy for every camera at once.
		# Hibernation beyond HIBERNATE_BUBBLE (never hibernate bosses or active hold-zone defenders).
		if dist_sq > HIBERNATE_BUBBLE_SQ:
			if e is QueenEntity:
				continue
			if _is_in_active_hold_zone(e.global_position, hold_zones):
				continue

			var variant: String = _get_enemy_variant(e)
			var saved:=_member_state(e)
			var pos: Vector2 = e.global_position
			var eid: int = e.get_instance_id()
			if tracked_nodes.has(eid):
				var sq_idx: int = int(tracked_nodes[eid])
				if not squads_to_fold.has(sq_idx):
					squads_to_fold[sq_idx] = []
				var fold_list: Array = squads_to_fold[sq_idx] as Array
				fold_list.append({"node": e, "variant": variant, "pos": pos,"saved":saved})
			else:
				if not bool(e.get_meta("director_transient",false)):
					stray_hibernated.append({"variant":variant,"pos":pos,"saved":saved})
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
		var folded_states:Array[Dictionary]=[]
		var avg_pos: Vector2 = Vector2.ZERO

		for entry_var in fold_entries:
			var entry: Dictionary = entry_var as Dictionary
			var n2d: Node2D = entry["node"] as Node2D
			folded_ids[n2d.get_instance_id()] = true
			folded_members.append(str(entry["variant"]))
			folded_states.append(entry.saved)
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
			sq["member_states"]=folded_states
			sq["pos"] = avg_pos
			virtual_squads[sq_idx] = sq
		else:
			# Squad split: keep closer nodes active, store far nodes in a new virtual squad.
			sq["nodes"] = remaining_nodes
			virtual_squads[sq_idx] = sq
			_append_hibernated_virtual_squad(avg_pos, folded_members, sq,folded_states)

	# Fold stray ambient enemies into nearby unmaterialized non-patrol squads or new ones.
	for item_dict: Dictionary in stray_hibernated:
		var variant: String = str(item_dict.get("variant", "normal"))
		var pos: Vector2 = item_dict.get("pos", Vector2.ZERO) as Vector2
		_merge_or_create_virtual_squad(pos, variant,item_dict.saved)


func _materialize_squad(world: Node, sq: Dictionary, cam_rect: Rect2,positions:Array[Vector2]) -> Array[Node2D]:
	var spawned: Array[Node2D] = []
	if not world.has_method("spawn_monster"):
		return spawned

	var base_pos:Vector2=sq.get("pos",Vector2.ZERO)
	# If the entire candidate patch is visible, defer rather than trying
	# dozens of impossible points inside a player's field of view.
	if cam_rect.grow(VIEW_MARGIN-196.).has_point(base_pos):return spawned
	var envelope:=cam_rect.size.max(Vector2(1020.,660.))
	for pos in positions:
		if Rect2(pos-envelope*.5,envelope).grow(VIEW_MARGIN-196.).has_point(base_pos):return spawned
	var raw_members: Variant = sq.get("members", [])
	var members: Array = raw_members if raw_members is Array else []
	var is_patrol: bool = bool(sq.get("is_patrol", false))
	var trail_val: Variant = sq.get("trail", PackedVector2Array())
	var trail: PackedVector2Array = trail_val if trail_val is PackedVector2Array else PackedVector2Array()
	var wp_idx: int = int(sq.get("wp_idx", 0))
	var group_id: int = int(sq.get("group_id", -1))
	var has_patrol_hook: bool = world.has_method("_connect_patrol_member")
	var places:Array[Vector2]=[]
	for i in members.size():
		var point:=_find_walkable_offset(world,base_pos,i,positions,cam_rect,places)
		if not point.is_finite():return spawned
		places.append(point)
	var saved:Array=sq.get("member_states",[])
	var failed_members:Array[String]=[];var failed_states:Array[Dictionary]=[]
	for idx in range(members.size()):
		var m_id: String = str(members[idx]).strip_edges().to_lower()
		if m_id.is_empty():
			m_id = "normal"

		var pt:Vector2=places[idx]
		var member:Dictionary=saved[idx] if idx<saved.size() else {}
		var res:Variant=world.call("spawn_monster",pt,m_id,int(member.get("elite",-1)),member.is_empty())
		if not (res is Node2D) or not is_instance_valid(res as Node2D):
			failed_members.append(m_id);failed_states.append(member);continue
		var z: Node2D = res as Node2D
		spawned.append(z)
		_restore_member_state(z,member)

		if is_patrol and trail.size() >= 2:
			var is_leader: bool = (spawned.size()==1)
			if has_patrol_hook:
				world.call("_connect_patrol_member", z, trail, wp_idx, is_leader, group_id)
			elif z is ZombieEntity:
				(z as ZombieEntity).setup_patrol(trail, wp_idx, is_leader, group_id)

	if not failed_members.is_empty() and not spawned.is_empty():_append_hibernated_virtual_squad(base_pos,failed_members,sq,failed_states)
	return spawned


func _find_walkable_offset(world:Node,base_pos:Vector2,idx:int,positions:Array[Vector2],camera:Rect2,used:Array[Vector2])->Vector2:
	var candidate:=base_pos+Vector2(float(idx-1)*28.,float(idx%2*20-10))
	for ring in range(0,7):
		for step in (1 if ring==0 else 12):
			var point:=candidate if ring==0 else base_pos+Vector2.from_angle(float(step)*TAU/12.+float(idx)*.55)*float(ring)*28.
			if used.any(func(q):return Vector2(q).distance_squared_to(point)<24.*24.):continue
			if _safe_spawn(world,point,positions,camera):return point
	return Vector2.INF

func _member_state(enemy:Node2D)->Dictionary:
	if enemy is CreatureBase:
		return {"hp":enemy.health/maxf(1.,enemy.max_health),"elite":int(enemy.is_elite),"limb_mask":enemy.limb_mask,"limb_health":enemy.limb_health.duplicate()}
	return {}

func _restore_member_state(enemy:Node2D,saved:Dictionary)->void:
	if saved.is_empty() or not enemy is CreatureBase:return
	enemy.health=clampf(float(saved.get("hp",1.))*enemy.max_health,1.,enemy.max_health)
	enemy.limb_mask=int(saved.get("limb_mask",enemy.limb_mask))
	enemy.limb_health=Dictionary(saved.get("limb_health",{})).duplicate()
	enemy.health_changed.emit(enemy.health,enemy.max_health)

func _append_hibernated_virtual_squad(pos: Vector2, members: Array[String], source_sq: Dictionary,states:Array[Dictionary]=[]) -> void:
	var trail_val: Variant = source_sq.get("trail", PackedVector2Array())
	var trail: PackedVector2Array = trail_val if trail_val is PackedVector2Array else PackedVector2Array()
	var entry: Dictionary = {
		"trail": trail,
		"wp_idx": int(source_sq.get("wp_idx", 0)),
		"wp_dir": int(source_sq.get("wp_dir", 1)),
		"pos": pos,
		"members": members,
		"member_states":states,
		"group_id": _next_group_id,
		"is_patrol": bool(source_sq.get("is_patrol", false)),
		"materialized": false,
		"nodes": [],
	}
	_next_group_id += 1
	virtual_squads.append(entry)


func _merge_or_create_virtual_squad(pos: Vector2, variant: String,saved:Dictionary={}) -> void:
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
				var states:Array=sq.get("member_states",[])
				while states.size()<members.size():states.append({})
				members.append(variant);states.append(saved)
				sq["member_states"]=states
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
		"member_states":[saved],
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


func _roll_rest_threshold()->float:
	if str(_plan.get("faction",""))==VietnamFaction.ID:
		return _rest_rng.randf_range(48.,72.)
	if str(_plan.get("faction",""))==SovietFaction.SOVIET:
		return _rest_rng.randf_range(SOVIET_REST_PRESSURE_MIN,SOVIET_REST_PRESSURE_MAX)
	return _rest_rng.randf_range(REST_PRESSURE_MIN,REST_PRESSURE_MAX)


func _rest_due() -> bool:
	return _rest_pressure_elapsed >= _rest_pressure_threshold or (squad_stress > 0.65 and _rest_pressure_elapsed >= REST_STRESS_MIN)


func _begin_rare_rest() -> void:
	phase = PHASE_RELAX
	phase_timer = _rest_rng.randf_range(REST_DURATION_MIN, REST_DURATION_MAX)
	_rest_pressure_elapsed = 0.0
	_rest_pressure_threshold = _roll_rest_threshold()


func _resume_buildup() -> void:
	phase = PHASE_BUILDUP
	phase_timer = randf_range(25.0, 42.0)
	_wave_spawn_timer = randf_range(3.0, 5.0)


func _wave_interval(world:Node,lo:float,hi:float)->float:
	var scale:=clampf(float(MissionTypes.difficulty_by_index(difficulty_index).get("spawn_interval",4.))/4.,.55,1.45)
	if world.has_method("get_horde_spawn_multipliers"):scale*=float(world.call("get_horde_spawn_multipliers").get("interval_mult",1.))
	return _encounter_rng.randf_range(lo,hi)*scale

func _tick_pacing(delta: float, world: Node, living_positions: Array[Vector2]) -> void:
	var world_phase_val: Variant = world.get("phase")
	if world_phase_val is String:
		var wp: String = (world_phase_val as String).strip_edges().to_lower()
		if wp == "landing" or wp == "briefing" or wp == "victory" or wp == "defeat":
			return

	_exploration_wave_cooldown=maxf(0.,_exploration_wave_cooldown-delta) if str(world_phase_val)=="extraction" else 0.0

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
				_wave_spawn_timer = _wave_interval(world,10.,14.)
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
				_wave_spawn_timer = _wave_interval(world,6.,9.)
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


func _ambient_pressure_limit(region:Dictionary)->float:
	var limit:=float(4+difficulty_index)+float(region.positions.size()-1)*2.5
	return limit*1.35 if bool(region.evac_focus) else limit

func _spawn_pacing_wave(world:Node,living_positions:Array[Vector2],is_peak:bool)->void:
	if not world.has_method("spawn_monster") or living_positions.is_empty():return
	var available:=_get_ground_capacity(world)-alive_count(world)
	if available<=0:return
	var regions:=pressure_regions(living_positions,world)
	# Completing an optional game camp can buy a local, time-limited
	# respite from new director waves. This does not affect the queued
	# mission events, patrol materialization, existing actors or other
	# separated player groups; the evacuation region is never suppressed.
	if world.has_method("ambient_camp_rest_for_region"):
		var eligible:Array[Dictionary]=[]
		for candidate in regions:
			if bool(candidate.evac_focus) or not bool(world.call("ambient_camp_rest_for_region",candidate.positions)):eligible.append(candidate)
		regions=eligible
	if regions.is_empty():return
	var extraction:=str(world.get("phase"))=="extraction"
	# Only ambient peak events favour the extraction region. If it is
	# crowded already, a distant region may still receive a regular patrol.
	var available_regions:Array[Dictionary]=[]
	if extraction and is_peak:
		for candidate in regions:
			if bool(candidate.evac_focus) and float(candidate.pressure)<=_ambient_pressure_limit(candidate):
				available_regions.append(candidate)
	var region:=_choose_region(available_regions if not available_regions.is_empty() else regions)
	if region.is_empty():return
	# A crowded region does not get repeated waves merely because its
	# timer expired. Nearby count and distance both matter.
	var n:int=region.positions.size()
	if float(region.pressure)>_ambient_pressure_limit(region):return
	var exploring:=extraction and not bool(region.evac_focus)
	if exploring and _exploration_wave_cooldown>0.:return
	var peak_here:=is_peak and not exploring
	var budget:=maxi(2,roundi(float((6+difficulty_index) if peak_here else (3+(difficulty_index>>1)))*(1.+.4*float(n-1))))
	var atmo:Node=world.get_tree().get_first_node_in_group("mission_atmosphere") if world.is_inside_tree() else null
	var night_now:=float(atmo.get("darkness"))>.55 if is_instance_valid(atmo) else is_night
	var squad:=pick_encounter_squad(difficulty_index,biome,night_now,budget)
	var camera:=_get_camera_world_rect(world,living_positions[0])
	var anchor:=_safe_anchor(world,region,living_positions,camera)
	if not anchor.is_finite():return
	var spawned:Array[Node2D]=[]
	var places:Array[Vector2]=[]
	for i in mini(available,squad.size()):
		var point:=_find_walkable_offset(world,anchor,i,living_positions,camera,places)
		if not point.is_finite():continue
		var enemy:Variant=world.call("spawn_monster",point,squad[i])
		if enemy is Node2D and is_instance_valid(enemy):
			spawned.append(enemy);places.append(point)
			enemy.set_meta("director_transient",true)
	if spawned.is_empty():return
	if exploring:_exploration_wave_cooldown=EXPLORATION_WAVE_GAP
	last_spawn_region=Vector2(region.center)
	# Between peaks the newly arriving pack joins the existing patrol
	# network instead of immediately behaving as an endless pursuit wave.
	if not peak_here and world.has_method("_connect_patrol_member"):
		var best:PackedVector2Array=PackedVector2Array()
		var wp:=0;var distance:=INF
		for path in _plan.get("trails",[]):
			if not path is PackedVector2Array or path.size()<2:continue
			for i in path.size():
				var d:=anchor.distance_squared_to(path[i])
				if d<distance:distance=d;best=path;wp=i
		if best.size()>=2 and distance<520.*520.:
			var group_id:=_next_group_id;_next_group_id+=1
			for i in spawned.size():
				spawned[i].set_meta("director_transient",false)
				world.call("_connect_patrol_member",spawned[i],best,wp,i==0,group_id)
			virtual_squads.append({"trail":best,"wp_idx":wp,"wp_dir":1,"pos":anchor,"members":squad,"group_id":group_id,"is_patrol":true,"materialized":true,"nodes":spawned})

# ---------------------------------------------------------------- internal: helpers

func _get_max_alive(world: Node) -> int:
	var diff: Dictionary = MissionTypes.difficulty_by_index(difficulty_index)
	var max_alive: int = int(diff.get("max_alive", 40))
	if world.has_method("get_horde_spawn_multipliers"):
		var mults_val: Variant = world.call("get_horde_spawn_multipliers")
		if mults_val is Dictionary:
			var mults: Dictionary = mults_val as Dictionary
			max_alive = maxi(1, int(round(float(max_alive) * float(mults.get("max_alive_mult", 1.0)))))
	if str(_plan.get("faction",""))==VietnamFaction.ID:
		var roster:Variant=world.get("players")
		var team:=clampi(roster.size() if roster is Array else 1,1,4)
		return mini(max_alive,11+floori(float(difficulty_index)*1.1)+(team-1)*3)
	if str(_plan.get("faction",""))==SovietFaction.SOVIET:
		# Fictional ranged NPCs are more persistent pressure than a melee horde.
		# Use the enrolled roster (including downed players), not momentary HP.
		var roster:Variant=world.get("players")
		var team:=clampi(roster.size() if roster is Array else 1,1,4)
		return mini(max_alive,9+floori(float(difficulty_index)*1.1)+(team-1)*3)
	return max_alive


func _get_ground_capacity(world:Node)->int:
	var cap:=_get_max_alive(world)
	# Preserve one of the existing live slots for the independent rare
	# cinematic air event on the two final difficulty levels.
	if str(_plan.get("faction",""))==SovietFaction.SOVIET and difficulty_index>=8:return maxi(1,cap-1)
	return cap


func _gather_active_hold_zones(world: Node) -> Array[Dictionary]:
	var zones: Array[Dictionary] = []
	var objs_val: Variant = world.get("objectives")
	if objs_val is Array:
		for raw_obj in (objs_val as Array):
			if raw_obj == null:
				continue
			if raw_obj is MissionObjective:
				var obj: MissionObjective = raw_obj as MissionObjective
				if obj.done or obj.failed or not bool(obj.state.get("started",false)):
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
		var ext_val: Variant = world.get("extract_pos")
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
			var rect:Rect2=r
			var camera:Camera2D=world.get_node_or_null("Camera2D") as Camera2D
			if is_instance_valid(camera) and camera.enabled:
				var rendered_size:=world.get_viewport().get_visible_rect().size/camera.zoom.abs().max(Vector2(.01,.01))
				var rendered:=Rect2(camera.get_screen_center_position()-rendered_size*.5,rendered_size)
				rect=rect.merge(rendered)
			return rect
	return Rect2(fallback_center - Vector2(540.0, 340.0), Vector2(1080.0, 680.0))


func _get_enemy_variant(e: Node2D) -> String:
	if e is SovietUnit or e is VietnamUnit:return e.role_id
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
	if e is ZombieEntity:
		var zv:String=e.zombie_variant.strip_edges().to_lower()
		if zv in ["normal","brute","runner"]:return zv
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
	return int(VietnamFaction.ROSTER[m_id].cost) if VietnamFaction.is_unit(m_id) else (int(SovietFaction.ROSTER[m_id].cost) if SovietFaction.is_unit(m_id) else int(UNIT_COSTS.get(m_id, 1)))


func _is_unit_allowed(m_id: String, diff_idx: int) -> bool:
	if VietnamFaction.is_unit(m_id):return VietnamFaction.allowed(m_id,diff_idx+1)
	if SovietFaction.is_unit(m_id):return SovietFaction.allowed(m_id,diff_idx+1)
	var min_d: int = int(UNIT_MIN_DIFF.get(m_id, 0))
	if diff_idx<min_d:return false
	if m_id in ["normal","zombie","brute"]:return true
	return m_id in MissionTypes.enemy_pool_for_difficulty(diff_idx)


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
