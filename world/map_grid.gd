class_name MapGrid
extends RefCounted

## Preload MapCell
const MapCellScript = preload("res://world/map_cell.gd")

## Cell size and isometric projection constants
const CELL_SIZE: int = 32
const CELL_SIZE_VEC: Vector2 = Vector2(32.0, 32.0)

## Boxhead 2Play Isometric ratio:
## World grid is flat (X, Y) where 1 cell = 32x32 pixels on screen.
## In Flash Boxhead:
## Screen X = cell_x * 32
## Screen Y = (cell_y + cell_z * PFactor) * 32
## PFactor = 1.0 (or -sin(tilt) in 3D XSI renderer). In standard top-down/isometric 2Play maps: PFactor = 1.0.
const P_FACTOR: float = 1.0

# Grid dimensions in cells
var grid_size: Vector2i = Vector2i.ZERO
# World size in screen/pixel space
var world_size: Vector2 = Vector2.ZERO

# 2D Array of MapCell: cells[y][x]
var cells: Array = []
var invalid_cell: MapCell = null
var current_session_id: int = 0

# Cached neighbor offset deltas (matching Flash CThing_Angle.mDirection_Deltas)
# 0: E (+1, 0), 1: SE (+1, +1), 2: S (0, +1), 3: SW (-1, +1)
# 4: W (-1, 0), 5: NW (-1, -1), 6: N (0, -1), 7: NE (+1, -1)
const DIRECTION_DELTAS: Array[Vector2i] = [
	Vector2i(1, 0),
	Vector2i(1, 1),
	Vector2i(0, 1),
	Vector2i(-1, 1),
	Vector2i(-1, 0),
	Vector2i(-1, -1),
	Vector2i(0, -1),
	Vector2i(1, -1)
]

func _init(width_cells: int = 0, height_cells: int = 0) -> void:
	if width_cells > 0 and height_cells > 0:
		init_grid(width_cells, height_cells)

## Initialize grid with given dimensions (in cells)
func init_grid(width_cells: int, height_cells: int) -> void:
	grid_size = Vector2i(width_cells, height_cells)
	world_size = Vector2(width_cells * CELL_SIZE, height_cells * CELL_SIZE)
	cells = []
	cells.resize(height_cells)
	
	for y in range(height_cells):
		var row: Array[MapCell] = []
		row.resize(width_cells)
		for x in range(width_cells):
			row[x] = MapCellScript.new(float(x), float(y))
		cells[y] = row
		
	# Apply boundary edge collision (Flash CMap.InitCells)
	var edge_flags: int = MapCellScript.COLLIDE_EDGE_OF_MAP | MapCellScript.COLLIDE_SOLID
	for x in range(width_cells):
		cells[0][x].collide_flags = edge_flags
		cells[height_cells - 1][x].collide_flags = edge_flags
	for y in range(height_cells):
		cells[y][0].collide_flags = edge_flags
		cells[y][width_cells - 1].collide_flags = edge_flags
		
	_setup_adjacencies()

## Initialize grid from screen/pixel dimensions (matching CMap constructor)
func init_from_world_size(pixel_width: float, pixel_height: float) -> void:
	var w: int = int(round(pixel_width / float(CELL_SIZE)))
	var h: int = int(round(pixel_height / float(CELL_SIZE)))
	init_grid(w, h)

func _setup_adjacencies() -> void:
	invalid_cell = MapCellScript.new(-1.0, -1.0)
	invalid_cell.collide_flags = MapCellScript.COLLIDE_SOLID
	
	for y in range(grid_size.y):
		for x in range(grid_size.x):
			var neighbors: Array[MapCell] = []
			neighbors.resize(8)
			for d in range(8):
				var delta: Vector2i = DIRECTION_DELTAS[d]
				var nx: int = x + delta.x
				var ny: int = y + delta.y
				if is_valid_cell_coord(nx, ny):
					neighbors[d] = cells[ny][nx]
				else:
					neighbors[d] = invalid_cell
			cells[y][x].set_adjacents(neighbors)

# ---------------------------------------------------------
# Coordinate Conversion Math (CMap_Math & CThing_Position)
# ---------------------------------------------------------

## Converts pixel/screen position to grid/cell float coordinates
func world_to_cell(world_pos: Vector2) -> Vector2:
	return Vector2(world_pos.x / float(CELL_SIZE), world_pos.y / float(CELL_SIZE))

## Converts cell float coordinate to cell discrete integer coordinates
func cell_to_grid(cell_pos: Vector2) -> Vector2i:
	return Vector2i(int(floor(cell_pos.x)), int(floor(cell_pos.y)))

## Converts pixel/screen position directly to cell integer coordinates
func world_to_grid(world_pos: Vector2) -> Vector2i:
	return Vector2i(int(floor(world_pos.x / float(CELL_SIZE))), int(floor(world_pos.y / float(CELL_SIZE))))

