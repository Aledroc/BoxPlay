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
const BiomeWindFxScript = preload("res://world/missions/biome_wind_fx.gd")
var _wind_fx: Node2D = null
var _fog_banks: Dictionary = {}
var _fog_centers: Array[Vector2] = []
var fog_observer := Vector2.ZERO
var _night_layer: CanvasModulate = null
var darkness: float = 0.0
var _soundscape: AmbientSoundscape
const FIELD_ACOUSTICS=preload("res://world/missions/field_acoustics.gd")
var _field_acoustics:Node2D
var _firefly_lights:Array[LocalLight]=[]
var _firefly_origins:Array[Vector2]=[]
var _firefly_time:float=0.0
const FIREFLY_LIGHT_BUDGET:=4
var _firefly_positions:Array[Vector2]=[]
var _firefly_strengths:Array[float]=[]
var _firefly_draw_layer:Node2D
var _night_enabled: bool = false


static var _cached_mist_tex: ImageTexture = null
static var _cached_rain_tex: ImageTexture = null


func _make_soft_circle_tex(tex_size: int = 32) -> ImageTexture:
	if tex_size == 32 and is_instance_valid(_cached_mist_tex):
		return _cached_mist_tex
	var img := Image.create(tex_size, tex_size, false, Image.FORMAT_RGBA8)
	var center := Vector2(tex_size * 0.5, tex_size * 0.5)
	var max_r := tex_size * 0.5
	for y in range(tex_size):
		for x in range(tex_size):
			var d := Vector2(x + 0.5, y + 0.5).distance_to(center) / max_r
			var a := clampf(1.0 - d, 0.0, 1.0)
			a = a * a
			img.set_pixel(x, y, Color(1.0, 1.0, 1.0, a))
	var tex := ImageTexture.create_from_image(img)
	if tex_size == 32:
		_cached_mist_tex = tex
	return tex


func _make_rain_streak_tex() -> ImageTexture:
	if is_instance_valid(_cached_rain_tex):
		return _cached_rain_tex
	var w := 3
	var h := 22
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	for y in range(h):
		var v := float(y) / float(h - 1)
		var y_alpha := clampf(sin(v * PI), 0.0, 1.0)
		for x in range(w):
			var x_alpha := 1.0 if x == 1 else 0.35
			img.set_pixel(x, y, Color(1.0, 1.0, 1.0, y_alpha * x_alpha))
	_cached_rain_tex = ImageTexture.create_from_image(img)
	return _cached_rain_tex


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
	_wind_fx = null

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
	_firefly_positions.clear();_firefly_strengths.clear()
	_firefly_draw_layer=Node2D.new();_firefly_draw_layer.name="HabitatFireflies";_firefly_draw_layer.z_index=16
	add_child(_firefly_draw_layer);_firefly_draw_layer.draw.connect(_draw_firefly_dots)
	_configure_firefly_habitats(ponds,map_w,map_h,_seed_val)
	_wind_fx = BiomeWindFxScript.new()
	_wind_fx.name = "BiomeWindFx"
	add_child(_wind_fx)
	_wind_fx.configure(biome, map_w, map_h, _seed_val, rain_enabled, is_fog_enabled())
	_field_acoustics=FIELD_ACOUSTICS.new();_field_acoustics.name="FieldAcoustics";add_child(_field_acoustics)
	_field_acoustics.configure(self,_soundscape,_seed_val)

