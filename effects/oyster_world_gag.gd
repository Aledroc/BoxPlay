extends Node2D
## Cosmetic bar-only events, anchored at the actor's feet. No hitboxes,
## projectiles, damage, inventory, gameplay effects or separate camera filter.
const INK:=Color("#191910")
const GOLD:=Color("#ffe6a4")
const DURATIONS:Dictionary={"lotus_tea":6.2,"pier_rum":5.5,"ginger_spark":5.8,"rain_bitter":6.5,"tin_coffee":5.8,"lime_tonic":6.5,"salt_lager":4.3,"smoked_plum":5.6,"citrus_grogg":6.5,"night_vermouth":4.5,"rice_frost":6.2,"black_tide":4.85,"sober_lager":1.4}
const REQUIRES_STANDING:=["lotus_tea","pier_rum","tin_coffee","lime_tonic","citrus_grogg","night_vermouth","rice_frost","black_tide"]
const CUES:Dictionary={"lotus_tea":"footsteps/wood_1.ogg","pier_rum":"bar/strain.ogg","ginger_spark":"bar/fire_crackle.ogg","rain_bitter":"footsteps/water_2.ogg","tin_coffee":"bar/clink.ogg","lime_tonic":"bar/sip2.ogg","salt_lager":"bar/sip1.ogg","smoked_plum":"bar/strain.ogg","citrus_grogg":"footsteps/wood_1.ogg","night_vermouth":"bar/impact.ogg","rice_frost":"bar/card2.ogg","black_tide":"bar/impact.ogg","sober_lager":"bar/clink.ogg"}
var kind:=""
var age:=0.
var duration:=5.
var actor:PlayerEntity
var _sound_stage:=-1
var teleported:=false
var _finished:=false

func setup(p:PlayerEntity,id:String)->void:
	actor=p;kind=id;duration=float(DURATIONS.get(id,5.))
	name="OysterGag_"+id;z_index=12
	p.set_meta("oyster_gag",kind);p.set_meta("oyster_gag_age",0.);p.set_meta("oyster_gag_duration",duration)
	# Body-local stage. No changes to the PlayerEntity scale/collisions.
	p.add_child(self);queue_redraw()

func advance(delta:float,allow_sound:bool)->bool:
	if _finished or not is_instance_valid(actor) or actor.is_dead:return false
	age+=delta
	if age>=duration:return false
	actor.set_meta("oyster_gag_age",age)
	var stage:=0 if age>.30 else -1
	if kind in ["pier_rum","tin_coffee","lotus_tea","citrus_grogg","rain_bitter"]:stage=floori(age*1.6)
	elif kind in ["salt_lager","ginger_spark","night_vermouth","rice_frost","smoked_plum"]:stage=1 if age>2.65 else stage
	if allow_sound and stage>_sound_stage and stage>=0:
		_sound_stage=stage
		SoundManager.play_sound(str(CUES.get(kind,"bar/clink.ogg")),.38,.16)
	queue_redraw()
	return true

func clear_pose()->void:
	if _finished:return
	_finished=true
	if is_instance_valid(actor) and str(actor.get_meta("oyster_gag",""))==kind:
		for key in ["oyster_gag","oyster_gag_age","oyster_gag_duration"]:actor.remove_meta(key)
		var rig:Node2D=actor.visual_root.get("_body_rig") if is_instance_valid(actor.visual_root) else null
		if is_instance_valid(rig) and rig.has_method("clear_oyster_gag"):rig.clear_oyster_gag()
	hide();queue_free()

func _exit_tree()->void:
	if not _finished and is_instance_valid(actor) and str(actor.get_meta("oyster_gag",""))==kind:
		for key in ["oyster_gag","oyster_gag_age","oyster_gag_duration"]:actor.remove_meta(key)

func _poly(pts:Array,c:Color,outline:=true)->void:
	var v:=PackedVector2Array(pts);draw_colored_polygon(v,c)
	if outline:v.append(v[0]);draw_polyline(v,INK,1.25,true)

func _flake(p:Vector2,r:float,c:Color)->void:
	_poly([p+Vector2(0,-r),p+Vector2(r*.74,-r*.2),p+Vector2(r*.5,r*.8),p+Vector2(-r*.76,r*.45),p+Vector2(-r*.7,-r*.35)],c)

func _bubble(p:Vector2,r:float,c:Color)->void:
	draw_circle(p,r+1.0,INK,true,-1,true);draw_circle(p,r,c,true,-1,true)
	draw_circle(p+Vector2(-.28,-.35)*r,maxf(.7,r*.22),GOLD,true,-1,true)

