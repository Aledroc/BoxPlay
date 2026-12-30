class_name SpitterEntity
extends ZombieEntity

## Spitter (Плевун) — ranged zombie unlocked at difficulty 5 (КАПИТАН).
## Keeps distance from players and spits acid projectiles after a short windup.

signal acid_spat(spitter: Node2D, projectile: Node2D, direction: Vector2)

const ACID_PROJECTILE_SCENE: PackedScene = preload("res://weapons/acid_projectile.tscn")
const BASE_SPEED_SPITTER: float = 20.0
const COLOR_IDLE := Color(0.55, 1.0, 0.45)
const COLOR_WINDUP := Color(0.75, 1.0, 0.2)

@export var spit_range: float = 320.0
@export var preferred_min_range: float = 170.0
@export var spit_cooldown: float = 2.6
@export var spit_windup: float = 0.45

var spit_state: String = "idle" ## "idle", "windup", "cooldown", "cancelled"
var spit_timer: float = 0.0
var spits_fired: int = 0
var _character_sprite: CanvasItem = null


func _init() -> void:
	super._init()
	monster_id = "spitter"
	armor_class = 1
	head_armor_class = 1 # retain the specialist game armor grade
	add_to_group("spitters")


func _ready() -> void:
	monster_id = "spitter"
	super._ready()
	add_to_group("spitters")
	_character_sprite = get_node_or_null("VisualRoot/CharacterSprite") as CanvasItem
	_update_spitter_tint()


func _apply_variant_stats(_variant: String) -> void:
	speed = BASE_SPEED_SPITTER * _difficulty_speed_mult
	max_health = 85.0 * _difficulty_hp_mult
	health = max_health
	attack_damage = 18.0 * _difficulty_damage_mult
	attack_interval = 1.0
	attack_range = 32.0
	mass = 0.9
	score_value = 220
	_hit_stun_mult = 1.0
	_update_spitter_tint()


func _update_spitter_tint() -> void:
	if not is_instance_valid(_character_sprite):
		_character_sprite = get_node_or_null("VisualRoot/CharacterSprite") as CanvasItem
	if _character_sprite:
		_character_sprite.modulate = COLOR_WINDUP if spit_state == "windup" else COLOR_IDLE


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


func _fire_acid(dir: Vector2) -> Node2D:
	var norm_dir := dir.normalized()
	if norm_dir.length_squared() < 0.001:
		norm_dir = Vector2.RIGHT
	var proj := ACID_PROJECTILE_SCENE.instantiate() as AcidProjectile
	if not proj:
		return null
	proj.direction = norm_dir
	proj.damage = attack_damage
	proj.source_owner = self
	proj.global_position = global_position + norm_dir * 14.0
	if is_inside_tree() and get_parent() != null:
		get_parent().add_child(proj)
	play_action_sound("Creature.Spitter.Cast.wav",520,.73)
	acid_spat.emit(self, proj, norm_dir)
	return proj


func tick_spit(delta: float) -> void:
	if is_dead:
		if spit_state == "windup":
			spit_state = "cancelled"
			spit_timer = 0.0
			_update_spitter_tint()
			queue_redraw()
		return

	match spit_state:
		"idle":
			if not current_target or not is_instance_valid(current_target) or current_target.get("is_dead") or SmokeCloudEffect.is_medical_covered(current_target):
				current_target = _find_nearest_living_player()
			if current_target and is_instance_valid(current_target):
				if global_position.distance_squared_to(current_target.global_position) <= spit_range * spit_range:
					spit_state = "windup"
					spit_timer = spit_windup
					_update_spitter_tint()
					queue_redraw()
		"windup":
			spit_timer -= delta
			queue_redraw()
			if spit_timer <= 0.0:
				var dir := Vector2.RIGHT
				if current_target and is_instance_valid(current_target):
					dir = (current_target.global_position - global_position)
				_fire_acid(dir)
				if visual_root and "_attack_anim_timer" in visual_root:
					visual_root.set("_attack_anim_timer",.40)
				spits_fired += 1
				spit_state = "cooldown"
				spit_timer = spit_cooldown
				_update_spitter_tint()
				queue_redraw()
		"cooldown":
			spit_timer -= delta
			if spit_timer <= 0.0:
				spit_state = "idle"
				spit_timer = 0.0


func _physics_process(delta: float) -> void:
	if is_emerging:
		super._physics_process(delta)
		return
	if has_signal_decoy() and spit_state!="windup":
		super._physics_process(delta)
		return
	tick_spit(delta)
	if is_dead:
		super._physics_process(delta)
		return
	if spit_state == "windup":
		velocity = Vector2.ZERO
		move_and_slide()
		return
	if current_target and is_instance_valid(current_target) and not current_target.get("is_dead"):
		var dist_sq := global_position.distance_squared_to(current_target.global_position)
		if dist_sq < preferred_min_range * preferred_min_range:
			velocity = (global_position - current_target.global_position).normalized() * speed * 0.85 * limb_mobility_mult() * terrain_mobility_mult() * get_status_speed_mult()
			move_and_slide()
			return
		if dist_sq <= spit_range * spit_range:
			velocity = Vector2.ZERO
			move_and_slide()
			return
	super._physics_process(delta)


func _draw() -> void:
	if spit_state == "windup" and not is_dead:
		var progress := 1.0 - clampf(spit_timer / maxf(spit_windup, 0.01), 0.0, 1.0)
		var ring_r := 14.0 + progress * 24.0
		var alpha := 1.0 - progress * 0.45
		draw_arc(Vector2.ZERO, ring_r, 0.0, TAU, 24, Color(0.55, 1.0, 0.25, alpha), 2.5)


func die() -> void:
	if spit_state == "windup":
		spit_state = "cancelled"
		spit_timer = 0.0
		_update_spitter_tint()
		queue_redraw()
	super.die()
