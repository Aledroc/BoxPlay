class_name LobbyVietnamRoom
extends RoomBase

## Vietnam War Jungle Firebase hub room for the playable Boxhead lobby.
## Uses lightweight Polygon2D/Sprite2D geometry with zero NavigationRegion2D
## overhead to keep 144 Hz frame pacing completely smooth.

const TEX_PALM: Texture2D = preload("res://assets/lobby/palm_tree.png")
const TEX_SANDBAG: Texture2D = preload("res://assets/lobby/sandbag_wall.png")
const TEX_AMMO_CRATE: Texture2D = preload("res://assets/lobby/ammo_crate.png")
const TEX_HELIPAD_LZ: Texture2D = preload("res://assets/lobby/helipad_lz.png")

const ROOM_RECT: Rect2 = Rect2(0.0, 0.0, 704.0, 544.0)
const CLEARING_RIM_RECT: Rect2 = Rect2(24.0, 32.0, 656.0, 480.0)
const CLEARING_SAND_RECT: Rect2 = Rect2(32.0, 40.0, 640.0, 464.0)

const COL_JUNGLE_FLOOR := Color(0.149, 0.267, 0.125, 1.0) # #264420
const COL_JUNGLE_CANOPY := Color(0.114, 0.212, 0.094, 1.0) # #1D3618
const COL_DIRT_RIM := Color(0.620, 0.525, 0.329, 1.0) # #9E8654
const COL_SAND_CLEARING := Color(0.839, 0.745, 0.541, 1.0) # #D6BE8A
const COL_DIRT_TRAIL := Color(0.761, 0.651, 0.439, 1.0) # #C2A670
const COL_GRASS_DARK := Color(0.282, 0.431, 0.184, 1.0)
const COL_GRASS_LIGHT := Color(0.420, 0.518, 0.259, 1.0) # #6B8442
const COL_OUTLINE := Color(0.071, 0.086, 0.063, 1.0)


func _ready() -> void:
	room_size = ROOM_RECT.size
	room_visual_bounds = ROOM_RECT
	super._ready()
	_build_collision_perimeter()
	_build_vietnam_firebase_visuals()


func get_room_bounds() -> Rect2:
	return ROOM_RECT


func get_playable_bounds() -> Rect2:
	return ROOM_RECT


func _build_monolithic_border() -> void:
	# Override RoomBase concrete slab so the lobby displays Vietnam jungle instead.
	pass


func _build_collision_perimeter() -> void:
	if not walls:
		return
	for c in walls.get_children():
		c.queue_free()

	# Framing walkable clearing: x in [36..668], y in [44..504]
	var segments: Array[Dictionary] = [
		{"name": "NorthJungleWall", "pos": Vector2(352.0, 20.0), "size": Vector2(704.0, 48.0)},
		{"name": "SouthJungleWall", "pos": Vector2(352.0, 528.0), "size": Vector2(704.0, 48.0)},
		{"name": "WestJungleWall", "pos": Vector2(16.0, 272.0), "size": Vector2(40.0, 544.0)},
		{"name": "EastJungleWall", "pos": Vector2(688.0, 272.0), "size": Vector2(40.0, 544.0)}
	]
	for seg in segments:
		var col := CollisionShape2D.new()
		col.name = seg["name"]
		col.position = seg["pos"]
		var rect := RectangleShape2D.new()
		rect.size = seg["size"]
		col.shape = rect
		walls.add_child(col)