## Converts grid coordinate (col, row) to top-left screen pixel position
func grid_to_world(grid_pos: Vector2i) -> Vector2:
	return Vector2(grid_pos.x * CELL_SIZE, grid_pos.y * CELL_SIZE)

## Converts cell float coordinate (and optional height Z) to screen pixel position
## Port of CThing_Position.ConvertCellToScreen: (round(x * 32), round((y + z * PFactor) * 32))
func cell_to_world(cell_pos: Vector2, cell_z: float = 0.0) -> Vector2:
	return Vector2(
		round(cell_pos.x * float(CELL_SIZE)),
		round((cell_pos.y + cell_z * P_FACTOR) * float(CELL_SIZE))
	)

## Converts cell coordinate to center of cell in screen pixels
func cell_to_world_center(cell_pos: Vector2) -> Vector2:
	return Vector2(
		(floor(cell_pos.x) + 0.5) * float(CELL_SIZE),
		(floor(cell_pos.y) + 0.5) * float(CELL_SIZE)
	)

# ---------------------------------------------------------
# Cell & Bounds Queries
# ---------------------------------------------------------

func is_valid_cell_coord(x: int, y: int) -> bool:
	return x >= 0 and x < grid_size.x and y >= 0 and y < grid_size.y

func is_valid_cell_pos(pos: Vector2) -> bool:
	var gx: int = int(floor(pos.x))
	var gy: int = int(floor(pos.y))
	return is_valid_cell_coord(gx, gy)

## Get cell at grid coordinate (clamped/safe)
func get_cell(x: int, y: int) -> MapCell:
	if is_valid_cell_coord(x, y):
		return cells[y][x]
	return invalid_cell

## Get cell at float cell position
func get_cell_at_pos(pos: Vector2) -> MapCell:
	var gx: int = int(floor(pos.x))
	var gy: int = int(floor(pos.y))
	return get_cell(gx, gy)

## Get cell at screen pixel position
func get_cell_at_world_pos(world_pos: Vector2) -> MapCell:
	return get_cell_at_pos(world_to_cell(world_pos))

## Flash CMap.GetCellBounds(oRect)
func get_cell_bounds(rect: Rect2) -> Rect2i:
	var left: int = maxi(0, int(round(rect.position.x)) - 1)
	var top: int = maxi(0, int(round(rect.position.y)) - 1)
	var right: int = mini(grid_size.x - 1, int(round(rect.position.x + rect.size.x)))
	var bottom: int = mini(grid_size.y - 1, int(round(rect.position.y + rect.size.y)))
	return Rect2i(left, top, right - left, bottom - top)

## Flash CMap.GetCellBounds_Min(oRect)
func get_cell_bounds_min(rect: Rect2) -> Rect2i:
	var left: int = maxi(0, int(floor(rect.position.x)))
	var top: int = maxi(0, int(floor(rect.position.y)))
	var right: int = mini(grid_size.x - 1, int(floor(rect.position.x + rect.size.x)))
	var bottom: int = mini(grid_size.y - 1, int(floor(rect.position.y + rect.size.y)))
	return Rect2i(left, top, right - left, bottom - top)

## Flash CMap.GetCellList_Area
func get_cell_list_area(area: Rect2, min_area: bool = false) -> Array[MapCell]:
	var result: Array[MapCell] = []
	var bounds: Rect2i = get_cell_bounds_min(area) if min_area else get_cell_bounds(area)
	var right: int = bounds.position.x + bounds.size.x
	var bottom: int = bounds.position.y + bounds.size.y
	
	for y in range(bounds.position.y, bottom + 1):
		var row: Array = cells[y]
		for x in range(bounds.position.x, right + 1):
			result.append(row[x])
	return result

## Flash CMap.GetCellList_Area_FilterSessionID
func get_cell_list_area_filtered(area: Rect2, min_area: bool, session_id: int) -> Array[MapCell]:
	var result: Array[MapCell] = []
	var bounds: Rect2i = get_cell_bounds_min(area) if min_area else get_cell_bounds(area)
	var right: int = bounds.position.x + bounds.size.x
	var bottom: int = bounds.position.y + bounds.size.y
	
	for y in range(bounds.position.y, bottom + 1):
		var row: Array = cells[y]
		for x in range(bounds.position.x, right + 1):
			var cell: MapCell = row[x]
			if cell.session_id_check != session_id:
				cell.session_id_check = session_id
				result.append(cell)
	return result

# ---------------------------------------------------------
# Collision Grid Checks (CMap_Collide)
# ---------------------------------------------------------

