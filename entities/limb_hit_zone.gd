class_name LimbHitZone
extends Area2D
const HIT_LAYER := 32
# Directional art is immutable and shared. Each Area2D keeps its own transform,
# collision layer and limb state while sharing only the Shape2D resource.
static var _art_shapes: Dictionary = {}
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
	disable_mode=CollisionObject2D.DISABLE_MODE_REMOVE
	monitoring = false
	monitorable = false # Direct physics queries use the exact layer and shape, not area overlap notifications.
	shape_node = CollisionShape2D.new()
	shape_node.shape = RectangleShape2D.new()
	add_child(shape_node)

func _use_art_shape(cache_key: String) -> bool:
	if not shape_node or cache_key.is_empty() or not _art_shapes.has(cache_key):
		return false
	var cached: Dictionary = _art_shapes[cache_key]
	shape_node.shape = cached.shape
	shape_node.position = cached.center
	return true

func _store_art_shape(cache_key: String, shape: Shape2D, center: Vector2) -> void:
	if not cache_key.is_empty():
		_art_shapes[cache_key] = {"shape": shape, "center": center}
	shape_node.shape = shape
	shape_node.position = center

func update_rect(size: Vector2, pivot: Vector2, cache_key: String = "") -> void:
	if not shape_node or _use_art_shape(cache_key):
		return
	# Never mutate a shape that may be shared by another creature.
	var shape := RectangleShape2D.new()
	shape.size = size * 0.9
	_store_art_shape(cache_key, shape, size*0.5-pivot)

func update_art_polygon(points:Array,pivot:Vector2,density:float, cache_key: String = "")->void:
	if points.size()<3 or not shape_node or _use_art_shape(cache_key):return
	var poly:=PackedVector2Array()
	var bounds:=Rect2(Vector2(float(points[0][0]),float(points[0][1]))/density-pivot,Vector2.ZERO)
	for pt:Array in points:
		var p:=Vector2(float(pt[0]),float(pt[1]))/density-pivot
		poly.append(p)
		bounds=bounds.expand(p)
	var center := bounds.get_center()
	for i in poly.size():poly[i]-=center
	var shape:=ConvexPolygonShape2D.new()
	shape.points=poly
	_store_art_shape(cache_key, shape, center)

func set_active(on: bool) -> void:
	if _enabled == on:
		return
	_enabled = on
	# A disabled limb never participates in queries. A zero layer alone
	# still leaves an Area in the physics space and updates its world
	# transform on every animation/movement step. Remove that inert Area
	# from the space; keep the exact local shape and reactivate on the
	# same deferred boundary as the existing layer change.
	if on:
		set_deferred("process_mode",Node.PROCESS_MODE_INHERIT)
		set_deferred("collision_layer",HIT_LAYER)
	else:
		set_deferred("collision_layer",0)
		set_deferred("process_mode",Node.PROCESS_MODE_DISABLED)

func contains_world_point(p: Vector2) -> bool:
	if not shape_node or not _enabled or not is_instance_valid(actor):
		return false
	var local:=shape_node.to_local(p)
	if shape_node.shape is ConvexPolygonShape2D:
		return Geometry2D.is_point_in_polygon(local,(shape_node.shape as ConvexPolygonShape2D).points)
	var s:=shape_node.shape as RectangleShape2D
	return Rect2(-s.size*.5,s.size).has_point(local)
