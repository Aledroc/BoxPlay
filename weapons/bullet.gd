class_name BulletProjectile
extends "res://weapons/projectile_base.gd"

const BOLT_ART: Texture2D = preload("res://assets/sprites/weapons/bolt_projectile.svg")

@export var trail_color: Color = Color(1.0, 0.9, 0.3, 0.8)
var _has_tracer: bool = false
var _tracer_outer: Color = Color.TRANSPARENT
var _tracer_mid: Color = Color.TRANSPARENT
var _tracer_core: Color = Color.TRANSPARENT


func _init() -> void:
	speed = 700.0
	localized_hits=true
	lifetime = 1.5


func _ready() -> void:
	super._ready()
	var spr:=get_node_or_null("Visual") as Sprite2D
	# The bullet scene mounts its authored sprite as Visual, not VisualRoot.
	if not spr:spr=get_node_or_null("VisualRoot/Sprite2D") as Sprite2D
	if projectile_visual_id=="crossbow":
		if BOLT_ART and spr:spr.texture=BOLT_ART;spr.scale=Vector2.ONE*.105
	_has_tracer = tracer_color.a > 0.01
	if _has_tracer:
		_tracer_outer = Color(tracer_color.r, tracer_color.g, tracer_color.b, 0.35 * tracer_color.a)
		_tracer_mid = Color(tracer_color.r, tracer_color.g, tracer_color.b, 0.88 * tracer_color.a)
		var core_rgb := tracer_color.lerp(Color.WHITE, 0.68)
		_tracer_core = Color(core_rgb.r, core_rgb.g, core_rgb.b, 0.96 * tracer_color.a)
		if spr:
			spr.modulate = Color(tracer_color.r, tracer_color.g, tracer_color.b, 1.0)
		queue_redraw()


func _physics_process(delta: float) -> void:
	super._physics_process(delta)
	if _has_tracer:
		queue_redraw()


func _draw() -> void:
	if not _has_tracer:
		return
	var tail_len := clampf(distance_traveled, 12.0, 44.0)
	draw_line(Vector2(-tail_len, 0.0), Vector2(4.0, 0.0), _tracer_outer, 6.0, true)
	draw_line(Vector2(-tail_len * 0.85, 0.0), Vector2(4.0, 0.0), _tracer_mid, 2.8, true)
	draw_line(Vector2(-tail_len * 0.55, 0.0), Vector2(3.5, 0.0), _tracer_core, 1.3, true)


func _spawn_hit_effect() -> void:
	super._spawn_hit_effect()


func _spawn_hit_wall_effect() -> void:
	super._spawn_hit_wall_effect()
