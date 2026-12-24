class_name DetachedLimbEffect
extends Node2D
var travel := Vector2.ZERO
var spin: float = 0.0
var life: float = 0.0

func _ready() -> void:
	top_level=true
	z_index=1
	add_to_group("detached_limbs")
	var group := get_tree().get_nodes_in_group("detached_limbs")
	if group.size()>80:
		group[0].queue_free()

func kick(dir:Vector2)->void:
	travel=dir.normalized()*95.0+Vector2(randf_range(-18,18),randf_range(-18,18))
	spin=randf_range(-5,5)

func _process(delta:float)->void:
	life+=delta
	global_position+=travel*delta
	travel=travel.move_toward(Vector2.ZERO,210.0*delta)
	rotation+=spin*delta
	spin=move_toward(spin,0.0,7.0*delta)
	modulate.a=clampf((14.0-life)/2.0,0.0,1.0)
	if life>=14.0:
		queue_free()
