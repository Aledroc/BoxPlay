class_name BiomeWindFx
extends Node2D

## Bounded, deterministic ambient wind presentation for Vietnam mission biomes.
## Visual-only: no collisions, navigation changes, or gameplay physics.
## Draws tapered isometric spiral gusts and two-facet stylized leaves.

const MAX_RIBBONS: int = 5
const MAX_LEAVES: int = 12
const BASE_WIND_SPEED: float = 135.0
const ISO_Y_SQUASH: float = 0.68

var _biome: String = "jungle"
var _map_w: float = 4800.0
var _map_h: float = 4800.0
var _rng := RandomNumberGenerator.new()

var _base_angle: float = 0.24
var _direction: Vector2 = Vector2(0.92, 0.39)
var _strength: float = 0.35
var _gust_factor: float = 0.0
var _gust_override: float = -1.0
var _phase: float = 0.0
var _time: float = 0.0

var _rain_enabled: bool = false
var _fog_enabled: bool = false
var _darkness: float = 0.0

var _active_ribbons: int = 4
var _active_leaves: int = 10
var _ribbons: Array[Dictionary] = []
var _leaves: Array[Dictionary] = []

var _ground_swirl_layer: Node2D = null
var _leaf_layer: Node2D = null
var _leaf_palette: Array[Color] = []
var _ribbon_color: Color = Color(0.95, 0.91, 0.76, 0.30)
var _focus_rect: Rect2 = Rect2(0.0, 0.0, 1280.0, 720.0)


func configure(biome: String, map_w: float, map_h: float, seed_val: int, rain_enabled: bool = false, fog_enabled: bool = false) -> void:
	_biome = biome
	_map_w = maxf(map_w, 640.0)
	_map_h = maxf(map_h, 480.0)
	_rain_enabled = rain_enabled
	_fog_enabled = fog_enabled
	_darkness = 0.0
	_rng.seed = seed_val ^ 0x51A7

	var sign_dir := 1.0 if (_rng.randi() % 2 == 0) else -1.0
	_base_angle = _rng.randf_range(0.14, 0.42) * sign_dir
	_direction = Vector2.from_angle(_base_angle).normalized()
	_time = _rng.randf_range(0.0, 20.0)
	_phase = _rng.randf_range(0.0, TAU)
	_gust_override = -1.0

	_setup_palette()
	_ensure_layers()
	_init_pools()
	_update_focus_rect()
	_update_wind_metrics(0.0)
	_recycle_all_to_focus()


func _setup_palette() -> void:
	match _biome:
		"swamp", "marsh":
			_ribbon_color = Color(0.86, 0.94, 0.82, 0.22)
			_leaf_palette = [
				Color(0.58, 0.72, 0.30, 1.0),
				Color(0.74, 0.68, 0.30, 1.0),
				Color(0.42, 0.59, 0.25, 1.0),
				Color(0.78, 0.57, 0.26, 1.0),
			]
		"rocky", "highland":
			_ribbon_color = Color(0.97, 0.90, 0.72, 0.22)
			_leaf_palette = [
				Color(0.84, 0.69, 0.34, 1.0),
				Color(0.86, 0.56, 0.28, 1.0),
				Color(0.64, 0.70, 0.32, 1.0),
				Color(0.80, 0.72, 0.40, 1.0),
			]
		_:
			_ribbon_color = Color(0.97, 0.94, 0.80, 0.22)
			_leaf_palette = [
				Color(0.66, 0.77, 0.31, 1.0),
				Color(0.85, 0.70, 0.32, 1.0),
				Color(0.46, 0.66, 0.26, 1.0),
				Color(0.80, 0.54, 0.24, 1.0),
			]


func _ensure_layers() -> void:
	if not is_instance_valid(_ground_swirl_layer):
		_ground_swirl_layer = Node2D.new()
		_ground_swirl_layer.name = "WindGroundSwirls"
		_ground_swirl_layer.z_index = 1
		add_child(_ground_swirl_layer)
		_ground_swirl_layer.draw.connect(_draw_ground_swirls)
	if not is_instance_valid(_leaf_layer):
		_leaf_layer = Node2D.new()
		_leaf_layer.name = "WindLeaves"
		_leaf_layer.z_index = 13
		add_child(_leaf_layer)
		_leaf_layer.draw.connect(_draw_leaves)


func _shuffled_slots(count: int) -> Array[int]:
	var slots: Array[int] = []
	for i in range(count):
		slots.append(i)
	for i in range(count - 1, 0, -1):
		var j := _rng.randi_range(0, i)
		var tmp := slots[i]
		slots[i] = slots[j]
		slots[j] = tmp
	return slots


