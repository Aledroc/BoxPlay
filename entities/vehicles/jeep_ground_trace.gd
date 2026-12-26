extends Node2D
## Bounded, purely decorative tire tracks and material particles. The pose
## comes from actual on-screen travel; nothing affects collision or movement.
const MARK_GAP:=9.
const PUFF_GAP:=13.
const MAX_MARKS:=128
const MAX_PUFFS:=64
const SURFACES:=["grass","gravel","sand","mud","water","wood","rock"]
var marks:Array[Dictionary]=[]
var puffs:Array[Dictionary]=[]
var _mark_clock:=0.
var _puff_clock:=0.
var _serial:=0

func _ready()->void:
	set_as_top_level(true)
	global_position=Vector2.ZERO
	z_as_relative=false;z_index=-1
	set_process(false)

func surface_code(surface:String)->int:
	return maxi(0,SURFACES.find(surface))

func surface_name(code:int)->String:
	return SURFACES[clampi(code,0,SURFACES.size()-1)]

func sample(before:Vector2,after:Vector2,heading:float,surface:String)->void:
	var displacement:=after-before;var d:=displacement.length()
	if d<.04 or d>94.:return
	var axis:=Vector2.from_angle(heading)
	var travel_dir:=displacement/d
	_mark_clock+=d;_puff_clock+=d
	if _mark_clock>=MARK_GAP:
		_mark_clock=fmod(_mark_clock,MARK_GAP)
		var at:=after-travel_dir*_mark_clock
		for side in [-1,1]:
			var p:=at+Vector2(-32.,24.*side).rotated(heading)*Vector2(.98,.49)
			if surface=="water":
				_push(marks,{"p":p,"a":heading,"s":surface,"age":0.,"life":.55},MAX_MARKS)
			elif surface!="wood":
				_push(marks,{"p":p,"a":heading,"s":surface,"age":0.,"life":8. if surface=="mud" else (5. if surface=="grass" else 7.)},MAX_MARKS)
	# Irregular paired wisps, not another evenly stamped line of tire marks.
	var spacing:=PUFF_GAP*(.83+.42*absf(sin(float(_serial)*19.31+.8)))
	if _puff_clock>=spacing:
		_puff_clock=fmod(_puff_clock,spacing)
		var at:=after-travel_dir*_puff_clock
		for side in [-1,1]:
			_serial+=1
			var grain:=sin(float(_serial)*42.72)
			var spread:=sin(float(_serial)*13.31+1.6)
			var pos:=at+Vector2(-32.,24.*side).rotated(heading)*Vector2(.98,.49)
			if surface=="wood" or (absf(grain)<.20 and surface!="water"):continue
			var jitter:Vector2=axis.orthogonal()*(spread*2.7+side*2.5)+travel_dir*grain*3.1
			pos+=jitter
			var drift:Vector2=-travel_dir*(12.+absf(grain)*18.)+axis.orthogonal()*(side*(9.+absf(spread)*12.)+spread*8.)
			_push(puffs,{"p":pos,"v":drift,"s":surface,"age":.02*absf(spread),"life":.46+absf(grain)*.34,"r":absf(grain)},MAX_PUFFS)
	set_process(true);queue_redraw()

func _push(list:Array[Dictionary],value:Dictionary,limit:int)->void:
	if list.size()>=limit:list.pop_front()
	list.append(value)

func _process(dt:float)->void:
	advance(dt)

func advance(dt:float)->void:
	for list in [marks,puffs]:
		for i in range(list.size()-1,-1,-1):
			var item:Dictionary=list[i]
			item.age+=dt
			if item.age>=item.life:list.remove_at(i)
			elif item.has("v"):item.p+=Vector2(item.v)*dt
	queue_redraw()
	if marks.is_empty() and puffs.is_empty():set_process(false)

func _tread_width(surface:String)->float:
	match surface:
		"grass":return 4.8
		"sand":return 7.1
		"mud":return 7.5
		"rock":return 5.6
		_:return 6.2

