class_name EnvironmentFire
extends Node2D
const PERF_HOTSPOT=preload("res://tests/perf_hotspots.gd")

const BURN_SHADER := preload("res://effects/vegetation_burn.gdshader")
const CHARRED_SHADER := preload("res://effects/charred_smolder.gdshader")
const FLAME_SHADER := preload("res://effects/stylized_flame.gdshader")
const SURFACE_FLAME_SHADER := preload("res://effects/surface_flame_overlay.gdshader")
const SCORCH_SHADER := preload("res://effects/ground_scorch_ember.gdshader")
const SMOKE_SHADER := preload("res://effects/volumetric_smoke.gdshader")

const BURNED_PATHS := {
	"palm": [
		"res://assets/missions/foliage/burned_palm.svg",
		"res://assets/missions/foliage/burned_palm_2.svg",
		"res://assets/missions/foliage/burned_palm_3.svg",
	],
	"tree": [
		"res://assets/missions/foliage/burned_tree_canopy.svg",
		"res://assets/missions/foliage/burned_tree_canopy_2.svg",
		"res://assets/missions/foliage/burned_tree_canopy_3.svg",
	],
	"bamboo": [
		"res://assets/missions/foliage/burned_bamboo.svg",
		"res://assets/missions/foliage/burned_bamboo_2.svg",
		"res://assets/missions/foliage/burned_bamboo_3.svg",
	],
	"bush": [
		"res://assets/missions/foliage/burned_bush.svg",
		"res://assets/missions/foliage/burned_bush_2.svg",
		"res://assets/missions/foliage/burned_bush_3.svg",
		"res://assets/missions/foliage/burned_bush_4.svg",
	],
	"bush_branching": [
		"res://assets/missions/foliage/burned_bush_2.svg",
		"res://assets/missions/foliage/burned_bush_4.svg",
		"res://assets/missions/foliage/burned_bush.svg",
	],
	"bush_stalk": [
		"res://assets/missions/foliage/burned_bush_3.svg",
		"res://assets/missions/foliage/burned_bush.svg",
		"res://assets/missions/foliage/burned_bush_4.svg",
	],
	"fern": [
		"res://assets/missions/foliage/burned_fern.svg",
		"res://assets/missions/foliage/burned_grass.svg",
		"res://assets/missions/foliage/burned_grass_2.svg",
	],
	"grass": [
		"res://assets/missions/foliage/burned_grass.svg",
		"res://assets/missions/foliage/burned_grass_2.svg",
		"res://assets/missions/foliage/burned_fern.svg",
	],
}
static var _burned_tex_cache: Dictionary = {}
static var _campfire_logs_tex: Texture2D = null
static var _campfire_audio_clip: AudioStreamOggVorbis = null
static var _smoke_cloud_tex: Texture2D = null
static var _flame_frame_cache: Array[Texture2D] = []

const MAX_AUDIO_SOURCES := 3
const MAX_ACTIVE_FIRES := 20
const MAX_ACTIVE_LIGHTS := 5
const LOD_SMOKE_DIST_SQ := 750.0 * 750.0
const CONTACT_TICK_INTERVAL := 0.35
const VISUAL_TICK_INTERVAL := 1.0 / 30.0

const ACTIVE_FIRES_GROUP := "active_environment_fires"
static var _light_budget_frame: int = -1
static var _wind_cache_frame: int = -1
static var _cached_wind_dir: Vector2 = Vector2(0.92, 0.39)
static var _cached_wind_strength: float = 0.30
static var _cached_wind_phase: float = 0.0
static var _ribbon_pts := PackedVector2Array()
static var _ribbon_verts := PackedVector2Array()
static var _ribbon_cols := PackedColorArray()
static var _ribbon_indices := PackedInt32Array()
static var _facet_poly := PackedVector2Array()
var _visual_timer: float = 0.0

var burn_duration := 10.0
var smolder_duration := 12.0
var fire_size := 18.0
var age := 0.0
var campfire := false
var visual_replica := false
var ground_patch := false
var fire_seed := 0.0
var target_sprite: Sprite2D
var firelight: LocalLight
var flame: Sprite2D
var _frames: Array[Texture2D] = []
var _sound: AudioStreamPlayer2D
var _smoke: CPUParticles2D
var _burn_material: ShaderMaterial
var _charred_underlay: Sprite2D
var _charred_material: ShaderMaterial
var _surface_flame: Sprite2D
var _surface_flame_material: ShaderMaterial
var _flame_quad: ColorRect
var _flame_material: ShaderMaterial
var _smoke_quad: ColorRect
var _smoke_material: ShaderMaterial
var _char_anim_style: int = 0
var _underlay_base_scale: Vector2 = Vector2.ONE
var _flame_base_y: float = 0.0
var _ground_layer: Node2D
var _ground_patches: Array[Dictionary] = []
var _ground_scorch_mats: Array[ShaderMaterial] = []
var _sub_flame_mats: Array[ShaderMaterial] = []
var _rng := RandomNumberGenerator.new()

var _ignition_uv: Vector2 = Vector2(0.5, 0.90)
var _spread_bias: Vector2 = Vector2(0.0, -0.40)
var _flame_aspect: float = 1.0
var _flame_turbulence: float = 1.0
var _flame_color_shift: float = 0.0
var _flame_asymmetry: float = 0.0

var _wind_dir: Vector2 = Vector2(0.92, 0.39)
var _wind_strength: float = 0.30
var _wind_phase: float = 0.0
var _contact_timer: float = 0.15

var _embers: Array[Dictionary] = []
var _falling_facets: Array[Dictionary] = []
var _ash_flakes: Array[Dictionary] = []
var _sparks: Array[Dictionary] = []
var _smoke_puffs: Array[Dictionary] = []
var _smoke_ribbon_layer: Node2D
var _smoke_ribbons: Array[Dictionary] = []
const SMOKE_ISO_Y_SQUASH: float = 0.68


