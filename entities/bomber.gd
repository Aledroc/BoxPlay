class_name BomberEntity
extends ZombieEntity

## Bomber (Подрывник) — volatile monster unlocked at difficulty 7 (ПОДПОЛКОВНИК).
## Sprints toward players and detonates with AoE damage and knockback either
## after a short fuse when close, or immediately upon death.

signal fuse_started(bomber: Node2D)
signal detonated(bomber: Node2D, pos: Vector2, hit_targets: Array)

const BASE_SPEED_BOMBER: float = 42.0
const BASE_HEALTH_BOMBER: float = 120.0
const BASE_EXPLOSION_DAMAGE: float = 65.0
const EXPLOSION_RADIUS: float = 110.0
const DETONATE_TRIGGER_RADIUS: float = 48.0
const FUSE_DURATION: float = 0.55
const KNOCKBACK_FORCE: float = 280.0

const EXPLOSION_FX_SCENE: PackedScene = preload("res://effects/explosion_fx.tscn")

const COLOR_NORMAL := Color(0.88, 0.42, 0.18, 1.0)
const COLOR_FUSE := Color(1.0, 0.85, 0.25, 1.0)
const TARGET_GROUPS: Array[String] = ["players", "enemies", "zombies"]

var fuse_active: bool = false
var fuse_timer: float = 0.0
var has_detonated: bool = false
var explosion_damage: float = BASE_EXPLOSION_DAMAGE
var _character_sprite: CanvasItem = null


func _init() -> void:
	super._init()
	monster_id = "bomber"
	armor_class = 2
	head_armor_class = 1 # retain the specialist game armor grade
	has_glowing_blisters = true
	add_to_group("bombers")


func _ready() -> void:
	monster_id = "bomber"
	super._ready()
	add_to_group("bombers")
	_character_sprite = get_node_or_null("VisualRoot/CharacterSprite") as CanvasItem
	if not blister_exploded.is_connected(_on_blister_exploded):
		blister_exploded.connect(_on_blister_exploded)
	_update_bomber_visual()


func _on_blister_exploded(_attacker: Node, _pos: Vector2) -> void:
	if not has_detonated:
		detonate()


func _apply_variant_stats(_variant: String) -> void:
	speed = BASE_SPEED_BOMBER * _difficulty_speed_mult
	max_health = BASE_HEALTH_BOMBER * _difficulty_hp_mult
	health = max_health
	attack_damage = 20.0 * _difficulty_damage_mult
	explosion_damage = BASE_EXPLOSION_DAMAGE * _difficulty_damage_mult
	attack_interval = 1.0
	attack_range = 36.0
	mass = 0.95
	score_value = 300
	_hit_stun_mult = 0.75
	_update_bomber_visual()


func _update_bomber_visual() -> void:
	if not is_instance_valid(_character_sprite):
		_character_sprite = get_node_or_null("VisualRoot/CharacterSprite") as CanvasItem
	if not _character_sprite:
		return
	if fuse_active:
		var blink := int(floor(fuse_timer * 14.0)) % 2 == 0
		_character_sprite.modulate = COLOR_FUSE if blink else COLOR_NORMAL
	else:
		_character_sprite.modulate = COLOR_NORMAL


func _find_nearest_living_player() -> Node2D:
	if not is_inside_tree():
		return null
	var tree := get_tree()
	if not tree:
		return null
	var best: Node2D = null
	var best_dist_sq := INF
	for p in ZombieEntity.get_cached_players(tree):
		if not (p is Node2D):
			continue
		if p.get("is_dead") or SmokeCloudEffect.is_medical_covered(p):
			continue
		var d_sq := global_position.distance_squared_to((p as Node2D).global_position)
		if d_sq < best_dist_sq:
			best_dist_sq = d_sq
			best = p as Node2D
	return best


func start_fuse() -> void:
	if fuse_active or has_detonated:
		return
	fuse_active = true
	fuse_timer = FUSE_DURATION
	_update_bomber_visual()
	fuse_started.emit(self)
	queue_redraw()


func tick_fuse(delta: float) -> void:
	if has_detonated or is_dead:
		return
	if not fuse_active:
		var target: Node2D = current_target
		if not target or not is_instance_valid(target) or target.get("is_dead") or SmokeCloudEffect.is_medical_covered(target):
			target = _find_nearest_living_player()
		if target and is_instance_valid(target):
			if global_position.distance_squared_to(target.global_position) <= DETONATE_TRIGGER_RADIUS * DETONATE_TRIGGER_RADIUS:
				start_fuse()
	else:
		fuse_timer -= delta
		_update_bomber_visual()
		queue_redraw()
		if fuse_timer <= 0.0:
			detonate()


func detonate() -> Array:
	if has_detonated:
		return []
	has_detonated = true
	fuse_active = false
	var hit_targets: Array = []

	if is_inside_tree():
		var tree := get_tree()
		if tree:
			var seen: Dictionary = {}
			for g in TARGET_GROUPS:
				for node in tree.get_nodes_in_group(g):
					if node == self or not (node is Node2D):
						continue
					var iid := node.get_instance_id()
					if seen.has(iid):
						continue
					seen[iid] = true
					if node.get("is_dead"):
						continue
					if not node.has_method("take_damage"):
						continue
					var n2 := node as Node2D
					var offset := n2.global_position - global_position
					var dist_sq := offset.length_squared()
					if dist_sq <= EXPLOSION_RADIUS * EXPLOSION_RADIUS:
						var dist := sqrt(dist_sq)
						var falloff := clampf(1.0 - (dist / EXPLOSION_RADIUS) * 0.5, 0.4, 1.0)
						var dir := offset.normalized() if dist > 0.001 else Vector2.RIGHT
						n2.take_damage(explosion_damage * falloff, self, dir * KNOCKBACK_FORCE * falloff)
						hit_targets.append(n2)

		var parent := get_parent()
		if parent and EXPLOSION_FX_SCENE:
			var fx := EXPLOSION_FX_SCENE.instantiate()
			if fx is Node2D:
				(fx as Node2D).global_position = global_position
			parent.add_child(fx)

	queue_redraw()
	detonated.emit(self, global_position, hit_targets)

	if not is_dead:
		super.take_damage(max_health * 10.0, self, Vector2.ZERO)

	return hit_targets


func take_damage(amount: float, attacker: Node = null, knockback_force: Vector2 = Vector2.ZERO, _source_type: String = "") -> void:
	var was_dead := is_dead
	super.take_damage(amount, attacker, knockback_force)
	if not was_dead and is_dead and not has_detonated:
		detonate()


func _physics_process(delta: float) -> void:
	if is_emerging:
		super._physics_process(delta)
		return
	if has_signal_decoy() and not fuse_active:
		super._physics_process(delta)
		return
	tick_fuse(delta)
	if has_detonated:
		return
	super._physics_process(delta)


func _draw() -> void:
	if fuse_active and not has_detonated:
		var pulse := 0.22 + 0.16 * absf(sin(fuse_timer * 18.0))
		draw_circle(Vector2.ZERO, EXPLOSION_RADIUS, Color(1.0, 0.30, 0.08, pulse))
		draw_arc(Vector2.ZERO, EXPLOSION_RADIUS, 0.0, TAU, 32, Color(1.0, 0.65, 0.15, 0.85), 2.5)