func _build_vietnam_firebase_visuals() -> void:
	if has_node("VietnamGround"):
		return

	var ground := Node2D.new()
	ground.name = "VietnamGround"
	ground.z_index = -3
	add_child(ground)
	move_child(ground, 0)

	# Huge outer jungle floor covering ultrawide/fullscreen displays without black bars
	ground.add_child(_make_rect_poly(Rect2(-800.0, -600.0, 2300.0, 1750.0), COL_JUNGLE_FLOOR))

	# Subtle darker jungle undergrowth patches around outside of clearing
	var canopy_patches: Array[Rect2] = [
		Rect2(-560.0, -420.0, 540.0, 440.0),
		Rect2(720.0, -380.0, 620.0, 460.0),
		Rect2(-580.0, 320.0, 560.0, 520.0),
		Rect2(710.0, 280.0, 640.0, 560.0),
		Rect2(60.0, -380.0, 580.0, 370.0),
		Rect2(80.0, 560.0, 560.0, 380.0)
	]
	for p_rect in canopy_patches:
		ground.add_child(_make_rect_poly(p_rect, COL_JUNGLE_CANOPY))

	# Clearing dirt rim & warm Vietnam sand center
	ground.add_child(_make_rect_poly(CLEARING_RIM_RECT, COL_DIRT_RIM))
	ground.add_child(_make_rect_outline(CLEARING_RIM_RECT, 2.0, COL_OUTLINE))
	ground.add_child(_make_rect_poly(CLEARING_SAND_RECT, COL_SAND_CLEARING))

	# Packed dirt trails linking central LZ (352, 272) to terminals & shooting pit
	var lz_center := Vector2(352.0, 272.0)
	var trail_targets: Array[Vector2] = [
		Vector2(352.0, 145.0), # Start radio
		Vector2(155.0, 180.0), # Mode board
		Vector2(550.0, 180.0), # Map table
		Vector2(155.0, 390.0), # Skin footlocker
		Vector2(520.0, 390.0)  # Firing pit
	]
	for target in trail_targets:
		ground.add_child(_make_trail_line(lz_center, target, 34.0, COL_DIRT_TRAIL))

	# Olive grass tufts scattered along clearing perimeter
	var grass_spots: Array[Vector2] = [
		Vector2(56.0, 64.0), Vector2(246.0, 58.0), Vector2(458.0, 58.0), Vector2(648.0, 64.0),
		Vector2(58.0, 268.0), Vector2(648.0, 250.0), Vector2(58.0, 482.0), Vector2(342.0, 486.0),
		Vector2(240.0, 468.0), Vector2(442.0, 474.0), Vector2(104.0, 118.0), Vector2(604.0, 118.0)
	]
	for g_pos in grass_spots:
		ground.add_child(_make_grass_tuft(g_pos))

	# Weathered LZ Helipad decal in the center of the sand clearing
	if TEX_HELIPAD_LZ:
		var lz_spr := Sprite2D.new()
		lz_spr.name = "HelipadLZ"
		lz_spr.texture = TEX_HELIPAD_LZ
		lz_spr.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		lz_spr.scale = Vector2(0.25, 0.25)
		lz_spr.position = Vector2(352.0, 278.0)
		lz_spr.modulate = Color(1.0, 1.0, 1.0, 0.55)
		ground.add_child(lz_spr)

	# Y-sorted perimeter props & jungle foliage
	var props_root := pieces if pieces else self
	if pieces:
		pieces.z_index = 0
		pieces.y_sort_enabled = true

	_add_sandbag_perimeter(props_root)
	_add_ammo_crates(props_root)
	_add_palm_jungle(props_root)


func _make_trail_line(a: Vector2, b: Vector2, w: float, col: Color) -> Line2D:
	var line := Line2D.new()
	line.points = PackedVector2Array([a, b])
	line.width = w
	line.default_color = col
	line.begin_cap_mode = Line2D.LINE_CAP_ROUND
	line.end_cap_mode = Line2D.LINE_CAP_ROUND
	return line


