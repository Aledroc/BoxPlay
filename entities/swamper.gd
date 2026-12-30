class_name SwamperEntity
extends ZombieEntity

## Swamper (Болотник) — ambush monster unlocked at difficulty 7 (ПОДПОЛКОВНИК).
## Immune to quicksand, can lurk submerged until a player approaches, grabs/stuns
## targets, and takes bonus damage from fire.

signal emerged(swamper: Node2D)
signal grabbed_target(swamper: Node2D, target: Node2D)

const BASE_SPEED_SWAMPER: float = 24.0
const FIRE_DAMAGE_MULT: float = 1.75
const GRAB_STUN_DURATION: float = 0.45
const COLOR_EMERGED := Color(0.32, 0.58, 0.34, 1.0)
const COLOR_SUBMERGED := Color(0.20, 0.38, 0.24, 0.42)

@export var ambush_radius: float = 175.0

var submerged: bool = false
var grabs_landed: int = 0
var _character_sprite: CanvasItem = null


func _init() -> void:
	super._init()
	monster_id = "swamper"
	emerge_duration=1.48
	armor_class = 0
	head_armor_class = 1 # retain the specialist game armor grade
	back_armor_class = 3
	has_weak_back = false
	add_to_group("swampers")


func _ready() -> void:
	monster_id = "swamper"
	super._ready()
	add_to_group("swampers")
	_character_sprite = get_node_or_null("VisualRoot/CharacterSprite") as CanvasItem
	_update_swamper_visual()


func _apply_variant_stats(_variant: String) -> void:
	speed = BASE_SPEED_SWAMPER * _difficulty_speed_mult
	max_health = 160.0 * _difficulty_hp_mult
	health = max_health
	attack_damage = 28.0 * _difficulty_damage_mult
	attack_interval = 1.1
	attack_range = 38.0
	mass = 1.35
	score_value = 280
	_hit_stun_mult = 0.85
	_update_swamper_visual()


func _update_swamper_visual() -> void:
	if not is_instance_valid(_character_sprite):
		_character_sprite = get_node_or_null("VisualRoot/CharacterSprite") as CanvasItem
	if _character_sprite:
		_character_sprite.modulate = COLOR_SUBMERGED if submerged else COLOR_EMERGED


func set_submerged(value: bool) -> void:
	if submerged == value:
		return
	submerged = value
	_update_swamper_visual()
	queue_redraw()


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


func tick_ambush(_delta: float) -> void:
	if not submerged or is_dead:
		return
	var target: Node2D = current_target
	if not target or not is_instance_valid(target) or target.get("is_dead") or SmokeCloudEffect.is_medical_covered(target):
		target = _find_nearest_living_player()
	if target and is_instance_valid(target):
		if global_position.distance_squared_to(target.global_position) <= ambush_radius * ambush_radius:
			submerged = false
			current_target = target
			_update_swamper_visual()
			queue_redraw()
			emerged.emit(self)


func apply_grab(target: Node2D) -> void:
	if not target or not is_instance_valid(target):
		return
	if target.get("is_dead"):
		return
	if target.has_method("apply_stun"):
		target.apply_stun(GRAB_STUN_DURATION)
	grabs_landed += 1
	grabbed_target.emit(self, target)


func is_fire_attacker(attacker: Node) -> bool:
	if attacker == null:
		return false
	if attacker.is_in_group("fire"):
		return true
	var n := attacker.name.to_lower()
	return n.contains("fire") or n.contains("flame") or n.contains("napalm") or n.contains("molotov")


func take_damage(amount: float, attacker: Node = null, knockback_force: Vector2 = Vector2.ZERO, _source_type: String = "") -> void:
	if is_fire_attacker(attacker):
		amount *= FIRE_DAMAGE_MULT
	if submerged:
		set_submerged(false)
		emerged.emit(self)
	super.take_damage(amount, attacker, knockback_force)


func _physics_process(delta: float) -> void:
	hazard_speed_mult = 1.0
	tick_ambush(delta)
	if submerged and not is_dead:
		velocity = Vector2.ZERO
		move_and_slide()
		return
	super._physics_process(delta)


func _draw() -> void:
	if submerged and not is_dead:
		draw_arc(Vector2.ZERO, 16.0, 0.0, TAU, 20, Color(0.28, 0.56, 0.34, 0.65), 2.0)
		draw_arc(Vector2(6.0, -5.0), 4.0, 0.0, TAU, 10, Color(0.45, 0.78, 0.50, 0.55), 1.5)
