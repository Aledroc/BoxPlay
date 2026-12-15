class_name MapCell
extends RefCounted

## Collision / cell flags ported from Boxhead 2Play CMap_Cell
const COLLIDE_NONE: int = 0
const COLLIDE_SOLID: int = 1
const COLLIDE_LEDGE: int = 2
const COLLIDE_SHOT: int = 4
const COLLIDE_PATH: int = 8
const COLLIDE_ROAD: int = 16
const COLLIDE_CREATURE: int = 32
const COLLIDE_PLAYER: int = 64
const COLLIDE_OBJECT: int = 128
const COLLIDE_EDGE_OF_MAP: int = 256

## Compound collision masks
const COLLIDE_STATIC_IMPASSABLE: int = COLLIDE_LEDGE | COLLIDE_SOLID
const COLLIDE_NON_SHOOTABLE: int = COLLIDE_SOLID
const COLLIDE_NON_MOVABLE: int = COLLIDE_STATIC_IMPASSABLE | COLLIDE_CREATURE | COLLIDE_OBJECT | COLLIDE_PLAYER
const COLLIDE_MOVING: int = COLLIDE_CREATURE | COLLIDE_PLAYER
const COLLIDE_NON_MOVABLE_PLAYER: int = COLLIDE_STATIC_IMPASSABLE | COLLIDE_CREATURE | COLLIDE_OBJECT | COLLIDE_PLAYER
const COLLIDE_NO_SPAWN: int = COLLIDE_CREATURE | COLLIDE_OBJECT
const COLLIDE_NAVIGATION: int = COLLIDE_STATIC_IMPASSABLE | COLLIDE_OBJECT

## Cell constants
const CELL_SIZE: int = 32
const SIZE: Vector2 = Vector2(32, 32)
const ADJACENT_CELLS_AMOUNT: int = 8

## Direction flags (bitfield matching AS2 mDirection_*)
const DIRECTION_E: int = 1
const DIRECTION_SE: int = 2
const DIRECTION_S: int = 4
const DIRECTION_SW: int = 8
const DIRECTION_W: int = 16
const DIRECTION_NW: int = 32
const DIRECTION_N: int = 64
const DIRECTION_NE: int = 128

const DIRECTIONS_DIAGONAL: int = DIRECTION_SE | DIRECTION_SW | DIRECTION_NW | DIRECTION_NE
const DIRECTIONS_STRAIGHT: int = DIRECTION_E | DIRECTION_S | DIRECTION_W | DIRECTION_N
const DIRECTIONS_ALL: int = DIRECTIONS_DIAGONAL | DIRECTIONS_STRAIGHT

const DIRECTION_M_E: int = ~(DIRECTION_E | DIRECTION_NE | DIRECTION_SE)
const DIRECTION_M_SE: int = ~DIRECTION_SE
const DIRECTION_M_S: int = ~(DIRECTION_S | DIRECTION_SE | DIRECTION_SW)
const DIRECTION_M_SW: int = ~DIRECTION_SW
const DIRECTION_M_W: int = ~(DIRECTION_W | DIRECTION_SW | DIRECTION_NW)
const DIRECTION_M_NW: int = ~DIRECTION_NW
const DIRECTION_M_N: int = ~(DIRECTION_N | DIRECTION_NW | DIRECTION_NE)
const DIRECTION_M_NE: int = ~DIRECTION_NE

## Direction order index in adjacent_cells:
## 0: E (+1, 0)
## 1: SE (+1, +1)
## 2: S (0, +1)
## 3: SW (-1, +1)
## 4: W (-1, 0)
## 5: NW (-1, -1)
## 6: N (0, -1)
## 7: NE (+1, -1)

# Instance variables
var position: Vector2 = Vector2.ZERO
var p1: Vector2 = Vector2.ZERO
var p2: Vector2 = Vector2.ZERO
var centre: Vector3 = Vector3.ZERO
var area: Rect2 = Rect2()
var child_count: int = 0
var collide_flags: int = COLLIDE_NONE
var objects: Dictionary = {} # Key: unique ID, Value: Object/Thing

# Adjacency links
var adjacent_cells: Array[MapCell] = []
var east: MapCell = null
var south: MapCell = null
var west: MapCell = null
var north: MapCell = null
var next_cell: MapCell = null

# Navigation / Session state
var nav_id: int = -1
var nav_dist: int = 0
var nav_vd: int = 0
var session_id_check: int = -1

func _init(cell_x: float, cell_y: float) -> void:
	position = Vector2(cell_x, cell_y)
	p1 = position
	p2 = Vector2(cell_x + 1.0, cell_y + 1.0)
	centre = Vector3(cell_x + 0.5, cell_y + 0.5, 0.0)
	area = Rect2(position.x, position.y, 1.0, 1.0)
	child_count = 0
	collide_flags = COLLIDE_NONE
	objects = {}
	nav_id = -1
	nav_dist = 0
	nav_vd = 0
	session_id_check = -1

func set_adjacents(adj_list: Array[MapCell]) -> void:
	adjacent_cells = adj_list
	if adjacent_cells.size() >= 8:
		east = adjacent_cells[0]
		south = adjacent_cells[2]
		west = adjacent_cells[4]
		north = adjacent_cells[6]
		next_cell = east

func is_solid() -> bool:
	return (collide_flags & COLLIDE_SOLID) != 0

