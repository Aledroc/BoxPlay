extends Node2D
# Decorative storage stack and ledger readout. No physics or damage code.
const STORAGE := preload("res://assets/missions/warehouse_storage.png")
const INK := Color("#20241b")
const WARM := Color("#c7a86c")
const GREEN := Color("#a5b77b")
var target_audit := 0.0
var audit := 0.0
var target_result := 0.0
var result := 0.0
var active := false
var finishing := false
var initialized := false
var art: Sprite2D

func _ready() -> void:
	var parent := get_parent() as Node2D
	for child in parent.get_children():
		if child is Sprite2D and not child.has_meta("ground_shadow"):
			child.hide()
	art = Sprite2D.new()
	art.texture = STORAGE
	art.name = "PaintedStorage"
	art.scale = Vector2.ONE * (112.0 / float(STORAGE.get_width()))
	art.position = Vector2(0,-24)
	art.show_behind_parent = true
	add_child(art)
	GameGroundShadow.clear(parent)
	GameGroundShadow.attach(parent, art, "supplies", -2)

func configure(audit_fraction: float, is_active: bool, result_fraction: float, is_finishing: bool) -> void:
	target_audit=clampf(audit_fraction,0.0,1.0)
	target_result=clampf(result_fraction,0.0,1.0)
	active=is_active
	finishing=is_finishing
	if not initialized:
		audit=target_audit
		result=target_result
		initialized=true
	queue_redraw()

func _process(delta: float) -> void:
	audit=move_toward(audit,target_audit,delta*1.6)
	result=move_toward(result,target_result,delta*1.6)
	queue_redraw()

func _draw() -> void:
	if not initialized:
		return
	# One AGGREGATE bar: individual confirmations are represented by each
	# separate painted tag. Two half-complete tags must not appear as one
	# checked tag. A second bar follows the existing game goal.
	draw_rect(Rect2(-30,20,60,8),INK,true)
	draw_rect(Rect2(-28,22,56,4),WARM.darkened(0.55),true)
	if audit>0.0:
		draw_rect(Rect2(-28,22,56*audit,4),GREEN if audit>=0.999 else WARM,true)
	if finishing:
		draw_rect(Rect2(-30,30,60,5), INK,true)
		draw_rect(Rect2(-28,31,56*result,3), GREEN,true)
