class_name AcidProjectile
extends "res://weapons/projectile_base.gd"
const ACID_ART:Texture2D=preload("res://assets/effects/acid_glob.svg")


func _init() -> void:
	speed = 220.0
	damage = 28.0
	lifetime = 2.0
	knockback_strength = 80.0


func _draw() -> void:
	if ACID_ART:
		draw_texture_rect(ACID_ART,Rect2(-7,-6,14,12),false)
		# Tiny directional acid streak: a cohesive projectile, not a dot.
		var back:=Vector2(-5.0,0.0)
		draw_colored_polygon(PackedVector2Array([back,back*1.6+Vector2(0,-1),back*2.1,back*1.6+Vector2(0,1)]),Color(.56,.75,.22,.6))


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
