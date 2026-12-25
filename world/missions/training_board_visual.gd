extends Node2D
# Purely decorative glowing game symbol. Texture state is server-authoritative.
var phase:=0.0
func _process(delta:float)->void:
	phase=fmod(phase+delta,TAU*30.0)
	queue_redraw()
func _draw()->void:
	var spr:=get_parent() as Sprite2D
	if not is_instance_valid(spr) or not spr.texture:return
	var index:=int(spr.texture.resource_path.get_file().get_basename().get_slice("_",2))
	if index<0 or index>=3:return
	# Artwork anchors on the single projected front plane, not a device function.
	var u:=16.5+21.0*float(index)
	var center:=spr.offset+Vector2((52.0+(u-24.0)*.85)/128.0-.5,(68.0+(u+24.0)*.425-41.0)/128.0-.5)*Vector2(spr.texture.get_size())
	var tint:=Color("#f0d7a4")
	tint.a=.25+.3*(.5+.5*sin(phase*3.0))
	draw_circle(center,4.0,tint)
