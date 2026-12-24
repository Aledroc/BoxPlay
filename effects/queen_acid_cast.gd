class_name QueenAcidCast
extends Node2D
## Local visual only. Actual damaging projectiles belong to QueenEntity.
var strength:=0.0
var release:=0.0
var aim:=Vector2.RIGHT
var phase:=0.0
func update_cast(charge:float,pulse:float,direction:Vector2,delta:float)->void:
	strength=clampf(charge,0,1)
	release=clampf(pulse,0,1)
	aim=direction.normalized() if direction.length_squared()>.01 else Vector2.RIGHT
	phase+=delta
	visible=strength>.02 or release>.02
	queue_redraw()
func _draw()->void:
	if not visible:return
	# The infected throat swells/brightens immediately before the spit.
	# Compact irregular facets instead of a large glowing circle.
	var a:=maxf(strength,release)
	var radius:=1.1+a*1.6
	draw_set_transform(Vector2.ZERO,aim.angle())
	draw_colored_polygon(PackedVector2Array([Vector2(-radius,-radius*.6),Vector2(radius*.55,-radius),Vector2(radius*1.6,0),Vector2(radius*.25,radius),Vector2(-radius,radius*.45)]),Color(.12,.22,.07,a*.85))
	draw_colored_polygon(PackedVector2Array([Vector2(-radius*.4,-radius*.4),Vector2(radius*.5,-radius*.65),Vector2(radius,0),Vector2(radius*.18,radius*.6)]),Color(.72,.86,.27,a))
	if release>.02:
		var reach:=3+7*(1-release)
		for k in range(3):
			var y:=float(k-1)*1.8
			var p:=Vector2(reach+float(k)*1.2,y)
			draw_colored_polygon(PackedVector2Array([p+Vector2(-2,0),p+Vector2(0,-1),p+Vector2(3,0),p+Vector2(0,1.3)]),Color(.48,.72,.19,release*.9))
	draw_set_transform(Vector2.ZERO)
