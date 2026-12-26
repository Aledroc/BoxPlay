extends Node2D
## Draw small, face-bound colored masks in exactly the same projection as
## the preexisting jeep vector artwork. Each painter belongs to one depth pass.
const Ink:=preload("res://assets/vehicles/jeep_motion/wear_shapes.gd")
var source:JeepWearState
var pass_name:="front"
var angle:=0.
var _cache:=PackedInt32Array()
var _last_angle:=INF

func set_state(wear:JeepWearState,heading:float,layer:String)->void:
	source=wear;angle=heading;pass_name=layer
	if not is_instance_valid(source):return
	var key:=source.visual_key()
	if key!=_cache or absf(angle-_last_angle)>.001:
		_cache=key;_last_angle=angle;queue_redraw()

func _screen(face:String,p:Vector2,mirror:float)->Vector2:
	var near:=1. if cos(angle)>=0. else -1.
	var x:=0.;var y:=0.;var z:=0.
	match face:
		"hood":x=p.x;y=p.y*mirror;z=41.
		"nose":x=53.;y=p.x*mirror;z=p.y
		"rear":x=-53.;y=p.x*mirror;z=p.y
		"side","side_rear":x=p.x;y=near*23.;z=p.y
		"fender_front":x=33.+p.x;y=near*p.y;z=31.
		_:x=-32.+p.x;y=near*p.y;z=31.
	var q:=Vector2(x,y).rotated(angle)
	return Vector2(q.x,q.y*.5-z*.866)

func _visible(face:String)->bool:
	# Accepted marks retain exactly their original face coordinates, shape
	# and palette; only the semantic surface's painter slot has changed.
	if face=="rear":return sin(angle)<-.06 and pass_name=="rear_body"
	if face=="nose" and sin(angle)<.12:return false
	if face=="hood" or face=="nose":return pass_name=="hood"
	var left:=cos(angle)<0.
	if face=="side" or face=="side_rear":
		return absf(cos(angle))>.05 and pass_name==("left_side" if left else "right_side")
	if face=="fender_front":return pass_name==("fender_2" if left else "fender_3")
	return pass_name==("fender_0" if left else "fender_1")

func _points(el:Dictionary,mirror:float=1.)->PackedVector2Array:
	var pts:=PackedVector2Array()
	for p in el.poly:pts.append(_screen(el.face,p,mirror))
	return pts

func _draw()->void:
	if not is_instance_valid(source):return
	for el in Ink.GRIME:
		if not _visible(el.face):continue
		var amount:=smoothstep(float(el.onset),float(el.onset)+.27,source.dirt)
		if amount<.02:continue
		var c:=source.grime_color.darkened(float(el.get("shade",.13)));c.a=clampf(amount*.76*float(el.tone),0.,.84)
		var pts:=_points(el);draw_colored_polygon(pts,c)
		var fleck:=Color("#39382a");fleck.a=c.a*.65
		for i in range(0,pts.size(),3):draw_line(pts[i],pts[i]+Vector2(.8,-.35),fleck,.32,true)
	for i in 2:
		var mirror:float=-1. if i==0 else 1.
		for kind in [0,1]:
			var amount:float=source.front_stains[i] if kind==0 else source.rear_stains[i]
			if amount<.01:continue
			for el in Ink.STAIN if kind==0 else Ink.REAR_STAIN:
				if not _visible(el.face):continue
				if el.face=="side_rear" and mirror!=(1. if cos(angle)>=0. else -1.):continue
				var c:=Color("#7e3930");c.a=amount*float(el.tone)*.86
				var pts:=_points(el,mirror);draw_colored_polygon(pts,c)
				var edge:=Color("#552e27");edge.a=c.a*.7
				if pts.size()>2:draw_polyline(PackedVector2Array([pts[0],pts[1],pts[2]]),edge,.65,true)
		var amount:float=source.chips[i]
		if amount<.04:continue
		for el in Ink.SCRATCHES:
			if not _visible(el.face) or (el.face=="side" and mirror!=(1. if cos(angle)>=0. else -1.)):continue
			var pts:=_points(el,mirror);var c:=Color("#322d26");c.a=amount
			draw_polyline(pts,c,.65,true)
			var shine:=PackedVector2Array()
			for p in pts:shine.append(p+Vector2(.36,.5))
			c=Color("#b4a07c");c.a=amount*.68
			draw_polyline(shine,c,.32,true)
