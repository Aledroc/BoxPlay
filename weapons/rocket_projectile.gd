class_name RocketProjectile
extends Area2D

const ExplosionHelper = preload("res://weapons/explosion_helper.gd")
const ROCKET_SMOKE_SCENE: PackedScene = preload("res://effects/rocket_smoke.tscn")

signal exploded(rocket: RocketProjectile, pos: Vector2)

# AS2 CThing_Shot_Rocket.as: initial delta = 0.5 cells/tick (400 px/s), * 1.1 per tick at 25 FPS
@export var speed: float = 400.0
@export var damage: float = 250.0
@export var explosion_radius: float = 88.0 # AS2 2 + (250-100)*0.005 = 2.75 cells = 88 px
@export var lifetime: float = 3.0

var direction: Vector2 = Vector2.RIGHT:
	set(val):
		if val.length_squared() > 0.001:
			direction = val.normalized()
			rotation = direction.angle()

var current_lifetime: float = 0.0
var is_exploded: bool = false
var source_owner: Node2D = null
var smoke_effect: Node2D = null
var _flight_light:LocalLight
var bigger_bang: int = 0
var cluster_explode: int = 0
var configured_radius:=0.0
var game_effect_context:Dictionary={}
var _ray_query: PhysicsRayQueryParameters2D = PhysicsRayQueryParameters2D.new()
var _excluded_rids: Array[RID] = []

@onready var collision_shape: CollisionShape2D = get_node_or_null("CollisionShape2D")
@onready var visual_root: Node2D = get_node_or_null("VisualRoot")


func _ready() -> void:
	top_level = true
	rotation = direction.angle()
	explosion_radius=configured_radius if configured_radius>0 else ExplosionHelper.compute_radius(damage)
	body_entered.connect(_on_body_entered)
	area_entered.connect(_on_area_entered)
	_attach_smoke_trail()
	_flight_light=LocalLight.attach(self,Color(1.0,.55,.24),58.0,.58)
	if _flight_light:_flight_light.position=Vector2(-12,0)


func _physics_process(delta: float) -> void:
	if is_exploded:
		return

	# AS2 CThing_Shot_Rocket: mDelta.ScaleN(1.1) per tick at 25 FPS
	speed *= pow(1.1, delta * 25.0)
	var step_vec := direction * speed * delta

	var world_2d := get_world_2d() if is_inside_tree() else null
	var space := world_2d.direct_space_state if world_2d else null
	if space and step_vec.length_squared() > 0.001:
		_ray_query.from = global_position
		_ray_query.to = global_position + step_vec
		_ray_query.collision_mask = collision_mask
		_excluded_rids.clear()
		if is_instance_valid(source_owner) and source_owner is CollisionObject2D:
			_excluded_rids.append((source_owner as CollisionObject2D).get_rid())
		_ray_query.exclude = _excluded_rids
		var hit := space.intersect_ray(_ray_query)
		if not hit.is_empty():
			global_position = hit.position
			explode()
			return

	global_position += step_vec

	if smoke_effect and is_instance_valid(smoke_effect):
		smoke_effect.global_position = global_position - direction * 12.0

	if _flight_light:_flight_light.energy=.55+sin(current_lifetime*29.0)*.12
	current_lifetime += delta
	if current_lifetime >= lifetime:
		explode()


func _on_body_entered(body: Node2D) -> void:
	if is_exploded or body == source_owner:
		return
	explode()


func _on_area_entered(area: Area2D) -> void:
	if is_exploded or area == source_owner or (area.get_parent() and area.get_parent() == source_owner):
		return
	explode()


func explode() -> void:
	if is_exploded:
		return
	is_exploded = true

	if collision_shape:
		collision_shape.set_deferred("disabled", true)

	exploded.emit(self, global_position)
	if smoke_effect and is_instance_valid(smoke_effect):
		if smoke_effect.has_method("stop_emitting"):
			smoke_effect.stop_emitting()

	explosion_radius=configured_radius if configured_radius>0 else ExplosionHelper.compute_radius(damage)
	ExplosionHelper.detonate(
		self,
		global_position,
		damage,
		explosion_radius,
		source_owner,
		bigger_bang,
		cluster_explode,
		true,
		game_effect_context
	)

	queue_free()


func _attach_smoke_trail() -> void:
	if not ROCKET_SMOKE_SCENE:
		return
	smoke_effect = ROCKET_SMOKE_SCENE.instantiate()
	if not smoke_effect:
		return
	smoke_effect.global_position = global_position
	var parent_node = get_parent()
	if parent_node:
		parent_node.call_deferred("add_child", smoke_effect)
	elif is_inside_tree():
		get_tree().root.call_deferred("add_child", smoke_effect)