func _init_pools() -> void:
	_ribbons.clear()
	var ribbon_slots := _shuffled_slots(MAX_RIBBONS)
	for i in range(MAX_RIBBONS):
		_ribbons.append({
			"pos": Vector2.ZERO,
			"life": lerpf(0.08, 0.92, float(i) / float(MAX_RIBBONS)),
			"duration": _rng.randf_range(4.5, 7.0),
			"length": _rng.randf_range(135.0, 220.0),
			"spiral_r": _rng.randf_range(26.0, 44.0),
			"turns": _rng.randf_range(1.20, 1.55),
			"wave_amp": _rng.randf_range(14.0, 24.0),
			"curl_sign": 1.0 if i % 2 == 0 else -1.0,
			"speed_mult": _rng.randf_range(0.72, 1.22),
			"width": _rng.randf_range(4.8, 7.6),
			"grid_slot": ribbon_slots[i],
		})
	_leaves.clear()
	var leaf_slots := _shuffled_slots(MAX_LEAVES)
	for i in range(MAX_LEAVES):
		_leaves.append({
			"pos": Vector2.ZERO,
			"life": lerpf(0.06, 0.94, float(i) / float(MAX_LEAVES)),
			"duration": _rng.randf_range(4.5, 7.5),
			"size": _rng.randf_range(3.2, 5.4),
			"rot": _rng.randf_range(0.0, TAU),
			"spin": _rng.randf_range(-2.8, 2.8),
			"wobble_freq": _rng.randf_range(2.2, 4.6),
			"wobble_amp": _rng.randf_range(14.0, 32.0),
			"wobble_phase": _rng.randf_range(0.0, TAU),
			"speed_mult": _rng.randf_range(0.82, 1.38),
			"color_idx": i % maxi(1, _leaf_palette.size()),
			"curve": _rng.randf_range(-0.30, 0.30),
			"hover_h": _rng.randf_range(6.0, 14.0),
			"grid_slot": leaf_slots[i],
		})


func set_weather_state(rain: bool, fog: bool, darkness_val: float) -> void:
	_rain_enabled = rain
	_fog_enabled = fog
	_darkness = clampf(darkness_val, 0.0, 1.0)
	_update_wind_metrics(0.0)


func set_gust_override(value: float) -> void:
	_gust_override = value
	_update_wind_metrics(0.0)


func get_wind_direction() -> Vector2:
	return _direction


func get_wind_strength() -> float:
	return _strength


func get_wind_velocity() -> Vector2:
	return _direction * _strength * BASE_WIND_SPEED


func get_gust_factor() -> float:
	return _gust_factor


func get_wind_phase() -> float:
	return _phase


func get_active_ribbon_count() -> int:
	return _active_ribbons


func get_active_leaf_count() -> int:
	return _active_leaves


func get_pool_limits() -> Dictionary:
	return {"max_ribbons": MAX_RIBBONS, "max_leaves": MAX_LEAVES}


const SIM_INTERVAL: float = 1.0 / 30.0
var _sim_accum: float = 0.0

func _process(delta: float) -> void:
	_sim_accum += delta
	if _sim_accum < SIM_INTERVAL:
		return
	var step_dt := _sim_accum
	_sim_accum = 0.0
	step_simulation(step_dt)


func step_simulation(delta: float) -> void:
	var dt := clampf(delta, 0.0, 0.1)
	_update_focus_rect()
	_update_wind_metrics(dt)
	_step_ribbons(dt)
	_step_leaves(dt)
	if is_visible_in_tree():
		if is_instance_valid(_ground_swirl_layer):
			_ground_swirl_layer.queue_redraw()
		if is_instance_valid(_leaf_layer):
			_leaf_layer.queue_redraw()


func _update_wind_metrics(dt: float) -> void:
	_time += dt
	var target_gust: float
	if _gust_override >= 0.0:
		target_gust = clampf(_gust_override, 0.0, 1.0)
	else:
		var slow := 0.5 + 0.5 * sin(_time * 0.14)
		var pulse := pow(maxf(0.0, sin(_time * 0.31 + 1.3)), 4.0)
		target_gust = clampf(slow * 0.32 + pulse * 0.68, 0.0, 1.0)
	if dt <= 0.0:
		_gust_factor = target_gust
	else:
		_gust_factor = move_toward(_gust_factor, target_gust, dt * 1.4)

	var angle_drift := sin(_time * 0.19) * 0.11 + cos(_time * 0.43) * 0.05
	_direction = Vector2.from_angle(_base_angle + angle_drift).normalized()

	var base_strength := lerpf(0.28, 1.18, _gust_factor)
	if _fog_enabled:
		base_strength *= 0.90
	if _rain_enabled:
		base_strength += 0.55 + _gust_factor * 0.42
	_strength = clampf(base_strength, 0.22, 2.15)
	_phase += dt * (1.2 + _strength * 1.45)

	var weather_boost := 0.28 if _rain_enabled else 0.0
	var intensity := clampf(_gust_factor * 0.75 + weather_boost, 0.0, 1.0)
	_active_ribbons = clampi(roundi(lerpf(1.0, float(MAX_RIBBONS), intensity)), 1, MAX_RIBBONS)
	_active_leaves = clampi(roundi(lerpf(3.0, float(MAX_LEAVES), intensity)), 2, MAX_LEAVES)