func _flame(p:Vector2,r:float,t:float)->void:
	var w:=r*.55
	var tip:=p+Vector2(sin(t*11.)*w,-r*(1.9+.25*cos(t*7.)))
	_poly([p+Vector2(-w,1),p+Vector2(-w*.8,-r*.7),p+Vector2(-w*.12,-r*.5),tip,p+Vector2(w*.33,-r*.95),p+Vector2(w,-r*.4),p+Vector2(w*.72,1)],Color("#df722b"))
	_poly([p+Vector2(-w*.4,0),p+Vector2(-w*.28,-r*.6),p+Vector2(w*.10,-r*1.15),p+Vector2(w*.42,-r*.2)],GOLD,false)

func _cloud(p:Vector2,r:float,c:Color,t:float)->void:
	var w:=r*(1.55+.05*sin(t*2.))
	_poly([p+Vector2(-w,2.),p+Vector2(-w*.86,-r*.48),p+Vector2(-w*.5,-r*.70),p+Vector2(-w*.28,-r*.94),p+Vector2(w*.13,-r*.86),p+Vector2(w*.40,-r*.48),p+Vector2(w*.80,-r*.45),p+Vector2(w,r*.13),p+Vector2(w*.70,r*.55),p+Vector2(-w*.58,r*.55)],c)
	_poly([p+Vector2(-w*.86,-r*.48),p+Vector2(-w*.5,-r*.70),p+Vector2(-w*.28,-r*.94),p+Vector2(w*.13,-r*.86),p+Vector2(w*.40,-r*.48),p+Vector2(-w*.20,-r*.27)],c.lightened(.20),false)
	_poly([p+Vector2(-w*.68,r*.35),p+Vector2(w*.7,r*.55),p+Vector2(w,r*.13),p+Vector2(w*.56,-r*.18),p+Vector2(w*.03,r*.12)],c.darkened(.24),false)

