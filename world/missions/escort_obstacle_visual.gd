extends Node2D
# A purely decorative fallen-branch composition reuses approved natural game art.
const LOG:=preload("res://assets/missions/foliage/approved_log.png")
const STONE:=preload("res://assets/missions/foliage/approved_stone.png")
var pieces:Array[Sprite2D]=[]
var bases:Array[Vector2]=[]
var destination:=0.0
var fraction:=0.0
var initialized:=false

func _ready()->void:
	var parent:=get_parent() as Node2D
	for child in parent.get_children():
		if child is Sprite2D and not child.has_meta("ground_shadow"):
			child.hide()
	for i in 3:
		var s:=Sprite2D.new()
		s.texture=LOG if i<2 else STONE
		s.scale=Vector2.ONE*((72.0 if i==0 else (58.0 if i==1 else 28.0))/float(s.texture.get_width()))
		s.position=[Vector2(-13,-6),Vector2(12,4),Vector2(18,9)][i]
		s.rotation=[-.08,.21,.03][i]
		s.show_behind_parent=true
		bases.append(s.position)
		pieces.append(s)
		add_child(s)

func configure(progress:float)->void:
	destination=clampf(progress,0.0,1.0)
	if not initialized:
		fraction=destination
		initialized=true
	_apply()

func _process(delta:float)->void:
	fraction=move_toward(fraction,destination,delta*1.6)
	_apply()

func _apply()->void:
	for i in pieces.size():
		var direction:Vector2=[Vector2(-34,4),Vector2(35,6),Vector2(30,12)][i]
		pieces[i].position=bases[i]+direction*fraction
		pieces[i].self_modulate.a=1.0-smoothstep(.65,1.0,fraction)*.65
