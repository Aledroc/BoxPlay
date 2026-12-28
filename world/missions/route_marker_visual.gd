extends Node2D
# A purely decorative paper pennant above the fictional waypoint board.
var phase:=0.0
func _process(delta:float)->void:
	phase=fmod(phase+delta,TAU*20.0)
	queue_redraw()
func _draw()->void:
	var spr:=get_parent() as Sprite2D
	if not is_instance_valid(spr) or not spr.texture:return
	var base:=spr.offset+Vector2(70.0/128.0-.5,13.0/128.0-.5)*Vector2(spr.texture.get_size())
	var origin:=base+Vector2(0,-12.0)
	draw_line(base,origin,Color("#161910"),2.6,true)
	var tint:=Color("#aabe74") if spr.texture.resource_path.ends_with("route_marker_checked.svg") else Color("#d7ad72")
	if spr.texture.resource_path.ends_with("route_marker_recording.svg"):tint=Color("#b9a268").lerp(Color("#e1ca8c"),.5+.5*sin(phase*2.6))
	var sway:=sin(phase*3.2)*2.0
	var points:=PackedVector2Array([origin,origin+Vector2(18.0,-5.0+sway),origin+Vector2(9.0,5.0+sway)])
	draw_colored_polygon(points,tint)
	draw_polyline(PackedVector2Array([points[0],points[1],points[2],points[0]]),Color("#161910"),2.0,true)
