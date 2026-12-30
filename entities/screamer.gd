class_name ScreamerEntity
extends ZombieEntity

## Screamer (Крикун) — special zombie unlocked at difficulty 5 (КАПИТАН).
## When it spots a living player within scream_detect_radius, it stops and
## screams for scream_duration seconds (red pulsing ring telegraph).
## If killed before the scream finishes, no reinforcement wave is summoned.

signal scream_started(screamer: Node2D)
signal scream_completed(screamer: Node2D, pos: Vector2)

const BASE_SPEED_SCREAMER: float = 19.0
const COLOR_IDLE := Color(1.0, 0.45, 0.55)
const COLOR_SCREAMING := Color(1.0, 0.2, 0.25)

@export var scream_detect_radius: float = 340.0
@export var scream_duration: float = 2.5
@export var scream_cooldown: float = 18.0

var scream_state: String = "idle" ## "idle", "screaming", "cooldown", "cancelled"
var scream_timer: float = 0.0
var screams_completed: int = 0
var _character_sprite: CanvasItem = null


func _init() -> void:
	super._init()
	monster_id = "screamer"
	armor_class = 0
	head_armor_class = 0
	add_to_group("screamers")


func _ready() -> void:
	monster_id = "screamer"
	super._ready()
	add_to_group("screamers")
	_character_sprite = get_node_or_null("VisualRoot/CharacterSprite") as CanvasItem
	_update_screamer_tint()


func _apply_variant_stats(_variant: String) -> void:
	speed = BASE_SPEED_SCREAMER * _difficulty_speed_mult
	max_health = 85.0 * _difficulty_hp_mult
	health = max_health
	attack_damage = 22.0 * _difficulty_damage_mult
	attack_interval = 0.85
	attack_range = 34.0
	mass = 0.9
	score_value = 200
	_hit_stun_mult = 1.0
	_update_screamer_tint()


func _update_screamer_tint() -> void:
	if not is_instance_valid(_character_sprite):
		_character_sprite = get_node_or_null("VisualRoot/CharacterSprite") as CanvasItem
	if _character_sprite:
		_character_sprite.modulate = COLOR_SCREAMING if scream_state == "screaming" else COLOR_IDLE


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


func tick_scream(delta: float) -> void:
	if is_dead:
		if scream_state == "screaming":
			scream_state = "cancelled"
			scream_timer = 0.0
			_update_screamer_tint()
			queue_redraw()
		return

	match scream_state:
		"idle":
			if not current_target or not is_instance_valid(current_target) or current_target.get("is_dead") or SmokeCloudEffect.is_medical_covered(current_target):
				current_target = _find_nearest_living_player()
			if current_target and is_instance_valid(current_target):
				if global_position.distance_squared_to(current_target.global_position) <= scream_detect_radius * scream_detect_radius:
					scream_state = "screaming"
					scream_timer = scream_duration
					_update_screamer_tint()
					play_action_sound("Creature.Screamer.Cast.wav",700,.82)
					scream_started.emit(self)
					queue_redraw()
		"screaming":
			scream_timer -= delta
			queue_redraw()
			if scream_timer <= 0.0:
				scream_state = "cooldown"
				scream_timer = scream_cooldown
				screams_completed += 1
				_update_screamer_tint()
				scream_completed.emit(self, global_position)
				queue_redraw()
		"cooldown":
			scream_timer -= delta
			if scream_timer <= 0.0:
				scream_state = "idle"
				scream_timer = 0.0


func _physics_process(delta: float) -> void:
	if is_emerging:
		super._physics_process(delta)
		return
	if has_signal_decoy() and scream_state!="screaming":
		super._physics_process(delta)
		return
	tick_scream(delta)
	if scream_state == "screaming" and not is_dead:
		velocity = Vector2.ZERO
		move_and_slide()
		return
	super._physics_process(delta)


func _draw() -> void:
	if scream_state == "screaming" and not is_dead:
		var progress := 1.0 - clampf(scream_timer / maxf(scream_duration, 0.01), 0.0, 1.0)
		var ring_r := 18.0 + progress * 72.0
		var alpha := 1.0 - progress * 0.55
		draw_arc(Vector2.ZERO, ring_r, 0.0, TAU, 32, Color(1.0, 0.2, 0.2, alpha), 3.0)
		draw_arc(Vector2.ZERO, 20.0 + fmod(progress * 3.0, 1.0) * 32.0, 0.0, TAU, 24, Color(1.0, 0.5, 0.2, 0.7), 2.0)


func die() -> void:
	if scream_state == "screaming":
		scream_state = "cancelled"
		scream_timer = 0.0
		_update_screamer_tint()
		queue_redraw()
	super.die()