func _ready() -> void:
	z_index = 18
	_register_fire()
	if is_zero_approx(fire_seed):
		fire_seed = fposmod(absf(position.x * 0.173 + position.y * 0.317) + float(get_instance_id() % 97), 97.0) + 1.0
	_rng.seed = int(round(fire_seed * 1000.0))

	# Per-object unique ignition point, spread direction and flame character
	var is_tall := fire_size >= 20.0
	if is_instance_valid(target_sprite) and target_sprite.texture != null:
		var path := target_sprite.texture.resource_path.to_lower()
		if path.contains("palm") or path.contains("tree"):
			is_tall = true
	if is_tall:
		_ignition_uv = Vector2(_rng.randf_range(0.38, 0.62), _rng.randf_range(0.82, 0.96))
	else:
		_ignition_uv = Vector2(_rng.randf_range(0.18, 0.82), _rng.randf_range(0.65, 0.94))
	_spread_bias = Vector2(_rng.randf_range(-0.25, 0.25), -0.40)
	_flame_aspect = _rng.randf_range(0.65, 1.45)
	_flame_turbulence = _rng.randf_range(0.75, 1.55)
	_flame_color_shift = _rng.randf_range(-0.65, 0.65)
	_flame_asymmetry = _rng.randf_range(-0.28, 0.28)
	_char_anim_style = _rng.randi_range(0, 3)
	_visual_timer = float(absp_id_phase())

	if campfire:
		if _campfire_logs_tex == null:
			_campfire_logs_tex = load("res://assets/effects/campfire_logs.svg") as Texture2D
		var logs := Sprite2D.new()
		logs.texture = _campfire_logs_tex
		logs.scale = Vector2.ONE * (fire_size * 2.7 / 140.0)
		logs.position = Vector2(0, 2)
		add_child(logs)

	if campfire or (not ground_patch and get_tree().get_nodes_in_group("env_fire_audio").size() < MAX_AUDIO_SOURCES):
		if _campfire_audio_clip == null:
			_campfire_audio_clip = load("res://assets/sounds/ambient/campfire.ogg") as AudioStreamOggVorbis
		if _campfire_audio_clip:
			var clip := _campfire_audio_clip.duplicate() as AudioStreamOggVorbis
			clip.loop = true
			_sound = AudioStreamPlayer2D.new()
			_sound.stream = clip
			_sound.bus = "Environment" if AudioServer.get_bus_index("SFX") >= 0 else "Master"
			_sound.max_distance = 220.0 if campfire else 240.0
			_sound.volume_db = -20.0
			add_child(_sound)
			if not campfire:
				add_to_group("env_fire_audio")
			_sound.play()

	if _flame_frame_cache.is_empty():
		for i in range(5):
			var tex := load("res://assets/effects/flames/%d.svg" % i) as Texture2D
			if tex:
				_flame_frame_cache.append(tex)
	_frames = _flame_frame_cache
	flame = Sprite2D.new()
	flame.centered = false
	flame.texture = _frames[0] if not _frames.is_empty() else null
	flame.scale = Vector2.ONE * (fire_size * 2.2 / 110.0)
	flame.offset = Vector2(-55, -96)
	flame.visible = false
	add_child(flame)

	_create_flame_quad()
	_create_smoke_quad()
	_create_ground_burn_patches()

	firelight = LocalLight.attach(self, Color(1.0, 0.57, 0.24), fire_size * 8.0, 0.72)
	if campfire and is_instance_valid(firelight):
		firelight.add_to_group(GameGroundShadow.ART_LIGHTS)

	if _smoke_cloud_tex == null:
		_smoke_cloud_tex = load("res://assets/effects/smoke_cloud.png") as Texture2D
	_smoke = CPUParticles2D.new()
	_smoke.texture = _smoke_cloud_tex
	_smoke.emitting = false
	_smoke.visible = false
	add_child(_smoke)

	_attach_burn_shader_and_underlay()
	_init_particle_pools()
	_sample_wind()


func _exit_tree() -> void:
	pass


func _register_fire() -> void:
	add_to_group(ACTIVE_FIRES_GROUP)
	if not is_inside_tree():
		return
	var fires := get_tree().get_nodes_in_group(ACTIVE_FIRES_GROUP)
	var live_count := 0
	for f in fires:
		if is_instance_valid(f) and not f.is_queued_for_deletion():
			live_count += 1
	if live_count <= MAX_ACTIVE_FIRES:
		return
	var to_evict := live_count - MAX_ACTIVE_FIRES
	for f in fires:
		if to_evict <= 0:
			break
		if f != self and is_instance_valid(f) and not f.is_queued_for_deletion() and f is EnvironmentFire and not f.campfire:
			f.queue_free()
			to_evict -= 1


func _get_camera_pos() -> Vector2:
	var cam := get_viewport().get_camera_2d() if is_inside_tree() else null
	return cam.global_position if is_instance_valid(cam) else global_position


func _refresh_light_budget(cam_pos: Vector2) -> void:
	if not is_inside_tree():
		return
	var frame := Engine.get_process_frames()
	if frame == _light_budget_frame:
		return
	_light_budget_frame = frame
	var candidates: Array[Dictionary] = []
	for node in get_tree().get_nodes_in_group(ACTIVE_FIRES_GROUP):
		if not is_instance_valid(node) or node.is_queued_for_deletion() or not (node is EnvironmentFire):
			continue
		var f: EnvironmentFire = node
		if not is_instance_valid(f.firelight):
			continue
		if f.get_phase() == "extinguished" or not f.is_visible_in_tree():
			f.firelight.visible = false
			continue
		candidates.append({
			"fire": f,
			"dist_sq": f.global_position.distance_squared_to(cam_pos),
		})
	candidates.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return float(a["dist_sq"]) < float(b["dist_sq"])
	)
	for i in range(candidates.size()):
		var f: EnvironmentFire = candidates[i]["fire"]
		f.firelight.visible = i < MAX_ACTIVE_LIGHTS


func _create_flame_quad() -> void:
	var qw := fire_size * (3.8 if not ground_patch else 2.8)
	var qh := fire_size * (4.6 if not ground_patch else 3.2)
	_flame_quad = ColorRect.new()
	_flame_quad.color = Color.WHITE
	_flame_quad.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_flame_quad.size = Vector2(qw, qh)
	_flame_base_y = -qh + fire_size * (1.15 if campfire else 0.55)
	_flame_quad.position = Vector2(-qw * 0.5, _flame_base_y)
	_flame_material = ShaderMaterial.new()
	_flame_material.shader = FLAME_SHADER
	_flame_material.set_shader_parameter("fire_seed", fire_seed)
	_flame_material.set_shader_parameter("flame_intensity", 1.0)
	_flame_material.set_shader_parameter("wind_lean", 0.0)
	_flame_material.set_shader_parameter("flame_time", 0.0)
	_flame_material.set_shader_parameter("aspect_shape", _flame_aspect)
	_flame_material.set_shader_parameter("turbulence", _flame_turbulence)
	_flame_material.set_shader_parameter("color_shift", _flame_color_shift)
	_flame_material.set_shader_parameter("asymmetry", _flame_asymmetry)
	_flame_quad.material = _flame_material
	add_child(_flame_quad)


