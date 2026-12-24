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
		if not shape_node.shape is RectangleShape2D:
			shape_node.shape=RectangleShape2D.new()
		(shape_node.shape as RectangleShape2D).size = size * 0.9
		shape_node.position = size*0.5-pivot

func update_art_polygon(points:Array,pivot:Vector2,density:float)->void:
	if points.size()<3 or not shape_node:return
	var poly:=PackedVector2Array()
	var bounds:=Rect2(Vector2(float(points[0][0]),float(points[0][1]))/density-pivot,Vector2.ZERO)
	for pt:Array in points:
		var p:=Vector2(float(pt[0]),float(pt[1]))/density-pivot
		poly.append(p)
		bounds=bounds.expand(p)
	shape_node.position=bounds.get_center()
	for i in poly.size():poly[i]-=bounds.get_center()
	var shape:=ConvexPolygonShape2D.new()
	shape.points=poly
	shape_node.shape=shape

func set_active(on: bool) -> void:
	if _enabled == on:
		return
	_enabled = on
	set_deferred("collision_layer",HIT_LAYER if on else 0)

func contains_world_point(p: Vector2) -> bool:
	if not shape_node or not _enabled or not is_instance_valid(actor):
		return false
	var local:=shape_node.to_local(p)
	if shape_node.shape is ConvexPolygonShape2D:
		return Geometry2D.is_point_in_polygon(local,(shape_node.shape as ConvexPolygonShape2D).points)
	var s:=shape_node.shape as RectangleShape2D
	return Rect2(-s.size*.5,s.size).has_point(local)
