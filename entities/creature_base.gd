class_name CreatureBase
extends CharacterBody2D

signal health_changed(current_health: float, max_health: float)
signal damaged(amount: float, attacker: Node)
signal died(creature: CreatureBase)

@export var max_health: float = 100.0
@export var speed: float = 120.0
@export var acceleration: float = 1200.0
@export var friction: float = 1000.0

var health: float = 100.0
var is_dead: bool = false
var facing_direction: Vector2 = Vector2.RIGHT:
	set(val):
		if val.length_squared() > 0.001:
			facing_direction = val.normalized()
			_update_facing_visual()

# Knockback handling
var knockback_velocity: Vector2 = Vector2.ZERO
var knockback_decay: float = 800.0

@onready var collision_shape: CollisionShape2D = get_node_or_null("CollisionShape2D")
@onready var visual_root: Node2D = get_node_or_null("VisualRoot")
@onready var animation_hook: Node2D = get_node_or_null("VisualRoot/AnimationHook")


func _ready() -> void:
	# Top-down 2.5D movement: treat all surfaces as walls so move_and_slide never snags on floor/ceiling classification
	motion_mode = CharacterBody2D.MOTION_MODE_FLOATING
	health = max_health
	health_changed.emit(health, max_health)
	_update_facing_visual()


func _physics_process(delta: float) -> void:
	if is_dead:
		return

	# Handle knockback decay
	if knockback_velocity.length_squared() > 1.0:
		knockback_velocity = knockback_velocity.move_toward(Vector2.ZERO, knockback_decay * delta)
	else:
		knockback_velocity = Vector2.ZERO


func take_damage(amount: float, attacker: Node = null, knockback_force: Vector2 = Vector2.ZERO) -> void:
	if is_dead:
		return

	health = maxf(0.0, health - amount)
	health_changed.emit(health, max_health)
	damaged.emit(amount, attacker)

	if knockback_force != Vector2.ZERO:
		apply_knockback(knockback_force)

	_play_hit_effect()
	_spawn_blood_splat(knockback_force)

	if health <= 0.0:
		die()


func apply_knockback(force: Vector2) -> void:
	knockback_velocity += force


func heal(amount: float) -> void:
	if is_dead:
		return
	health = minf(max_health, health + amount)
	health_changed.emit(health, max_health)


func die() -> void:
	if is_dead:
		return
	is_dead = true
	health = 0.0
	velocity = Vector2.ZERO
	knockback_velocity = Vector2.ZERO
	
	if collision_shape:
		collision_shape.set_deferred("disabled", true)

	died.emit(self)
	_spawn_blood_pool()
	_play_death_animation()


func _update_facing_visual() -> void:
	if visual_root:
		visual_root.rotation = facing_direction.angle()


func _play_hit_effect() -> void:
	# Flash effect or animation hook
	if visual_root and visual_root.modulate != Color.RED:
		var prev_mod = visual_root.modulate
		visual_root.modulate = Color(1.5, 0.4, 0.4, 1.0)
		var tree = get_tree()
		if tree:
			var tween = tree.create_tween()
			if tween:
				tween.tween_property(visual_root, "modulate", prev_mod, 0.12)


func _play_death_animation() -> void:
	# Animation hook for death
	if visual_root:
		var tree = get_tree()
		if tree:
			var tween = tree.create_tween()
			if tween:
				tween.tween_property(visual_root, "modulate:a", 0.0, 0.5)
				tween.tween_callback(queue_free)
				return
	queue_free()


func _spawn_blood_splat(force_dir: Vector2 = Vector2.ZERO) -> void:
	if not is_inside_tree():
		return
	var splat_scene = load("res://effects/blood_splat.tscn")
	if not splat_scene:
		return
	var splat = splat_scene.instantiate()
	if not splat:
		return
	splat.global_position = global_position
	if splat.has_method("init_splat"):
		splat.init_splat(force_dir)
	var parent_node = get_parent()
	if parent_node:
		parent_node.add_child(splat)
	else:
		get_tree().root.add_child(splat)


func _spawn_blood_pool() -> void:
	if not is_inside_tree():
		return
	var pool_scene = load("res://effects/blood_pool.tscn")
	if not pool_scene:
		return
	var pool = pool_scene.instantiate()
	if not pool:
		return
	pool.global_position = global_position
	var parent_node = get_parent()
	if parent_node:
		parent_node.add_child(pool)
	else:
		get_tree().root.add_child(pool)
