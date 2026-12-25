extends Node2D
# The existing painted open-state texture and the decorative visual difference
# between closed/open states are separate for a progressive game animation.
const OPEN:=preload("res://assets/missions/open_gate.svg")
const OVERLAY:=preload("res://assets/missions/rescue_gate_overlay.svg")
var base:Sprite2D
var overlay:Sprite2D
var original:Sprite2D
var fraction:=0.0
var target:=0.0
var initialized:=false

func _ready()->void:
	original=get_parent().get_node("Gate") as Sprite2D
	original.self_modulate.a=0.0
	base=Sprite2D.new()
	base.texture=OPEN
	base.scale=original.scale
	base.position=original.position
	add_child(base)
	overlay=Sprite2D.new()
	overlay.texture=OVERLAY
	overlay.scale=original.scale
	overlay.position=original.position
	add_child(overlay)

func configure(progress:float)->void:
	target=clampf(progress,0.0,1.0)
	if not initialized:
		fraction=target
		initialized=true
	_apply()

func _process(delta:float)->void:
	fraction=move_toward(fraction,target,delta*1.6)
	_apply()

func _apply()->void:
	if not is_instance_valid(overlay):
		return
	overlay.position=original.position+Vector2(13.0,-2.0)*fraction
	overlay.self_modulate.a=1.0-smoothstep(0.0,1.0,fraction)
