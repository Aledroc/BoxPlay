class_name BulletProjectile
extends "res://weapons/projectile_base.gd"

@export var trail_color: Color = Color(1.0, 0.9, 0.3, 0.8)


func _init() -> void:
	speed = 700.0
	localized_hits=true
	lifetime = 1.5


func _ready() -> void:
	super._ready()
	if projectile_visual_id=="crossbow":
		var art:=load("res://assets/sprites/weapons/bolt_projectile.svg") as Texture2D
		var spr:=get_node_or_null("Visual") as Sprite2D
		# The bullet scene mounts its authored sprite as Visual, not VisualRoot.
		if not spr:spr=get_node_or_null("VisualRoot/Sprite2D") as Sprite2D
		if art and spr:spr.texture=art;spr.scale=Vector2.ONE*.105


func _spawn_hit_effect() -> void:
	super._spawn_hit_effect()


func _spawn_hit_wall_effect() -> void:
	super._spawn_hit_wall_effect()
