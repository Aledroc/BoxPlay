extends Control
## Local fictional survey inset, drawn by the existing native chart renderer.
## No living entities, objectives, loot, or off-map extraction marks.
signal cell_selected(cell:int)
const GRID:=9
const HALF_WORLD:=450.
const CENTER_CELL:=40

class SurveyTerrain extends MissionHud.MissionMinimap:
	var origin:=Vector2.ZERO
	func _draw()->void:
		if size.x<2. or size.y<2.:return
		_draw_field_terrain(origin,450.,minf(size.x,size.y)/900.)

var terrain:Control
var overlay:Control
var selected:=CENTER_CELL
var marks:Array=[]
var configured:=false

func _ready()->void:
	custom_minimum_size=Vector2.ONE*clampf(get_viewport_rect().size.y-360.,216.,270.)
	mouse_filter=Control.MOUSE_FILTER_STOP
	terrain=SurveyTerrain.new()
	add_child(terrain)
	terrain.is_local_radar=true
	terrain.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay=Control.new();overlay.mouse_filter=Control.MOUSE_FILTER_IGNORE
	add_child(overlay);overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.draw.connect(_draw_grid)
	resized.connect(func():overlay.queue_redraw())

func configure(plan:Dictionary,origin:Vector2)->void:
	terrain.origin=origin
	terrain.map_size=Vector2(float(plan.get("map_width",4800)),float(plan.get("map_height",4800)))
	terrain.set_terrain(str(plan.get("biome","jungle")),plan.get("water_bodies",[]),[],[])
	terrain.set_field_chart(plan.get("noise_data",{}).get("height",null),plan.get("rivers",[]),plan.get("trails",[]),plan.get("jungle_massifs",[]))
	configured=true;overlay.queue_redraw()

func set_marks(cell:int,values:Array)->void:
	selected=cell;marks=values.duplicate()
	if is_instance_valid(overlay):overlay.queue_redraw()

func cell_center(cell:int)->Vector2:
	return (Vector2(cell%GRID,floori(float(cell)/GRID))+Vector2.ONE*.5)*(size/float(GRID))

func _label(text:String,point:Vector2,col:Color,font_size:=12)->void:
	var font:=VietnamTheme.FONT_BOLD
	var width:=font.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,font_size).x
	var at:=point+Vector2(-width*.5,4.)
	overlay.draw_string_outline(font,at,text,HORIZONTAL_ALIGNMENT_LEFT,-1,font_size,3,Color("#1a2117"))
	overlay.draw_string(font,at,text,HORIZONTAL_ALIGNMENT_LEFT,-1,font_size,col)

func _draw_grid()->void:
	if not configured or size.x<2. or size.y<2.:return
	var unit:=size/float(GRID)
	var ink:=Color("#1a2117")
	var line_col:=Color("#b8ba89",.28)
	var gold:=Color("#e9cd8d")
	for i in range(1,GRID):
		overlay.draw_line(Vector2(unit.x*i,0),Vector2(unit.x*i,size.y),line_col,1.)
		overlay.draw_line(Vector2(0,unit.y*i),Vector2(size.x,unit.y*i),line_col,1.)
	overlay.draw_rect(Rect2(Vector2.ZERO,size),ink,false,2.)
	var base:=cell_center(CENTER_CELL)
	overlay.draw_arc(base,9.,0.,TAU,24,ink,4.,true)
	overlay.draw_arc(base,9.,0.,TAU,24,gold,2.,true)
	overlay.draw_circle(base,2.,gold)
	_label("ПОСТ",base+Vector2(0,14.),gold,10)
	for i in marks.size():
		var cell:=int(marks[i])
		if cell<0:continue
		var point:=cell_center(cell)+Vector2(0,-8. if cell==CENTER_CELL else 0.)
		# Multiple real sites can be in one chart square; list every number.
		if marks.find(cell)!=i:continue
		var labels:Array[String]=[]
		for j in marks.size():
			if int(marks[j])==cell:labels.append(str(j+1))
		var r:=10.
		var diamond:=PackedVector2Array([point+Vector2(0,-r),point+Vector2(r,0),point+Vector2(0,r),point+Vector2(-r,0)])
		overlay.draw_colored_polygon(diamond,ink)
		diamond.append(diamond[0])
		overlay.draw_polyline(diamond,Color("#a9bb89"),1.8,true)
		_label("/".join(labels),point,Color("#d8e6ae"),11)
	var cursor_rect:=Rect2(cell_center(selected)-unit*.5+Vector2.ONE*2.,unit-Vector2.ONE*4.)
	overlay.draw_rect(cursor_rect,Color(gold,.15))
	for i in 4:
		var corner:=cursor_rect.position+Vector2(cursor_rect.size.x if i&1 else 0.,cursor_rect.size.y if i&2 else 0.)
		var h:=Vector2(-1. if i&1 else 1.,0.)
		var v:=Vector2(0.,-1. if i&2 else 1.)
		overlay.draw_polyline(PackedVector2Array([corner+h*8.,corner,corner+v*8.]),ink,3.8,true)
		overlay.draw_polyline(PackedVector2Array([corner+h*8.,corner,corner+v*8.]),gold,1.6,true)
	# Compass and printed east/south axes are fixed to actual world north.
	_label("С",Vector2(size.x-14.,14.),gold,11)

func _gui_input(event:InputEvent)->void:
	if event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_LEFT and Rect2(Vector2.ZERO,size).has_point(event.position):
		var cell:=Vector2i((event.position/size*float(GRID)).floor())
		cell_selected.emit(clampi(cell.x,0,8)+clampi(cell.y,0,8)*GRID)
		accept_event()