func _configure_firefly_habitats(ponds:Array,map_w:float,map_h:float,seed_value:int)->void:
	var rng:=RandomNumberGenerator.new();rng.seed=seed_value^0x7F12
	var room:=get_parent()
	var actual:=is_instance_valid(room) and room.has_method("is_firefly_habitat")
	var wet:Array[Vector2]=[];var jungle:Array[Vector2]=[]
	if actual:
		# Stratified deterministic sampling of real terrain, not a dot carpet.
		for y in range(220,int(map_h)-180,265):
			for x in range(220,int(map_w)-180,265):
				var pos:=Vector2(x,y)+Vector2(rng.randf_range(-75.,75.),rng.randf_range(-75.,75.))
				if not room.is_firefly_habitat(room.to_global(pos)):continue
				var biome:String=room.get_biome_at(room.to_global(pos))
				if biome=="jungle":jungle.append(pos)
				else:wet.append(pos)
		for pond in ponds:
			var center:=Vector2(pond.get("pos",Vector2.ZERO));var rad:=float(pond.get("radius",120.))+36.
			for i in 6:
				var pos:=center+Vector2.from_angle(float(i)*TAU/6.+rng.randf_range(-.25,.25))*rad
				if room.is_firefly_habitat(room.to_global(pos)):wet.append(pos)
	else:
		# Standalone art previews still place flies on authored pond banks.
		for pond in ponds:
			var center:=Vector2(pond.get("pos",Vector2.ZERO));var rad:=float(pond.get("radius",120.))+25.
			for i in 3:wet.append(center+Vector2.from_angle(rng.randf_range(0.,TAU))*rad)
	var sites:Array[Vector2]=[]
	for group in 2:
		var pool:Array[Vector2]=wet if group==0 else jungle
		var accepted:=0;var max_sites:=14 if group==0 else 12
		while not pool.is_empty() and accepted<max_sites:
			var i:=rng.randi_range(0,pool.size()-1);var pos:Vector2=pool[i];pool.remove_at(i)
			var near:=false
			for existing in sites:
				if existing.distance_squared_to(pos)<32400.:near=true;break
			if near:continue
			sites.append(pos);accepted+=1
			for member in rng.randi_range(2,4):
				var origin:=pos+Vector2(rng.randf_range(-19.,19.),rng.randf_range(-14.,14.))
				if actual and not room.is_firefly_habitat(room.to_global(origin)):continue
				_firefly_origins.append(origin)

func _firefly_on_screen(pos:Vector2)->bool:
	var vp:=get_viewport()
	if not vp.get_camera_2d():return true
	var canvas_bounds:=get_global_transform_with_canvas()*Rect2(pos-Vector2(22.,22.),Vector2(44.,44.))
	return vp.get_visible_rect().grow(12.).intersects(canvas_bounds)

func _release_firefly_lights()->void:
	for glow in _firefly_lights:
		if is_instance_valid(glow):remove_child(glow);glow.queue_free()
	_firefly_lights.clear()

func _refresh_fireflies()->void:
	if darkness<=.22 and _firefly_positions.is_empty() and _firefly_lights.is_empty():
		return
	var had_points:=not _firefly_positions.is_empty()
	_firefly_positions.clear();_firefly_strengths.clear()
	if darkness<=.22:
		_release_firefly_lights()
		if had_points and is_instance_valid(_firefly_draw_layer):_firefly_draw_layer.queue_redraw()
		return
	var strength:=smoothstep(.22,.82,darkness)*(.35 if _rain_enabled else 1.)
	var nearest:Array[Dictionary]=[]
	var cam:=get_viewport().get_camera_2d()
	var observer:=to_local(cam.get_screen_center_position()) if cam else Vector2.ZERO
	for i in _firefly_origins.size():
		var phase:=_firefly_time*(.73+float(i%3)*.10)+float(i)*1.71
		var pos:=_firefly_origins[i]+Vector2(sin(phase)*9.,cos(phase*.82)*6.)
		if not _firefly_on_screen(pos):continue
		var flicker:=.13+.87*pow(.5+.5*sin(phase*2.7),3)
		_firefly_positions.append(pos);_firefly_strengths.append(flicker*strength)
		nearest.append({"pos":pos,"power":flicker*strength,"dist":pos.distance_squared_to(observer)})
	nearest.sort_custom(func(a,b):return float(a.dist)<float(b.dist))
	var desired:=mini(FIREFLY_LIGHT_BUDGET,nearest.size())
	while _firefly_lights.size()>desired:
		var glow:LocalLight=_firefly_lights.pop_back();remove_child(glow);glow.queue_free()
	while _firefly_lights.size()<desired:
		var glow:=LocalLight.attach(self,Color(.83,.98,.46),42.,.18)
		if not glow:break
		_firefly_lights.append(glow)
	for i in _firefly_lights.size():
		var glow:=_firefly_lights[i];glow.position=nearest[i].pos
		glow.enabled=true;glow.energy=float(nearest[i].power)*.27
	if (had_points or not _firefly_positions.is_empty()) and is_instance_valid(_firefly_draw_layer):_firefly_draw_layer.queue_redraw()

