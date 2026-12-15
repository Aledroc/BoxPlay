class_name RoomBase
extends Node2D

@export var room_size: Vector2 = Vector2(704.0, 544.0)
@export var room_visual_bounds: Rect2 = Rect2(0.0, 0.0, 704.0, 544.0)

@onready var background: Sprite2D = $Background
@onready var shadows: Node2D = get_node_or_null("Shadows")
@onready var pieces: Node2D = get_node_or_null("Pieces")
@onready var walls: StaticBody2D = $Walls
@onready var nav_region: NavigationRegion2D = $NavigationRegion2D
@onready var spawners: Node2D = $Spawners

@onready var spawn_p1: Marker2D = $Spawners/SpawnP1
@onready var spawn_p2: Marker2D = $Spawners/SpawnP2
@onready var player_spawns: Node2D = get_node_or_null("Spawners/PlayerSpawns")
@onready var zombie_spawns: Node2D = $Spawners/ZombieSpawns
@onready var devil_spawns: Node2D = $Spawners/DevilSpawns
@onready var barrel_spawns: Node2D = $Spawners/BarrelSpawns
@onready var pickup_spawns: Node2D = $Spawners/PickupSpawns
@onready var wall_spawns: Node2D = get_node_or_null("Spawners/WallSpawns")


func _ready() -> void:
	y_sort_enabled = true
	if pieces:
		pieces.y_sort_enabled = true
	if spawners:
		for child in spawners.get_children():
			_hide_debug_visuals(child)
	_ensure_spawn_groups()


func _hide_debug_visuals(node: Node) -> void:
	if node is CanvasItem:
		node.visible = false
	for child in node.get_children():
		_hide_debug_visuals(child)


func _ensure_spawn_groups() -> void:
	var p1 := _get_spawn_p1()
	if p1 and not p1.is_in_group("spawn_player"):
		p1.add_to_group("spawn_player")
	var p2 := _get_spawn_p2()
	if p2 and not p2.is_in_group("spawn_player"):
		p2.add_to_group("spawn_player")
	if player_spawns:
		for child in player_spawns.get_children():
			if child is Marker2D and not child.is_in_group("spawn_player"):
				child.add_to_group("spawn_player")
	for entry in [
		[_get_zombie_spawns(), "spawn_zombie"],
		[_get_devil_spawns(), "spawn_devil"],
		[_get_barrel_spawns(), "barrel"],
		[_get_pickup_spawns(), "pickup"],
	]:
		var container: Node2D = entry[0]
		var group_name: String = entry[1]
		if container:
			for child in container.get_children():
				if child is Marker2D and not child.is_in_group(group_name):
					child.add_to_group(group_name)


func get_room_size() -> Vector2:
	if room_size != Vector2.ZERO:
		return room_size
	var bg := get_node_or_null("Background") as Sprite2D
	if bg and bg.texture:
		return bg.texture.get_size()
	return Vector2(704.0, 544.0)


func get_room_bounds() -> Rect2:
	if room_visual_bounds.size != Vector2.ZERO:
		return room_visual_bounds
	return Rect2(Vector2.ZERO, get_room_size())


func _get_spawn_p1() -> Marker2D:
	if spawn_p1:
		return spawn_p1
	return get_node_or_null("Spawners/SpawnP1") as Marker2D


func _get_spawn_p2() -> Marker2D:
	if spawn_p2:
		return spawn_p2
	return get_node_or_null("Spawners/SpawnP2") as Marker2D


func _get_zombie_spawns() -> Node2D:
	if zombie_spawns:
		return zombie_spawns
	return get_node_or_null("Spawners/ZombieSpawns") as Node2D


func _get_devil_spawns() -> Node2D:
	if devil_spawns:
		return devil_spawns
	return get_node_or_null("Spawners/DevilSpawns") as Node2D


func _get_barrel_spawns() -> Node2D:
	if barrel_spawns:
		return barrel_spawns
	return get_node_or_null("Spawners/BarrelSpawns") as Node2D


func _get_pickup_spawns() -> Node2D:
	if pickup_spawns:
		return pickup_spawns
	return get_node_or_null("Spawners/PickupSpawns") as Node2D


