class_name BloodSplatEffect
extends Node2D

const BLOOD_HIT_BACK_TEX: Texture2D = preload("res://assets/effects/blood_hit_back.png")

@export var particle_count: int = 12
@export var min_speed: float = 70.0
@export var max_speed: float = 210.0
@export var lifetime: float = 0.35
@export var blood_color: Color = Color(.62,.10,.08,1.0)
@export var leave_decal: bool = true
@export var intense_splat: bool = false
const MAX_ACTIVE_SPLATS:=32
const MAX_LIVE_PARTICLES:=720
@export var origin_offset:Vector2=Vector2(0,-8)

var particles: Array[Dictionary] = []
var elapsed: float = 0.0
var splat_direction: Vector2 = Vector2.ZERO
var _streak_sprite: Sprite2D = null


func _ready() -> void:
	top_level = true
	z_as_relative = false
	z_index = 2
	add_to_group("active_blood_splats")
	var active:=get_tree().get_nodes_in_group("active_blood_splats")
	var count:=1
	var total_particles:=particle_count
	for old in active:
		if old==self or old.is_queued_for_deletion():continue
		count+=1
		total_particles+=int(old.get("particle_count"))
	# New visible impacts take priority over old, fading particles during
	# crowded fights. Keep the requested stronger burst without runaway cost.
	for old in active:
		if count<=MAX_ACTIVE_SPLATS and total_particles<=MAX_LIVE_PARTICLES:break
		if old==self or old.is_queued_for_deletion():continue
		count-=1
		total_particles-=int(old.get("particle_count"))
		old.queue_free()
	_init_particles()
	_setup_hit_streak()
	if leave_decal:
		_spawn_floor_splat_decal()


func init_splat(dir: Vector2 = Vector2.ZERO, color_override: Color = Color.TRANSPARENT) -> void:
	splat_direction = dir.normalized() if dir.length_squared() > 0.001 else Vector2.ZERO
	if color_override != Color.TRANSPARENT:
		blood_color = color_override


func _setup_hit_streak() -> void:
	if splat_direction == Vector2.ZERO:
		return
	_streak_sprite = Sprite2D.new()
	_streak_sprite.texture = BLOOD_HIT_BACK_TEX
	_streak_sprite.centered = false
	_streak_sprite.offset = Vector2(-4.0, -4.0)
	_streak_sprite.rotation = splat_direction.angle()
	_streak_sprite.position = origin_offset
	_streak_sprite.scale = Vector2.ONE*(1.15 if intense_splat else 1.0)
	add_child(_streak_sprite)


func _init_particles() -> void:
	particles.clear()
	var base_angle := splat_direction.angle() if splat_direction != Vector2.ZERO else randf() * TAU

	for i in range(particle_count):
		var angle: float
		if splat_direction != Vector2.ZERO:
			angle = base_angle + randf_range(-0.85, 0.85)
		else:
			angle = randf() * TAU

		var spd := randf_range(min_speed, max_speed)
		var vel := Vector2.from_angle(angle) * spd
		var size := randf_range(2.4, 5.2) if intense_splat else randf_range(1.7, 3.7)
		var p_life := randf_range(lifetime * 0.55, lifetime)

		particles.append({
			"pos": origin_offset,
			"vel": vel,
			"size": size,
			"lifetime": p_life,
			"age": 0.0,
			"alpha": 1.0
		})


func _process(delta: float) -> void:
	elapsed += delta
	var all_dead := true

	if _streak_sprite:
		var streak_t := clampf(elapsed / 0.14, 0.0, 1.0)
		_streak_sprite.modulate.a = 1.0 - streak_t
		_streak_sprite.scale.x = lerpf(0.6, 1.2, streak_t)
		if streak_t >= 1.0:
			_streak_sprite.visible = false

	for p in particles:
		p.age += delta
		if p.age < p.lifetime:
			all_dead = false
			p.pos += p.vel * delta
			p.vel = p.vel.move_toward(Vector2.ZERO, 420.0 * delta)
			p.alpha = clampf(1.0 - (p.age / p.lifetime), 0.0, 1.0)
		else:
			p.alpha = 0.0

	queue_redraw()

	if all_dead or elapsed >= lifetime:
		if leave_decal:
			_spawn_ground_spots()
		queue_free()


func _draw() -> void:
	for p in particles:
		if p.alpha > 0.01:
			var c := blood_color
			c.a *= p.alpha
			var len:float=float(p.size)*(0.6+0.4*p.alpha)
			var d:Vector2=Vector2(p.vel).normalized() if Vector2(p.vel).length_squared()>.01 else Vector2.RIGHT
			var side:=d.orthogonal()
			var v:Vector2=p.pos
			draw_colored_polygon(PackedVector2Array([v-d*len*.7,v-side*len*.5,v+d*len*1.45,v+side*len*.44]),c)


func _spawn_floor_splat_decal() -> void:
	var parent_node := get_parent()
	if not parent_node:
		return

	# AS2 CMap_Decal.Draw_BloodSplat: random offset +/-0.25 cells (+/-8 px), random 120-deg angle
	var decal := BloodSpotDecal.new()
	var offset_vec := Vector2(randf_range(-8.0, 8.0), randf_range(-5.0, 5.0))
	if splat_direction != Vector2.ZERO:
		offset_vec += splat_direction * randf_range(4.0, 14.0)
	decal.global_position = global_position + offset_vec
	decal.use_splat_sprite = true
	decal.decal_scale = randf_range(1.05, 1.35) if intense_splat else randf_range(0.66, 0.92)
	var dir_choices := [0.0, TAU / 3.0, 2.0 * TAU / 3.0]
	decal.decal_rotation = dir_choices[randi() % 3] + randf_range(-0.35, 0.35)
	decal.spot_color = Color(1.0, 1.0, 1.0, randf_range(0.75, 0.95))
	decal.fade_time = 22.0
	parent_node.add_child(decal)


func _spawn_ground_spots() -> void:
	var parent_node := get_parent()
	if not parent_node:
		return

	var spot_count := randi_range(5, 7) if intense_splat else randi_range(3, 4)
	for i in range(mini(spot_count, particles.size())):
		var p = particles[i]
		var spot := BloodSpotDecal.new()
		spot.global_position = global_position + Vector2(p.pos.x, p.pos.y * 0.6)
		spot.spot_size = p.size * randf_range(0.8, 1.3)
		var spot_col := blood_color
		spot_col.a = randf_range(0.55, 0.8)
		spot.spot_color = spot_col
		spot.use_splat_sprite = false
		parent_node.add_child(spot)