func _create_smoke_quad() -> void:
	var sw := fire_size * (7.5 if not ground_patch else 5.5)
	var sh := fire_size * (9.5 if not ground_patch else 6.5)
	_smoke_quad = ColorRect.new()
	_smoke_quad.color = Color.WHITE
	_smoke_quad.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_smoke_quad.z_index = 2
	_smoke_quad.size = Vector2(sw, sh)
	_smoke_quad.position = Vector2(-sw * 0.5, -sh + fire_size * 0.85)
	_smoke_quad.visible = false
	_smoke_material = ShaderMaterial.new()
	_smoke_material.shader = SMOKE_SHADER
	_smoke_material.set_shader_parameter("smoke_seed", fire_seed)
	_smoke_material.set_shader_parameter("smoke_density", 0.0)
	_smoke_material.set_shader_parameter("warm_glow", 0.0)
	_smoke_material.set_shader_parameter("wind_lean", 0.0)
	_smoke_material.set_shader_parameter("smoke_time", 0.0)
	_smoke_quad.material = _smoke_material
	add_child(_smoke_quad)

	_smoke_ribbon_layer = Node2D.new()
	_smoke_ribbon_layer.name = "SmokeRibbons"
	_smoke_ribbon_layer.z_index = 2
	add_child(_smoke_ribbon_layer)
	_smoke_ribbon_layer.draw.connect(_draw_smoke_ribbons)


func _create_ground_burn_patches() -> void:
	_ground_patches.clear()
	_ground_scorch_mats.clear()
	_sub_flame_mats.clear()
	if campfire or ground_patch:
		return

	_ground_layer = Node2D.new()
	_ground_layer.name = "GroundBurnLayer"
	_ground_layer.z_as_relative = false
	_ground_layer.z_index = 1
	add_child(_ground_layer)

	# Larger central scorch beneath the burning prop + 4..6 faster wider random satellite patches
	_add_scorch_patch(Vector2(0.0, 2.0), fire_size * 3.8, fire_size * 2.5, 0.0, false, 0)
	var count := _rng.randi_range(4, 6)
	for i in range(count):
		var ang := _rng.randf_range(0.0, TAU)
		var dist := fire_size * _rng.randf_range(1.30, 3.90)
		var off := Vector2(cos(ang) * dist, sin(ang) * dist * 0.60)
		var pw := fire_size * _rng.randf_range(2.0, 3.2)
		var ph := pw * _rng.randf_range(0.58, 0.72)
		var delay := _rng.randf_range(0.08, 0.55)
		_add_scorch_patch(off, pw, ph, delay, i < 3, i + 1)


func _add_scorch_patch(off: Vector2, pw: float, ph: float, delay: float, has_flame: bool, idx: int) -> void:
	var rect := ColorRect.new()
	rect.color = Color.WHITE
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rect.size = Vector2(pw, ph)
	rect.position = off - rect.size * 0.5
	var mat := ShaderMaterial.new()
	mat.shader = SCORCH_SHADER
	mat.set_shader_parameter("patch_seed", fire_seed + float(idx) * 3.7)
	mat.set_shader_parameter("appear", 0.0)
	mat.set_shader_parameter("ember_heat", 0.0)
	mat.set_shader_parameter("burn_time", 0.0)
	rect.material = mat
	_ground_layer.add_child(rect)
	_ground_scorch_mats.append(mat)
	_ground_patches.append({"delay": delay, "has_flame": has_flame})

	if has_flame:
		var sq := ColorRect.new()
		var sw := fire_size * _rng.randf_range(1.45, 2.05)
		var sh := fire_size * _rng.randf_range(1.65, 2.35)
		sq.color = Color.WHITE
		sq.mouse_filter = Control.MOUSE_FILTER_IGNORE
		sq.size = Vector2(sw, sh)
		sq.position = off + Vector2(-sw * 0.5, -sh + fire_size * 0.36)
		var smat := ShaderMaterial.new()
		smat.shader = FLAME_SHADER
		smat.set_shader_parameter("fire_seed", fire_seed + float(idx + 1) * 5.7)
		smat.set_shader_parameter("flame_intensity", 0.0)
		smat.set_shader_parameter("wind_lean", 0.0)
		smat.set_shader_parameter("flame_time", 0.0)
		smat.set_shader_parameter("aspect_shape", _rng.randf_range(0.75, 1.4))
		smat.set_shader_parameter("turbulence", _rng.randf_range(0.8, 1.45))
		smat.set_shader_parameter("color_shift", _rng.randf_range(-0.55, 0.55))
		smat.set_shader_parameter("asymmetry", _rng.randf_range(-0.25, 0.25))
		sq.material = smat
		add_child(sq)
		_sub_flame_mats.append(smat)


func _load_burned_tex(path: String) -> Texture2D:
	if _burned_tex_cache.has(path):
		return _burned_tex_cache[path] as Texture2D
	var tex := load(path) as Texture2D
	if tex != null:
		_burned_tex_cache[path] = tex
	return tex


func _pick_burned_texture() -> Texture2D:
	var key := "bush"
	if is_instance_valid(target_sprite) and target_sprite.texture != null:
		var path := target_sprite.texture.resource_path.to_lower()
		if path.contains("bamboo"):
			key = "bamboo"
		elif path.contains("fern"):
			key = "fern"
		elif path.contains("grass"):
			key = "grass"
		elif path.contains("banyan") or path.contains("dipterocarp") or path.contains("mangrove") or path.contains("leaning") or path.contains("banana") or path.contains("tree"):
			key = "tree"
		elif path.contains("palm"):
			key = "palm"
		elif path.contains("taro") or path.contains("pandanus") or path.contains("ginger"):
			key = "bush_stalk"
		elif path.contains("branching"):
			key = "bush_branching"
		else:
			key = "bush"
	elif fire_size >= 20.0:
		key = "palm"
	elif ground_patch:
		key = "grass"
	var list: Array = BURNED_PATHS.get(key, BURNED_PATHS["bush"])
	var idx := absi(int(round(fire_seed * 13.0))) % list.size()
	return _load_burned_tex(str(list[idx]))