## Check if an area circle/box in cell coords collides with static impassable cells
func is_cell_blocked(pos: Vector2, radius: float) -> bool:
	var rect: Rect2 = Rect2(pos.x - radius, pos.y - radius, radius * 2.0, radius * 2.0)
	var cell_list: Array[MapCell] = get_cell_list_area(rect, true)
	for cell in cell_list:
		if (cell.collide_flags & MapCellScript.COLLIDE_STATIC_IMPASSABLE) != 0:
			return true
	return false

## Mark rectangular cell region with collision flags (CMap_Collide.MarkArea_PP)
func mark_area(p1: Vector2i, p2: Vector2i, flags: int) -> void:
	var y1: int = clampi(mini(p1.y, p2.y), 0, grid_size.y)
	var y2: int = clampi(maxi(p1.y, p2.y), 0, grid_size.y)
	var x1: int = clampi(mini(p1.x, p2.x), 0, grid_size.x)
	var x2: int = clampi(maxi(p1.x, p2.x), 0, grid_size.x)
	
	for y in range(y1, y2):
		for x in range(x1, x2):
			cells[y][x].collide_flags |= flags

## Step movement with sliding against collision grid (CMap_Collide.Collide_Map)
func collide_map(pos: Vector2, delta: Vector2, radius: float) -> Vector2:
	var cell: MapCell = get_cell_at_pos(pos)
	if (cell.collide_flags & MapCellScript.COLLIDE_EDGE_OF_MAP) != 0:
		return pos
		
	var target: Vector2 = pos + delta
	if not is_cell_blocked(target, radius):
		return target
		
	# Try sliding along X
	var slide_x: Vector2 = Vector2(target.x, pos.y)
	if not is_cell_blocked(slide_x, radius):
		return slide_x
		
	# Try sliding along Y
	var slide_y: Vector2 = Vector2(pos.x, target.y)
	if not is_cell_blocked(slide_y, radius):
		return slide_y
		
	return pos

# ---------------------------------------------------------
# Raycast / Line of Sight (CMap_Collide.Collide_Line)
# ---------------------------------------------------------

## Casts a ray across grid cells from p1 to p2 in cell coordinates.
## step_size default is 1.0 cell. Returns collision info dictionary or empty if clear.
func collide_line(p1: Vector2, p2: Vector2, radius: float = 0.5, map_only: bool = true, step_size: float = 1.0) -> Dictionary:
	var delta: Vector2 = p2 - p1
	var length: float = delta.length()
	if is_zero_approx(length):
		return {}
		
	var steps: float = length / step_size
	var step_dir: Vector2 = delta / steps
	var cur_box_pos: Vector2 = p1
	
	var x_gradient: float = delta.y / delta.x if not is_zero_approx(delta.x) else 1e9
	var y_gradient: float = delta.x / delta.y if not is_zero_approx(delta.y) else 1e9
	var x_dir: float = signf(delta.x)
	var y_dir: float = signf(delta.y)
	
	current_session_id += 1
	var closest_hit: Dictionary = {}
	var min_dist_sqr: float = INF
	
	var remaining_steps: float = steps
	while remaining_steps > 0.0:
		var area: Rect2 = Rect2(cur_box_pos.x - radius, cur_box_pos.y - radius, radius * 2.0, radius * 2.0)
		var cell_list: Array[MapCell] = get_cell_list_area_filtered(area, false, current_session_id)
		
		for cell in cell_list:
			var hit: Dictionary = cell.line_intersection_map(p1, x_dir, y_dir, x_gradient, y_gradient)
			if not hit.is_empty():
				var d_sqr: float = (hit["poi"] as Vector2).distance_squared_to(p1)
				if d_sqr < min_dist_sqr:
					min_dist_sqr = d_sqr
					closest_hit = hit
					
		if not closest_hit.is_empty():
			return closest_hit
			
		remaining_steps -= step_size
		cur_box_pos += step_dir
		
	# Final check at p2
	var final_area: Rect2 = Rect2(p2.x - radius, p2.y - radius, radius * 2.0, radius * 2.0)
	var final_cells: Array[MapCell] = get_cell_list_area_filtered(final_area, false, current_session_id)
	for cell in final_cells:
		var hit: Dictionary = cell.line_intersection_map(p1, x_dir, y_dir, x_gradient, y_gradient)
		if not hit.is_empty():
			var d_sqr: float = (hit["poi"] as Vector2).distance_squared_to(p1)
			if d_sqr < min_dist_sqr:
				min_dist_sqr = d_sqr
				closest_hit = hit
				
	return closest_hit

## Quick boolean line of sight check between two points in cell coordinates
func has_line_of_sight(from_pos: Vector2, to_pos: Vector2, radius: float = 0.2) -> bool:
	var hit: Dictionary = collide_line(from_pos, to_pos, radius, true)
	return hit.is_empty()
