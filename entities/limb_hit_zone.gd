class_name LimbHitZone
extends Area2D
const HIT_LAYER := 32
var actor: Node2D
var part_id := ""
var limb_id := "torso"
var shape_node: CollisionShape2D
var _enabled := true

func configure(target: Node2D, part: String) -> void:
	actor = target
	part_id = part
	if "arm" in part or "hand" in part:
		limb_id = "arm_left" if part.ends_with("left") else "arm_right"
	elif "thigh" in part or "shin" in part or "foot" in part:
		limb_id = "leg_left" if part.ends_with("left") else "leg_right"
	elif part == "head":
		limb_id = "head"
	collision_layer = HIT_LAYER
	collision_mask = 0
	monitoring = false
	monitorable = true
	shape_node = CollisionShape2D.new()
	shape_node.shape = RectangleShape2D.new()
	add_child(shape_node)

func update_rect(size: Vector2, pivot: Vector2) -> void:
	if shape_node:
		(shape_node.shape as RectangleShape2D).size = size * 0.9
		shape_node.position = size*0.5-pivot

func set_active(on: bool) -> void:
	if _enabled == on:
		return
	_enabled = on
	set_deferred("collision_layer",HIT_LAYER if on else 0)

func contains_world_point(p: Vector2) -> bool:
	if not shape_node or not _enabled or not is_instance_valid(actor):
		return false
	var s := shape_node.shape as RectangleShape2D
	return Rect2(-s.size*.5,s.size).has_point(shape_node.to_local(p))