func _attach_burn_shader_and_underlay() -> void:
	if not is_instance_valid(target_sprite):
		return

	var prev_sway := 3.5
	if target_sprite.material is ShaderMaterial:
		var old_mat := target_sprite.material as ShaderMaterial
		var sw = old_mat.get_shader_parameter("sway_strength")
		if sw != null:
			prev_sway = float(sw)

	var mat := ShaderMaterial.new()
	mat.shader = BURN_SHADER
	mat.set_shader_parameter("sway_strength", prev_sway)
	mat.set_shader_parameter("burn_seed", fire_seed)
	mat.set_shader_parameter("burn_progress", 0.0)
	mat.set_shader_parameter("smolder_amount", 0.0)
	mat.set_shader_parameter("burn_time", 0.0)
	mat.set_shader_parameter("ignition_uv", _ignition_uv)
	mat.set_shader_parameter("spread_bias", _spread_bias)
	target_sprite.material = mat
	_burn_material = mat

	var burned_tex := _pick_burned_texture()
	if target_sprite.texture != null and burned_tex != null:
		var underlay := Sprite2D.new()
		underlay.name = "CharredUnderlay"
		underlay.texture = burned_tex
		underlay.centered = target_sprite.centered
		underlay.show_behind_parent = true
		underlay.position = Vector2.ZERO
		var orig_w := maxf(1.0, float(target_sprite.texture.get_width()))
		var orig_h := maxf(1.0, float(target_sprite.texture.get_height()))
		var burn_w := maxf(1.0, float(burned_tex.get_width()))
		var burn_h := maxf(1.0, float(burned_tex.get_height()))
		var sx := orig_w / burn_w
		var sy := orig_h / burn_h
		underlay.scale = Vector2(sx, sy)
		underlay.offset = Vector2(target_sprite.offset.x / sx, target_sprite.offset.y / sy)

		_charred_material = ShaderMaterial.new()
		_charred_material.shader = CHARRED_SHADER
		_charred_material.set_shader_parameter("sway_strength", prev_sway)
		_charred_material.set_shader_parameter("burn_seed", fire_seed)
		_charred_material.set_shader_parameter("burn_progress", 0.0)
		_charred_material.set_shader_parameter("ignition_uv", _ignition_uv)
		_charred_material.set_shader_parameter("spread_bias", _spread_bias)
		_charred_material.set_shader_parameter("smolder_amount", 0.0)
		_charred_material.set_shader_parameter("burn_time", 0.0)
		_charred_material.set_shader_parameter("char_anim_style", _char_anim_style)
		underlay.material = _charred_material
		_underlay_base_scale = underlay.scale
		target_sprite.add_child(underlay)
		_charred_underlay = underlay

	# Surface flame overlay crawling directly along the trunk and sprite texture
	if target_sprite.texture != null:
		var sf := Sprite2D.new()
		sf.name = "SurfaceFlame"
		sf.texture = target_sprite.texture
		sf.centered = target_sprite.centered
		sf.offset = target_sprite.offset
		sf.show_behind_parent = false
		sf.z_index = 1
		_surface_flame_material = ShaderMaterial.new()
		_surface_flame_material.shader = SURFACE_FLAME_SHADER
		_surface_flame_material.set_shader_parameter("sway_strength", prev_sway)
		_surface_flame_material.set_shader_parameter("burn_seed", fire_seed)
		_surface_flame_material.set_shader_parameter("burn_progress", 0.0)
		_surface_flame_material.set_shader_parameter("flame_intensity", 1.0)
		_surface_flame_material.set_shader_parameter("ignition_uv", _ignition_uv)
		_surface_flame_material.set_shader_parameter("spread_bias", _spread_bias)
		_surface_flame_material.set_shader_parameter("burn_time", 0.0)
		_surface_flame_material.set_shader_parameter("wind_lean", 0.0)
		_surface_flame_material.set_shader_parameter("color_shift", _flame_color_shift)
		sf.material = _surface_flame_material
		target_sprite.add_child(sf)
		_surface_flame = sf


func _init_particle_pools() -> void:
	_ember_init()


func absp_id_phase() -> float:
	return float(absi(get_instance_id()) % 17) / 17.0 * VISUAL_TICK_INTERVAL


func _ember_init() -> void:
	_embers.clear()
	var ember_count := 4 if ground_patch else 6
	for i in range(ember_count):
		_embers.append({
			"x": _rng.randf_range(-fire_size * 0.60, fire_size * 0.60),
			"y": _rng.randf_range(-fire_size * 0.30, fire_size * 0.18),
			"phase": _rng.randf_range(0.0, TAU),
			"freq": _rng.randf_range(2.2, 4.6),
			"size": _rng.randf_range(1.0, 2.0),
		})

	_falling_facets.clear()
	var facet_count := 4 if ground_patch else 9
	for i in range(facet_count):
		_falling_facets.append(_make_falling_facet(lerpf(0.0, 1.0, float(i) / float(maxi(1, facet_count)))))

	_ash_flakes.clear()
	var ash_count := 6 if ground_patch else 14
	for i in range(ash_count):
		_ash_flakes.append(_make_ash_flake(lerpf(0.0, 1.0, float(i) / float(maxi(1, ash_count)))))

	_sparks.clear()
	var spark_count := 3 if ground_patch else 6
	for i in range(spark_count):
		_sparks.append(_make_spark(lerpf(0.0, 1.0, float(i) / float(maxi(1, spark_count)))))

	_smoke_puffs.clear()
	var puff_count := 3 if ground_patch else 6
	for i in range(puff_count):
		_smoke_puffs.append(_make_smoke_puff(lerpf(0.0, 1.0, float(i) / float(maxi(1, puff_count)))))

	_smoke_ribbons.clear()
	var r_count := 3 if ground_patch else 4
	for i in range(r_count):
		_smoke_ribbons.append(_make_smoke_ribbon(lerpf(0.05, 0.95, float(i) / float(maxi(1, r_count))), i))


func _make_smoke_ribbon(initial_t: float, idx: int) -> Dictionary:
	return {
		"life": initial_t,
		"duration": _rng.randf_range(2.6, 4.2),
		"height": fire_size * _rng.randf_range(3.8, 6.2),
		"wave_amp": fire_size * _rng.randf_range(0.55, 1.05),
		"spiral_r": fire_size * _rng.randf_range(0.55, 0.95),
		"turns": _rng.randf_range(0.85, 1.35),
		"curl_sign": 1.0 if idx % 2 == 0 else -1.0,
		"width": fire_size * _rng.randf_range(0.16, 0.28),
		"x_off": _rng.randf_range(-fire_size * 0.42, fire_size * 0.42),
	}


