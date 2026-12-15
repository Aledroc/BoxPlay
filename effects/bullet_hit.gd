class_name BulletHitEffect
extends Node2D

const BULLET_HIT_TEX: Texture2D = preload("res://assets/effects/bullet_hit.png")

@export var duration: float = 0.22
var _elapsed: float = 0.0
var _sprite: Sprite2D = null


func _ready() -> void:
	top_level = true
	z_as_relative = false
	z_index = 6
	_sprite = Sprite2D.new()
	_sprite.texture = BULLET_HIT_TEX
	_sprite.centered = false
	# SWF bounds: x=[-8.3, 8.3], y=[-23.8, 3.6] -> origin near bottom-center
	_sprite.offset = Vector2(-11.5, -27.0)
	add_child(_sprite)


func _process(delta: float) -> void:
	_elapsed += delta
	var t := clampf(_elapsed / maxf(duration, 0.001), 0.0, 1.0)
	if _sprite:
		_sprite.position.y = -8.0 * t
		_sprite.scale = Vector2.ONE * lerpf(0.8, 1.35, t)
		_sprite.modulate.a = 1.0 - t
	if t >= 1.0:
		queue_free()
