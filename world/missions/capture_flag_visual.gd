extends Node2D
## Presentation of the capture objective only. The original sprite remains
## the backward-compatible host prop; this child owns separately animated
## painted mast/fabric, never objective state or physics.
const MAST := preload("res://assets/missions/capture_mast.png")
const CLOTH := preload("res://assets/missions/capture_cloth.png")
const WIND := preload("res://assets/missions/capture_cloth.gdshader")
const LOW_OFFSET := 66.0
const ART_SCALE := 0.82
var target_lift := 0.0
var lift := 0.0
var delivered := false
var completed := false
var initialized := false
var cloth: Sprite2D
var mast: Sprite2D
var _ready_to_draw := false

func _ready() -> void:
	var parent := get_parent() as Sprite2D
	if parent == null:
		return
	# Preserve the original replicated texture for old scene references,
	# while the two new visible painted pieces occupy its same world pivot.
	parent.self_modulate.a = 0.0
	mast = Sprite2D.new()
	mast.name = "PaintedMast"
	mast.texture = MAST
	mast.scale = Vector2.ONE * ART_SCALE
	mast.position = Vector2(0, -26)
	add_child(mast)
	cloth = Sprite2D.new()
	cloth.name = "PaintedCloth"
	cloth.texture = CLOTH
	cloth.scale = mast.scale
	var mat := ShaderMaterial.new()
	mat.shader = WIND
	mat.set_shader_parameter("wind_phase", fposmod(parent.global_position.x * 0.017, TAU))
	cloth.material = mat
	add_child(cloth)
	GameGroundShadow.clear(parent)
	GameGroundShadow.attach(parent, mast, "flag", -2)
	_ready_to_draw = true
	_apply()

func configure(applied_progress: float, is_delivered: bool, is_completed: bool) -> void:
	target_lift = clampf(applied_progress, 0.0, 1.0)
	delivered = is_delivered
	completed = is_completed
	if not initialized:
		# Late joining or first render uses the host's confirmed progress.
		lift = target_lift
		initialized = true
	_apply()

func _process(delta: float) -> void:
	# Interpolate only toward a confirmed host sample. Leaving the circle
	# never creates local rise or locally grants completion.
	lift = move_toward(lift, target_lift, delta * 0.25)
	_apply()

func _apply() -> void:
	if not _ready_to_draw:
		return
	cloth.visible = delivered
	cloth.position = mast.position + Vector2(0, LOW_OFFSET * (1.0 - lift))
