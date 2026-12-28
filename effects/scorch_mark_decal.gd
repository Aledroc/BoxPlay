class_name ScorchMarkDecal
extends Node2D

const SCORCH_MARK_TEX: Texture2D = preload("res://assets/effects/scorch_mark.png")
const MAX_SCORCH_DECALS := 36
const ACTIVE_SCORCH_GROUP := "active_scorch_decals"

@export var mark_radius: float = 36.0
@export var scorch_color: Color = Color(1.0, 1.0, 1.0, 1.0)
@export var fade_time: float = 25.0

var age: float = 0.0


func _ready() -> void:
	top_level = true
	z_as_relative = false
	z_index = -1 # Above Background (-2), beneath characters/barrels (0)
	_register_decal()
	_setup_sprites()
	set_process(false)
	var tw := create_tween()
	tw.tween_interval(fade_time)
	tw.tween_property(self, "modulate:a", 0.0, 4.0)
	tw.tween_callback(queue_free)


func _exit_tree() -> void:
	pass


func _register_decal() -> void:
	add_to_group(ACTIVE_SCORCH_GROUP)
	if not is_inside_tree():
		return
	var decals := get_tree().get_nodes_in_group(ACTIVE_SCORCH_GROUP)
	var live_count := 0
	for d in decals:
		if is_instance_valid(d) and not d.is_queued_for_deletion():
			live_count += 1
	if live_count <= MAX_SCORCH_DECALS:
		return
	var to_evict := live_count - MAX_SCORCH_DECALS
	for d in decals:
		if to_evict <= 0:
			break
		if d != self and is_instance_valid(d) and not d.is_queued_for_deletion():
			d.queue_free()
			to_evict -= 1


func _setup_sprites() -> void:
	# Original scorch_mark.png has soft alpha (~14% max), so layer 2 passes with 120-deg offset
	# and AS2 CMap_Decal pGlobalScale.y = 0.6 so the scorch mark reads clearly on the floor.
	var base_scale := clampf(mark_radius / 38.0, 0.5, 1.5)
	var dir_choices := [0.0, TAU / 3.0, 2.0 * TAU / 3.0]
	var base_rot: float = dir_choices[randi() % 3]
	for i in range(2):
		var spr := Sprite2D.new()
		spr.texture = SCORCH_MARK_TEX
		spr.centered = true
		spr.rotation = base_rot + float(i) * (TAU / 3.0)
		spr.scale = Vector2(base_scale, base_scale * 0.6)
		spr.modulate = scorch_color
		add_child(spr)


func _process(delta: float) -> void:
	age += delta
	if age > fade_time:
		var fade_progress := (age - fade_time) / 4.0
		modulate.a = clampf(1.0 - fade_progress, 0.0, 1.0)
		if fade_progress >= 1.0:
			queue_free()
