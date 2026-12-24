class_name DetachedLimbEffect
extends Node2D
var travel := Vector2.ZERO
var spin: float = 0.0
var life: float = 0.0
var _ground_position:=Vector2.ZERO
var _height:=0.0
var _lift_speed:=0.0
var _airborne:=false

func _ready() -> void:
	top_level=true
	z_index=1
	add_to_group("detached_limbs")
	var group := get_tree().get_nodes_in_group("detached_limbs")
	if group.size()>80:
		group[0].queue_free()

func kick(dir:Vector2)->void:
	var flight_dir:=dir.normalized() if dir.length_squared()>.01 else Vector2.from_angle(randf()*TAU)
	travel=flight_dir*155.0+Vector2(randf_range(-22,22),randf_range(-22,22))
	spin=randf_range(-7,7)
	_ground_position=global_position
	_lift_speed=65.0
	_airborne=true
	z_index=4

func _process(delta:float)->void:
	life+=delta
	_ground_position+=travel*delta
	travel=travel.move_toward(Vector2.ZERO,235.0*delta)
	if _airborne:
		_lift_speed-=230.0*delta
		_height=maxf(0.,_height+_lift_speed*delta)
		if _height<=0. and _lift_speed<0.:
			_airborne=false
			z_index=0
	global_position=_ground_position-Vector2(0,_height)
	rotation+=spin*delta
	spin=move_toward(spin,0.0,7.0*delta)
	modulate.a=clampf((14.0-life)/2.0,0.0,1.0)
	if life>=14.0:
		queue_free()
