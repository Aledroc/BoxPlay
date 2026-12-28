class_name QueenEntity
extends ZombieEntity

## Nest Queen (Королева гнезда) — boss/elite spawner monster unlocked at difficulty 9 (ГЕНЕРАЛ).
## Periodically summons runner minions (up to a cap), fires a 3-way acid burst at medium range,
## and releases a final brood of runners on death.

signal minion_spawned(queen: Node2D, minion: Node2D)
signal acid_burst_fired(queen: Node2D, projectile_count: int)
signal acid_charge_started(queen:Node2D,target:Vector2)
signal death_brood_released(queen: Node2D, count: int)
signal shell_cracked(queen: Node2D)

const QUEEN_BLISTER_COUNT: int = 6
const QUEEN_BLISTER_HP_FRAC: float = 0.12

const RUNNER_SCENE: PackedScene = preload("res://entities/runner.tscn")
const ACID_SCENE: PackedScene = preload("res://weapons/acid_projectile.tscn")

const BASE_SPEED_QUEEN: float = 14.0
const BASE_HEALTH_QUEEN: float = 1400.0
const BASE_DAMAGE_QUEEN: float = 85.0
const SPAWN_COOLDOWN: float = 7.0
const SPAWN_BATCH_SIZE: int = 2
const MAX_ACTIVE_MINIONS: int = 6
const MINION_SPAWN_RADIUS: float = 56.0
const DEATH_BROOD_COUNT: int = 3
const ACID_BURST_COOLDOWN: float = 5.5
const ACID_CHARGE_DURATION:=.30
const ACID_BURST_RANGE: float = 320.0
const ACID_BURST_COUNT: int = 3
const ACID_BURST_SPREAD_RAD: float = 0.35
const ABILITY_TRIGGER_RANGE: float = 600.0

const COLOR_NORMAL := Color(0.95, 0.97, 0.89, 1.0)

var active_minions: Array[Node2D] = []
var spawn_cooldown_timer: float = 3.0
var acid_burst_timer: float = 2.5
var acid_charge_remaining:=0.0
var acid_cast_target:=Vector2.ZERO
var _death_brood_done: bool = false
var blisters_remaining: int = QUEEN_BLISTER_COUNT
var shell_opened: bool = false
var _character_sprite: CanvasItem = null


func _init() -> void:
	super._init()
	monster_id = "queen"
	emerge_duration=2.15
	armor_class = 4
	head_armor_class = 1 # retain the specialist game armor grade
	back_armor_class = 2
	has_weak_back = true
	has_glowing_blisters = true
	add_to_group("queens")


func _ready() -> void:
	monster_id = "queen"
	super._ready()
	add_to_group("queens")
	_character_sprite = get_node_or_null("VisualRoot/CharacterSprite") as CanvasItem
	if not blister_exploded.is_connected(_on_blister_exploded):
		blister_exploded.connect(_on_blister_exploded)
	_update_queen_visual()


func _on_blister_exploded(attacker: Node, _pos: Vector2) -> void:
	if is_dead or blisters_remaining <= 0:
		return
	blisters_remaining -= 1
	take_damage(max_health * QUEEN_BLISTER_HP_FRAC, attacker, Vector2.ZERO, "blister")
	if blisters_remaining <= 0 and not shell_opened:
		shell_opened = true
		armor_class = 0
		has_glowing_blisters = false
		shell_cracked.emit(self)


func _apply_variant_stats(_variant: String) -> void:
	speed = BASE_SPEED_QUEEN * _difficulty_speed_mult
	max_health = BASE_HEALTH_QUEEN * _difficulty_hp_mult
	health = max_health
	attack_damage = BASE_DAMAGE_QUEEN * _difficulty_damage_mult
	attack_interval = 1.25
	attack_range = 52.0
	mass = 8.0
	score_value = 1200
	_hit_stun_mult = 0.05
	_update_queen_visual()


func _update_queen_visual() -> void:
	if not is_instance_valid(_character_sprite):
		_character_sprite = get_node_or_null("VisualRoot/CharacterSprite") as CanvasItem
	if _character_sprite:
		_character_sprite.modulate = COLOR_NORMAL


func prune_dead_minions() -> int:
	for i in range(active_minions.size() - 1, -1, -1):
		var m := active_minions[i]
		if not is_instance_valid(m) or bool(m.get("is_dead")):
			active_minions.remove_at(i)
	return active_minions.size()


