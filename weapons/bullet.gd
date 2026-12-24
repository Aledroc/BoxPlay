class_name BulletProjectile
extends "res://weapons/projectile_base.gd"

@export var trail_color: Color = Color(1.0, 0.9, 0.3, 0.8)


func _init() -> void:
	speed = 700.0
	localized_hits=true
	lifetime = 1.5


func _ready() -> void:
	super._ready()


func _spawn_hit_effect() -> void:
	super._spawn_hit_effect()


func _spawn_hit_wall_effect() -> void:
	super._spawn_hit_wall_effect()
