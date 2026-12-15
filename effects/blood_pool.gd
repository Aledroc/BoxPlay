class_name BloodPoolEffect
extends Node2D

const BLOOD_POOL_TEX: Texture2D = preload("res://assets/effects/blood_pool.png")

@export var max_radius: float = 22.0
@export var grow_duration: float = 1.2
@export var persist_duration: float = 20.0
@export var fade_duration: float = 4.0
@export var blood_color: Color = Color(1.0, 1.0, 1.0, 0.9)

var current_radius: float = 2.0
var elapsed: float = 0.0
var is_fading: bool = false
var lobes: Array[Dictionary] = []
var _target_scale: float = 0.72
var _pool_rotation: float = 0.0
var _sprite: Sprite2D = null


func _ready() -> void:
	top_level = true
	z_as_relative = false
	z_index = -1 # Above Background (-2), beneath characters/barrels (0)
	_target_scale = clampf(max_radius / 28.0, 0.45, 1.4)
	_pool_rotation = randf() * TAU
	_setup_sprite()


func _setup_sprite() -> void:
	_sprite = Sprite2D.new()
	_sprite.texture = BLOOD_POOL_TEX
	_sprite.centered = true
	_sprite.rotation = _pool_rotation
	_sprite.modulate = blood_color
	_sprite.scale = Vector2(0.15 * _target_scale, 0.15 * _target_scale * 0.72)
	add_child(_sprite)


func _process(delta: float) -> void:
	elapsed += delta

	if elapsed <= grow_duration:
		var t: float = elapsed / maxf(grow_duration, 0.001)
		var ease_t: float = 1.0 - pow(1.0 - t, 3.0)
		current_radius = lerpf(2.0, max_radius, ease_t)
		var s: float = lerpf(0.15 * _target_scale, _target_scale, ease_t)
		if _sprite:
			_sprite.scale = Vector2(s, s * 0.72)
	elif elapsed <= grow_duration + persist_duration:
		current_radius = max_radius
		if _sprite:
			_sprite.scale = Vector2(_target_scale, _target_scale * 0.72)
	elif elapsed <= grow_duration + persist_duration + fade_duration:
		is_fading = true
		var fade_t: float = (elapsed - (grow_duration + persist_duration)) / maxf(fade_duration, 0.001)
		modulate.a = clampf(1.0 - fade_t, 0.0, 1.0)
	else:
		queue_free()
