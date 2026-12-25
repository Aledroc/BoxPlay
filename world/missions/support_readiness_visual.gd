extends Node2D
# Purely decorative lamp shimmer for fictional camp acknowledgement.
var phase:=0.0
func _process(delta:float)->void:
	phase=fmod(phase+delta,TAU*20.0)
	queue_redraw()
func _draw()->void:
	var spr:=get_parent() as Sprite2D
	if not is_instance_valid(spr) or not spr.texture:return
	var path:=spr.texture.resource_path
	var is_lamp:=path.begins_with("res://assets/missions/support_lantern_")
	var ready:=path.ends_with("support_lantern_checked.svg") or path.ends_with("support_board_2.svg")
	var anchor:=Vector2(42.0,59.0) if is_lamp else Vector2(63.0,43.0)
	var center:=spr.offset+(anchor/128.0-Vector2(.5,.5))*Vector2(spr.texture.get_size())
	var tint:=Color("#bedb85") if ready else Color("#d8b274")
	tint.a=.28+.38*(.5+.5*sin(phase*2.9))
	draw_circle(center,4.0,tint)