func _update_focus_rect() -> void:
	var vp := get_viewport()
	var cam := vp.get_camera_2d() if vp else null
	if cam != null:
		var center := to_local(cam.get_screen_center_position())
		var zoom := cam.zoom
		var vrect := vp.get_visible_rect().size
		var size := Vector2(vrect.x / maxf(zoom.x, 0.25) + 120.0, vrect.y / maxf(zoom.y, 0.25) + 120.0)
		_focus_rect = Rect2(center - size * 0.5, size)
	else:
		var size := Vector2(1280.0, 720.0)
		_focus_rect = Rect2(Vector2(_map_w, _map_h) * 0.5 - size * 0.5, size)


func _stratified_point(rect: Rect2, slot_idx: int, cols: int, rows: int) -> Vector2:
	var c := slot_idx % cols
	var r := (slot_idx / cols) % rows
	var cw := rect.size.x / float(cols)
	var ch := rect.size.y / float(rows)
	var cx := rect.position.x + (float(c) + 0.5) * cw
	var cy := rect.position.y + (float(r) + 0.5) * ch
	return Vector2(
		cx + _rng.randf_range(-cw * 0.30, cw * 0.30),
		cy + _rng.randf_range(-ch * 0.30, ch * 0.30)
	)


func _recycle_all_to_focus() -> void:
	var inner_r := _focus_rect.grow(-60.0)
	for i in range(_ribbons.size()):
		var r := _ribbons[i]
		r["pos"] = _stratified_point(inner_r, int(r["grid_slot"]), 4, 3)
		r["life"] = lerpf(0.18, 0.84, float(i) / float(maxi(1, _ribbons.size() - 1)))
	var inner_l := _focus_rect.grow(-40.0)
	for i in range(_leaves.size()):
		var lf := _leaves[i]
		lf["pos"] = _stratified_point(inner_l, int(lf["grid_slot"]), 7, 4)
		lf["life"] = lerpf(0.12, 0.88, float(i) / float(maxi(1, _leaves.size() - 1)))


func _spawn_on_upwind_edge(slot_idx: int = 0, slot_count: int = 1) -> Vector2:
	var perp := Vector2(-_direction.y, _direction.x)
	var center := _focus_rect.get_center()
	var half_span := _focus_rect.size.length() * 0.42
	var upwind := center - _direction * (_focus_rect.size.x * 0.44)
	var span_pos := 0.0
	if slot_count > 1:
		var band := lerpf(-half_span * 0.82, half_span * 0.82, float(slot_idx) / float(slot_count - 1))
		var jitter := (half_span * 1.64 / float(slot_count)) * 0.35
		span_pos = band + _rng.randf_range(-jitter, jitter)
	else:
		span_pos = _rng.randf_range(-half_span * 0.82, half_span * 0.82)
	return upwind + perp * span_pos


func _step_ribbons(dt: float) -> void:
	var vel := _direction * (_strength * BASE_WIND_SPEED * 0.68)
	for i in range(_active_ribbons):
		var r := _ribbons[i]
		r["pos"] = (r["pos"] as Vector2) + vel * float(r["speed_mult"]) * dt
		r["life"] = float(r["life"]) + dt / maxf(0.5, float(r["duration"]))
		if float(r["life"]) >= 1.0 or not _focus_rect.grow(110.0).has_point(r["pos"] as Vector2):
			r["life"] = 0.05
			r["pos"] = _spawn_on_upwind_edge(int(r["grid_slot"]), MAX_RIBBONS)


