class_name AcidProjectile
extends "res://weapons/projectile_base.gd"


func _init() -> void:
	speed = 220.0
	damage = 28.0
	lifetime = 2.0
	knockback_strength = 80.0


func _draw() -> void:
	draw_circle(Vector2.ZERO, 6.5, Color(0.18, 0.45, 0.12, 0.95))
	draw_circle(Vector2.ZERO, 4.8, Color(0.55, 0.98, 0.25, 1.0))
	draw_circle(Vector2.ZERO, 2.0, Color(0.88, 1.0, 0.65, 1.0))


func _apply_damage_to_target(target: Node2D) -> void:
	has_hit = true
	if target.has_method("take_damage"):
		target.take_damage(damage, source_owner, direction * knockback_strength)
	hit_target.emit(target, global_position)
	queue_free()