func _get_wall_spawns() -> Node2D:
	if wall_spawns:
		return wall_spawns
	return get_node_or_null("Spawners/WallSpawns") as Node2D


func _collect_marker_positions(container: Node2D) -> Array[Vector2]:
	var positions: Array[Vector2] = []
	if container:
		for child in container.get_children():
			if child is Marker2D:
				positions.append(child.global_position if is_inside_tree() else child.position)
	return positions


func get_spawn_points_player() -> Array[Vector2]:
	var pts: Array[Vector2] = [get_p1_spawn_position(), get_p2_spawn_position()]
	var extra_container := get_node_or_null("Spawners/PlayerSpawns") as Node2D
	for p in _collect_marker_positions(extra_container):
		if not _has_close_point(pts, p, 8.0):
			pts.append(p)

	if pts.size() < 4:
		var bounds := get_room_bounds()
		var margin := 48.0 if (bounds.size.x > 160.0 and bounds.size.y > 160.0) else 24.0
		var safe_rect := Rect2(
			bounds.position + Vector2(margin, margin),
			Vector2(maxf(bounds.size.x - margin * 2.0, 16.0), maxf(bounds.size.y - margin * 2.0, 16.0))
		)
		var center := safe_rect.get_center()
		var p1 := pts[0]
		var p2 := pts[1] if pts.size() > 1 else p1
		var candidates: Array[Vector2] = [
			p1.lerp(center, 0.35) + Vector2(0.0, 44.0),
			p2.lerp(center, 0.35) + Vector2(0.0, -44.0),
			p1 + Vector2(44.0, 0.0),
			p2 + Vector2(-44.0, 0.0),
			center + Vector2(-40.0, 40.0),
			center + Vector2(40.0, -40.0)
		]
		for cand in candidates:
			if pts.size() >= 4:
				break
			var clamped := Vector2(
				clampf(cand.x, safe_rect.position.x, safe_rect.end.x),
				clampf(cand.y, safe_rect.position.y, safe_rect.end.y)
			)
			if not _has_close_point(pts, clamped, 24.0):
				pts.append(clamped)
		while pts.size() < 4:
			var idx := pts.size()
			var fallback := center + Vector2((idx - 2) * 32.0, 32.0)
			pts.append(Vector2(
				clampf(fallback.x, safe_rect.position.x, safe_rect.end.x),
				clampf(fallback.y, safe_rect.position.y, safe_rect.end.y)
			))

	return pts


func get_player_spawn_position(player_idx: int) -> Vector2:
	var pts := get_spawn_points_player()
	if pts.is_empty():
		return get_room_bounds().get_center()
	var idx := posmod(player_idx - 1, pts.size())
	return pts[idx]


func _has_close_point(pts: Array[Vector2], target: Vector2, min_dist: float) -> bool:
	var min_sq := min_dist * min_dist
	for pt in pts:
		if pt.distance_squared_to(target) < min_sq:
			return true
	return false


func get_spawn_points_zombie() -> Array[Vector2]:
	return get_zombie_spawn_positions()


func get_p1_spawn_position() -> Vector2:
	var node := _get_spawn_p1()
	if node:
		return node.global_position if is_inside_tree() else node.position
	return global_position if is_inside_tree() else position


func get_p2_spawn_position() -> Vector2:
	var node := _get_spawn_p2()
	if node:
		return node.global_position if is_inside_tree() else node.position
	return global_position if is_inside_tree() else position


func get_zombie_spawn_positions() -> Array[Vector2]:
	return _collect_marker_positions(_get_zombie_spawns())


func get_devil_spawn_positions() -> Array[Vector2]:
	return _collect_marker_positions(_get_devil_spawns())


func get_barrel_spawn_positions() -> Array[Vector2]:
	return _collect_marker_positions(_get_barrel_spawns())


func get_pickup_spawn_positions() -> Array[Vector2]:
	return _collect_marker_positions(_get_pickup_spawns())


func get_wall_spawn_positions() -> Array[Vector2]:
	return _collect_marker_positions(_get_wall_spawns())
