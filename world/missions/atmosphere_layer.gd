class_name AtmosphereLayer
extends Node2D

## Procedural atmospheric effects for Vietnam mission maps (GL Compatibility safe):
## - Mist drifting over ponds/swamps
## - Jungle butterflies / fireflies floating across the sector
## - Optional rain modifier overlay (CanvasLayer + CPUParticles2D)

var _mist_emitters: Array[CPUParticles2D] = []
var _wildlife_emitter: CPUParticles2D = null
var _rain_layer: CanvasLayer = null
var _rain_particles: CPUParticles2D = null
var _rain_tint: ColorRect = null
var _rain_enabled: bool = false
const FOG_SHADER := preload("res://world/missions/station_fog.gdshader")
var _fog_banks: Dictionary = {}
var _fog_centers: Array[Vector2] = []
var fog_observer := Vector2.ZERO
var _night_layer: CanvasModulate = null
var darkness: float = 0.0
var _soundscape: AmbientSoundscape
var _firefly_lights:Array[LocalLight]=[]
var _firefly_origins:Array[Vector2]=[]
var _firefly_time:float=0.0
var _night_enabled: bool = false


func _make_soft_circle_tex(tex_size: int = 32) -> ImageTexture:
	var img := Image.create(tex_size, tex_size, false, Image.FORMAT_RGBA8)
	var center := Vector2(tex_size * 0.5, tex_size * 0.5)
	var max_r := tex_size * 0.5
	for y in range(tex_size):
		for x in range(tex_size):
			var d := Vector2(x + 0.5, y + 0.5).distance_to(center) / max_r
			var a := clampf(1.0 - d, 0.0, 1.0)
			a = a * a
			img.set_pixel(x, y, Color(1.0, 1.0, 1.0, a))
	return ImageTexture.create_from_image(img)


func _make_rain_streak_tex() -> ImageTexture:
	var w := 3
	var h := 22
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	for y in range(h):
		var v := float(y) / float(h - 1)
		var y_alpha := clampf(sin(v * PI), 0.0, 1.0)
		for x in range(w):
			var x_alpha := 1.0 if x == 1 else 0.35
			img.set_pixel(x, y, Color(1.0, 1.0, 1.0, y_alpha * x_alpha))
	return ImageTexture.create_from_image(img)


