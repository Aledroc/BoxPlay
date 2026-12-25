extends Node2D
# Abstract fictional fungal scenery, three hand-painted silhouettes.
const ART:=[preload("res://assets/missions/nest_crown.svg"),preload("res://assets/missions/nest_pods.svg"),preload("res://assets/missions/nest_roots.svg")]
var variant:=0
var art:Sprite2D
var phase:=0.0

func _ready()->void:
	art=Sprite2D.new()
	art.texture=ART[posmod(variant,ART.size())]
	art.scale=Vector2.ONE*(76.0/art.texture.get_width())
	art.position=Vector2(0,-8)
	art.show_behind_parent=true
	add_child(art)
	phase=float(variant)*1.3

func _process(delta:float)->void:
	phase=fmod(phase+delta,TAU*30.0)
	# A restrained organic breathing motion; root footprint and gameplay unchanged.
	var wobble:=sin(phase*1.6)*.035
	art.scale=Vector2(1.0-wobble*.5,1.0+wobble)*(76.0/art.texture.get_width())
	art.position.y=-8.0-wobble*10.0
	queue_redraw()

func _draw()->void:
	for i in 5:
		var life:=fmod(phase*.32+float(i)*.21,1.0)
		var p:=Vector2(sin(float(i)*2.7+life*3.0)*8.0+float(i-2)*5.0,-9.0-life*25.0)
		var fade:=sin(life*PI)*.5
		draw_circle(p,1.2+life*.35,Color(.73,.72,.44,fade))
