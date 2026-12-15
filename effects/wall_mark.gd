class_name WallMarkDecal
extends Node2D

const WALL_MARK_TEX: Texture2D = preload("res://assets/effects/wall_mark.png")

@export var fade_time: float = 15.0
var _age: float = 0.0


func _ready() -> void:
	top_level = true
	z_as_relative = false
	z_index = -1
	var spr := Sprite2D.new()
	spr.texture = WALL_MARK_TEX
	spr.centered = true
	spr.rotation = randf() * TAU
	add_child(spr)


func _process(delta: float) -> void:
	_age += delta
	if _age > fade_time:
		var fade_progress := (_age - fade_time) / 3.0
		modulate.a = clampf(1.0 - fade_progress, 0.0, 1.0)
		if fade_progress >= 1.0:
			queue_free()
