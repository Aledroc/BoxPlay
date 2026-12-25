extends Node2D
# Purely decorative status signal. The acknowledged state comes from the
# same authoritative texture already replicated by the mission prop protocol.
var phase:=0.0
func _process(delta:float)->void:
	phase=fmod(phase+delta,TAU*30.0)
	queue_redraw()
func _draw()->void:
	var spr:=get_parent() as Sprite2D
	if not is_instance_valid(spr) or not spr.texture:return
	var confirmed:=spr.texture.resource_path.ends_with("sector_post_checked.svg")
	var center:=spr.offset+Vector2(79.4/128.0-.5,58.0/128.0-.5)*Vector2(spr.texture.get_size())
	var tint:=Color("#c4da87") if confirmed else Color("#d9b069")
	tint.a=.45+.35*(.5+.5*sin(phase*(2.5 if confirmed else 1.4)))
	draw_circle(center,3.8,tint)
