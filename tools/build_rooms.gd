extends SceneTree

func _set_owner_recursive(node: Node, owner_node: Node) -> void:
	for child in node.get_children():
		child.owner = owner_node
		_set_owner_recursive(child, owner_node)


func _rect_to_poly(r: Rect2) -> PackedVector2Array:
	return PackedVector2Array([
		Vector2(r.position.x, r.position.y),
		Vector2(r.position.x + r.size.x, r.position.y),
		Vector2(r.position.x + r.size.x, r.position.y + r.size.y),
		Vector2(r.position.x, r.position.y + r.size.y),
	])


func _build_nav_polygon(room_w: float, room_h: float, col_rects: Array) -> NavigationPolygon:
	var nav := NavigationPolygon.new()
	nav.agent_radius = 12.0
	var source_geom := NavigationMeshSourceGeometryData2D.new()
	source_geom.add_traversable_outline(_rect_to_poly(Rect2(2.0, 2.0, room_w - 4.0, room_h - 4.0)))
	for rc in col_rects:
		source_geom.add_obstruction_outline(_rect_to_poly(rc))
	NavigationServer2D.bake_from_source_geometry_data(nav, source_geom)
	if nav.get_polygon_count() == 0:
		# Retry with smaller agent_radius for ultra-tight corridors
		nav.agent_radius = 6.0
		NavigationServer2D.bake_from_source_geometry_data(nav, source_geom)
	return nav


func _add_marker(parent: Node2D, marker_name: String, pos: Vector2, group_name: String, owner_node: Node) -> void:
	var m := Marker2D.new()
	m.name = marker_name
	m.position = pos
	m.add_to_group(group_name, true)
	parent.add_child(m)
	m.owner = owner_node


func _add_boundary_wall(walls: StaticBody2D, wall_name: String, rect: Rect2, owner_node: Node) -> void:
	var cs := CollisionShape2D.new()
	cs.name = wall_name
	var shape := RectangleShape2D.new()
	shape.size = rect.size
	cs.shape = shape
	cs.position = rect.position + rect.size * 0.5
	walls.add_child(cs)
	cs.owner = owner_node


