extends Node2D
# A decorative animated game-beacon indication, not real radio equipment.
const BEACON:=preload("res://assets/missions/search_beacon.png")
var art:Sprite2D
var phase:=0.0
var active:=false
var progress:=0.0

func _ready()->void:
	var parent:=get_parent() as Sprite2D
	parent.self_modulate.a=0.0
	art=Sprite2D.new()
	art.name="PaintedBeacon"
	art.texture=BEACON
	art.scale=Vector2.ONE*(72.0/(float(BEACON.get_width())*parent.scale.x))
	art.position=Vector2(0,-95)
	art.show_behind_parent=true
	add_child(art)
	GameGroundShadow.clear(parent)
	GameGroundShadow.attach(parent,art,"radio",-2)

func configure(fraction:float,is_active:bool)->void:
	progress=clampf(fraction,0.0,1.0)
	active=is_active
	queue_redraw()

func _process(delta:float)->void:
	if active:
		phase=fposmod(phase+delta*.85,1.0)
		queue_redraw()

func _draw()->void:
	if not active:
		if progress>=0.999:
			draw_rect(Rect2(-64,16,128,16),Color("#20241b"),true)
			draw_rect(Rect2(-58,20,116,8),Color("#a5b77b"),true)
		return
	# Restrained UI pulse above the painted beacon, no gameplay detection logic.
	for i in 2:
		var u:=fposmod(phase+float(i)*.5,1.0)
		draw_arc(Vector2(0,-145),lerpf(9.0,55.0,u),-PI*.85,-PI*.15,22,Color(.82,.73,.47,(1.0-u)*.58),4.0,true)
	draw_rect(Rect2(-64,16,128,16),Color("#20241b"),true)
	draw_rect(Rect2(-58,20,116*progress,8),Color("#a5b77b"),true)