func _build_smoke_ribbon_points(r: Dictionary, head_u: float, tail_u: float) -> PackedVector2Array:
	var h := float(r["height"])
	var wave_amp := float(r["wave_amp"])
	var spiral_r := float(r["spiral_r"])
	var turns := float(r["turns"])
	var csign := float(r["curl_sign"])
	var wind_push := _wind_dir.x * _wind_strength * h * 0.55
	var base := Vector2(float(r["x_off"]), -fire_size * 0.25)
	var stem_top := base + Vector2(wind_push, -h * 0.62)
	var curl_center := stem_top + Vector2(csign * spiral_r, -spiral_r * 0.35 * SMOKE_ISO_Y_SQUASH)
	var base_ang := (-Vector2(csign, 0.0)).angle()
	var steps := 14
	if _ribbon_pts.size() != steps + 1:
		_ribbon_pts.resize(steps + 1)
	for s in range(steps + 1):
		var u := lerpf(tail_u, head_u, float(s) / float(steps))
		if u <= 0.58:
			var k := u / 0.58
			var rise := k * h * 0.62
			var drift_x := wind_push * pow(k, 1.25) + sin(k * PI * 1.45) * wave_amp * csign * (1.0 - k * 0.25)
			_ribbon_pts[s] = base + Vector2(drift_x, -rise)
		else:
			var k := (u - 0.58) / 0.42
			var ang := base_ang + csign * k * turns * TAU
			var rad := spiral_r * lerpf(1.0, 0.22, pow(k, 0.9))
			var off := Vector2.from_angle(ang) * rad
			off.y *= SMOKE_ISO_Y_SQUASH
			_ribbon_pts[s] = curl_center + off
	return _ribbon_pts


func _draw_tapered_smoke_ribbon(layer: Node2D, pts: PackedVector2Array, max_width: float, base_col: Color, top_col: Color) -> void:
	if pts.size() < 3 or (base_col.a <= 0.005 and top_col.a <= 0.005):
		return
	var n := pts.size()
	var vert_count := n * 2
	var idx_count := (n - 1) * 6
	if _ribbon_verts.size() != vert_count:
		_ribbon_verts.resize(vert_count)
		_ribbon_cols.resize(vert_count)
	if _ribbon_indices.size() != idx_count:
		_ribbon_indices.resize(idx_count)
		for i in range(n - 1):
			var idx := i * 2
			var base_i := i * 6
			_ribbon_indices[base_i] = idx
			_ribbon_indices[base_i + 1] = idx + 2
			_ribbon_indices[base_i + 2] = idx + 3
			_ribbon_indices[base_i + 3] = idx
			_ribbon_indices[base_i + 4] = idx + 3
			_ribbon_indices[base_i + 5] = idx + 1
	for i in range(n):
		var tangent: Vector2
		if i == 0:
			tangent = (pts[1] - pts[0]).normalized()
		elif i == n - 1:
			tangent = (pts[n - 1] - pts[n - 2]).normalized()
		else:
			tangent = (pts[i + 1] - pts[i - 1]).normalized()
		if tangent.length_squared() < 0.0001:
			tangent = Vector2.UP
		var normal := Vector2(-tangent.y, tangent.x)
		var u := float(i) / float(n - 1)
		var s := sin(u * PI)
		var w := max_width * pow(maxf(s, 0.0), 0.72) * (0.75 + u * 0.55)
		var a_fade := pow(maxf(s, 0.0), 0.65)
		var vc := base_col.lerp(top_col, u)
		vc.a *= a_fade
		var v_i := i * 2
		_ribbon_verts[v_i] = pts[i] + normal * w
		_ribbon_verts[v_i + 1] = pts[i] - normal * w
		_ribbon_cols[v_i] = vc
		_ribbon_cols[v_i + 1] = vc
	RenderingServer.canvas_item_add_triangle_array(layer.get_canvas_item(), _ribbon_indices, _ribbon_verts, _ribbon_cols)


func _draw_smoke_ribbons() -> void:
	if not is_instance_valid(_smoke_ribbon_layer):
		return
	var phase := get_phase()
	if phase == "extinguished":
		return
	var active_ratio := _get_active_intensity()
	var smolder_ratio := _get_smolder_intensity()
	var dens := 0.92 * active_ratio if phase == "active" else 0.62 * smolder_ratio
	if dens <= 0.02:
		return
	var warm_base := Color(0.72, 0.48, 0.28, 0.85 * dens)
	var cool_base := Color(0.32, 0.34, 0.30, 0.75 * dens)
	var base_col := cool_base.lerp(warm_base, active_ratio * 0.65)
	var top_col := Color(0.76, 0.78, 0.72, 0.55 * dens)
	for r in _smoke_ribbons:
		var t := clampf(float(r["life"]), 0.0, 1.0)
		var fade := clampf(sin(t * PI) * 1.25, 0.0, 1.0)
		if fade <= 0.03:
			continue
		var head_u := clampf(t * 1.18, 0.16, 1.0)
		var tail_u := clampf(head_u - 0.78, 0.0, 0.65)
		var pts := _build_smoke_ribbon_points(r, head_u, tail_u)
		var max_w := float(r["width"])
		_draw_tapered_smoke_ribbon(_smoke_ribbon_layer, pts, max_w * 2.5, Color(base_col.r, base_col.g, base_col.b, base_col.a * fade * 0.22), Color(top_col.r, top_col.g, top_col.b, top_col.a * fade * 0.16))
		_draw_tapered_smoke_ribbon(_smoke_ribbon_layer, pts, max_w * 1.05, Color(base_col.r, base_col.g, base_col.b, base_col.a * fade * 0.52), Color(top_col.r, top_col.g, top_col.b, top_col.a * fade * 0.44))


func _make_falling_facet(initial_t: float = 0.0) -> Dictionary:
	var start_x := _rng.randf_range(-fire_size * 0.9, fire_size * 0.9)
	var start_y := _rng.randf_range(-fire_size * 2.4, -fire_size * 0.9)
	return {
		"pos": Vector2(start_x, start_y),
		"start_y": start_y,
		"land_y": _rng.randf_range(-4.0, 14.0),
		"vy": _rng.randf_range(13.0, 24.0),
		"rot": _rng.randf_range(0.0, TAU),
		"spin": _rng.randf_range(-2.8, 2.8),
		"size": _rng.randf_range(2.6, 4.6),
		"life": initial_t,
		"duration": _rng.randf_range(3.6, 5.8),
		"landed": false,
		"ember": _rng.randf() < 0.72,
		"olive": _rng.randf() < 0.45,
	}


