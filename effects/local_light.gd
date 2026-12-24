class_name LocalLight
extends PointLight2D
const MAX_LIGHTS:=30
static var live_count:=0

static func attach(parent:Node2D,col:Color,radius:float,intensity:float)->LocalLight:
	if not parent or live_count>=MAX_LIGHTS:
		return null
	var l:=LocalLight.new()
	l.texture=load("res://assets/effects/soft_light.svg") as Texture2D
	if not l.texture:
		l.free()
		return null
	l.color=col
	l.texture_scale=maxf(.02,radius/128.0)
	l.energy=intensity
	l.blend_mode=Light2D.BLEND_MODE_ADD
	l.range_z_min=-100
	l.range_z_max=100
	parent.add_child(l)
	return l
func _enter_tree()->void:
	live_count+=1
func _exit_tree()->void:
	live_count=maxi(0,live_count-1)
