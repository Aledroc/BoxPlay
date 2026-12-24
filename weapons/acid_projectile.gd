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
	_react_vegetation()
	if target.has_method("take_damage"):
		target.take_damage(damage, source_owner, direction * knockback_strength)
	hit_target.emit(target, global_position)
	queue_free()


func _react_vegetation()->void:
	if not is_inside_tree() or get_meta("is_visual_only",false):
		return
	var room:=get_tree().get_first_node_in_group("environment_reactive_room")
	if room:
		room.call_deferred("react_vegetation",global_position,48.0,"poison")
func _spawn_hit_wall_effect()->void:
	_react_vegetation()
func _expire()->void:
	_react_vegetation()
	super._expire()