func _draw()->void:
	if _finished:return
	var t:=age;var inout:=smoothstep(0.,.3,t)*(1.-smoothstep(duration-1.,duration,t));modulate.a=inout
	var head:=Vector2(0,-31.)
	if is_instance_valid(actor) and is_instance_valid(actor.visual_root):
		var rig:Node2D=actor.visual_root.get("_body_rig")
		if is_instance_valid(rig):
			var part:Sprite2D=rig.get_part("head")
			if is_instance_valid(part):head=to_local(part.to_global(part.get_rect().get_center()))
	var side:=1. if not is_instance_valid(actor) or actor.facing_direction.x>=0. else -1.
	match kind:
		"lotus_tea":
			for i in 6:
				var u:=fmod(t*.55+i*.19,1.);var q:=Vector2(cos(t*2.4+i*1.3)*(9.+22.*u),-8.-24.*u)
				_poly([q+Vector2(-3,0),q+Vector2(0,-4),q+Vector2(4,1),q+Vector2(0,3)],Color("#d78b79"))
		"pier_rum":
			var jump:=1.-fmod(t*1.65,1.)
			for i in 6:
				var d:=Vector2.from_angle(i*TAU/6.+.2)
				var q:=Vector2(d.x,d.y*.52)*(8.+jump*13.)
				_flake(q,2.4*(1.-jump)+1.2,Color("#c6ae76"))
		"ginger_spark":
			# Flames travel up the outer clothing, rather than a row of isolated
			# floor stamps. Follow the actual pose-dependent head height.
			for i in 7:
				var outer:float=-1. if i%2==0 else 1.
				var u:=float(i)/6.
				var q:=Vector2(outer*(6.+2.*sin(t*5.+i)),lerpf(-2.,head.y*.68,u))
				_flame(q,6.5+2.5*sin(t*5.+i),t+i)
			for i in 4:
				var u:=fmod(t*.75+i*.24,1.)
				_flake(head+Vector2(sin(i*3.+t)*9.,-4.-u*18.),2.+u*2.,Color("#77715b"))
		"rain_bitter":
			_cloud(head+Vector2(0,-22.),10.,Color("#808e85"),t)
			for i in 13:
				var u:=fmod(t*2.1+i*.11,1.);var q:=Vector2((i-6)*2.1,head.y-15.+u*absf(head.y-1.))
				draw_line(q,q+Vector2(-1.5,5),Color("#a1cbd2"),1.8,true)
			draw_arc(Vector2.ZERO,14.,0.,TAU,30,Color(.49,.69,.65,.65),1.4,true)
		"tin_coffee":
			for i in 5:
				var y:=-5.-i*4.5;var x:=-side*(11.+fmod(t*48+i*7,19.))
				draw_line(Vector2(x,y),Vector2(x-side*8.,y),Color("#e9c678"),1.7,true)
			for i in 3:
				_flake(Vector2(sin(t*12.+i*2)*8.,-3.),2.,Color("#c9b181"))
		"lime_tonic","citrus_grogg":
			var f:=smoothstep(.2,1.0,t)*(1.-smoothstep(duration-1.25,duration,t))
			var r:=12.+f*(10. if kind=="citrus_grogg" else -5.)
			for i in 8:
				var a:=i*TAU/8.+t*.55
				var q:=Vector2(cos(a)*r,sin(a)*r*.4)
				_flake(q,2.4,Color("#d6bf65") if kind=="citrus_grogg" else Color("#a5c66c"))
		"salt_lager":
			var u:=smoothstep(.25,1.6,t);var pop:=smoothstep(1.7,2.0,t)
			if t<1.95:
				var center:=head+Vector2(side*(7.+u*6.),2.)
				var radius:=(2.+9.*u)*(1.-pop)+1.
				_bubble(center,radius,Color("#d4ae58"))
				for k in 5:
					var v:=Vector2.from_angle(PI+k*.58)
					_bubble(center+v*radius*.75,maxf(1.,radius*.26),Color("#f4e3b0"))
			else:
				for i in 10:
					var v:=Vector2.from_angle(i*TAU/10.)
					_bubble(head+Vector2(side*13.,2.)+v*(4.+pop*17.)+Vector2(0,-(t-2.)*5.),maxf(1.,4.-(t-2.)*1.4),Color("#ecd49b"))
		"smoked_plum":
			for i in 5:
				var u:=fmod(t*.48+i*.19,1.)
				_cloud(Vector2(-side*(8.+24.*u),-4.-u*11.),4.+u*6.,Color("#8c7883"),t+i)
		"night_vermouth":
			var u:=smoothstep(.15,1.4,t)
			for i in 9:
				var a:=i*TAU/9.+t*.9;var r:=6.+18.*u
				_flake(Vector2(cos(a)*r,-13.+sin(a)*r*.6),3.7*(1.-smoothstep(3.,4.5,t))+1.,Color("#adb7aa"))
		"rice_frost":
			var melt:=smoothstep(3.2,4.6,t)
			if melt<.98:
				var r:=15.;var y:=head.y-8.
				# Actual volume: top, lit left facet, darker right facet and
				# transparent front. Native actor stays inside the ice.
				_poly([Vector2(-r,0),Vector2(-r-2.,y+10.),Vector2(-5.,y),Vector2(7.,y-2.),Vector2(r+3.,y+9.),Vector2(r+4.,-5.),Vector2(2.,5.)],Color(.52,.75,.80,.52),true)
				_poly([Vector2(-r-2.,y+10.),Vector2(-5.,y),Vector2(7.,y-2.),Vector2(r+3.,y+9.),Vector2(0.,y+16.)],Color(.83,.96,.96,.85),true)
				_poly([Vector2(-r-2.,y+10.),Vector2(0.,y+16.),Vector2(2.,5.),Vector2(-r,0)],Color(.59,.83,.88,.42),false)
				_poly([Vector2(0.,y+16.),Vector2(r+3.,y+9.),Vector2(r+4.,-5.),Vector2(2.,5.)],Color(.37,.63,.72,.54),false)
				draw_polyline(PackedVector2Array([Vector2(-9.,y+12.),Vector2(-7.,-17.),Vector2(-1.,-12.),Vector2(-4.,2.)]),Color("#d6f1e7"),1.6,true)
				draw_line(Vector2(11.,y+13.),Vector2(12.,-7.),Color(.83,.96,.96,.75),1.2,true)
			for i in 8:
				var a:=i*TAU/8.;_flake(Vector2(cos(a)*melt*25.,-14.+sin(a)*melt*20.),3.+melt,Color("#bde0dc"))
		"black_tide":
			for i in 3:
				_flake(head+Vector2((i-1)*7.,-8.-2.*sin(t*3.+i)),2.8,GOLD)
		"sober_lager":
			for i in 5:
				var q:=head+Vector2((i-2)*5.,-10.-t*8.)
				draw_line(q-Vector2(2.,0),q+Vector2(2.,0),GOLD,1.3,true);draw_line(q-Vector2(0,2.),q+Vector2(0,2.),GOLD,1.3,true)
