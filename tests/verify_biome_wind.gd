extends Node

var failures: Array[String] = []

func check(ok: bool, msg: String) -> void:
	if not ok:
		failures.append(msg)

func _ready() -> void:
	call_deferred("_run")

func _run() -> void:
	var plan := MissionGenerator.generate(777, 1)
	var room := load("res://world/missions/mission_strip_room.tscn").instantiate() as MissionStripRoom
	room.configure_from_plan(plan)
	add_child(room)
	await get_tree().process_frame

	var atmo := room.get_atmosphere()
	check(is_instance_valid(atmo), "atmosphere created")
	var wind := atmo.get_wind_fx() if is_instance_valid(atmo) else null
	check(is_instance_valid(wind), "BiomeWindFx created")
	if not is_instance_valid(wind):
		_finish()
		return

	var swirls := wind.get_node_or_null("WindGroundSwirls") as Node2D
	var leaves := wind.get_node_or_null("WindLeaves") as Node2D
	check(swirls != null and swirls.z_index == 1, "WindGroundSwirls layer z_index == 1")
	check(leaves != null and leaves.z_index == 13, "WindLeaves layer z_index == 13")

	# No collision or navigation nodes inside BiomeWindFx
	for n in _all_descendants(wind):
		check(not (n is CollisionObject2D) and not (n is CollisionShape2D) and not (n is NavigationRegion2D),
			"wind FX must not create collision/nav nodes: " + n.name)

	var limits: Dictionary = wind.get_pool_limits()
	var max_r: int = int(limits["max_ribbons"])
	var max_l: int = int(limits["max_leaves"])

	# Calm weather
	room.set_rain_enabled(false)
	room.set_fog_enabled(false)
	atmo.set_wind_gust_override(0.0)
	wind.step_simulation(0.05)
	room._sync_biome_wind()
	var calm_strength: float = float(wind.get_wind_strength())
	var calm_ribbons: int = int(wind.get_active_ribbon_count())
	var calm_leaves: int = int(wind.get_active_leaf_count())

	# Gust
	atmo.set_wind_gust_override(1.0)
	for _i in range(25):
		wind.step_simulation(0.05)
	room._sync_biome_wind()
	var gust_strength: float = float(wind.get_wind_strength())
	var gust_ribbons: int = int(wind.get_active_ribbon_count())
	var gust_leaves: int = int(wind.get_active_leaf_count())

	# Rain + moderate gust
	room.set_rain_enabled(true)
	atmo.set_wind_gust_override(0.5)
	for _i in range(25):
		wind.step_simulation(0.05)
	room._sync_biome_wind()
	var rain_strength: float = float(wind.get_wind_strength())
	var rain_dir: Vector2 = wind.get_wind_direction()
	var rain_vel: Vector2 = wind.get_wind_velocity()
	var rain_phase: float = float(wind.get_wind_phase())

	check(calm_strength < gust_strength, "calm strength (%.2f) < gust strength (%.2f)" % [calm_strength, gust_strength])
	check(calm_strength < rain_strength, "calm strength (%.2f) < rain strength (%.2f)" % [calm_strength, rain_strength])
	check(calm_ribbons < gust_ribbons and gust_ribbons <= max_r, "ribbons scale within pool: calm=%d gust=%d max=%d" % [calm_ribbons, gust_ribbons, max_r])
	check(calm_leaves < gust_leaves and gust_leaves <= max_l, "leaves scale within pool: calm=%d gust=%d max=%d" % [calm_leaves, gust_leaves, max_l])
	check(absf(rain_dir.length() - 1.0) < 0.001, "wind direction is unit vector")
	check(rain_dir.dot(rain_vel.normalized()) > 0.999, "wind velocity aligned with direction")

	# Verify foliage_sway shader uniforms match BiomeWindFx
	var synced_mats := 0
	for mat in room._airlift_materials:
		if is_instance_valid(mat) and mat.shader and mat.shader.resource_path.ends_with("foliage_sway.gdshader"):
			synced_mats += 1
			var m_dir: Vector2 = mat.get_shader_parameter("wind_dir")
			var m_str: float = float(mat.get_shader_parameter("wind_strength"))
			var m_phase: float = float(mat.get_shader_parameter("wind_phase"))
			check(m_dir.distance_to(rain_dir) < 0.001, "foliage wind_dir synced")
			check(absf(m_str - rain_strength) < 0.001, "foliage wind_strength synced")
			check(absf(m_phase - rain_phase) < 0.001, "foliage wind_phase synced")
	check(synced_mats > 0, "at least one foliage_sway material synced")

	print("BIOME_WIND calm=%.2f(%dr/%dl) gust=%.2f(%dr/%dl) rain=%.2f synced_mats=%d dir=%s" % [
		calm_strength, calm_ribbons, calm_leaves,
		gust_strength, gust_ribbons, gust_leaves,
		rain_strength, synced_mats, str(rain_dir)
	])
	room.queue_free()
	await get_tree().process_frame
	_finish()

func _finish() -> void:
	if failures.is_empty():
		print("PASS verify_biome_wind")
		get_tree().quit(0)
	else:
		for f in failures:
			printerr("FAIL: " + f)
		get_tree().quit(1)

func _all_descendants(node: Node) -> Array[Node]:
	var out: Array[Node] = []
	for c in node.get_children():
		out.append(c)
		out.append_array(_all_descendants(c))
	return out
