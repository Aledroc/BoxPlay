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
	return art.position+Vector2(x/160.0-.5,y/144.0-.5)*Vector2(CONSOLE.get_size())*art.scale

func _draw()->void:
	if not is_instance_valid(art) or not powered:return
	var color:=GREEN if progress>=0.999 else (STOP if jammed else (GREEN if online else WARM))
	var points:=PackedVector2Array()
	for i in 28:
		var x:=40.0+float(i)*2.1
		var wave:=sin(float(i)*.67-phase*6.0)*3.3+sin(float(i)*1.8-phase*2.7)*1.4 if online and not jammed else 0.0
		points.append(point(x,46.0+(x-40.0)*.04+wave))
	draw_polyline(points,color,3.8,true)
	var count:=floori(progress*3.0+.0001)
	for i in 3:
		var tint:=GREEN if i<count else (WARM if i==count and online else WARM.darkened(.65))
		if i==count-1 and acknowledge and online:tint=GREEN.lerp(Color.WHITE,.28+.28*sin(phase*8.0))
		var a:=point(41.0+float(i)*21.0,65.5+float(i)*.65)
		draw_circle(a,4.0,tint)
