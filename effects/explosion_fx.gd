class_name ExplosionFX
extends Node2D

const SMOKE_CLOUD_TEX: Texture2D = preload("res://assets/effects/smoke_cloud.png")

const EXPLOSION_FRAMES: Array[Texture2D] = [
	preload("res://assets/effects/explosion/01.png"),
	preload("res://assets/effects/explosion/02.png"),
	preload("res://assets/effects/explosion/03.png"),
	preload("res://assets/effects/explosion/04.png"),
	preload("res://assets/effects/explosion/05.png"),
	preload("res://assets/effects/explosion/06.png"),
	preload("res://assets/effects/explosion/07.png"),
	preload("res://assets/effects/explosion/08.png"),
	preload("res://assets/effects/explosion/09.png"),
	preload("res://assets/effects/explosion/10.png"),
	preload("res://assets/effects/explosion/11.png"),
	preload("res://assets/effects/explosion/12.png"),
	preload("res://assets/effects/explosion/13.png"),
	preload("res://assets/effects/explosion/14.png"),
	preload("res://assets/effects/explosion/15.png"),
	preload("res://assets/effects/explosion/16.png"),
	preload("res://assets/effects/explosion/17.png"),
]

const EXPLOSION_MIDAIR_FRAMES: Array[Texture2D] = [
	preload("res://assets/effects/explosion_midair/01.png"),
	preload("res://assets/effects/explosion_midair/02.png"),
	preload("res://assets/effects/explosion_midair/03.png"),
	preload("res://assets/effects/explosion_midair/04.png"),
	preload("res://assets/effects/explosion_midair/05.png"),
	preload("res://assets/effects/explosion_midair/06.png"),
	preload("res://assets/effects/explosion_midair/07.png"),
	preload("res://assets/effects/explosion_midair/08.png"),
	preload("res://assets/effects/explosion_midair/09.png"),
	preload("res://assets/effects/explosion_midair/10.png"),
	preload("res://assets/effects/explosion_midair/11.png"),
	preload("res://assets/effects/explosion_midair/12.png"),
	preload("res://assets/effects/explosion_midair/13.png"),
	preload("res://assets/effects/explosion_midair/14.png"),
	preload("res://assets/effects/explosion_midair/15.png"),
	preload("res://assets/effects/explosion_midair/16.png"),
	preload("res://assets/effects/explosion_midair/17.png"),
]

@export var max_radius: float = 64.0
@export var duration: float = 0.55
@export var flash_duration: float = 0.34 # AS2 Animate(2.5) over 18 frames @ 25 TPS (~0.29-0.36s)
@export var particle_count: int = 8
@export var shockwave_width: float = 3.0
@export var is_mid_air: bool = false
@export var spawn_scorch: bool = true

var elapsed: float = 0.0
var particles: Array[Dictionary] = []
var shockwave_radius: float = 0.0
var _blast_sprite: Sprite2D = null
var _light:LocalLight
var _blast_frames: Array[Texture2D] = EXPLOSION_FRAMES
var _ember_poly: PackedVector2Array = PackedVector2Array([Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO])
var _smoke_tex_size: Vector2 = Vector2.ZERO
var smoke_tint:=Color(0.55,0.55,0.55,1.)


func _ready() -> void:
	top_level = true
	z_as_relative = false
	z_index = 10 # High visual priority above characters and walls
	_smoke_tex_size = SMOKE_CLOUD_TEX.get_size()
	_blast_frames = EXPLOSION_MIDAIR_FRAMES if is_mid_air else EXPLOSION_FRAMES
	_setup_blast_sprite()
	_light=LocalLight.attach(self,Color(1,.56,.27),max_radius*2.6,1.4)
	_init_particles()
	if spawn_scorch:
		_spawn_scorch_mark()


func _setup_blast_sprite() -> void:
	_blast_sprite = Sprite2D.new()
	_blast_sprite.texture = _blast_frames[0]
	_blast_sprite.centered = false
	# Exact SWF registration origin: x=[-108.3, 108.3], y=[-108.3, ...]
	_blast_sprite.offset = Vector2(-108.3, -108.3)
	var scale_factor := clampf(max_radius / 64.0, 0.45, 1.6)
	_blast_sprite.scale = Vector2(scale_factor, scale_factor)
	add_child(_blast_sprite)


func _init_particles() -> void:
	particles.clear()
	var puff_count := maxi(particle_count, 4)
	var spread_scale := clampf(max_radius / 64.0, 0.45, 1.5)
	for i in range(puff_count):
		var angle := (float(i) / float(puff_count)) * TAU + randf_range(-0.3, 0.3)
		var spd := randf_range(25.0, 95.0) * spread_scale
		var is_ember := (i % 3 == 0)
		var life := randf_range(duration * 0.55, duration)
		particles.append({
			"pos": Vector2(randf_range(-10.0, 10.0), randf_range(-8.0, 4.0)) * spread_scale,
			"vel": Vector2.from_angle(angle) * spd + Vector2(0.0, -18.0),
			"size": randf_range(0.35, 0.6) * spread_scale,
			"lifetime": life,
			"age": 0.0,
			"is_ember": is_ember,
			"rot": randf() * TAU
		})


func _process(delta: float) -> void:
	elapsed += delta
	if _light:
		_light.energy=1.4*pow(1-clampf(elapsed/maxf(duration,.01),0,1),2)

	var anim_dur := minf(duration, flash_duration)
	if _blast_sprite:
		if elapsed < anim_dur:
			var frame_idx := mini(int((elapsed / maxf(anim_dur, 0.001)) * _blast_frames.size()), _blast_frames.size() - 1)
			_blast_sprite.texture = _blast_frames[frame_idx]
			_blast_sprite.visible = true
		else:
			_blast_sprite.visible = false

	for p in particles:
		p.age += delta
		p.pos += p.vel * delta
		p.vel = p.vel.move_toward(Vector2(0.0, -12.0), 160.0 * delta)
		if not p.is_ember:
			p.size += delta * 0.25

	queue_redraw()

	if elapsed >= duration:
		queue_free()


func _draw() -> void:
	for p in particles:
		if p.age >= p.lifetime:
			continue
		var alpha_ratio := clampf(1.0 - (p.age / p.lifetime), 0.0, 1.0)
		if p.is_ember:
			var ember_col := Color(1.0, 0.65, 0.15, alpha_ratio * 0.9)
			var v:Vector2=p.pos
			var n:=3.0*alpha_ratio
			if n < 0.1:
				continue
			_ember_poly[0] = v + Vector2(-n, 0.0)
			_ember_poly[1] = v + Vector2(0.0, -n * 0.6)
			_ember_poly[2] = v + Vector2(n * 1.2, 0.0)
			_ember_poly[3] = v + Vector2(0.0, n * 0.6)
			draw_colored_polygon(_ember_poly, ember_col)
		else:
			var sz := _smoke_tex_size * float(p.size)
			var rect := Rect2(p.pos - sz * 0.5, sz)
			draw_texture_rect(SMOKE_CLOUD_TEX, rect, false, Color(smoke_tint.r,smoke_tint.g,smoke_tint.b, alpha_ratio * 0.45))


func _spawn_scorch_mark() -> void:
	var parent_node := get_parent()
	if not parent_node:
		return

	var scorch := ScorchMarkDecal.new()
	scorch.global_position = global_position
	scorch.mark_radius = randf_range(max_radius * 0.55, max_radius * 0.75)
	parent_node.add_child(scorch)
