class_name BloodSpotDecal
extends Node2D

const BLOOD_SPLAT_TEX: Texture2D = preload("res://assets/effects/blood_splat.png")

@export var spot_size: float = 3.0
@export var spot_color: Color = Color(0.75, 0.05, 0.05, 0.8)
@export var fade_time: float = 18.0
@export var use_splat_sprite: bool = false
@export var decal_scale: float = 0.65
@export var decal_rotation: float = 0.0

var age: float = 0.0
const MAX_BLOOD_DECALS:=220


func _ready() -> void:
	top_level = true
	z_as_relative = false
	z_index = -1 # Above Background (-2), beneath characters/barrels (0)
	add_to_group("blood_spot_decals")
	var spots:=get_tree().get_nodes_in_group("blood_spot_decals")
	if spots.size()>MAX_BLOOD_DECALS:
		for old in spots:
			if old!=self and not old.is_queued_for_deletion():
				old.queue_free()
				break
	if use_splat_sprite:
		var spr := Sprite2D.new()
		spr.texture = BLOOD_SPLAT_TEX
		spr.centered = true
		spr.rotation = decal_rotation
		# AS2 CMap_Decal.Draw_BloodSplat uses pGlobalScale = (1.0, 0.6)
		spr.scale = Vector2(decal_scale, decal_scale * 0.6)
		spr.modulate = Color(1.0, 1.0, 1.0, spot_color.a)
		add_child(spr)
	else:
		queue_redraw()
	if fade_time > 0.0:
		set_process(false)
		get_tree().create_timer(fade_time).timeout.connect(_begin_fade)


func _begin_fade() -> void:
	age = fade_time
	set_process(true)


func _process(delta: float) -> void:
	age += delta
	if age > fade_time:
		var fade_progress := (age - fade_time) / 3.0
		modulate.a = clampf(1.0 - fade_progress, 0.0, 1.0)
		if fade_progress >= 1.0:
			queue_free()


func _draw() -> void:
	if not use_splat_sprite:
		var points:=PackedVector2Array([Vector2(-.8,-.25),Vector2(-.35,-.84),Vector2(.42,-.75),Vector2(.87,-.15),Vector2(.59,.62),Vector2(-.11,.88),Vector2(-.85,.40)])
		for i in points.size():points[i]*=spot_size
		draw_colored_polygon(points,spot_color)