func _step_leaves(dt: float) -> void:
	var vel := _direction * (_strength * BASE_WIND_SPEED * 0.64)
	var perp := Vector2(-_direction.y, _direction.x)
	for i in range(_active_leaves):
		var lf := _leaves[i]
		var life := float(lf["life"]) + dt / maxf(0.5, float(lf["duration"]))
		var wobble := sin(_time * float(lf["wobble_freq"]) + float(lf["wobble_phase"])) * float(lf["wobble_amp"]) * (0.45 + _gust_factor * 0.75)
		lf["pos"] = (lf["pos"] as Vector2) + (vel * float(lf["speed_mult"]) + perp * wobble) * dt
		lf["rot"] = float(lf["rot"]) + float(lf["spin"]) * (0.65 + _strength * 0.6) * dt
		lf["life"] = life
		if life >= 1.0 or not _focus_rect.grow(110.0).has_point(lf["pos"] as Vector2):
			lf["life"] = 0.05
			lf["pos"] = _spawn_on_upwind_edge(int(lf["grid_slot"]), MAX_LEAVES)


func _build_swirl_points(r: Dictionary, head_u: float, tail_u: float) -> PackedVector2Array:
	var perp := Vector2(-_direction.y, _direction.x)
	var origin: Vector2 = r["pos"]
	var len_px := float(r["length"]) * (0.78 + _gust_factor * 0.42)
	var wave_amp := float(r["wave_amp"]) * (0.75 + _gust_factor * 0.45)
	var spiral_r := float(r["spiral_r"]) * (0.80 + _gust_factor * 0.42)
	var turns := float(r["turns"])
	var csign := float(r["curl_sign"])
	var curl_center := origin + perp * (csign * spiral_r * ISO_Y_SQUASH)
	var base_ang := (Vector2(-perp.x, -perp.y) * csign).angle()
	var steps := 30
	var pts := PackedVector2Array()
	for s in range(steps + 1):
		var u := lerpf(tail_u, head_u, float(s) / float(steps))
		if u <= 0.52:
			var k := u / 0.52
			var dist := (1.0 - k) * len_px
			var sway := sin(k * PI * 1.45) * wave_amp * csign * (1.0 - k * 0.35)
			pts.append(origin - _direction * dist + perp * (sway * ISO_Y_SQUASH))
		else:
			var k := (u - 0.52) / 0.48
			var ang := base_ang + csign * k * turns * TAU
			var rad := spiral_r * lerpf(1.0, 0.24, pow(k, 0.9))
			var offset := Vector2.from_angle(ang) * rad
			offset.y *= ISO_Y_SQUASH
			pts.append(curl_center + offset)
	return pts


func _draw_tapered_ribbon(layer: Node2D, pts: PackedVector2Array, max_width: float, color: Color) -> void:
	if pts.size() < 3 or color.a <= 0.01:
		return
	var n := pts.size()
	var verts := PackedVector2Array()
	var cols := PackedColorArray()
	var indices := PackedInt32Array()
	for i in range(n):
		var tangent: Vector2
		if i == 0:
			tangent = (pts[1] - pts[0]).normalized()
		elif i == n - 1:
			tangent = (pts[n - 1] - pts[n - 2]).normalized()
		else:
			tangent = (pts[i + 1] - pts[i - 1]).normalized()
		if tangent.length_squared() < 0.0001:
			tangent = _direction
		var normal := Vector2(-tangent.y, tangent.x)
		var u := float(i) / float(n - 1)
		var s := sin(u * PI)
		var w := max_width * pow(maxf(s, 0.0), 0.72) * (1.0 - u * 0.18)
		var a_fade := pow(maxf(s, 0.0), 0.65)
		var vc := Color(color.r, color.g, color.b, color.a * a_fade)
		verts.append(pts[i] + normal * w)
		verts.append(pts[i] - normal * w)
		cols.append(vc)
		cols.append(vc)
	for i in range(n - 1):
		var idx := i * 2
		indices.append(idx)
		indices.append(idx + 2)
		indices.append(idx + 3)
		indices.append(idx)
		indices.append(idx + 3)
		indices.append(idx + 1)
	RenderingServer.canvas_item_add_triangle_array(layer.get_canvas_item(), indices, verts, cols)