func _init() -> void:
	print("=== BUILDING ALL 18 ROOM SCENES ===")
	var json_text := FileAccess.get_file_as_string("res://assets/rooms/rooms_data.json")
	var data: Dictionary = JSON.parse_string(json_text)
	var pieces_meta: Dictionary = data["pieces_meta"]
	var rooms: Dictionary = data["rooms"]

	var room_base_scene := load("res://world/rooms/room_base.tscn") as PackedScene
	if not room_base_scene:
		push_error("Failed to load room_base.tscn")
		quit(1)
		return

	# Preload piece textures
	var piece_solid_tex: Dictionary = {}
	var piece_shadow_tex: Dictionary = {}
	for pname in pieces_meta.keys():
		var pm: Dictionary = pieces_meta[pname]
		var slug: String = pm["slug"]
		piece_solid_tex[pname] = load("res://assets/rooms/pieces/piece_%s_solid.png" % slug)
		if pm.get("has_shadow", false):
			piece_shadow_tex[pname] = load("res://assets/rooms/pieces/piece_%s_shadow.png" % slug)

	var room_ids := rooms.keys()
	room_ids.sort()

	for room_id_var in room_ids:
		var room_id: String = str(room_id_var)
		var r: Dictionary = rooms[room_id]
		var num_str: String = room_id.replace("room_", "")
		var w := float(r["width"])
		var h := float(r["height"])

		var room := room_base_scene.instantiate() as RoomBase
		room.name = "Room%s" % num_str
		room.room_size = Vector2(w, h)

		var bg := room.get_node("Background") as Sprite2D
		var shadows_node := room.get_node("Shadows") as Node2D
		var pieces_node := room.get_node("Pieces") as Node2D
		var walls_node := room.get_node("Walls") as StaticBody2D
		var nav_node := room.get_node("NavigationRegion2D") as NavigationRegion2D
		var spawn_p1 := room.get_node("Spawners/SpawnP1") as Marker2D
		var spawn_p2 := room.get_node("Spawners/SpawnP2") as Marker2D
		var player_spawns := room.get_node("Spawners/PlayerSpawns") as Node2D
		var zombie_spawns := room.get_node("Spawners/ZombieSpawns") as Node2D
		var devil_spawns := room.get_node("Spawners/DevilSpawns") as Node2D
		var barrel_spawns := room.get_node("Spawners/BarrelSpawns") as Node2D
		var pickup_spawns := room.get_node("Spawners/PickupSpawns") as Node2D
		var wall_spawns := room.get_node("Spawners/WallSpawns") as Node2D

		bg.texture = load("res://assets/rooms/%s_floor.png" % room_id)

		var visual_bounds := Rect2(0.0, 0.0, w, h)
		var col_rects: Array = []

		var pieces_arr: Array = r["pieces"]
		for idx in range(pieces_arr.size()):
			var pc: Dictionary = pieces_arr[idx]
			var pname: String = pc["type"]
			var pm: Dictionary = pieces_meta[pname]
			var slug: String = pm["slug"]
			var px := float(pc["x"])
			var py := float(pc["y"])
			var sort_y := float(pc["sort_y"])
			var sort_y_off := float(pm["sort_y_offset"])
			var piv_x := float(pm["svg_origin"][0])
			var piv_y := float(pm["svg_origin"][1])
			var sz_w := float(pm["size"][0])
			var sz_h := float(pm["size"][1])

			visual_bounds = visual_bounds.merge(Rect2(px - piv_x, py - piv_y, sz_w, sz_h))

			if piece_shadow_tex.has(pname) and piece_shadow_tex[pname] != null:
				var sh := Sprite2D.new()
				sh.name = "Shadow_%d_%s" % [idx, slug]
				sh.texture = piece_shadow_tex[pname]
				sh.centered = false
				sh.position = Vector2(px, py)
				sh.offset = Vector2(-piv_x, -piv_y)
				shadows_node.add_child(sh)
				sh.owner = room

			var sp := Sprite2D.new()
			sp.name = "Piece_%d_%s" % [idx, slug]
			sp.texture = piece_solid_tex[pname]
			sp.centered = false
			sp.position = Vector2(px, sort_y)
			sp.offset = Vector2(-piv_x, -piv_y - sort_y_off)
			pieces_node.add_child(sp)
			sp.owner = room

			var cr: Array = pc["collision_rect"]
			var rect := Rect2(float(cr[0]), float(cr[1]), float(cr[2]), float(cr[3]))
			col_rects.append(rect)
			_add_boundary_wall(walls_node, "ColPiece_%d_%s" % [idx, slug], rect, room)

		# Outer room boundary walls outside [0, 0, w, h] so doorways allow spawns inside [0..w, 0..h]
		# while keeping players and enemies inside the arena
		_add_boundary_wall(walls_node, "BoundTop", Rect2(-32.0, -32.0, w + 64.0, 32.0), room)
		_add_boundary_wall(walls_node, "BoundBottom", Rect2(-32.0, h, w + 64.0, 32.0), room)
		_add_boundary_wall(walls_node, "BoundLeft", Rect2(-32.0, 0.0, 32.0, h), room)
		_add_boundary_wall(walls_node, "BoundRight", Rect2(w, 0.0, 32.0, h), room)

		room.room_visual_bounds = visual_bounds

		# Bake & save NavigationPolygon
		var nav_poly := _build_nav_polygon(w, h, col_rects)
		var nav_path := "res://world/rooms/%s_nav.tres" % room_id
		ResourceSaver.save(nav_poly, nav_path)
		nav_node.navigation_polygon = load(nav_path)

		# Populate Spawners
		var spawns: Dictionary = r["spawns"]
		var p1_arr: Array = spawns["player1"]
		var p2_arr: Array = spawns["player2"]
		var p1_pos := Vector2(float(p1_arr[0][0]), float(p1_arr[0][1])) if not p1_arr.is_empty() else Vector2(w * 0.4, h * 0.5)
		var p2_pos := Vector2(float(p2_arr[0][0]), float(p2_arr[0][1])) if not p2_arr.is_empty() else (p1_pos + Vector2(64.0, 0.0))

		spawn_p1.position = p1_pos
		spawn_p1.add_to_group("spawn_player", true)
		spawn_p2.position = p2_pos
		spawn_p2.add_to_group("spawn_player", true)

		for i in range(1, p1_arr.size()):
			_add_marker(player_spawns, "Player1_%d" % i, Vector2(float(p1_arr[i][0]), float(p1_arr[i][1])), "spawn_player", room)
		for i in range(1, p2_arr.size()):
			_add_marker(player_spawns, "Player2_%d" % i, Vector2(float(p2_arr[i][0]), float(p2_arr[i][1])), "spawn_player", room)

		var z_arr: Array = spawns["zombie"]
		for i in range(z_arr.size()):
			_add_marker(zombie_spawns, "Zombie_%d" % i, Vector2(float(z_arr[i][0]), float(z_arr[i][1])), "spawn_zombie", room)

		var d_arr: Array = spawns["devil"]
		for i in range(d_arr.size()):
			_add_marker(devil_spawns, "Devil_%d" % i, Vector2(float(d_arr[i][0]), float(d_arr[i][1])), "spawn_devil", room)

		var b_arr: Array = spawns["barrel"]
		for i in range(b_arr.size()):
			_add_marker(barrel_spawns, "Barrel_%d" % i, Vector2(float(b_arr[i][0]), float(b_arr[i][1])), "barrel", room)

		var pk_arr: Array = spawns["pickup"]
		for i in range(pk_arr.size()):
			_add_marker(pickup_spawns, "Pickup_%d" % i, Vector2(float(pk_arr[i][0]), float(pk_arr[i][1])), "pickup", room)

		var w_arr: Array = spawns["wall"]
		for i in range(w_arr.size()):
			_add_marker(wall_spawns, "Wall_%d" % i, Vector2(float(w_arr[i][0]), float(w_arr[i][1])), "object_wall", room)

		_set_owner_recursive(room, room)

		var packed := PackedScene.new()
		var pack_err := packed.pack(room)
		if pack_err != OK:
			push_error("Failed to pack %s: %d" % [room_id, pack_err])
			quit(1)
			return
		var scene_path := "res://world/rooms/%s.tscn" % room_id
		ResourceSaver.save(packed, scene_path)
		room.free()
		print("Built %s (%dx%d, nav_polys=%d, pieces=%d)" % [scene_path, int(w), int(h), nav_poly.get_polygon_count(), pieces_arr.size()])

	print("=== ALL 18 ROOMS BUILT ===")
	quit(0)
