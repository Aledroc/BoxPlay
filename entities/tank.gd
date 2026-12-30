class_name TankEntity
extends ZombieEntity

## Tank mutant (Танк-мутант) — heavy armored monster unlocked at difficulty 9 (ГЕНЕРАЛ).
## Reduces incoming damage from light weapons, resists hit-stun, and performs a
## short forward charge that knocks back players on impact.

signal armor_deflected(tank: Node2D, raw_damage: float, final_damage: float)
signal charge_started(tank: Node2D, direction: Vector2)
signal charge_impact(tank: Node2D, target: Node2D, damage: float)

const BASE_SPEED_TANK: float = 16.0
const BASE_HEALTH_TANK: float = 420.0
const BASE_DAMAGE_TANK: float = 40.0
const CHARGE_SPEED_TANK: float = 95.0
const CHARGE_TRIGGER_MIN: float = 80.0
const CHARGE_TRIGGER_MAX: float = 240.0
const CHARGE_TRIGGER_MIN_SQ: float = CHARGE_TRIGGER_MIN * CHARGE_TRIGGER_MIN
const CHARGE_TRIGGER_MAX_SQ: float = CHARGE_TRIGGER_MAX * CHARGE_TRIGGER_MAX
const CHARGE_DURATION: float = 0.65
const CHARGE_COOLDOWN: float = 4.5
const CHARGE_HIT_RADIUS: float = 38.0
const CHARGE_HIT_RADIUS_SQ: float = CHARGE_HIT_RADIUS * CHARGE_HIT_RADIUS
const CHARGE_KNOCKBACK: float = 420.0
const ARMOR_LEVEL: int = 3
const ARMOR_LIGHT_DAMAGE_MULT: float = 0.25
const HEAVY_DAMAGE_THRESHOLD: float = 75.0

const COLOR_NORMAL := Color(0.45, 0.52, 0.42, 1.0)
const COLOR_CHARGE := Color(0.95, 0.35, 0.20, 1.0)

var armor_level: int = ARMOR_LEVEL
var is_charging: bool = false
var charge_timer: float = 0.0
var charge_cooldown: float = 0.0
var charge_direction: Vector2 = Vector2.RIGHT
var charge_speed: float = CHARGE_SPEED_TANK
var _character_sprite: CanvasItem = null


func _init() -> void:
	super._init()
	monster_id = "tank"
	armor_class = 3
	head_armor_class = 1
	back_armor_class = 1
	has_weak_back = true
	add_to_group("tanks")


func _ready() -> void:
	monster_id = "tank"
	super._ready()
	add_to_group("tanks")
	_character_sprite = get_node_or_null("VisualRoot/CharacterSprite") as CanvasItem
	_update_tank_visual()


func _apply_variant_stats(_variant: String) -> void:
	speed = BASE_SPEED_TANK * _difficulty_speed_mult
	max_health = BASE_HEALTH_TANK * _difficulty_hp_mult
	health = max_health
	attack_damage = BASE_DAMAGE_TANK * _difficulty_damage_mult
	charge_speed = CHARGE_SPEED_TANK * _difficulty_speed_mult
	attack_interval = 1.15
	attack_range = 44.0
	mass = 5.0
	score_value = 600
	_hit_stun_mult = 0.15
	armor_level = ARMOR_LEVEL
	_update_tank_visual()


func _update_tank_visual() -> void:
	if not is_instance_valid(_character_sprite):
		_character_sprite = get_node_or_null("VisualRoot/CharacterSprite") as CanvasItem
	if not _character_sprite:
		return
	_character_sprite.modulate = COLOR_CHARGE if is_charging else COLOR_NORMAL


func is_armor_pierced(amount: float, attacker: Node) -> bool:
	if amount >= HEAVY_DAMAGE_THRESHOLD:
		return true
	if attacker != null:
		var ap = attacker.get("armor_piercing")
		if ap != null and int(ap) >= armor_level:
			return true
		# Some damage sources are ordinary PlayerEntity/CreatureBase nodes.
		# Missing optional flags are null; never cast null to bool in Godot 4.
		var explosive=attacker.get("is_explosive")
		var fire=attacker.get("is_fire")
		if explosive!=null and bool(explosive):
			return true
		if fire!=null and bool(fire):
			return true
	return false


