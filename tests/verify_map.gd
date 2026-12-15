extends SceneTree

func _init() -> void:
	print("--- TESTING MAP_CELL & MAP_GRID ---")
	var cell_script = load("res://world/map_cell.gd")
	var grid_script = load("res://world/map_grid.gd")
	
	# Test MapCell creation and constants
	var cell = cell_script.new(5.0, 10.0)
	assert(cell.position == Vector2(5.0, 10.0), "MapCell position mismatch")
	assert(cell.p2 == Vector2(6.0, 11.0), "MapCell p2 mismatch")
	assert(cell.centre == Vector3(5.5, 10.5, 0.0), "MapCell centre mismatch")
	assert(cell.is_walkable(), "New cell should be walkable")
	
	cell.collide_flags |= cell_script.COLLIDE_SOLID
	assert(cell.is_solid(), "Cell should be solid")
	assert(not cell.is_walkable(), "Solid cell should not be walkable")
	print("[PASS] MapCell constants & state flags")
	
	# Test MapGrid creation & boundaries
	var grid = grid_script.new(20, 15)
	assert(grid.grid_size == Vector2i(20, 15), "Grid size mismatch")
	assert(grid.world_size == Vector2(640, 480), "World size mismatch")
	
	# Check border cells have COLLIDE_EDGE_OF_MAP and COLLIDE_SOLID
	var top_left = grid.call("get_cell", 0, 0)
	assert(top_left.is_solid(), "Border cell should be solid")
	assert((top_left.collide_flags & cell_script.COLLIDE_EDGE_OF_MAP) != 0, "Border cell should have COLLIDE_EDGE_OF_MAP")
	
	# Check inner cell is free
	var inner = grid.call("get_cell", 5, 5)
	assert(not inner.is_solid(), "Inner cell should not be solid")
	assert(inner.east == grid.call("get_cell", 6, 5), "Inner east adjacent mismatch")
	assert(inner.north == grid.call("get_cell", 5, 4), "Inner north adjacent mismatch")
	assert(inner.south == grid.call("get_cell", 5, 6), "Inner south adjacent mismatch")
	assert(inner.west == grid.call("get_cell", 4, 5), "Inner west adjacent mismatch")
	print("[PASS] MapGrid initialization & adjacency links")
	
	# Test coordinate conversions
	var world_p = Vector2(96.0, 160.0)
	var cell_p = grid.call("world_to_cell", world_p)
	assert(cell_p == Vector2(3.0, 5.0), "world_to_cell mismatch")
	assert(grid.call("cell_to_world", cell_p) == world_p, "cell_to_world mismatch")
	assert(grid.call("world_to_grid", world_p) == Vector2i(3, 5), "world_to_grid mismatch")
	assert(grid.call("grid_to_world", Vector2i(3, 5)) == world_p, "grid_to_world mismatch")
	print("[PASS] Coordinate conversions")
	
	# Test collision sliding
	inner.collide_flags |= cell_script.COLLIDE_SOLID # block (5, 5)
	var start_pos = Vector2(4.2, 5.5)
	var delta = Vector2(0.5, 0.0) # move into (5, 5)
	var moved = grid.call("collide_map", start_pos, delta, 0.4)
	assert(moved.x < 4.7, "Should collide and not penetrate solid cell")
	print("[PASS] Collision detection and sliding")
	
	# Test line of sight
	assert(not grid.call("has_line_of_sight", Vector2(3.5, 5.5), Vector2(6.5, 5.5), 0.2), "Line of sight should be blocked by (5,5)")
	assert(grid.call("has_line_of_sight", Vector2(3.5, 3.5), Vector2(6.5, 3.5), 0.2), "Line of sight should be clear along row 3")
	print("[PASS] Line of sight & raycasting")
	
	print("--- ALL MAP TESTS PASSED ---")
	quit(0)