func is_impassable() -> bool:
	return (collide_flags & COLLIDE_STATIC_IMPASSABLE) != 0

func is_walkable() -> bool:
	return (collide_flags & COLLIDE_NON_MOVABLE) == 0

func is_shootable() -> bool:
	return (collide_flags & COLLIDE_NON_SHOOTABLE) == 0

func add_thing(thing: Variant) -> void:
	var uid: Variant = null
	if "s_unique_id" in thing:
		uid = thing.s_unique_id
	elif "mUniqueID" in thing:
		uid = "t" + str(thing.mUniqueID)
	elif "unique_id" in thing:
		uid = thing.unique_id
	elif "id" in thing:
		uid = thing.id
	else:
		uid = thing.get_instance_id()
	
	objects[uid] = thing
	child_count = objects.size()

func delete_thing(thing: Variant) -> void:
	var uid: Variant = null
	if "s_unique_id" in thing:
		uid = thing.s_unique_id
	elif "mUniqueID" in thing:
		uid = "t" + str(thing.mUniqueID)
	elif "unique_id" in thing:
		uid = thing.unique_id
	elif "id" in thing:
		uid = thing.id
	else:
		uid = thing.get_instance_id()
		
	if objects.has(uid):
		objects.erase(uid)
		child_count = objects.size()

func collide_flags_in_direction(d: int) -> int:
	var target_cell: MapCell = adjacent_cells[d]
	var flags: int = target_cell.collide_flags if target_cell != null else COLLIDE_SOLID
	if (d & 1) == 0:
		return flags
	# Diagonal checks also check adjacent cardinal cells
	var left_cell: MapCell = adjacent_cells[(d - 1) & 7]
	var right_cell: MapCell = adjacent_cells[(d + 1) & 7]
	var left_flags: int = left_cell.collide_flags if left_cell != null else COLLIDE_SOLID
	var right_flags: int = right_cell.collide_flags if right_cell != null else COLLIDE_SOLID
	return flags | (left_flags | right_flags)

func get_clear_move_direction(d2: int, d1: int) -> int:
	var step: int = -1
	if d2 <= d1:
		step = -1 if absi(d2 - d1) <= 4 else 1
	else:
		step = 1 if absi(d2 - d1) <= 4 else -1
		
	if (d2 & 1) != 0:
		var i: int = 1
		while i <= 3:
			var dir_cand: int = (d2 + i * step) & 7
			if (collide_flags_in_direction(dir_cand) & COLLIDE_NON_MOVABLE) == 0:
				return dir_cand
			dir_cand = (d2 - i * step) & 7
			if (collide_flags_in_direction(dir_cand) & COLLIDE_NON_MOVABLE) == 0:
				return dir_cand
			i += 2
	else:
		var dir_cand: int = (d2 + 2 * step) & 7
		if (collide_flags_in_direction(dir_cand) & COLLIDE_NON_MOVABLE) == 0:
			return dir_cand
		dir_cand = (d2 - 2 * step) & 7
		if (collide_flags_in_direction(dir_cand) & COLLIDE_NON_MOVABLE) == 0:
			return dir_cand
	return -1

func valid_move_direction() -> MapCell:
	var i: int = 0
	while i < 8:
		var cell: MapCell = adjacent_cells[i]
		if cell != null and (cell.collide_flags & COLLIDE_STATIC_IMPASSABLE) == 0:
			return cell
		i += 2
	return null

## Wall ray-box intersection against cell unit bounds [p1, p2]
## Ray parameters: origin (p1_line), dir (direction sign: +1, -1, 0), x_gradient (dy/dx), y_gradient (dx/dy)
func line_intersection_map(p1_line: Vector2, x_dir: float, y_dir: float, x_grad: float, y_grad: float) -> Dictionary:
	if (collide_flags & COLLIDE_SOLID) == 0:
		return {}
		
	var hit_x: bool = false
	var hit_y: bool = false
	var x_poi: Vector2 = Vector2.ZERO
	var y_poi: Vector2 = Vector2.ZERO
	
	if x_dir > 0.0:
		var cy: float = p1_line.y + (p1.x - p1_line.x) * x_grad
		if cy >= p1.y and cy <= p2.y:
			hit_x = true
			x_poi = Vector2(p1.x, cy)
	elif x_dir < 0.0:
		var cy: float = p1_line.y + (p2.x - p1_line.x) * x_grad
		if cy >= p1.y and cy <= p2.y:
			hit_x = true
			x_poi = Vector2(p2.x, cy)
			
	if y_dir > 0.0:
		var cx: float = p1_line.x + (p1.y - p1_line.y) * y_grad
		if cx >= p1.x and cx <= p2.x:
			hit_y = true
			y_poi = Vector2(cx, p1.y)
	elif y_dir < 0.0:
		var cx: float = p1_line.x + (p2.y - p1_line.y) * y_grad
		if cx >= p1.x and cx <= p2.x:
			hit_y = true
			y_poi = Vector2(cx, p2.y)
			
	if hit_x and hit_y:
		var poi: Vector2 = y_poi if x_poi.distance_squared_to(p1_line) >= y_poi.distance_squared_to(p1_line) else x_poi
		return {"collide_type": "wall", "poi": poi}
	elif hit_x:
		return {"collide_type": "wall", "poi": x_poi}
	elif hit_y:
		return {"collide_type": "wall", "poi": y_poi}
		
	return {}