func spawn_minions(count: int = SPAWN_BATCH_SIZE, ignore_cap: bool = false) -> Array[Node2D]:
	prune_dead_minions()
	var to_spawn := count if ignore_cap else mini(count, maxi(0, MAX_ACTIVE_MINIONS - active_minions.size()))
	var spawned: Array[Node2D] = []
	var parent_node := get_parent()
	if parent_node == null or to_spawn <= 0:
		return spawned
	for i in range(to_spawn):
		var angle := TAU * float(i) / maxf(1.0, float(to_spawn))
		var point:=global_position+Vector2.from_angle(angle)*MINION_SPAWN_RADIUS
		var mission:Node=parent_node
		while is_instance_valid(mission) and not mission.has_method("_maybe_start_ground_emerge"):mission=mission.get_parent()
		if is_instance_valid(mission):
			point=Vector2.INF
			for r in [MINION_SPAWN_RADIUS,82.,110.]:
				for offset in [0.,PI/4.,-PI/4.,PI/2.,-PI/2.,PI]:
					var trial:=global_position+Vector2.from_angle(angle+float(offset))*float(r)
					if mission.is_spawn_pos_walkable(trial,12.) and (not is_instance_valid(mission.current_room) or mission.current_room.is_ground_mark_surface(trial,6.)) and not spawned.any(func(other):return other.global_position.distance_to(trial)<30.):
						point=trial;break
				if point.is_finite():break
			if not point.is_finite():continue
		var minion := RUNNER_SCENE.instantiate() as CreatureBase
		if not minion:continue
		minion.position=parent_node.to_local(point) if parent_node is Node2D else point
		parent_node.add_child(minion)
		minion.reset_physics_interpolation()
		if is_instance_valid(mission):mission._maybe_start_ground_emerge(minion,point,true)
		else:minion.start_emerge("ground")
		active_minions.append(minion)
		spawned.append(minion)
		minion_spawned.emit(self, minion)
	return spawned


func begin_acid_charge(target_pos:Vector2)->void:
	if is_dead or acid_charge_remaining>0:return
	acid_cast_target=target_pos
	acid_charge_remaining=ACID_CHARGE_DURATION
	var dir:=target_pos-global_position
	if dir.length_squared()>.01:facing_direction=dir.normalized()
	acid_charge_started.emit(self,target_pos)

func fire_acid_burst(target_pos: Vector2) -> int:
	var parent_node := get_parent()
	if parent_node == null:
		return 0
	var offset := target_pos - global_position
	var base_dir := offset.normalized() if offset.length_squared() > .0001 else Vector2.RIGHT
	facing_direction=base_dir
	var mouth:=global_position+base_dir*24.0
	if is_instance_valid(visual_root) and visual_root.has_method("get_queen_mouth_world"):
		mouth=visual_root.get_queen_mouth_world(base_dir)
	var aim_from_mouth:=target_pos-mouth
	if aim_from_mouth.length_squared()>.01:base_dir=aim_from_mouth.normalized()
	var spawned := 0
	for i in range(ACID_BURST_COUNT):
		var angle_offset := (float(i) - float(ACID_BURST_COUNT - 1) * 0.5) * ACID_BURST_SPREAD_RAD
		var dir := base_dir.rotated(angle_offset)
		var proj := ACID_SCENE.instantiate() as AcidProjectile
		if not proj:
			continue
		proj.direction = dir
		proj.damage = attack_damage * 0.45
		proj.source_owner = self
		parent_node.add_child(proj)
		proj.global_position = mouth + dir * 6.0
		spawned += 1
	play_action_sound("Creature.Acid.Cast.wav",760,.85)
	acid_burst_fired.emit(self, spawned)
	return spawned


func _find_nearest_living_player() -> Node2D:
	if not is_inside_tree():
		return null
	var tree := get_tree()
	if not tree:
		return null
	var best: Node2D = null
	var best_dist := INF
	for p in CreatureBase.get_cached_living_players(tree):
		if not (p is Node2D):
			continue
		if p.get("is_dead"):
			continue
		var d := global_position.distance_squared_to((p as Node2D).global_position)
		if d < best_dist:
			best_dist = d
			best = p as Node2D
	return best


func tick_queen_abilities(delta: float) -> void:
	if is_dead or is_emerging:
		return
	if spawn_cooldown_timer > 0.0:
		spawn_cooldown_timer = maxf(0.0, spawn_cooldown_timer - delta)
	if acid_burst_timer > 0.0:
		acid_burst_timer = maxf(0.0, acid_burst_timer - delta)
	if acid_charge_remaining>0.0:
		acid_charge_remaining=maxf(0.0,acid_charge_remaining-delta)
		var held_dir:=acid_cast_target-global_position
		if held_dir.length_squared()>.01:facing_direction=held_dir.normalized()
		if acid_charge_remaining<=0.0:
			fire_acid_burst(acid_cast_target)
			acid_burst_timer=ACID_BURST_COOLDOWN
		return

	var target: Node2D = current_target
	if not target or not is_instance_valid(target) or target.get("is_dead"):
		target = _find_nearest_living_player()
	if target == null or not is_instance_valid(target):
		return

	var dist_sq := global_position.distance_squared_to(target.global_position)
	if spawn_cooldown_timer <= 0.0 and dist_sq <= ABILITY_TRIGGER_RANGE * ABILITY_TRIGGER_RANGE and prune_dead_minions() < MAX_ACTIVE_MINIONS:
		spawn_minions(SPAWN_BATCH_SIZE)
		spawn_cooldown_timer = SPAWN_COOLDOWN
	if acid_burst_timer <= 0.0 and dist_sq <= ACID_BURST_RANGE * ACID_BURST_RANGE:
		begin_acid_charge(target.global_position)


func die() -> void:
	if not is_dead and not _death_brood_done:
		_death_brood_done = true
		var released := spawn_minions(DEATH_BROOD_COUNT, true)
		death_brood_released.emit(self, released.size())
	super.die()


func _physics_process(delta: float) -> void:
	tick_queen_abilities(delta)
	super._physics_process(delta)