func take_damage(amount: float, attacker: Node = null, knockback_force: Vector2 = Vector2.ZERO, _source_type: String = "") -> void:
	if not _resolved_game_armor_hit and not is_dead and amount > 0.0 and not is_armor_pierced(amount, attacker):
		var reduced := amount * ARMOR_LIGHT_DAMAGE_MULT
		armor_deflected.emit(self, amount, reduced)
		super.take_damage(reduced, attacker, knockback_force * 0.25)
		return
	super.take_damage(amount, attacker, knockback_force)


func _find_nearest_living_player() -> Node2D:
	if not is_inside_tree():
		return null
	var tree := get_tree()
	if not tree:
		return null
	var best: Node2D = null
	var best_dist := INF
	for p in ZombieEntity.get_cached_players(tree):
		if not (p is Node2D):
			continue
		if p.get("is_dead") or SmokeCloudEffect.is_medical_covered(p):
			continue
		var d := global_position.distance_squared_to((p as Node2D).global_position)
		if d < best_dist:
			best_dist = d
			best = p as Node2D
	return best


func start_charge(dir: Vector2) -> void:
	if is_charging or is_dead or is_crawling():
		return
	var norm_dir := dir.normalized() if dir.length_squared() > 0.0001 else Vector2.RIGHT
	is_charging = true
	charge_timer = CHARGE_DURATION
	charge_direction = norm_dir
	facing_direction = norm_dir
	_update_tank_visual()
	charge_started.emit(self, charge_direction)
	queue_redraw()


func _end_charge() -> void:
	is_charging = false
	charge_timer = 0.0
	charge_cooldown = CHARGE_COOLDOWN
	velocity = Vector2.ZERO
	_update_tank_visual()
	queue_redraw()


func tick_charge(delta: float) -> void:
	if is_dead:
		return
	# A severed leg prevents a standing rush. A living tank continues the
	# ordinary crawl AI, and an interrupted rush returns to that gait.
	if is_crawling():
		if is_charging:_end_charge()
		return
	if charge_cooldown > 0.0:
		charge_cooldown = maxf(0.0, charge_cooldown - delta)

	if not is_charging:
		if charge_cooldown <= 0.0:
			var target: Node2D = current_target
			if not target or not is_instance_valid(target) or target.get("is_dead") or SmokeCloudEffect.is_medical_covered(target):
				target = _find_nearest_living_player()
			if target and is_instance_valid(target):
				var offset := target.global_position - global_position
				var dist_sq := offset.length_squared()
				if dist_sq >= CHARGE_TRIGGER_MIN_SQ and dist_sq <= CHARGE_TRIGGER_MAX_SQ:
					start_charge(offset)
		return

	charge_timer -= delta
	if is_inside_tree():
		var tree := get_tree()
		if tree:
			for p in ZombieEntity.get_cached_players(tree):
				if not (p is Node2D):
					continue
				if p.get("is_dead"):
					continue
				var n2 := p as Node2D
				if global_position.distance_squared_to(n2.global_position) <= CHARGE_HIT_RADIUS_SQ:
					var dmg := attack_damage * 1.25
					if n2.has_method("take_damage"):
						n2.take_damage(dmg, self, charge_direction * CHARGE_KNOCKBACK)
					charge_impact.emit(self, n2, dmg)
					_end_charge()
					return
		velocity = charge_direction * charge_speed * limb_mobility_mult() * terrain_mobility_mult() * get_status_speed_mult()
		move_and_slide()

	if charge_timer <= 0.0:
		_end_charge()


func _physics_process(delta: float) -> void:
	if is_emerging:
		super._physics_process(delta)
		return
	if has_signal_decoy() and not is_charging:
		super._physics_process(delta)
		return
	tick_charge(delta)
	if is_charging:
		queue_redraw()
		return
	super._physics_process(delta)


func _draw() -> void:
	if is_charging and not is_dead:
		draw_line(Vector2.ZERO, charge_direction * 64.0, Color(1.0, 0.25, 0.15, 0.85), 4.0)
