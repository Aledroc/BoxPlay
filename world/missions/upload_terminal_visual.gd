extends Node2D
# Decorative fictional game console. The waveform is a nonfunctional graphic.
const CONSOLE:=preload("res://assets/missions/upload_console.svg")
const INK:=Color("#303c32")
const GREEN:=Color("#a5c18b")
const WARM:=Color("#c7a86c")
const STOP:=Color("#ae7156")
var art:Sprite2D
var powered:=false
var progress:=0.0
var online:=false
var jammed:=false
var acknowledge:=false
var phase:=0.0

func _ready()->void:
	var parent:=get_parent() as Sprite2D
	parent.self_modulate.a=0.0
	art=Sprite2D.new()
	art.name="PaintedConsole"
	art.texture=CONSOLE
	art.scale=Vector2.ONE*(90.0/(float(CONSOLE.get_width())*parent.scale.x))
	art.position=Vector2(0,-95)
	art.show_behind_parent=true
	add_child(art)
	GameGroundShadow.clear(parent)
	GameGroundShadow.attach(parent,art,"radio",-2)

func configure(power:bool,fraction:float,is_online:bool,interrupted:bool,confirming:bool)->void:
	powered=power
	progress=clampf(fraction,0.0,1.0)
	online=is_online
	jammed=interrupted
	acknowledge=confirming
	queue_redraw()

func _process(delta:float)->void:
	if online:
		phase+=delta
		queue_redraw()

func point(x:float,y:float)->Vector2:
	return art.position+Vector2(x/180.0-.5,y/180.0-.5)*Vector2(CONSOLE.get_size())*art.scale

func _draw()->void:
	if not is_instance_valid(art) or not powered:return
	var color:=GREEN if progress>=0.999 else (STOP if jammed else (GREEN if online else WARM))
	var points:=PackedVector2Array()
	for i in 28:
		var t:=float(i)/27.0
		var x:=lerpf(47.4,85.2,t)
		var wave:=sin(float(i)*.67-phase*6.0)*2.0+sin(float(i)*1.8-phase*2.7)*.7 if online and not jammed else 0.0
		points.append(point(x,lerpf(60.1,79.0,t)+wave))
	draw_polyline(points,color,3.0,true)
	var count:=floori(progress*3.0+.0001)
	for i in 3:
		var tint:=GREEN if i<count else (WARM if i==count and online else WARM.darkened(.65))
		if i==count-1 and acknowledge and online:tint=GREEN.lerp(Color.WHITE,.28+.28*sin(phase*8.0))
		var a:=point(51.9+float(i)*14.4,80.75+float(i)*7.2)
		draw_circle(a,3.0,tint)
