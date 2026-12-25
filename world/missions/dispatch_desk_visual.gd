extends Node2D
# Purely decorative paper acknowledgement; the replicated desk texture is truth.
var previous:=-1
var pulse:=0.0
func _process(delta:float)->void:
	var spr:=get_parent() as Sprite2D
	if not is_instance_valid(spr) or not spr.texture:return
	var count:=int(spr.texture.resource_path.get_file().get_basename().get_slice("_",2))
	if previous>=0 and count>previous:pulse=1.0
	previous=count
	pulse=maxf(0.0,pulse-delta*1.6)
	queue_redraw()
func _draw()->void:
	if pulse<=0.0:return
	var spr:=get_parent() as Sprite2D
	if not is_instance_valid(spr) or not spr.texture:return
	var center:=spr.offset+Vector2(.68-.5,.49-.5)*Vector2(spr.texture.get_size())+Vector2(0,-12.0*pulse)
	var tint:=Color("#e9d39b");tint.a=pulse
	draw_rect(Rect2(center-Vector2(5,3),Vector2(10,6)),tint)
