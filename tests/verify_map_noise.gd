extends Node2D

const MapNoiseScript = preload("res://world/missions/map_noise.gd")

var _failed: bool = false


func _check(cond: bool, msg: String) -> void:
	if not cond:
		_failed = true
		push_error("ASSERTION FAILED: " + msg)


func _ready() -> void:
	print("--- VERIFYING MAP NOISE ---")
	call_deferred("_run_tests")


func _run_tests() -> void:
	for seed_id in 4:
		var data := MapNoiseScript.generate(seed_id,128)
		var grid: PackedByteArray = data.biome_grid
		var lead: int = MapNoiseScript.ROTATION[seed_id]
		_check(grid.count(lead)==roundi(.70*grid.size()),"dominant biome area")
		for i in 128:
			for p in [i,127*128+i,i*128,i*128+127]:
				_check(grid[p]==lead,"perimeter follows biome")
	var d1: Dictionary = MapNoiseScript.generate(12345)
	var required_keys := ["seed", "mask_size", "height", "moisture", "detail", "biome", "biome_grid", "splat"]
	for k in required_keys:
		_check(d1.has(k), "Missing key: " + k)

	if not _failed:
		var h_img: Image = d1["height"]
		var m_img: Image = d1["moisture"]
		var dt_img: Image = d1["detail"]
		var b_img: Image = d1["biome"]
		var sp_img: Image = d1["splat"]
		var b_grid: PackedByteArray = d1["biome_grid"]

		_check(h_img.get_width() == 256 and h_img.get_height() == 256, "height size must be 256x256")
		_check(m_img.get_width() == 256 and m_img.get_height() == 256, "moisture size must be 256x256")
		_check(dt_img.get_width() == 256 and dt_img.get_height() == 256, "detail size must be 256x256")
		_check(b_img.get_width() == 256 and b_img.get_height() == 256, "biome size must be 256x256")
		_check(sp_img.get_width() == 256 and sp_img.get_height() == 256, "splat size must be 256x256")
		_check(b_grid.size() == 256 * 256, "biome_grid size must be 256*256")

		# Determinism
		var d2: Dictionary = MapNoiseScript.generate(12345)
		_check(h_img.get_data() == d2["height"].get_data(), "height must be deterministic")
		_check(m_img.get_data() == d2["moisture"].get_data(), "moisture must be deterministic")
		_check(b_grid == d2["biome_grid"], "biome_grid must be deterministic")
		_check(sp_img.get_data() == d2["splat"].get_data(), "splat must be deterministic")

		# Variability
		var d3: Dictionary = MapNoiseScript.generate(99999)
		_check(h_img.get_data() != d3["height"].get_data(), "different seeds must produce different height")

		# Biome diversity
		var seen := {}
		for i in range(b_grid.size()):
			seen[int(b_grid[i])] = true
		print("Unique biomes found for seed 12345: ", seen.keys())
		_check(seen.size() >= 3, "Expected >= 3 distinct biomes, got " + str(seen.size()))

		# Sample helpers
		for pos in [Vector2(0, 0), Vector2(2400, 2400), Vector2(-500, 9999)]:
			var sb: int = MapNoiseScript.sample_biome(d1, pos)
			var sh: float = MapNoiseScript.sample_height(d1, pos)
			var sm: float = MapNoiseScript.sample_moisture(d1, pos)
			var sw: bool = MapNoiseScript.is_swamp_water(d1, pos)
			_check(sb >= 0 and sb <= 5, "sample_biome out of range at " + str(pos))
			_check(sh >= 0.0 and sh <= 1.0, "sample_height out of range at " + str(pos))
			_check(sm >= 0.0 and sm <= 1.0, "sample_moisture out of range at " + str(pos))
			_check(typeof(sw) == TYPE_BOOL, "is_swamp_water must return bool")

	if _failed:
		printerr("\n>>> MAP NOISE TESTS FAILED! <<<")
		get_tree().quit(1)
		return

	print("\n--- ALL MAP NOISE TESTS PASSED ---")
	get_tree().quit(0)