func _make_ash_flake(initial_t: float = 0.0) -> Dictionary:
	return {
		"pos": Vector2(_rng.randf_range(-fire_size * 0.75, fire_size * 0.75), _rng.randf_range(-fire_size * 2.0, -2.0)),
		"life": initial_t,
		"duration": _rng.randf_range(2.8, 4.8),
		"size": _rng.randf_range(1.2, 2.8),
		"rise": _rng.randf_range(12.0, 26.0),
		"wobble": _rng.randf_range(0.0, TAU),
		"speed_mult": _rng.randf_range(0.65, 1.25),
		"shade": _rng.randf_range(0.42, 0.78),
	}


func _make_smoke_puff(initial_t: float = 0.0) -> Dictionary:
	return {
		"pos": Vector2(_rng.randf_range(-fire_size * 0.45, fire_size * 0.45), _rng.randf_range(-fire_size * 1.4, -fire_size * 0.5)),
		"life": initial_t,
		"duration": _rng.randf_range(3.0, 4.8),
		"size": fire_size * _rng.randf_range(0.42, 0.78),
		"rise": _rng.randf_range(18.0, 32.0),
		"wobble": _rng.randf_range(0.0, TAU),
		"speed_mult": _rng.randf_range(0.55, 1.05),
	}


func _make_spark(initial_t: float = 0.0) -> Dictionary:
	return {
		"pos": Vector2(_rng.randf_range(-fire_size * 0.45, fire_size * 0.45), _rng.randf_range(-fire_size * 0.5, 0.0)),
		"life": initial_t,
		"duration": _rng.randf_range(1.5, 2.9),
		"rise": _rng.randf_range(26.0, 52.0),
		"wobble": _rng.randf_range(0.0, TAU),
		"size": _rng.randf_range(0.9, 1.7),
	}


func get_phase() -> String:
	if campfire or age < burn_duration:
		return "active"
	if age < burn_duration + smolder_duration:
		return "smolder"
	return "extinguished"


func _sample_wind() -> void:
	var frame := Engine.get_process_frames() if is_inside_tree() else -1
	if frame >= 0 and frame == _wind_cache_frame:
		_wind_dir = _cached_wind_dir
		_wind_strength = _cached_wind_strength
		_wind_phase = _cached_wind_phase
		return
	var room := get_tree().get_first_node_in_group("environment_reactive_room") if is_inside_tree() else null
	if is_instance_valid(room) and room.has_method("get_atmosphere"):
		var atm = room.get_atmosphere()
		if is_instance_valid(atm) and atm.has_method("get_wind_fx"):
			var wind = atm.get_wind_fx()
			if is_instance_valid(wind):
				_cached_wind_dir = wind.get_wind_direction()
				_cached_wind_strength = float(wind.get_wind_strength())
				_cached_wind_phase = float(wind.get_wind_phase())
				_wind_cache_frame = frame
				_wind_dir = _cached_wind_dir
				_wind_strength = _cached_wind_strength
				_wind_phase = _cached_wind_phase
				return
	_wind_cache_frame = frame
	_cached_wind_dir = Vector2(0.92, 0.39)
	_cached_wind_strength = 0.30
	_cached_wind_phase += 0.015
	_wind_dir = _cached_wind_dir
	_wind_strength = _cached_wind_strength
	_wind_phase = _cached_wind_phase


func _process(delta:float)->void:
	var started:=PERF_HOTSPOT.begin()
	_perf_original__process(delta)
	PERF_HOTSPOT.finish("environment_fire_process",started)

