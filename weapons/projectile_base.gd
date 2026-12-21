class_name ProjectileBase
extends Area2D

signal hit_target(target: Node2D, hit_pos: Vector2)
signal hit_wall(wall: Node2D, hit_pos: Vector2)

@export var speed: float = 600.0
@export var damage: float = 25.0
@export var lifetime: float = 1.5
@export var max_range: float = 0.0 # If > 0, expires after traveling max_range pixels
@export var knockback_strength: float = 240.0
@export var source_type: String = "bullet"
@export var penetration: int = 0
@export var damage_type: String = "ballistic"
@export var status_effect: String = ""

var direction: Vector2 = Vector2.RIGHT:
	set(val):
		if val.length_squared() > 0.001:
			direction = val.normalized()
			rotation = direction.angle()

var source_owner: Node2D = null
var current_lifetime: float = 0.0
var distance_traveled: float = 0.0
var has_hit: bool = false


func _ready() -> void:
	top_level = true
	body_entered.connect(_on_body_entered)
	area_entered.connect(_on_area_entered)
	rotation = direction.angle()


func _physics_process(delta: float) -> void:
	if has_hit:
		return

	var step_vec := direction * speed * delta
	if max_range > 0.0 and distance_traveled + step_vec.length() > max_range:
		var remaining := maxf(0.0, max_range - distance_traveled)
		step_vec = direction * remaining

	# Swept raycast so high-speed projectiles never tunnel through thin walls or enemies at 25 TPS
	if is_inside_tree() and get_world_2d() and get_world_2d().direct_space_state and step_vec.length_squared() > 0.001:
		var query := PhysicsRayQueryParameters2D.create(global_position, global_position + step_vec)
		query.collision_mask = collision_mask
		if source_owner is CollisionObject2D:
			query.exclude = [(source_owner as CollisionObject2D).get_rid()]
		var hit := get_world_2d().direct_space_state.intersect_ray(query)
		if not hit.is_empty():
			global_position = hit.position
			var col = hit.get("collider")
			if col is Node2D:
				_on_body_entered(col as Node2D)
				return

	global_position += step_vec
	distance_traveled += step_vec.length()

	if max_range > 0.0 and distance_traveled >= max_range:
		_expire()
		return

	current_lifetime += delta
	if current_lifetime >= lifetime:
		_expire()


func _on_body_entered(body: Node2D) -> void:
	if has_hit:
		return
	if body == source_owner:
		return
	if get_meta("is_visual_only", false):
		has_hit = true
		queue_free()
		return

	if body is CreatureBase:
		_apply_damage_to_target(body)
		return

	if body.has_method("take_damage"):
		_apply_damage_to_target(body)
		return

	_on_hit_wall(body)


func _on_area_entered(area: Area2D) -> void:
	if has_hit:
		return
	if area == source_owner or area.get_parent() == source_owner:
		return

	if area.has_method("take_damage"):
		_apply_damage_to_target(area)
	elif area.get_parent() and area.get_parent().has_method("take_damage"):
		_apply_damage_to_target(area.get_parent())


func _apply_damage_to_target(target: Node2D) -> void:
	has_hit = true
	# AS2 State_BulletHit: knockback scales with damage (~240 px/s minimum)
	var kb_mag := maxf(knockback_strength, maxf(damage * 4.0, 240.0))
	var kb = direction * kb_mag
	if target.has_method("take_damage"):
		if target is CreatureBase and (penetration > 0 or not status_effect.is_empty() or damage_type != "ballistic"):
			var hit_info: Dictionary = DamageSystem.make_hit(
				damage,
				penetration,
				StringName(damage_type),
				source_owner,
				DamageSystem.ZONE_BODY,
				direction,
				kb,
				false,
				StringName(status_effect)
			)
			(target as CreatureBase).take_damage_info(hit_info)
		elif target is CreatureBase:
			target.take_damage(damage, source_owner, kb, source_type)
		else:
			target.take_damage(damage, source_owner, kb)

	hit_target.emit(target, global_position)
	_spawn_hit_effect()
	queue_free()


func _on_hit_wall(wall: Node2D) -> void:
	has_hit = true
	hit_wall.emit(wall, global_position)
	_spawn_hit_wall_effect()
	queue_free()


func _spawn_hit_effect() -> void:
	pass


func _spawn_hit_wall_effect() -> void:
	if is_inside_tree() and has_node("/root/SoundManager"):
		var sm = get_node("/root/SoundManager")
		var hit_snds = [
			"Shot.HitWall.1.wav",
			"Shot.HitWall.2.wav",
			"Shot.HitWall.3.wav"
		]
		sm.play_sound(hit_snds[randi() % hit_snds.size()], 0.5)


func _expire() -> void:
	queue_free()
