extends Control
## Field waybill of the actual generated game road. North is screen up.
signal endpoint_selected(index:int)
var road:=PackedVector2Array()
var marked:Array=[]
var endpoints:=PackedVector2Array()
const INK:=Color("#433e2b")
const GREEN:=Color("#50613a")
const PAPER:=Color("#e7d5a5")

func _ready()->void:
	custom_minimum_size=Vector2(350,188);mouse_filter=Control.MOUSE_FILTER_STOP
	resized.connect(queue_redraw)

func configure(points:PackedVector2Array,selection:Array)->void:
	road=points.duplicate();marked=selection.duplicate();queue_redraw()

func projected_route()->PackedVector2Array:
	var pts:=PackedVector2Array()
	if road.size()<2:return pts
	var rect:=Rect2(road[0],Vector2.ZERO)
	for point in road:rect=rect.expand(point)
	var factor:=minf((size.x-64.)/maxf(rect.size.x,1.),(size.y-56.)/maxf(rect.size.y,1.))
	for point in road:pts.append(size*.5+(point-rect.get_center())*factor)
	return pts

func _draw()->void:
	draw_rect(Rect2(Vector2.ZERO,size),PAPER)
	draw_rect(Rect2(Vector2.ONE,size-Vector2.ONE*2.),INK,false,2.)
	var pts:=projected_route()
	if pts.size()<2:return
	# Fine printed reference lines are decorative, not a puzzle grid.
	for x in range(24,int(size.x)-12,40):draw_line(Vector2(x,10),Vector2(x,size.y-10),Color("#c6b684"),1.)
	for y in range(24,int(size.y)-12,40):draw_line(Vector2(10,y),Vector2(size.x-10,y),Color("#c6b684"),1.)
	draw_polyline(pts,INK,7.,true);draw_polyline(pts,Color("#af9361"),4.,true)
	draw_polyline(pts,GREEN,2.,true)
	endpoints=PackedVector2Array([pts[0],pts[-1]])
	for i in 2:
		var at:=endpoints[i]
		var selected:bool=i in marked
		draw_circle(at,13.,INK);draw_circle(at,10.,GREEN if selected else PAPER)
		var font:=VietnamTheme.FONT_BOLD
		var text:="А" if i==0 else "Б"
		draw_string(font,at+Vector2(-font.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,14).x*.5,5),text,HORIZONTAL_ALIGNMENT_LEFT,-1,14,PAPER if selected else INK)
	var n:=Vector2(size.x-15.,18.)
	draw_colored_polygon(PackedVector2Array([n+Vector2(0,-8),n+Vector2(-4,1),n+Vector2(4,1)]),INK)
	draw_string(VietnamTheme.FONT_BOLD,n+Vector2(-4,12),"С",HORIZONTAL_ALIGNMENT_LEFT,-1,11,INK)

func _gui_input(event:InputEvent)->void:
	if event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_LEFT:
		var pts:=projected_route()
		if pts.size()<2:return
		for i in 2:
			if event.position.distance_to(pts[0] if i==0 else pts[-1])<=18.:
				endpoint_selected.emit(i);accept_event();return
