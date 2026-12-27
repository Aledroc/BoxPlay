class_name DetachedLimbEffect
extends Node2D
const LIMIT:=20
var travel := Vector2.ZERO
var spin: float = 0.0
var life: float = 0.0
var _ground_position:=Vector2.ZERO
var _height:=0.0
var _lift_speed:=0.0
var _airborne:=false
var _fade:Tween

func _ready() -> void:
	top_level=true
	z_index=1
	add_to_group("detached_limbs")
	var group := get_tree().get_nodes_in_group("detached_limbs")
	var excess:=group.size()-LIMIT
	for i in group.size():
		if excess<=0:break
		var old:Node=group[i]
		if old!=self and is_instance_valid(old) and not old.is_queued_for_deletion():
			old.queue_free()
			excess-=1

var _volume:=12.
func kick(dir:Vector2,floor_point:=Vector2.INF,limb:="")->void:
	var flight_dir:=dir.normalized() if dir.length_squared()>.01 else Vector2.from_angle(randf()*TAU)
	travel=flight_dir*155.0+Vector2(randf_range(-22,22),randf_range(-22,22))
	spin=randf_range(-7,7)
	_ground_position=global_position
	if floor_point.is_finite():
		_ground_position.y=maxf(floor_point.y,global_position.y)
		_height=_ground_position.y-global_position.y
	_volume=16. if limb=="head" else (14. if limb.begins_with("leg") else 10.)
	var stream:=preload("res://effects/blood_stream.gd").new()
	stream.anchor=self
	stream.actor=self
	stream.loose=true
	stream.direction=flight_dir
	stream.speed=39.
	stream.thickness=2.3
	stream.duration=.86
	stream.volume=_volume*.61
	get_parent().add_child(stream)
	_lift_speed=65.0
	_airborne=true
	z_index=4
	set_process(true)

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
			travel=Vector2.ZERO
			spin=0.
			var pool:=BloodPoolEffect.new()
			pool.max_radius=_volume*.68
			pool.grow_duration=1.6
			get_parent().add_child(pool)
			pool.global_position=_ground_position
	global_position=_ground_position-Vector2(0,_height)
	rotation+=spin*delta
	spin=move_toward(spin,0.0,7.0*delta)
	if not _airborne and travel.is_zero_approx() and is_zero_approx(spin):
		set_process(false)
		set_physics_process(false)
		var remain:=maxf(0.0,14.0-life)
		var fade_wait:=maxf(0.0,12.0-life)
		_fade=create_tween()
		if fade_wait>0.0:_fade.tween_interval(fade_wait)
		_fade.tween_property(self,"modulate:a",0.0,minf(2.0,remain))
		_fade.tween_callback(queue_free)
		return
	modulate.a=clampf((14.0-life)/2.0,0.0,1.0)
	if life>=14.0:
		queue_free()
