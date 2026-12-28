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
var _rim:=PackedVector2Array()
const MAX_BLOOD_DECALS:=32


func _ready() -> void:
	top_level = true
	z_as_relative = false
	z_index=BloodPoolEffect.GROUND_Z
	z_as_relative=false
	physics_interpolation_mode=Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_to_group("blood_spot_decals")
	var spots:=get_tree().get_nodes_in_group("blood_spot_decals")
	var excess:=spots.size()-MAX_BLOOD_DECALS
	for old in spots:
		if excess<=0:break
		if old!=self and is_instance_valid(old) and not old.is_queued_for_deletion():
			old.queue_free()
			excess-=1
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
		var sides:=randi_range(5,10)
		var tilt:=randf_range(-.6,.6)
		var aspect:=randf_range(.59,1.5)
		for i in sides:
			var a:=TAU*(i+randf_range(-.18,.18))/sides
			var p:=Vector2.from_angle(a)*Vector2(aspect,1.)
			_rim.append(p.rotated(tilt)*spot_size*randf_range(.55,1.23))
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
		var points:=_rim
		draw_colored_polygon(points,Color(.16,.046,.032,spot_color.a))
		draw_colored_polygon(Transform2D.IDENTITY.scaled(Vector2(.78,.68))*points,Color(.56,.092,.057,spot_color.a))
		if spot_size>1.8:draw_line(points[1]*.54,points[2]*.49,Color(.93,.46,.25,.78),.34)