func _draw_firefly_dots()->void:
	for i in _firefly_positions.size():
		var pos:=_firefly_positions[i];var alpha:=_firefly_strengths[i]
		_firefly_draw_layer.draw_circle(pos,3.2,Color(.84,1.,.45,alpha*.10))
		_firefly_draw_layer.draw_circle(pos,1.15,Color(.96,1.,.60,alpha*.90))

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

var _firefly_refresh_timer := 0.0

func _process(delta:float)->void:
	_update_local_biome(delta)
	_firefly_time+=delta
	_tick_fog(delta)
	_firefly_refresh_timer -= delta
	if _firefly_refresh_timer <= 0.0:
		_firefly_refresh_timer = 0.1
		_refresh_fireflies()

func set_rain_enabled(enabled: bool) -> void:
	_rain_enabled = enabled
	if is_instance_valid(_rain_layer):
		_rain_layer.visible = enabled
	if is_instance_valid(_rain_particles):
		_rain_particles.emitting = enabled
	if is_instance_valid(_wind_fx):
		_wind_fx.set_weather_state(_rain_enabled, is_fog_enabled(), darkness)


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
	if is_instance_valid(_wind_fx):
		_wind_fx.set_weather_state(_rain_enabled, is_fog_enabled(), darkness)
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
	var was_night:=darkness>.22
	darkness = clampf(value,0.0,1.0)
	if is_instance_valid(_soundscape):
		_soundscape.set_darkness(darkness)
	if is_instance_valid(_wind_fx):
		_wind_fx.set_weather_state(_rain_enabled, is_fog_enabled(), darkness)
	_night_enabled = darkness >= 0.5
	if is_instance_valid(_night_layer):
		_night_layer.color = Color.WHITE.lerp(Color(0.50,0.59,0.80),darkness)
	if is_instance_valid(_wildlife_emitter):
		# Original daytime insects remain; no map-wide random glowing dots at night.
		var daytime:=darkness<=.22
		_wildlife_emitter.emitting=daytime;_wildlife_emitter.visible=daytime
		_wildlife_emitter.color=Color(0.92,0.89,0.56,0.35)
	if was_night!=(darkness>.22):_refresh_fireflies()


# Compatibility for old test scenes and authored previews, not a station modifier.
func set_night_enabled(enabled: bool) -> void:
	_apply_darkness(1.0 if enabled else 0.0)


func is_night_enabled() -> bool:
	return _night_enabled


func get_mist_emitter_count() -> int:
	return _mist_emitters.size()


func has_wildlife_emitter() -> bool:
	return is_instance_valid(_wildlife_emitter)


func get_wind_fx() -> Node2D:
	return _wind_fx


func get_wind_direction() -> Vector2:
	return (_wind_fx.call("get_wind_direction") as Vector2) if is_instance_valid(_wind_fx) else Vector2(0.92, 0.39)


func get_wind_strength() -> float:
	return float(_wind_fx.call("get_wind_strength")) if is_instance_valid(_wind_fx) else 0.0


func get_wind_velocity() -> Vector2:
	return (_wind_fx.call("get_wind_velocity") as Vector2) if is_instance_valid(_wind_fx) else Vector2.ZERO


func set_wind_gust_override(value: float) -> void:
	if is_instance_valid(_wind_fx):
		_wind_fx.call("set_gust_override", value)
