class_name RocketSmokeEffect
extends Node2D

const ROCKET_SMOKE_FRAMES: Array[Texture2D] = [
	preload("res://assets/effects/rocket_smoke/01.png"),
	preload("res://assets/effects/rocket_smoke/02.png"),
	preload("res://assets/effects/rocket_smoke/03.png"),
	preload("res://assets/effects/rocket_smoke/04.png"),
	preload("res://assets/effects/rocket_smoke/05.png"),
	preload("res://assets/effects/rocket_smoke/06.png"),
]

@export var emit_interval: float = 0.04
@export var smoke_lifetime: float = 0.32
@export var max_particles: int = 40
@export var smoke_color: Color = Color(1.0, 1.0, 1.0, 0.85)

var particles: Array[Dictionary] = []
var emit_timer: float = 0.0
var is_emitting: bool = true


func _ready() -> void:
	top_level = true
	z_as_relative = false
	z_index = 4


func stop_emitting() -> void:
	is_emitting = false


func _process(delta: float) -> void:
	if is_emitting:
		emit_timer += delta
		while emit_timer >= emit_interval:
			emit_timer -= emit_interval
			_spawn_puff()

	var active_count := 0
	for p in particles:
		p.age += delta
		if p.age < p.lifetime:
			active_count += 1
			p.pos += p.vel * delta
			p.vel = p.vel.move_toward(Vector2.ZERO, 60.0 * delta)
			p.alpha = clampf(1.0 - (p.age / p.lifetime), 0.0, 1.0)
		else:
			p.alpha = 0.0

	queue_redraw()

	if not is_emitting and active_count == 0:
		queue_free()


func _spawn_puff() -> void:
	if particles.size() >= max_particles:
		particles.pop_front()

	var puff_pos := global_position + Vector2(randf_range(-2.0, 2.0), randf_range(-2.0, 2.0))
	var vel := Vector2(randf_range(-12.0, 12.0), randf_range(-16.0, 6.0))

	particles.append({
		"pos": puff_pos,
		"vel": vel,
		"size": randf_range(0.32, 0.45),
		"lifetime": randf_range(smoke_lifetime * 0.75, smoke_lifetime),
		"age": 0.0,
		"alpha": 1.0,
		"rot": randf() * TAU
	})


func _draw() -> void:
	for p in particles:
		if p.alpha <= 0.01:
			continue
		var progress := clampf(p.age / maxf(p.lifetime, 0.001), 0.0, 0.999)
		var frame_idx := int(progress * ROCKET_SMOKE_FRAMES.size())
		var tex := ROCKET_SMOKE_FRAMES[frame_idx]
		var w: float = float(tex.get_width()) * float(p.size)
		var h: float = float(tex.get_height()) * float(p.size)
		var local_pos := to_local(p.pos)
		var c := smoke_color
		c.a *= p.alpha
		draw_texture_rect(tex, Rect2(local_pos - Vector2(w * 0.5, h * 0.5), Vector2(w, h)), false, c)