func configure(ponds: Array, biome: String, map_w: float, map_h: float, _seed_val: int, rain_enabled: bool = false) -> void:
	for child in get_children():
		child.queue_free()
	_mist_emitters.clear()
	_wildlife_emitter = null
	_rain_layer = null
	_rain_particles = null
	_rain_tint = null
	_rain_enabled = rain_enabled
	_fog_banks.clear()
	_fog_centers.clear()
	_night_layer = null
	darkness = 0.0
	_night_enabled = false

	var mist_tex := _make_soft_circle_tex(32)
	for i in range(ponds.size()):
		var pond = ponds[i]
		if not (pond is Dictionary):
			continue
		var pos: Vector2 = pond.get("pos", Vector2.ZERO)
		var radius: float = maxf(float(pond.get("radius", 120.0)) * 0.85, 60.0)
		var mist := CPUParticles2D.new()
		mist.name = "Mist_%d" % i
		mist.position = pos
		mist.z_index = 12
		mist.texture = mist_tex
		mist.emission_shape = CPUParticles2D.EMISSION_SHAPE_SPHERE
		mist.emission_sphere_radius = radius
		mist.amount = 8
		mist.lifetime = 5.5
		mist.preprocess = 2.5
		mist.gravity = Vector2(8.0, -4.0)
		mist.initial_velocity_min = 4.0
		mist.initial_velocity_max = 12.0
		mist.scale_amount_min = 2.2
		mist.scale_amount_max = 2.8
		mist.color = Color(0.84, 0.90, 0.84, 0.24)
		add_child(mist)
		_mist_emitters.append(mist)

	_wildlife_emitter = CPUParticles2D.new()
	_wildlife_emitter.name = "JungleWildlife"
	_wildlife_emitter.position = Vector2(map_w * 0.5, map_h * 0.5)
	_wildlife_emitter.z_index = 16
	_wildlife_emitter.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	_wildlife_emitter.emission_rect_extents = Vector2(map_w * 0.48, map_h * 0.48)
	_wildlife_emitter.amount = 45
	_wildlife_emitter.lifetime = 6.0
	_wildlife_emitter.preprocess = 2.0
	_wildlife_emitter.gravity = Vector2(0.0, -3.0)
	_wildlife_emitter.direction = Vector2(1.0, 0.0)
	_wildlife_emitter.spread = 180.0
	_wildlife_emitter.initial_velocity_min = 12.0
	_wildlife_emitter.initial_velocity_max = 28.0
	_wildlife_emitter.tangential_accel_min = -18.0
	_wildlife_emitter.tangential_accel_max = 18.0
	_wildlife_emitter.scale_amount_min = 2.5
	_wildlife_emitter.scale_amount_max = 4.5
	if biome == "swamp":
		_wildlife_emitter.color = Color(0.82, 0.98, 0.62, 0.85)
	else:
		_wildlife_emitter.color = Color(0.98, 0.92, 0.55, 0.85)
	add_child(_wildlife_emitter)

	_rain_layer = CanvasLayer.new()
	_rain_layer.name = "RainLayer"
	_rain_layer.layer = 5
	_rain_layer.visible = rain_enabled
	add_child(_rain_layer)

	_rain_tint = ColorRect.new()
	_rain_tint.name = "RainTint"
	_rain_tint.set_anchors_preset(Control.PRESET_FULL_RECT)
	_rain_tint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rain_tint.color = Color(0.08, 0.14, 0.22, 0.10)
	_rain_layer.add_child(_rain_tint)

	_rain_particles = CPUParticles2D.new()
	_rain_particles.name = "RainParticles"
	_rain_particles.position = Vector2(640.0, -40.0)
	_rain_particles.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	_rain_particles.emission_rect_extents = Vector2(850.0, 20.0)
	_rain_particles.texture = _make_rain_streak_tex()
	_rain_particles.amount = 90
	_rain_particles.lifetime = 1.35
	_rain_particles.preprocess = 0.8
	_rain_particles.direction = Vector2(-0.22, 1.0)
	_rain_particles.spread = 4.0
	_rain_particles.gravity = Vector2(0.0, 0.0)
	_rain_particles.initial_velocity_min = 680.0
	_rain_particles.initial_velocity_max = 920.0
	_rain_particles.angle_min = -12.0
	_rain_particles.angle_max = -12.0
	_rain_particles.color = Color(0.76, 0.86, 0.96, 0.42)
	_rain_particles.emitting = rain_enabled
	_rain_layer.add_child(_rain_particles)

	_night_layer = CanvasModulate.new()
	_night_layer.name = "WorldAmbient"
	_night_layer.color = Color.WHITE
	add_child(_night_layer)
	add_to_group("mission_atmosphere")
	_soundscape = AmbientSoundscape.new()
	add_child(_soundscape)
	_soundscape.configure(biome)
	_firefly_lights.clear()
	_firefly_origins.clear()
	var rng:=RandomNumberGenerator.new()
	rng.seed=_seed_val^0x7F12
	for i in range(mini(10,maxi(3,ponds.size()*2))):
		var pos:=Vector2(rng.randf_range(250,map_w-250),rng.randf_range(250,map_h-250))
		if not ponds.is_empty():
			var pond:Dictionary=ponds[i%ponds.size()]
			pos=pond.get("pos",pos)+Vector2.from_angle(rng.randf_range(0,TAU))*(float(pond.get("radius",120))+25.0)
		var glow:=LocalLight.attach(self,Color(.82,.98,.48),25.0,.2)
		if glow:
			glow.position=pos
			glow.enabled=false
			_firefly_lights.append(glow)
			_firefly_origins.append(pos)


# Culling uses an expanded viewport in canvas coordinates, so a firefly
# whose glow overlaps the screen remains on even when its centre is outside.
func _firefly_on_screen(glow:LocalLight)->bool:
	var vp:=get_viewport()
	if not vp.get_camera_2d() or not glow.texture:
		return true
	var half_size:=Vector2(glow.texture.get_size())*glow.texture_scale*.5
	var rect:=Rect2(-half_size,half_size*2.)
	var canvas_bounds:=glow.get_global_transform_with_canvas()*rect
	return vp.get_visible_rect().grow(12.).intersects(canvas_bounds)

