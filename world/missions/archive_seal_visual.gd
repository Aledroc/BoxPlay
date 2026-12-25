extends Node2D
# Purely decorative small animated acknowledgement at a fictional archive prop.
var phase:=0.0
func _process(delta:float)->void:
	phase=fmod(phase+delta,TAU*20.0)
	queue_redraw()
func _draw()->void:
	var spr:=get_parent() as Sprite2D
	if not is_instance_valid(spr) or not spr.texture:return
	var path:=spr.texture.resource_path
	var ready:=path.ends_with("depot_archive_open.svg") or path.ends_with("depot_receipt_checked.svg")
	var center:=spr.offset+Vector2(.5-.5,.37-.5)*Vector2(spr.texture.get_size())
	var tint:=Color("#a6bd79") if ready else Color("#d2b178")
	tint.a=.3+.3*(.5+.5*sin(phase*2.7))
	draw_circle(center,4.0,tint)
