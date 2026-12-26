extends Node2D
## Short local toast animation. Coordinates are relative to the drinker's head.
const INK := Color("#201b16")
const LIGHT := Color("#fff1c1")
var kind: String
var age := 0.0
var _world_actor:WeakRef
var _lifetime:=4.4

func follow_actor(actor:PlayerEntity)->void:
	_world_actor=weakref(actor)
	_lifetime=5.8
	z_index=18
	scale=Vector2.ONE*.30

func _init(id:String) -> void:
	kind = id

func _process(delta:float) -> void:
	age += delta
	if _world_actor:
		var actor:=_world_actor.get_ref() as PlayerEntity
		if not is_instance_valid(actor) or not is_instance_valid(actor.visual_root):queue_free();return
		var rig:Node2D=actor.visual_root.get("_body_rig")
		if is_instance_valid(rig):
			var head:Sprite2D=rig.get_part("head")
			if is_instance_valid(head):global_position=head.global_position
	if age >= _lifetime:
		queue_free()
		return
	modulate.a = smoothstep(0.,.18,age) * (1.-smoothstep(_lifetime-.8,_lifetime,age))
	queue_redraw()

func _disc(p:Vector2,r:float,c:Color) -> void:
	draw_circle(p,r+2.,INK)
	draw_circle(p,r,c)

func _shape(points:PackedVector2Array,c:Color) -> void:
	draw_colored_polygon(points,c)
	points.append(points[0])
	draw_polyline(points,INK,2.4,true)

func _draw() -> void:
	var t := age
	var p := Vector2(0,-62+sin(t*5.)*5)
	match kind:
		"sober_lager":
			# A final ridiculous bubble pops; three crisp glints settle into place.
			var puff:=1.-smoothstep(.15,.85,t)
			_disc(p,26.*puff+5.,Color("#a9d8bd"))
			for i in 8:
				var v:=Vector2.from_angle(i*TAU/8.)
				var q:=p+v*(12.+48.*smoothstep(.15,1.2,t))
				draw_line(q-v*5.,q+v*5.,Color(.8,1.,.86,1.-smoothstep(1.5,2.7,t)),3.)
			for i in [-1,0,1]:
				var q:=p+Vector2(i*21,-10+abs(i)*8)
				draw_line(q-Vector2(7,0),q+Vector2(7,0),LIGHT,2.3)
				draw_line(q-Vector2(0,7),q+Vector2(0,7),LIGHT,2.3)
		"salt_lager":
			# A beer-foam crown lands, wobbles, then erupts into bubbles.
			var crown_y:=-10.-55.*(1.-smoothstep(.0,.65,t))+5.*sin(t*8.)
			for x in range(-2,3):
				_disc(p+Vector2(x*10,crown_y-abs(x)*1.3),9.+2.*sin(t*5.+x),Color("#f4dea0"))
			# A question mark assembles from rising beer bubbles.
			for i in 12:
				var a := PI+i*.52
				var q := p+Vector2(cos(a)*16,sin(a)*16-10) if i<10 else p+Vector2(0,9+(i-10)*15)
				q.y += (1.-smoothstep(i*.055,i*.055+.46,t))*68
				q.x += sin(i+t*6.)*2
				_disc(q,5.,Color("#e9ad43"))
				draw_circle(q-Vector2(1,2),2.,LIGHT)
		"rain_bitter":
			# A tiny personal monsoon, complete with a wobbling leaf umbrella.
			var umbrella:=p+Vector2(21*sin(t*4.),-24.)
			_shape([umbrella+Vector2(-24,4),umbrella+Vector2(-9,-12),umbrella+Vector2(14,-10),umbrella+Vector2(25,4),umbrella+Vector2(0,0)],Color("#7d9a58"))
			draw_line(umbrella,umbrella+Vector2(0,29),Color("#c8af72"),3.)
			for i in 11:
				var q := p+Vector2(i*7-35,fmod(t*115+i*31,48.))
				draw_line(q,q+Vector2(-3,9),Color("#8ad8ff"),3.)
			for i in range(-2,3):
				_disc(p+Vector2(i*12,abs(i)*4),16.-abs(i)*3,Color("#88aabb"))
		"pier_rum":
			draw_set_transform(p+Vector2(22*sin(t*3),0),.32*sin(t*6))
			_shape([Vector2(-30,0),Vector2(31,0),Vector2(17,14),Vector2(-20,14)],Color("#cf753e"))
			_shape([Vector2(-4,-32),Vector2(21,-5),Vector2(-4,-5)],LIGHT)
			for i in 7:
				draw_arc(Vector2(i*12-36,15+4*sin(t*6+i)),8,0,PI,10,Color("#6ccacc"),4)
		"lotus_tea":
			for i in range(-3,4):
				draw_set_transform(p+Vector2(0,18),i*.46*smoothstep(0.,1.,t)+.09*sin(t*4))
				_shape([Vector2.ZERO,Vector2(-11,-25),Vector2(0,-51),Vector2(11,-25)],Color("#efa68e").lightened(.1*(3-abs(i))))
			_disc(Vector2.ZERO,6,LIGHT)
		"tin_coffee":
			for i in [-1,0,1]:
				draw_set_transform(p+Vector2(i*30,abs(i)*12+4*sin(t*22+i)),i*.42)
				_shape([Vector2(0,-24),Vector2(-12,4),Vector2(-2,4),Vector2(-6,24),Vector2(14,-5),Vector2(5,-5),Vector2(11,-24)],Color("#ffe05d"))
		"lime_tonic":
			for i in [-1,1]:
				var q := Vector2(i*54,-18-58*abs(sin(t*4+i*.52)))
				_disc(q,17,Color("#92cc4e"))
				for j in 6:
					draw_line(q,q+Vector2.from_angle(t*5+j*TAU/6)*14,LIGHT,2)
				draw_arc(q,14,0,TAU,24,LIGHT,2)
		"ginger_spark":
			for i in 19:
				var u := fmod(t*1.6+i*.31,1.)
				var v := Vector2.from_angle(i*2.4)
				draw_line(p+v*u*63,p+v*(u*63+13),Color(1.,.51+.45*u,.14,1.-u),5.)
		"smoked_plum":
			for i in 5:
				var q := p+Vector2(63*sin(t*3+i*1.26),24*cos(t*5+i))
				var wing := 14*sin(t*16+i)
				_shape([q+Vector2(-18,wing),q+Vector2(0,-3),q+Vector2(18,wing),q+Vector2(0,8)],Color("#ab749a"))
		"citrus_grogg":
			for i in 3:
				var a := t*4+i*TAU/3
				var q := p+Vector2(52*cos(a),18*sin(a))
				for j in 8:
					var v := Vector2.from_angle(j*PI/4-t)
					draw_line(q+v*12,q+v*18,LIGHT,3)
				_disc(q,9,Color("#ff912c"))
		"night_vermouth":
			_disc(p,20,LIGHT)
			draw_circle(p+Vector2(8,-6),17,Color("#25334a"))
			for i in 13:
				var q := p+Vector2(63*sin(i*7+t),32*cos(i*4+t*2))
				draw_circle(q,3+sin(t*6+i)*2,LIGHT)
