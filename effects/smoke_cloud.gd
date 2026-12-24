class_name SmokeCloudEffect
extends Node2D

const SMOKE_CLOUD_TEX: Texture2D = preload("res://assets/effects/smoke_cloud.png")

@export var duration: float = 0.48
@export var start_scale: float = 0.5
@export var end_scale: float = 1.1
var hold_fraction:float=0.0
var visual_replica:=false
var _elapsed: float = 0.0
var _sprite: Sprite2D = null


func _ready() -> void:
	top_level = true
	z_as_relative = false
	z_index = 6
	_sprite = Sprite2D.new()
	_sprite.texture = SMOKE_CLOUD_TEX
	_sprite.centered = true
	_sprite.scale = Vector2.ONE * start_scale
	_sprite.rotation = randf() * TAU
	add_child(_sprite)


func _process(delta: float) -> void:
	_elapsed += delta
	var t := clampf(_elapsed / maxf(duration, 0.001), 0.0, 1.0)
	if _sprite:
		_sprite.scale=Vector2.ONE*lerpf(start_scale,end_scale,minf(1.0,t*3.0) if hold_fraction>0.0 else t)
		_sprite.position.y=-12.0*t
		_sprite.modulate.a=1.0-smoothstep(hold_fraction,1.0,t) if hold_fraction>0.0 else 1.0-t
	if t >= 1.0 and not visual_replica:
		queue_free()


func network_visual_state()->PackedFloat32Array:
	return PackedFloat32Array([duration,start_scale,end_scale,hold_fraction,_elapsed,_sprite.rotation if is_instance_valid(_sprite) else 0.])

func apply_network_presentation(state:PackedFloat32Array)->void:
	if not visual_replica or state.size()!=6:return
	_elapsed=maxf(0.,state[4])
	if is_instance_valid(_sprite):_sprite.rotation=state[5]
