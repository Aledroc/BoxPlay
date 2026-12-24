class_name MissionSector
extends RefCounted

## Registry of the whole-sector paintings and the analyser that reads the
## terrain straight off the picture.
##
## A sector is one continuous 4096x4096 Vietnam battlefield. The game does not
## place tiles any more: the painting is the ground of the whole 4800x4800
## operation area. The analyser reads the painting down to a 24x24 terrain
## grid, so the water, jungle and rock the player collides with are exactly
## the water, jungle and rock he can see.

const SECTOR_ART_SIZE: float = 4096.0

## The sector is cut into GRID x GRID analysis cells of 200 px.
const GRID: int = 24
const CELL_PX: float = 200.0

const GROUND: int = 0
const WATER: int = 1
const JUNGLE: int = 2
const ROCK: int = 3

const DEFINITIONS: Array[Dictionary] = [
	{"id": "sector_01_river_crossing", "tex": "res://assets/missions/sectors/sector_01.jpg"},
	{"id": "sector_02_west_river", "tex": "res://assets/missions/sectors/sector_02.jpg"},
	{"id": "sector_03_delta", "tex": "res://assets/missions/sectors/sector_03.jpg"}
]

static var _cache: Dictionary = {}


static func count() -> int:
	return DEFINITIONS.size()


static func id_at(index: int) -> String:
	return str(DEFINITIONS[posmod(index, DEFINITIONS.size())].get("id", ""))


static func by_id(sector_id: String) -> Dictionary:
	for d in DEFINITIONS:
		if str(d.get("id", "")) == sector_id:
			return d
	return DEFINITIONS[0]


## Reads the painting and returns its terrain grid (GRID x GRID class ids).
static func analyze(sector_id: String) -> Dictionary:
	if not _cache.has(sector_id):
		var def := by_id(sector_id)
		var result:Dictionary={"ok":false,"grid":[]}
		# The exact original 24×24 Godot classification is retained in a
		# compact semantic resource, independent of decorative JPG quality.
		var parsed:Variant=JSON.parse_string(FileAccess.get_file_as_string("res://assets/missions/sector_grid.json"))
		if parsed is Dictionary and parsed.has(str(def.get("id",""))):
			result={"ok":true,"grid":parsed[str(def["id"])]}
		else:
			var bytes:=FileAccess.get_file_as_bytes(str(def.get("tex","")))
			var img:=Image.new()
			if bytes.size()>0 and img.load_jpg_from_buffer(bytes)==OK:
				img.resize(GRID,GRID,Image.INTERPOLATE_BILINEAR)
				result={"ok":true,"grid":_classify(img)}
		_cache[sector_id]=result
	var cached: Dictionary = _cache[sector_id]
	return {"ok": bool(cached.get("ok", false)), "grid": copy_grid(cached.get("grid", []))}


## Deep copy of a terrain grid - the routes are carved into the copy.
static func copy_grid(grid: Array) -> Array:
	var out: Array = []
	for row in grid:
		out.append((row as Array).duplicate())
	return out


static func _classify(img: Image) -> Array:
	var out: Array = []
	for y in range(GRID):
		var row: Array = []
		for x in range(GRID):
			row.append(_class_of(img.get_pixel(x, y)))
		out.append(row)
	return out


## One pixel of the painting decides what it is: teal water, dark green
## jungle canopy, neutral grey stone or plain ground.
static func _class_of(c: Color) -> int:
	var r := c.r
	var g := c.g
	var b := c.b
	var mx := maxf(r, maxf(g, b))
	var mn := minf(r, minf(g, b))
	var spread := mx - mn
	if b > r + 0.05 and mx > 0.25 and (g > r + 0.01 or b > g):
		return WATER
	if g > r * 1.14 and g > b * 1.10 and g < 0.62 and spread > 0.07:
		return JUNGLE
	if spread < 0.13 and mx > 0.40 and mx < 0.96:
		return ROCK
	return GROUND


static func cell_at(grid: Array, x: int, y: int) -> int:
	if y < 0 or y >= grid.size():
		return GROUND
	var row: Array = grid[y]
	if x < 0 or x >= row.size():
		return GROUND
	return int(row[x])


static func is_solid(cls: int) -> bool:
	return cls == JUNGLE or cls == ROCK


## How much of a logical 6x6 cell is free ground (0..1).
static func open_ratio(grid: Array, cell_x: int, cell_y: int, logical_cols: int, logical_rows: int) -> float:
	var step_x := maxi(1, int(GRID / maxi(1, logical_cols)))
	var step_y := maxi(1, int(GRID / maxi(1, logical_rows)))
	var free := 0
	var total := 0
	for y in range(cell_y * step_y, mini((cell_y + 1) * step_y, GRID)):
		for x in range(cell_x * step_x, mini((cell_x + 1) * step_x, GRID)):
			total += 1
			if not is_solid(cell_at(grid, x, y)):
				free += 1
	if total == 0:
		return 0.0
	return float(free) / float(total)


