extends Node2D
# Illustrative wreck with an abstract animated archive beacon, not equipment logic.
const ART:=preload("res://assets/missions/wreck_scene.svg")
var art:Sprite2D
var powered:=false
var progress:=0.0
var reading:=false
var retrieved:=false
var phase:=0.0
const INK:=Color("#25291f")
const WARM:=Color("#c7ab73")
const GREEN:=Color("#b1ce91")

func _ready()->void:
	art=Sprite2D.new()
	art.texture=ART
	art.scale=Vector2.ONE*(148.0/float(ART.get_width()))
	art.position=Vector2(0,-14)
	art.show_behind_parent=true
	add_child(art)

func configure(power:bool,fraction:float,is_reading:bool,ready_record:bool)->void:
	powered=power
	progress=clampf(fraction,0.0,1.0)
	reading=is_reading
	retrieved=ready_record
	queue_redraw()

func _process(delta:float)->void:
	if reading:
		phase+=delta
		queue_redraw()

func _draw()->void:
	if not powered:return
	var center:=Vector2(10,-22)
	var tint:=GREEN if retrieved or reading else WARM
	if reading:tint=tint.lerp(Color.WHITE,.22+.18*sin(phase*7.0))
	draw_circle(center,4.1,INK)
	draw_circle(center,2.4,tint)
	if progress>0.0 or reading or retrieved:
		for i in 5:
			var p:=Vector2(-12.0+float(i)*6.0,-52.0)
			draw_rect(Rect2(p,Vector2(5,3)),INK)
			if float(i+1)<=progress*5.0+.0001:draw_rect(Rect2(p,Vector2(4,2)),GREEN)
			elif reading and i==floori(progress*5.0):draw_rect(Rect2(p,Vector2(4,2)),tint)