var _local_biome_timer:=0.
func _update_local_biome(delta:float)->void:
	_local_biome_timer-=delta
	if _local_biome_timer>0.:return
	_local_biome_timer=.45
	var room:=get_parent()
	if not room or not room.has_method("get_biome_at") or not is_instance_valid(_soundscape):return
	var nm:=get_node_or_null("/root/NetworkManager")
	var slot:int=nm.get_local_player_index() if nm and nm.is_network_active() else 1
	for pl in get_tree().get_nodes_in_group("players"):
		if pl is PlayerEntity and pl.player_index==slot and not pl.is_dead:
			_soundscape.set_local_biome(room.get_biome_at(pl.global_position));break

func _process(delta:float)->void:
	_update_local_biome(delta)
	_firefly_time+=delta
	_tick_fog(delta)
	var redraw:=false
	for i in _firefly_lights.size():
		var glow:=_firefly_lights[i]
		var was_on:=glow.enabled
		if darkness>.25:
			var p:=_firefly_time*.65+i*1.7
			glow.position=_firefly_origins[i]+Vector2(sin(p)*19,cos(p*.82)*12)
			glow.enabled=_firefly_on_screen(glow)
			if glow.enabled:
				glow.energy=(.05+.28*pow(.5+.5*sin(p*3),2))*darkness
		else:
			glow.enabled=false
		redraw=redraw or was_on or glow.enabled
	if redraw:
		queue_redraw()

func _draw()->void:
	for l in _firefly_lights:
		if l.enabled:
			draw_circle(l.position,1.3,Color(.9,1,.55,minf(1,l.energy*3)))

func set_rain_enabled(enabled: bool) -> void:
	_rain_enabled = enabled
	if is_instance_valid(_rain_layer):
		_rain_layer.visible = enabled
	if is_instance_valid(_rain_particles):
		_rain_particles.emitting = enabled


func is_rain_enabled() -> bool:
	return _rain_enabled


func set_fog_enabled(enabled: bool) -> void:
	var centers: Array[Vector2] = []
	if enabled:
		centers.append(fog_observer)
	set_fog_zones(centers)


func is_fog_enabled() -> bool:
	return not _fog_centers.is_empty()


func set_fog_zones(centers: Array[Vector2]) -> void:
	_fog_centers = centers
	for center in centers:
		if _fog_banks.has(center):
			continue
		var bank := Polygon2D.new()
		bank.name = "StationFog"
		bank.z_index = 18
		bank.polygon = PackedVector2Array([Vector2(-680,-680), Vector2(680,-680),
			Vector2(680,680), Vector2(-680,680)])
		var mat := ShaderMaterial.new()
		mat.shader = FOG_SHADER
		mat.set_shader_parameter("spread", 0.0)
		bank.material = mat
		add_child(bank)
		bank.global_position = center
		_fog_banks[center] = bank


func _tick_fog(delta: float) -> void:
	if _fog_banks.is_empty():
		return
	for center: Vector2 in _fog_banks.keys():
		var bank: Polygon2D = _fog_banks[center]
		var mat := bank.material as ShaderMaterial
		var active := _fog_centers.has(center)
		var spread := float(mat.get_shader_parameter("spread"))
		spread = move_toward(spread, 1.0 if active else 0.0, delta / (9.0 if active else 4.0))
		if not active and spread <= 0.0:
			_fog_banks.erase(center)
			bank.queue_free()
			continue
		mat.set_shader_parameter("spread", spread)
		mat.set_shader_parameter("observer", fog_observer - center)


func set_day_night(elapsed: float) -> void:
	_apply_darkness(DayNightCycle.darkness_at(elapsed))

func _apply_darkness(value: float) -> void:
	darkness = clampf(value,0.0,1.0)
	if is_instance_valid(_soundscape):
		_soundscape.set_darkness(darkness)
	_night_enabled = darkness >= 0.5
	if is_instance_valid(_night_layer):
		_night_layer.color = Color.WHITE.lerp(Color(0.50,0.59,0.80),darkness)
	if is_instance_valid(_wildlife_emitter):
		_wildlife_emitter.color = Color(0.92,0.89,0.56,0.35).lerp(Color(0.84,1.0,0.50,0.90),darkness)

# Compatibility for old test scenes and authored previews, not a station modifier.
func set_night_enabled(enabled: bool) -> void:
	_apply_darkness(1.0 if enabled else 0.0)


func is_night_enabled() -> bool:
	return _night_enabled


func get_mist_emitter_count() -> int:
	return _mist_emitters.size()


func has_wildlife_emitter() -> bool:
	return is_instance_valid(_wildlife_emitter)