func _mark_color(s:String)->Color:
	match s:
		"mud":return Color("#513d2b")
		"sand":return Color("#866c3d")
		"rock":return Color("#5d5948")
		"gravel":return Color("#8a6340")
		"water":return Color("#c1dbd0")
		_:return Color("#4c5930")

func _puff_color(s:String)->Color:
	match s:
		"mud":return Color("#79563c")
		"sand":return Color("#c0a376")
		"rock":return Color("#a39b85")
		"gravel":return Color("#bb9062")
		"water":return Color("#d3e2d5")
		_:return Color("#8e9867")

func _draw()->void:
	for m in marks:
		var s:String=m.s;var fade:=1.-smoothstep(.42,1.,float(m.age)/float(m.life))
		var color:=_mark_color(s)
		color.a=(.48 if s=="mud" else (.30 if s=="sand" else (.18 if s=="grass" else .27)))*fade
		var point:Vector2=m.p
		draw_set_transform(point,float(m.a))
		if s=="water":
			color.a=.19*fade
			var ripple:=sin(point.x*.71+point.y*.23)
			var rad:float=3.6+float(m.age)*(10.+absf(ripple)*7.)
			draw_arc(Vector2.ZERO,rad,PI*(.56+.06*ripple),PI*(1.46+.08*ripple),10,color,lerpf(1.35,.8,float(m.age)/float(m.life)),true)
		elif s=="grass":
			draw_line(Vector2(-4.,-4.),Vector2(4.,4.),color,1.25,true)
			draw_line(Vector2(-4.,4.),Vector2(4.,-4.),color,1.15,true)
		else:
			var width:=_tread_width(s)
			for side in [-1,1]:
				var cut:=.72*sin(point.x*.31+point.y*.39+side)
				draw_colored_polygon(PackedVector2Array([Vector2(-2.8+cut,side*width),Vector2(.7,side*1.2),Vector2(3.2+cut,side*2.7),Vector2(.1,side*width)]),color)
				if s=="mud" or s=="sand":
					var edge:=color;edge.a*=.48
					draw_line(Vector2(-4.,side*(width+.5)),Vector2(3.5,side*(width+.8)),edge,1.,true)
	for p in puffs:
		var s:String=p.s;var t:=float(p.age)/float(p.life)
		var color:=_puff_color(s)
		var pos:Vector2=p.p
		color.a=(.43 if s=="water" else (.44 if s=="mud" else (.40 if s=="sand" else (.37 if s=="gravel" or s=="rock" else .26))))*sin(PI*t)
		draw_set_transform(pos)
		if s=="water":
			var rise:=sin(PI*t)*5.
			for i in 3:
				draw_line(Vector2((i-1)*3.,-rise),Vector2((i-1)*5.,-rise-2.5),color,1.2,true)
		elif s=="mud" or s=="grass":
			var a:=sin(PI*t)*4.
			draw_colored_polygon(PackedVector2Array([Vector2(-2.,-a),Vector2(1.5,-a-2.),Vector2(3.5,-a),Vector2(1.,-a+1.)]),color)
		else:
			var rad:float=lerpf(2.5,10.5,t)*(.88+float(p.r)*.3)
			var pts:=PackedVector2Array()
			for i in 7:
				var a:=float(i)*TAU/7.+float(p.r)*.72
				var wisp:float=.78+.22*sin(float(i)*2.19+float(p.r)*12.)
				pts.append(Vector2(cos(a),sin(a)*.55-0.18)*rad*wisp)
			# Thin, soft expanding wisps with a slightly denser uneven core.
			var halo:=color;halo.a*=.44
			draw_colored_polygon(pts,halo)
			var core:=PackedVector2Array()
			for q in pts:core.append(q*.65+Vector2(1.1,-.25))
			color.a*=.70
			draw_colored_polygon(core,color)
	draw_set_transform(Vector2.ZERO)
