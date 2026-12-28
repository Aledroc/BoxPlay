extends Control
## Uses the very same field-chart renderer as the in-mission tablet. The
## only extra marks are the known landing point, main goal numbers, and
## a straight-line planning bearing; it is not a fabricated terrain map.
signal goal_picked(index:int)
signal landing_picked(index:int)
const MAP_INK:=Color("#1a2117")
const MAP_GOLD:=Color("#e4c78b")
const MAP_EVAC:=Color("#bad0ab")
var chart:Control
var ink:Control
var world_size:=Vector2.ONE*4800.
var insertion:=Vector2.ZERO
var landing_sites:Array[Vector2]=[]
var landing_index:=0
var evacuation:=Vector2.ZERO
var goals:Array[Vector2]=[]
var picked:=-1
var selection_enabled:=true
var configured:=false

func _ready()->void:
	mouse_filter=Control.MOUSE_FILTER_STOP
	chart=MissionHud.MissionMinimap.new();chart.name="NativeFieldChart";add_child(chart)
	chart.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT);chart.mouse_filter=Control.MOUSE_FILTER_IGNORE
	ink=Control.new();ink.name="BriefingMarks";add_child(ink)
	ink.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT);ink.mouse_filter=Control.MOUSE_FILTER_IGNORE
	ink.draw.connect(_draw_marks)
	resized.connect(func():
		if is_instance_valid(ink):ink.queue_redraw())

func configure(plan:Dictionary)->void:
	landing_sites.clear()
	for p in plan.get("landing_sites",[plan.landing_pos]):landing_sites.append(Vector2(p))
	landing_index=0;insertion=landing_sites[0];evacuation=Vector2(plan.extract_pos)
	world_size=Vector2(float(plan.map_width),float(plan.map_height))
	goals.clear()
	for station in plan.stations:goals.append(Vector2(station.pos))
	chart.set_terrain(str(plan.biome),plan.get("water_bodies",[]),[],[],[],insertion,[],"")
	chart.set_field_chart(plan.noise_data.get("height",null),plan.get("rivers",[]),plan.get("trails",[]),plan.get("jungle_massifs",[]))
	configured=true;set_choice(-1)

func set_choice(index:int)->void:
	picked=index if index>=0 and index<goals.size() else -1
	if not configured or not is_instance_valid(chart):return
	var objectives:Array[Dictionary]=[]
	var empty:Array[Vector2]=[]
	for i in goals.size():objectives.append({"pos":goals[i],"codename":"","active":i==picked})
	chart.set_data(world_size,empty,objectives,evacuation,true,empty)
	ink.queue_redraw()

func set_landing(index:int)->void:
	landing_index=clampi(index,0,landing_sites.size()-1)
	insertion=landing_sites[landing_index]
	if is_instance_valid(ink):ink.queue_redraw()

func landing_screen(index:int)->Vector2:
	return _point(landing_sites[index]) if index>=0 and index<landing_sites.size() else Vector2.INF

func goal_screen(index:int)->Vector2:
	return _point(goals[index]) if index>=0 and index<goals.size() else Vector2.INF

func _point(pos:Vector2)->Vector2:
	return pos/world_size*size

func _tag(at:Vector2,text:String,color:Color)->void:
	var font_size:=14
	var font:=VietnamTheme.FONT_BOLD
	var width:=font.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,font_size).x
	var x:=at.x+10.
	if x+width>size.x-4.:x=at.x-width-10.
	var y:=clampf(at.y+4.,float(font_size)+2.,size.y-3.)
	var origin:=Vector2(clampf(x,3.,size.x-width-3.),y)
	ink.draw_string_outline(font,origin,text,HORIZONTAL_ALIGNMENT_LEFT,-1,font_size,3,MAP_INK)
	ink.draw_string(font,origin,text,HORIZONTAL_ALIGNMENT_LEFT,-1,font_size,color)

func _draw_marks()->void:
	if not configured:return
	var start:=_point(insertion)
	if picked>=0:
		var end:=_point(goals[picked])
		# Dashed survey line: straight-line orientation only, not a road
		# or promise that the route is walkable.
		var d:=start.distance_to(end)
		var direction:=start.direction_to(end)
		for offset in range(10,roundi(d)-8,14):
			var a:=start+direction*float(offset)
			var b:=start+direction*minf(float(offset+7),d-8.)
			ink.draw_line(a,b,Color(MAP_INK,.9),3.,true)
			ink.draw_line(a,b,MAP_GOLD,1.3,true)
	ink.draw_arc(start,8.,0.,TAU,24,MAP_INK,3.8,true)
	ink.draw_arc(start,8.,0.,TAU,24,MAP_GOLD,1.8,true)
	ink.draw_circle(start,3.1,MAP_GOLD)
	_tag(start,"ВЫС "+("А" if landing_index==0 else "Б"),MAP_GOLD)
	for i in landing_sites.size():
		if i==landing_index:continue
		var point:=landing_screen(i)
		ink.draw_arc(point,7.,0.,TAU,24,MAP_INK,3.8,true)
		ink.draw_arc(point,7.,0.,TAU,24,MAP_EVAC,1.8,true)
		_tag(point,"ВЫС "+("А" if i==0 else "Б"),MAP_EVAC)
	_tag(_point(evacuation),"ЭВАК",MAP_EVAC)
	for i in goals.size():_tag(_point(goals[i]),str(i+1),MAP_GOLD if i==picked else Color("#ddd3adee"))

func _gui_input(event:InputEvent)->void:
	if not selection_enabled or not configured:return
	if event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_LEFT:
		var best:=-1;var distance:=20.
		for i in landing_sites.size():
			if event.position.distance_to(landing_screen(i))<14.:
				landing_picked.emit(i);accept_event();return
		for i in goals.size():
			var d:float=event.position.distance_to(goal_screen(i))
			if d<distance:best=i;distance=d
		if best>=0:goal_picked.emit(best);accept_event()