## Analysis cell in the middle of a logical 6x6 cell.
static func analysis_cell(cell: Vector2i, logical_cols: int, logical_rows: int) -> Vector2i:
	var step_x := maxi(1, int(GRID / maxi(1, logical_cols)))
	var step_y := maxi(1, int(GRID / maxi(1, logical_rows)))
	return Vector2i(cell.x * step_x + step_x / 2, cell.y * step_y + step_y / 2)


## Clears the solid cells on an L shaped path, so the player can always walk
## from the landing zone to a station and to the extraction pad.
static func carve_path(grid: Array, from_cell: Vector2i, to_cell: Vector2i) -> void:
	var x := from_cell.x
	var y := from_cell.y
	while x != to_cell.x:
		_clear(grid, x, y)
		x += signi(to_cell.x - x)
	while y != to_cell.y:
		_clear(grid, x, y)
		y += signi(to_cell.y - y)
	_clear(grid, x, y)


static func _clear(grid: Array, x: int, y: int) -> void:
	if y < 0 or y >= grid.size():
		return
	var row: Array = grid[y]
	if x < 0 or x >= row.size():
		return
	if is_solid(int(row[x])):
		row[x] = GROUND


## True when a path of free ground connects the two analysis cells.
static func connected(grid: Array, from_cell: Vector2i, to_cell: Vector2i) -> bool:
	var seen := {}
	var queue: Array[Vector2i] = [from_cell]
	seen[from_cell] = true
	while not queue.is_empty():
		var c: Vector2i = queue.pop_back()
		if c == to_cell:
			return true
		for step in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var n := Vector2i(c.x + step.x, c.y + step.y)
			if n.x < 0 or n.y < 0 or n.x >= GRID or n.y >= GRID:
				continue
			if seen.has(n):
				continue
			if is_solid(cell_at(grid, n.x, n.y)):
				continue
			seen[n] = true
			queue.append(n)
	return false


## Merges the terrain grid into world space boxes: water (wadeable), jungle
## and rock (solid cover).
static func build_boxes(grid: Array) -> Array[Dictionary]:
	var runs_by_row: Array = []
	var out: Array[Dictionary] = []
	for y in range(GRID):
		var runs: Array = []
		var x := 0
		while x < GRID:
			var cls := cell_at(grid, x, y)
			if cls == GROUND:
				x += 1
				continue
			var start := x
			while x < GRID and cell_at(grid, x, y) == cls:
				x += 1
			runs.append({"cls": cls, "x0": start, "x1": x - 1})
		for run in runs:
			var merged := false
			for prev in runs_by_row:
				if int(prev["cls"]) == int(run["cls"]) and int(prev["x0"]) == int(run["x0"]) and int(prev["x1"]) == int(run["x1"]):
					prev["y1"] = y
					merged = true
					break
			if not merged:
				out.append({"cls": int(run["cls"]), "x0": int(run["x0"]), "x1": int(run["x1"]), "y0": y, "y1": y})
		runs_by_row = runs

	var boxes: Array[Dictionary] = []
	for b in out:
		var cls := int(b["cls"])
		var kind := "rock"
		var passable := false
		if cls == WATER:
			kind = "water"
			passable = true
		elif cls == JUNGLE:
			kind = "jungle"
		var x0 := float(int(b["x0"])) * CELL_PX
		var x1 := float(int(b["x1"]) + 1) * CELL_PX
		var y0 := float(int(b["y0"])) * CELL_PX
		var y1 := float(int(b["y1"]) + 1) * CELL_PX
		var w := x1 - x0
		var h := y1 - y0
		var center := Vector2((x0 + x1) * 0.5, (y0 + y1) * 0.5)
		boxes.append({
			"type": "box",
			"kind": kind,
			"passable": passable,
			"pos": center,
			"size": Vector2(w, h),
			"radius": maxf(w, h) * 0.5,
			"bound_r": sqrt(w * w + h * h) * 0.5,
			"rot": 0.0,
			"pts": box_points(center, Vector2(w, h), 0.0)
		})
	return boxes


## Four corners of a box, used by the tactical map.
static func box_points(center: Vector2, box_size: Vector2, rot: float) -> PackedVector2Array:
	var hw := box_size.x * 0.5
	var hh := box_size.y * 0.5
	var ca := cos(rot)
	var sa := sin(rot)
	var pts := PackedVector2Array()
	for lp in [Vector2(-hw, -hh), Vector2(hw, -hh), Vector2(hw, hh), Vector2(-hw, hh)]:
		pts.append(center + Vector2(lp.x * ca - lp.y * sa, lp.x * sa + lp.y * ca))
	return pts
