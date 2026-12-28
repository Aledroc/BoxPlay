extends Control
## Native printed compass for fictional broad search areas.
signal direction_selected(direction:int)
const RECORD:=preload("res://world/missions/search_sector_record.gd")
var selected:=0:
	set(value):
		selected=clampi(value,0,8)
		queue_redraw()

func _ready()->void:
	custom_minimum_size=Vector2(224,224)
	mouse_filter=Control.MOUSE_FILTER_STOP
	resized.connect(queue_redraw)

func _dial_center()->Vector2:
	return size*.5
func _radius()->float:
	return minf(size.x,size.y)*.45
func direction_point(direction:int)->Vector2:
	if direction==8:return _dial_center()
	return _dial_center()+Vector2.from_angle(float(direction)*PI/4.-PI*.5)*(_radius()*.78)
func _label(text:String,at:Vector2,font_size:int,col:Color)->void:
	var font:=VietnamTheme.FONT_BOLD
	var width:=font.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,font_size).x
	draw_string(font,at+Vector2(-width*.5,4.),text,HORIZONTAL_ALIGNMENT_LEFT,-1,font_size,col)
func _draw()->void:
	var c:=_dial_center();var r:=_radius()
	if r<10.:return
	var ink:=Color("#343726");var edge:=Color("#68614a");var gold:=Color("#e2cd95")
	draw_circle(c,r+3.,ink)
	draw_circle(c,r,Color("#4b573b"))
	draw_circle(c,r*.68,Color("#5f6849"))
	draw_arc(c,r*.68,0.,TAU,64,ink,1.8,true)
	for i in 8:
		var a:=float(i)*PI/4.-PI*.5
		var b:=a-PI/8.
		var e:=a+PI/8.
		var poly:=PackedVector2Array([c+Vector2.from_angle(b)*r*.69,c+Vector2.from_angle(b)*r*.96,c+Vector2.from_angle(a)*r*.96,c+Vector2.from_angle(e)*r*.96,c+Vector2.from_angle(e)*r*.69,c+Vector2.from_angle(a)*r*.69])
		if i==selected:draw_colored_polygon(poly,Color("#b0ad73"))
		draw_line(c+Vector2.from_angle(b)*r*.68,c+Vector2.from_angle(b)*r,edge,1.,true)
		_label(RECORD.DIRECTIONS[i],c+Vector2.from_angle(a)*r*.81,15,ink if i==selected else gold)
	for i in 32:
		var a:=float(i)*TAU/32.
		var d:=Vector2.from_angle(a)
		draw_line(c+d*r*.98,c+d*r*(.91 if i%4==0 else .95),Color("#c1b384"),1.,true)
	if selected<8:
		var d:=Vector2.from_angle(float(selected)*PI/4.-PI*.5)
		var poly:=PackedVector2Array([c+d*r*.62,c-d*r*.40+d.orthogonal()*7.,c-d*r*.21,c-d*r*.40-d.orthogonal()*7.])
		draw_colored_polygon(poly,Color("#e5c783"))
		poly.append(poly[0]);draw_polyline(poly,ink,2.,true)
	draw_circle(c,r*.24,ink)
	draw_circle(c,r*.21,Color("#b0ad73") if selected==8 else Color("#646e49"))
	_label("ПОСТ",c,10,ink if selected==8 else gold)
	draw_arc(c,r,0.,TAU,64,ink,2.,true)
func _gui_input(event:InputEvent)->void:
	if event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_LEFT:
		var rel:Vector2=event.position-_dial_center()
		if rel.length()>_radius()+4.:return
		var dir:=8 if rel.length()<_radius()*.27 else posmod(roundi(atan2(rel.x,-rel.y)/(PI*.25)),8)
		accept_event();direction_selected.emit(dir)