func _draw_ground_swirls() -> void:
	if not is_instance_valid(_ground_swirl_layer):
		return
	var night_col := Color(0.58, 0.70, 0.84, 0.24)
	var base_col := _ribbon_color.lerp(night_col, _darkness * 0.68)
	var alpha_boost := clampf(0.75 + _strength * 0.40, 0.72, 1.35)
	for i in range(_active_ribbons):
		var r := _ribbons[i]
		var t := clampf(float(r["life"]), 0.0, 1.0)
		var fade := clampf(sin(t * PI) * 1.25, 0.0, 1.0) * alpha_boost
		if fade <= 0.03:
			continue
		var head_u := clampf(t * 1.18, 0.18, 1.0)
		var tail_u := clampf(head_u - 0.80, 0.0, 0.68)
		var pts := _build_swirl_points(r, head_u, tail_u)
		var max_w := float(r["width"])
		var halo_col := Color(base_col.r, base_col.g, base_col.b, base_col.a * fade * 0.25)
		var core_col := Color(base_col.r, base_col.g, base_col.b, base_col.a * fade * 0.80)
		var inner_col := Color(minf(1.0, base_col.r + 0.08), minf(1.0, base_col.g + 0.08), minf(1.0, base_col.b + 0.06), base_col.a * fade * 0.50)
		_draw_tapered_ribbon(_ground_swirl_layer, pts, max_w * 2.9, halo_col)
		_draw_tapered_ribbon(_ground_swirl_layer, pts, max_w * 1.2, core_col)
		_draw_tapered_ribbon(_ground_swirl_layer, pts, max_w * 0.44, inner_col)
		# Smooth parallel companion wisp for fuller air volume
		var perp := Vector2(-_direction.y, _direction.x)
		var csign := float(r["curl_sign"])
		var wisp_pts := PackedVector2Array()
		for k in range(12):
			var u := float(k) / 11.0
			var p := (r["pos"] as Vector2) - _direction * (float(r["length"]) * (0.20 + u * 0.58)) + perp * (-csign * 20.0 * ISO_Y_SQUASH + sin(u * PI * 1.2) * 9.0 * csign)
			wisp_pts.append(p)
		var wisp_col := Color(base_col.r, base_col.g, base_col.b, base_col.a * fade * 0.50)
		_draw_tapered_ribbon(_ground_swirl_layer, wisp_pts, max_w * 0.50, wisp_col)


func _draw_leaves() -> void:
	if not is_instance_valid(_leaf_layer) or _leaf_palette.is_empty():
		return
	var outline := Color(0.07, 0.09, 0.05, 0.58)
	var night_tint := Color(0.32, 0.40, 0.54, 1.0)
	for i in range(_active_leaves):
		var lf := _leaves[i]
		var t := float(lf["life"])
		var fade := clampf(sin(t * PI) * 1.55, 0.0, 1.0)
		if fade <= 0.05:
			continue
		var p: Vector2 = lf["pos"]
		var sz := float(lf["size"])
		var rot := float(lf["rot"])
		var curve := float(lf["curve"])
		var hover_h := float(lf["hover_h"])
		var dir_x := Vector2.from_angle(rot)
		var dir_y := Vector2(-dir_x.y, dir_x.x)
		var tip := p + dir_x * sz * 1.45 + dir_y * (curve * sz * 0.6)
		var base := p - dir_x * sz * 1.05 + dir_y * (curve * sz * 0.3)
		var sh_a := p + dir_x * sz * 0.35 + dir_y * (sz * 0.68 + curve * sz * 0.25)
		var waist_a := p - dir_x * sz * 0.45 + dir_y * (sz * 0.54 + curve * sz * 0.15)
		var sh_b := p + dir_x * sz * 0.28 - dir_y * (sz * 0.62 - curve * sz * 0.20)
		var waist_b := p - dir_x * sz * 0.48 - dir_y * (sz * 0.48 - curve * sz * 0.10)
		# Airborne drop shadow
		var sh_off := Vector2(3.0, hover_h)
		var shadow_col := Color(0.05, 0.08, 0.04, 0.18 * fade)
		_leaf_layer.draw_colored_polygon(PackedVector2Array([
			tip + sh_off, sh_a + sh_off, waist_a + sh_off, base + sh_off, waist_b + sh_off, sh_b + sh_off
		]), shadow_col)
		var base_col := _leaf_palette[int(lf["color_idx"]) % _leaf_palette.size()].lerp(night_tint, _darkness * 0.52)
		var light_col := base_col.lightened(0.20)
		var dark_col := base_col.darkened(0.16)
		light_col.a = fade * 0.82
		dark_col.a = fade * 0.82
		var edge := Color(outline.r, outline.g, outline.b, outline.a * fade)
		_leaf_layer.draw_colored_polygon(PackedVector2Array([tip, sh_a, waist_a, base]), light_col)
		_leaf_layer.draw_colored_polygon(PackedVector2Array([tip, base, waist_b, sh_b]), dark_col)
		_leaf_layer.draw_polyline(PackedVector2Array([tip, sh_a, waist_a, base, waist_b, sh_b, tip]), edge, 0.9, true)
		_leaf_layer.draw_line(base, tip.lerp(base, 0.14), Color(edge.r, edge.g, edge.b, edge.a * 0.55), 0.7, true)