func _perf_original__process(delta: float) -> void:
	var dt := clampf(delta, 0.0, 0.1)
	age += delta
	_sample_wind()

	var cam_pos := _get_camera_pos()
	_refresh_light_budget(cam_pos)
	var dist_sq := global_position.distance_squared_to(cam_pos)
	var is_far := dist_sq > LOD_SMOKE_DIST_SQ
	if is_instance_valid(_ground_layer):
		_ground_layer.visible = dist_sq <= 1100.0 * 1100.0

	var phase := get_phase()
	var active_ratio := _get_active_intensity()
	var smolder_ratio := _get_smolder_intensity()
	var wind_lean := _wind_dir.x * _wind_strength
	var bp := clampf(age / maxf(0.1, burn_duration), 0.0, 1.0)
	_visual_timer -= dt
	var visual_tick := not is_far and _visual_timer <= 0.0
	if visual_tick:
		_visual_timer = VISUAL_TICK_INTERVAL

	if is_instance_valid(_flame_quad):
		_flame_quad.visible = not is_far and active_ratio > 0.01
	if is_instance_valid(_surface_flame):
		_surface_flame.visible = not is_far and active_ratio > 0.01
	if is_instance_valid(_smoke_ribbon_layer):
		_smoke_ribbon_layer.visible = not is_far and phase != "extinguished"

	if visual_tick:
		if is_instance_valid(_flame_material):
			_flame_material.set_shader_parameter("flame_time", age)
			_flame_material.set_shader_parameter("flame_intensity", active_ratio * 0.82)
			_flame_material.set_shader_parameter("wind_lean", wind_lean)
		if is_instance_valid(_flame_quad):
			if not campfire:
				_flame_quad.position.y = _flame_base_y + lerpf(0.0, -fire_size * 0.95, clampf(bp, 0.0, 0.85))
			else:
				_flame_quad.position.y = _flame_base_y

		var sub_idx := 0
		for i in range(_ground_scorch_mats.size()):
			var gmat := _ground_scorch_mats[i]
			var delay := float(_ground_patches[i]["delay"])
			var appear := clampf((age - delay) / 0.55, 0.0, 1.0)
			gmat.set_shader_parameter("appear", appear)
			gmat.set_shader_parameter("ember_heat", maxf(active_ratio * 0.85, smolder_ratio))
			gmat.set_shader_parameter("burn_time", age)
			if bool(_ground_patches[i]["has_flame"]) and sub_idx < _sub_flame_mats.size():
				var smat := _sub_flame_mats[sub_idx]
				smat.set_shader_parameter("flame_time", age + float(sub_idx + 1) * 1.3)
				smat.set_shader_parameter("flame_intensity", active_ratio * appear * 0.68)
				smat.set_shader_parameter("wind_lean", wind_lean)
				sub_idx += 1

		if is_instance_valid(_burn_material):
			_burn_material.set_shader_parameter("burn_progress", bp)
			_burn_material.set_shader_parameter("smolder_amount", smolder_ratio)
			_burn_material.set_shader_parameter("burn_time", age)
			_burn_material.set_shader_parameter("wind_dir", _wind_dir)
			_burn_material.set_shader_parameter("wind_strength", _wind_strength)
			_burn_material.set_shader_parameter("wind_phase", _wind_phase)
		elif is_instance_valid(target_sprite):
			target_sprite.modulate = Color(1.0 - 0.68 * bp, 1.0 - 0.75 * bp, 1.0 - 0.78 * bp, target_sprite.modulate.a)

		if is_instance_valid(_surface_flame_material):
			_surface_flame_material.set_shader_parameter("burn_progress", bp)
			_surface_flame_material.set_shader_parameter("flame_intensity", active_ratio)
			_surface_flame_material.set_shader_parameter("burn_time", age)
			_surface_flame_material.set_shader_parameter("wind_lean", wind_lean)
			_surface_flame_material.set_shader_parameter("wind_dir", _wind_dir)
			_surface_flame_material.set_shader_parameter("wind_strength", _wind_strength)
			_surface_flame_material.set_shader_parameter("wind_phase", _wind_phase)

		if is_instance_valid(_charred_material):
			_charred_material.set_shader_parameter("burn_progress", bp)
			_charred_material.set_shader_parameter("smolder_amount", smolder_ratio)
			_charred_material.set_shader_parameter("burn_time", age)
			_charred_material.set_shader_parameter("wind_dir", _wind_dir)
			_charred_material.set_shader_parameter("wind_strength", _wind_strength)
			_charred_material.set_shader_parameter("wind_phase", _wind_phase)
		if is_instance_valid(_charred_underlay) and _char_anim_style == 1:
			var settle := smoothstep(0.68, 1.0, bp)
			var tilt_sign := 1.0 if fposmod(fire_seed, 2.0) < 1.0 else -1.0
			_charred_underlay.rotation = tilt_sign * 0.08 * settle
			_charred_underlay.scale = Vector2(_underlay_base_scale.x, _underlay_base_scale.y * lerpf(1.0, 0.92, settle))

		if is_instance_valid(_smoke_ribbon_layer) and phase != "extinguished":
			_smoke_ribbon_layer.queue_redraw()
	elif is_far:
		if is_instance_valid(_smoke):
			_smoke.emitting = false
			_smoke.visible = false
		if is_instance_valid(_smoke_quad):
			_smoke_quad.visible = false

	if is_instance_valid(firelight):
		if phase == "active":
			firelight.energy = (0.72 * active_ratio) + sin(age * 15.0) * 0.08 * active_ratio + sin(age * 5.2) * 0.05 * active_ratio
		elif phase == "smolder":
			firelight.energy = 0.26 * smolder_ratio * (0.84 + 0.16 * sin(age * 7.0))
		else:
			firelight.energy = 0.0

	if is_instance_valid(_sound):
		var sm = get_node_or_null("/root/SoundManager")
		var active_audio: bool = sm != null and bool(sm.sound_active) and float(sm.sfx_volume) > 0.001
		if not active_audio or phase == "extinguished":
			_sound.volume_db = -80.0
		else:
			var phase_gain := 1.0 if phase == "active" else (0.35 * smolder_ratio)
			var vol := maxf(0.0001, 0.34 * phase_gain)
			_sound.volume_db = linear_to_db(vol)

	if not is_far:
		_step_particles(dt, phase)
	_step_enemy_contact(dt, phase)

	if not campfire and phase == "extinguished":
		if is_instance_valid(_charred_material):
			_charred_material.set_shader_parameter("burn_progress", 1.0)
			_charred_material.set_shader_parameter("smolder_amount", 0.0)
		if is_instance_valid(_surface_flame):
			_surface_flame.queue_free()
			_surface_flame = null
		if not visual_replica:
			queue_free()
		else:
			visible = false
			if is_instance_valid(firelight):
				firelight.energy = 0.0
	if visual_tick and phase != "extinguished" and is_visible_in_tree():
		queue_redraw()


func _get_active_intensity() -> float:
	if campfire:
		return 1.0
	if age >= burn_duration:
		return 0.0
	var fade_in := clampf(age / 0.6, 0.0, 1.0)
	var fade_out := clampf((burn_duration - age) / 1.8, 0.0, 1.0)
	return minf(fade_in, fade_out)


func _get_smolder_intensity() -> float:
	if campfire:
		return 0.35
	if age < burn_duration:
		return clampf((age / maxf(0.1, burn_duration)) * 0.45, 0.0, 0.45)
	var sm_age := age - burn_duration
	if sm_age >= smolder_duration:
		return 0.0
	var rise := clampf(sm_age / 1.2, 0.0, 1.0)
	var fall := clampf(1.0 - (sm_age / maxf(0.1, smolder_duration)), 0.0, 1.0)
	return lerpf(0.45, 1.0, rise) * fall


func _step_particles(dt: float, phase: String) -> void:
	var wind_vel := _wind_dir * (18.0 + _wind_strength * 58.0)
	var can_respawn := (phase != "extinguished")

	for f in _falling_facets:
		f["life"] = float(f["life"]) + dt / float(f["duration"])
		if not bool(f["landed"]):
			var pos: Vector2 = f["pos"]
			pos.x += wind_vel.x * 0.32 * dt + sin(age * 3.8 + float(f["rot"])) * 9.0 * dt
			pos.y += float(f["vy"]) * dt
			f["rot"] = float(f["rot"]) + float(f["spin"]) * dt
			if pos.y >= float(f.get("land_y", 0.0)):
				pos.y = float(f.get("land_y", 0.0))
				f["landed"] = true
			f["pos"] = pos
		if float(f["life"]) >= 1.0 and can_respawn:
			var fresh := _make_falling_facet(0.0)
			for k in fresh.keys():
				f[k] = fresh[k]

	for a in _ash_flakes:
		a["life"] = float(a["life"]) + dt / float(a["duration"])
		var pos: Vector2 = a["pos"]
		var sm := float(a["speed_mult"])
		pos.x += wind_vel.x * sm * dt + sin(age * 2.8 + float(a["wobble"])) * 6.0 * dt
		pos.y += (wind_vel.y * 0.30 - float(a["rise"])) * sm * dt
		a["pos"] = pos
		if float(a["life"]) >= 1.0 and can_respawn:
			var fresh_a := _make_ash_flake(0.0)
			for k in fresh_a.keys():
				a[k] = fresh_a[k]

	for s in _sparks:
		s["life"] = float(s["life"]) + dt / float(s["duration"])
		var pos: Vector2 = s["pos"]
		pos.x += wind_vel.x * 0.55 * dt + sin(age * 6.5 + float(s["wobble"])) * 10.0 * dt
		pos.y -= float(s["rise"]) * dt
		s["pos"] = pos
		if float(s["life"]) >= 1.0 and phase == "active":
			var fresh_s := _make_spark(0.0)
			for k in fresh_s.keys():
				s[k] = fresh_s[k]

	for p in _smoke_puffs:
		p["life"] = float(p["life"]) + dt / float(p["duration"])
		var pos: Vector2 = p["pos"]
		var sm := float(p["speed_mult"])
		pos.x += wind_vel.x * 0.65 * sm * dt + sin(age * 1.9 + float(p["wobble"])) * 6.0 * dt
		pos.y -= float(p["rise"]) * sm * dt
		p["pos"] = pos
		if float(p["life"]) >= 1.0 and can_respawn:
			var fresh_p := _make_smoke_puff(0.0)
			for k in fresh_p.keys():
				p[k] = fresh_p[k]

	for i in range(_smoke_ribbons.size()):
		var r := _smoke_ribbons[i]
		r["life"] = float(r["life"]) + dt / float(r["duration"])
		if float(r["life"]) >= 1.0 and can_respawn:
			_smoke_ribbons[i] = _make_smoke_ribbon(0.02, i)