func _make_grass_tuft(pos: Vector2) -> Node2D:
	var tuft := Node2D.new()
	tuft.position = pos
	var poly_back := Polygon2D.new()
	poly_back.polygon = PackedVector2Array([
		Vector2(-10.0, 4.0), Vector2(-6.0, -7.0), Vector2(-1.0, 2.0),
		Vector2(4.0, -9.0), Vector2(8.0, 2.0), Vector2(12.0, -5.0), Vector2(11.0, 5.0)
	])
	poly_back.color = COL_GRASS_DARK
	tuft.add_child(poly_back)

	var poly_front := Polygon2D.new()
	poly_front.polygon = PackedVector2Array([
		Vector2(-7.0, 5.0), Vector2(-3.0, -4.0), Vector2(2.0, 4.0),
		Vector2(7.0, -5.0), Vector2(9.0, 5.0)
	])
	poly_front.color = COL_GRASS_LIGHT
	tuft.add_child(poly_front)
	return tuft


func _add_sandbag_perimeter(parent_node: Node2D) -> void:
	if not TEX_SANDBAG:
		return
	var positions: Array[Dictionary] = [
		# North barricade
		{"pos": Vector2(104.0, 34.0), "rot": 0.0},
		{"pos": Vector2(174.0, 34.0), "rot": 0.0},
		{"pos": Vector2(262.0, 34.0), "rot": 0.0},
		{"pos": Vector2(442.0, 34.0), "rot": 0.0},
		{"pos": Vector2(530.0, 34.0), "rot": 0.0},
		{"pos": Vector2(600.0, 34.0), "rot": 0.0},
		# South barricade
		{"pos": Vector2(104.0, 514.0), "rot": 0.0},
		{"pos": Vector2(180.0, 514.0), "rot": 0.0},
		{"pos": Vector2(280.0, 514.0), "rot": 0.0},
		{"pos": Vector2(424.0, 514.0), "rot": 0.0},
		{"pos": Vector2(524.0, 514.0), "rot": 0.0},
		{"pos": Vector2(600.0, 514.0), "rot": 0.0},
		# West & East sandbag flanks
		{"pos": Vector2(24.0, 128.0), "rot": PI * 0.5},
		{"pos": Vector2(24.0, 224.0), "rot": PI * 0.5},
		{"pos": Vector2(24.0, 320.0), "rot": PI * 0.5},
		{"pos": Vector2(24.0, 416.0), "rot": PI * 0.5},
		{"pos": Vector2(680.0, 128.0), "rot": PI * 0.5},
		{"pos": Vector2(680.0, 224.0), "rot": PI * 0.5},
		{"pos": Vector2(680.0, 320.0), "rot": PI * 0.5},
		{"pos": Vector2(680.0, 416.0), "rot": PI * 0.5}
	]
	for spec in positions:
		var spr := Sprite2D.new()
		spr.texture = TEX_SANDBAG
		spr.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		spr.scale = Vector2(0.25, 0.25)
		spr.position = spec["pos"]
		spr.rotation = float(spec["rot"])
		parent_node.add_child(spr)


func _add_ammo_crates(parent_node: Node2D) -> void:
	if not TEX_AMMO_CRATE:
		return
	var crate_positions: Array[Vector2] = [
		Vector2(66.0, 68.0),
		Vector2(638.0, 68.0),
		Vector2(66.0, 476.0),
		Vector2(452.0, 476.0)
	]
	for c_pos in crate_positions:
		var spr := Sprite2D.new()
		spr.texture = TEX_AMMO_CRATE
		spr.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		spr.scale = Vector2(0.25, 0.25)
		spr.position = c_pos
		parent_node.add_child(spr)