func _step_enemy_contact(dt: float, phase: String) -> void:
	if campfire or visual_replica or phase != "active" or not is_inside_tree():
		return
	var nm := get_node_or_null("/root/NetworkManager")
	if nm and nm.is_client():
		return
	_contact_timer -= dt
	if _contact_timer > 0.0:
		return
	_contact_timer = CONTACT_TICK_INTERVAL
	var r := maxf(28.0, fire_size * 1.5)
	var r2 := r * r
	for enemy in get_tree().get_nodes_in_group("enemies"):
		if enemy is CreatureBase and not enemy.is_dead:
			if global_position.distance_squared_to(enemy.global_position) <= r2:
				enemy.apply_status(DamageSystem.STATUS_BURN, 3.5, null)


func _draw() -> void:
	var active_ratio := _get_active_intensity()
	var smolder_ratio := _get_smolder_intensity()

	# Soft glowing embers near the base (smoke is rendered volumetrically by _smoke_quad)
	for e in _embers:
		var pulse := 0.5 + 0.5 * sin(age * float(e["freq"]) + float(e["phase"]))
		var alpha := clampf((active_ratio * 0.58 + smolder_ratio * 0.78) * (0.45 + 0.55 * pulse), 0.0, 1.0)
		if alpha > 0.03:
			var pos := Vector2(float(e["x"]), float(e["y"]))
			var sz := float(e["size"]) * (0.75 + 0.35 * pulse)
			draw_circle(pos, sz * 1.9, Color(0.95, 0.34, 0.06, alpha * 0.25))
			draw_circle(pos, sz, Color(1.0, 0.62 + 0.22 * pulse, 0.20, alpha * 0.85))

	# Falling small teardrop scorched & charred leaves (never on campfires)
	if not campfire:
		for f in _falling_facets:
			var t := float(f["life"])
			if t >= 1.0:
				continue
			var alpha := clampf((1.0 - maxf(0.0, (t - 0.68) / 0.32)) * (0.62 + 0.32 * maxf(active_ratio, smolder_ratio)), 0.0, 1.0)
			if alpha <= 0.04:
				continue
			var pos: Vector2 = f["pos"]
			var sz := float(f["size"])
			var rot := float(f["rot"])
			if _facet_poly.size() != 6:
				_facet_poly.resize(6)
			_facet_poly[0] = pos + Vector2(cos(rot), sin(rot) * 0.72) * sz * 1.25
			_facet_poly[1] = pos + Vector2(cos(rot + 0.85), sin(rot + 0.85) * 0.72) * sz * 0.78
			_facet_poly[2] = pos + Vector2(cos(rot + 2.25), sin(rot + 2.25) * 0.72) * sz * 0.70
			_facet_poly[3] = pos + Vector2(cos(rot + PI), sin(rot + PI) * 0.72) * sz * 0.95
			_facet_poly[4] = pos + Vector2(cos(rot - 2.25), sin(rot - 2.25) * 0.72) * sz * 0.70
			_facet_poly[5] = pos + Vector2(cos(rot - 0.85), sin(rot - 0.85) * 0.72) * sz * 0.78
			var fill_col := Color(0.32, 0.27, 0.16, alpha) if bool(f["olive"]) else Color(0.18, 0.15, 0.13, alpha)
			draw_colored_polygon(_facet_poly, fill_col)
			if bool(f["ember"]) and t < 0.85:
				var ember_a := alpha * (1.0 - t / 0.85) * 0.88
				draw_circle(pos, sz * 1.45, Color(1.0, 0.45, 0.08, ember_a * 0.34))
				draw_line(_facet_poly[0], _facet_poly[1], Color(1.0, 0.64, 0.18, ember_a), 1.3)

	# Rising soft dual-halo sparks
	for s in _sparks:
		var t := float(s["life"])
		if t >= 1.0 or active_ratio <= 0.02:
			continue
		var fade := (1.0 - t) * active_ratio
		var sz := float(s["size"])
		draw_circle(s["pos"], sz * 2.2, Color(1.0, 0.48, 0.12, fade * 0.28))
		draw_circle(s["pos"], sz, Color(1.0, 0.88, 0.52, fade * 0.90))

	# Fine ash slivers carried by biome wind (never grey circles in smoke)
	if not campfire:
		for a in _ash_flakes:
			var t := float(a["life"])
			if t >= 1.0:
				continue
			var fade := sin(clampf(t, 0.0, 1.0) * PI)
			var alpha := fade * (0.38 + 0.30 * maxf(active_ratio, smolder_ratio))
			if alpha <= 0.04:
				continue
			var sh := float(a["shade"])
			var pos: Vector2 = a["pos"]
			var sz := float(a["size"]) * 0.85
			draw_line(pos - Vector2(sz, sz * 0.4), pos + Vector2(sz, sz * 0.4), Color(sh, sh * 0.96, sh * 0.92, alpha), 1.2)


func network_visual_state() -> PackedFloat32Array:
	return PackedFloat32Array([burn_duration, fire_size, age])


func apply_network_presentation(state: PackedFloat32Array) -> void:
	if not visual_replica or state.size() != 3:
		return
	age = maxf(0.0, state[2])
	visible = age < (burn_duration + smolder_duration)