func _add_palm_jungle(parent_node: Node2D) -> void:
	if not TEX_PALM:
		return
	# Dense palm perimeter extending outside 704x544 so widescreen displays show lush jungle
	var palm_specs: Array[Dictionary] = [
		# Inner rim corners & edges
		{"pos": Vector2(18.0, 24.0), "sc": 0.27, "rot": -0.15},
		{"pos": Vector2(688.0, 24.0), "sc": 0.27, "rot": 0.18},
		{"pos": Vector2(16.0, 520.0), "sc": 0.27, "rot": 0.10},
		{"pos": Vector2(688.0, 520.0), "sc": 0.27, "rot": -0.12},
		{"pos": Vector2(352.0, -4.0), "sc": 0.26, "rot": 0.05},
		{"pos": Vector2(352.0, 548.0), "sc": 0.26, "rot": -0.06},
		# Left jungle belt (visible on 16:9+ fullscreen)
		{"pos": Vector2(-56.0, 74.0), "sc": 0.28, "rot": -0.25},
		{"pos": Vector2(-72.0, 186.0), "sc": 0.30, "rot": 0.22},
		{"pos": Vector2(-52.0, 294.0), "sc": 0.26, "rot": -0.10},
		{"pos": Vector2(-76.0, 404.0), "sc": 0.29, "rot": 0.30},
		{"pos": Vector2(-150.0, 32.0), "sc": 0.30, "rot": 0.14},
		{"pos": Vector2(-168.0, 142.0), "sc": 0.27, "rot": -0.28},
		{"pos": Vector2(-148.0, 252.0), "sc": 0.31, "rot": 0.08},
		{"pos": Vector2(-170.0, 368.0), "sc": 0.28, "rot": -0.20},
		{"pos": Vector2(-144.0, 486.0), "sc": 0.29, "rot": 0.16},
		{"pos": Vector2(-248.0, 96.0), "sc": 0.30, "rot": -0.18},
		{"pos": Vector2(-252.0, 292.0), "sc": 0.31, "rot": 0.25},
		{"pos": Vector2(-242.0, 446.0), "sc": 0.28, "rot": -0.08},
		# Right jungle belt (visible on 16:9+ fullscreen)
		{"pos": Vector2(760.0, 74.0), "sc": 0.28, "rot": 0.22},
		{"pos": Vector2(776.0, 186.0), "sc": 0.30, "rot": -0.18},
		{"pos": Vector2(756.0, 294.0), "sc": 0.26, "rot": 0.12},
		{"pos": Vector2(780.0, 404.0), "sc": 0.29, "rot": -0.24},
		{"pos": Vector2(854.0, 32.0), "sc": 0.30, "rot": -0.14},
		{"pos": Vector2(872.0, 142.0), "sc": 0.27, "rot": 0.26},
		{"pos": Vector2(852.0, 252.0), "sc": 0.31, "rot": -0.09},
		{"pos": Vector2(874.0, 368.0), "sc": 0.28, "rot": 0.20},
		{"pos": Vector2(848.0, 486.0), "sc": 0.29, "rot": -0.16},
		{"pos": Vector2(952.0, 96.0), "sc": 0.30, "rot": 0.18},
		{"pos": Vector2(956.0, 292.0), "sc": 0.31, "rot": -0.25},
		{"pos": Vector2(946.0, 446.0), "sc": 0.28, "rot": 0.08},
		# Outer North & South jungle fringe
		{"pos": Vector2(124.0, -54.0), "sc": 0.29, "rot": 0.12},
		{"pos": Vector2(246.0, -64.0), "sc": 0.27, "rot": -0.20},
		{"pos": Vector2(468.0, -62.0), "sc": 0.28, "rot": 0.24},
		{"pos": Vector2(586.0, -52.0), "sc": 0.30, "rot": -0.12},
		{"pos": Vector2(124.0, 598.0), "sc": 0.29, "rot": -0.14},
		{"pos": Vector2(246.0, 608.0), "sc": 0.27, "rot": 0.20},
		{"pos": Vector2(468.0, 606.0), "sc": 0.28, "rot": -0.22},
		{"pos": Vector2(586.0, 596.0), "sc": 0.30, "rot": 0.15}
	]
	for spec in palm_specs:
		var spr := Sprite2D.new()
		spr.texture = TEX_PALM
		spr.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		var sc := float(spec["sc"])
		spr.scale = Vector2(sc, sc)
		spr.position = spec["pos"]
		spr.rotation = float(spec["rot"])
		parent_node.add_child(spr)
