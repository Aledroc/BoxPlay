extends Node2D
## Cosmetic bar-only events, anchored at the actor's feet. No hitboxes,
## projectiles, damage, inventory, gameplay effects or separate camera filter.
# One authored native SVG atlas, with 21 isolated motifs and three flame
# silhouettes. Every effect is a local body/ground element, not a screen filter.
const ART:=preload("res://assets/lobby/blue_oyster_runtime/beer_world_fx.svg")
const CELL:=192
const ART_COLUMNS:=6
enum {PETAL, FOAM, DUST, EMBER, SMOKE, RAIN_CLOUD, DROP, PUDDLE, BEAN, LIME, CITRUS, BUBBLE, PLUM, VAPOUR, ICE, SHARD, STAR, SPARK, FLAME_A, FLAME_B, FLAME_C}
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
var _pose_owned:=true
var _behind:Node2D

func setup(p:PlayerEntity,id:String,animate_pose:=true)->void:
	actor=p;kind=id;duration=float(DURATIONS.get(id,5.));_pose_owned=animate_pose
	name="OysterGag_"+id;z_index=12
	if _pose_owned:
		p.set_meta("oyster_gag",kind);p.set_meta("oyster_gag_age",0.);p.set_meta("oyster_gag_duration",duration)
	# Actor anchors in the bar have a 24-layer separation. Front +12 and
	# back -8 remain within the actor's slot, preserving furniture order.
	p.add_child(self)
	_behind=Node2D.new();_behind.name="GroundAndBack";_behind.z_index=-20
	_behind.draw.connect(_draw_back);add_child(_behind)
	queue_redraw();_behind.queue_redraw()

func advance(delta:float,allow_sound:bool)->bool:
	if _finished or not is_instance_valid(actor) or actor.is_dead:return false
	age+=delta
	if age>=duration:return false
	if _pose_owned:actor.set_meta("oyster_gag_age",age)
	var stage:=0 if age>.30 else -1
	if kind in ["pier_rum","tin_coffee","lotus_tea","citrus_grogg","rain_bitter"]:stage=floori(age*1.6)
	elif kind in ["salt_lager","ginger_spark","night_vermouth","rice_frost","smoked_plum"]:stage=1 if age>2.65 else stage
	if allow_sound and _pose_owned and stage>_sound_stage and stage>=0:
		_sound_stage=stage
		SoundManager.play_sound(str(CUES.get(kind,"bar/clink.ogg")),.38,.16)
	queue_redraw()
	if is_instance_valid(_behind):_behind.queue_redraw()
	return true

func clear_pose()->void:
	if _finished:return
	_finished=true
	if _pose_owned and is_instance_valid(actor) and str(actor.get_meta("oyster_gag",""))==kind:
		for key in ["oyster_gag","oyster_gag_age","oyster_gag_duration"]:actor.remove_meta(key)
		var rig:Node2D=actor.visual_root.get("_body_rig") if is_instance_valid(actor.visual_root) else null
		if is_instance_valid(rig) and rig.has_method("clear_oyster_gag"):rig.clear_oyster_gag()
	hide();queue_free()

func _exit_tree()->void:
	if not _finished and _pose_owned and is_instance_valid(actor) and str(actor.get_meta("oyster_gag",""))==kind:
		for key in ["oyster_gag","oyster_gag_age","oyster_gag_duration"]:actor.remove_meta(key)

# Each atlas region is drawn with authored geometry, warm ink and highlights.
# Animation continuously changes position, angle, scale and opacity; frame
# selection is reserved for the flame silhouettes.
func _stamp(canvas:Node2D,id:int,at:Vector2,extent:Vector2,angle:=0.,opacity:=1.,tint:=Color.WHITE)->void:
	if opacity<.015 or extent.x<.4 or extent.y<.4:return
	var origin:=Vector2(posmod(id,ART_COLUMNS),floori(float(id)/ART_COLUMNS))*CELL
	canvas.draw_set_transform(at,angle)
	var color:=tint;color.a*=clampf(opacity,0.,1.)
	canvas.draw_texture_rect_region(ART,Rect2(-extent*.5,extent),Rect2(origin,Vector2.ONE*CELL),color)
	canvas.draw_set_transform(Vector2.ZERO)

func _head()->Vector2:
	if is_instance_valid(actor) and is_instance_valid(actor.visual_root):
		var rig:Node2D=actor.visual_root.get("_body_rig")
		if is_instance_valid(rig):
			var part:Sprite2D=rig.get_part("head")
			if is_instance_valid(part):return to_local(part.to_global(part.get_rect().get_center()))
	return Vector2(0,-31.)

func _side()->float:
	return 1. if not is_instance_valid(actor) or actor.facing_direction.x>=0. else -1.

func _envelope()->float:
	return smoothstep(0.,.26,age)*(1.-smoothstep(duration-.85,duration,age))

func _life(t:float)->float:
	return smoothstep(0.,.15,t)*(1.-smoothstep(.66,1.,t))

func _front_particle(id:int,at:Vector2,sz:float,angle:float,alpha:float)->void:
	_stamp(self,id,at,Vector2.ONE*sz,angle,alpha)

# Ground effects are occluded by both the actor and furniture in front.
func _draw_back()->void:
	if _finished:return
	var t:=age;var env:=_envelope();var head:=_head();var side:=_side()
	match kind:
		"pier_rum":
			var cycle:=fposmod(t*1.5+.55,1.)
			for i in 4:
				var a:=float(i)*TAU/4.+.55;var q:=Vector2(cos(a),sin(a)*.40)*(8.+cycle*19.)
				_stamp(_behind,DUST,q,Vector2(12.,7.)*(1.+cycle*.6),a*.12,_life(cycle)*env*.85)
		"rain_bitter":
			var wet:=smoothstep(.4,2.1,t)*(1.-smoothstep(duration-.8,duration,t))
			_stamp(_behind,PUDDLE,Vector2(0,0),Vector2(38.,22.)*(.55+wet*.45),.02,wet*.90)
			for i in 3:
				var u:=fposmod(t*1.55+i*.35,1.)
				_stamp(_behind,PUDDLE,Vector2((i-1)*11.,3.),Vector2(10.,5.)*(.6+u),.0,_life(u)*wet*.6)
		"tin_coffee":
			for i in 4:
				var u:=fposmod(t*2.7+i*.24,1.)
				_stamp(_behind,DUST,Vector2(side*(-5.-u*18.),sin(i*2.)*4.),Vector2(11.,6.)*(1.+u*.6),.2,_life(u)*env*.7)
		"lime_tonic","citrus_grogg":
			var burst:=smoothstep(.12,.6,t)*(1.-smoothstep(.6,1.35,t))
			var ending:=smoothstep(duration-1.6,duration-1.,t)*(1.-smoothstep(duration-1.,duration-.4,t))
			var a:=maxf(burst,ending)
			for i in 5:
				var ang:=i*TAU/5.+.2
				_stamp(_behind,DUST,Vector2(cos(ang),sin(ang)*.42)*(10.+a*13.),Vector2(15.,7.)*(.7+a*.6),ang*.08,a*.9)
		"smoked_plum":
			for i in 3:
				var u:=fposmod(t*.58+i*.32,1.)
				_stamp(_behind,PLUM,Vector2(-side*(13.+u*31.),-8.-u*13.),Vector2(18.,15.)*(.7+u*.85),sin(t*2.+i)*.18,_life(u)*env*.7)
		"ginger_spark":
			# One closely overlapping silhouette around each side of the
			# torso, anchored to the pose. Back tongues peek past the arms.
			for i in 2:
				var side_i:float=-1. if i==0 else 1.
				var q:=Vector2(head.x*.45+side_i*(5.8+sin(t*5.+i)*1.5),head.y*.42-3.)
				_stamp(_behind,FLAME_A+posmod(floori(t*7.+i),3),q,Vector2(19.,28.+sin(t*5.+i)*3.),side_i*.18+sin(t*4.+i)*.07,env*.83)
		"night_vermouth":
			var bloom:=maxf(smoothstep(.15,.83,t)*(1.-smoothstep(1.3,1.85,t)),smoothstep(1.7,2.0,t)*(1.-smoothstep(2.35,3.8,t)))
			_stamp(_behind,VAPOUR,Vector2(head.x*.4,-13.),Vector2(38.,27.)*(.7+bloom*.45),t*.13,bloom*.87)

func _draw()->void:
	if _finished:return
	var t:=age;var env:=_envelope();var head:=_head();var side:=_side()
	match kind:
		"lotus_tea":
			for i in 8:
				var u:=fposmod(t*.62+i*.127,1.);var a:=t*2.7+i*2.4
				var q:=Vector2(head.x*.55+cos(a)*(11.+u*24.),-7.-u*35.+sin(a)*4.)
				_front_particle(PETAL,q,8.+u*4.,a*.8,_life(u)*env)
		"pier_rum":
			var cycle:=fposmod(t*1.5+.55,1.)
			for i in 5:
				var a:=i*TAU/5.+.22
				var q:=Vector2(cos(a)*(9.+cycle*22.),sin(a)*6.-9.*sin(cycle*PI))
				_front_particle(FOAM,q,9.+3.*sin(cycle*PI),a*.3,_life(cycle)*env)
			for i in 2:
				var u:=fposmod(t*1.5+i*.20,1.)
				_front_particle(BUBBLE,head+Vector2(side*(10.+u*12.),-3.-u*10.),5.+4.*u,.1,_life(u)*env)
		"ginger_spark":
			# Short, staggered tongues sweep along the clothing silhouette, not
			# a blanket drawn over the operative's eyes.
			for i in 2:
				var side_i:float=-1. if i==0 else 1.
				var q:=Vector2(head.x*.36+side_i*(4.2+sin(t*5.+i)*1.2),head.y*.20-3.)
				_stamp(self,FLAME_A+posmod(floori(t*7.+i*1.4),3),q,Vector2(15.+2.*sin(t*6.+i),20.+3.*sin(t*5.+i)),side_i*.12,env*.84)
			for i in 6:
				var u:=fposmod(t*.85+i*.16,1.)
				_front_particle(EMBER,Vector2(head.x+sin(t*4.+i*1.9)*(9.+u*9.),head.y*.4-u*35.),4.+u*4.,u*2.,_life(u)*env)
			for i in 3:
				var u:=fposmod(t*.52+i*.33,1.)
				_stamp(self,SMOKE,head+Vector2(sin(t+i*2.)*9.+u*6.,-9.-u*25.),Vector2(14.,11.)*(.7+u),sin(i)*.15,_life(u)*env*.6)
		"rain_bitter":
			var cloud_pos:=head+Vector2(sin(t*2.)*3.,-24.+sin(t*1.4)*1.5)
			_stamp(self,RAIN_CLOUD,cloud_pos,Vector2(45.,26.),sin(t*1.4)*.03,env)
			for i in 12:
				var u:=fposmod(t*1.82+i*.083,1.);var x:=float(posmod(i*7,13)-6)*2.65
				var q:=Vector2(cloud_pos.x+x+u*3.,lerpf(cloud_pos.y+8.,-1.,u))
				_stamp(self,DROP,q,Vector2(3.2,8.2),-.19,_life(u)*env*.95)
		"tin_coffee":
			for i in 5:
				var u:=fposmod(t*2.35+i*.21,1.)
				var q:=Vector2(-side*(12.+u*23.),-8.-i*4.8)
				_stamp(self,FOAM,q,Vector2(8.+u*11.,3.4),side*.10,_life(u)*env*.69,Color(.88,.77,.53))
			for i in 4:
				var u:=fposmod(t*.9+i*.25,1.)
				_front_particle(BEAN,head+Vector2(sin(t*7.+i*2.)*(12.+u*12.),-4.-u*19.),6.+u*3.,t*4.+i,_life(u)*env)
		"lime_tonic","citrus_grogg":
			var burst:=maxf(smoothstep(.12,.55,t)*(1.-smoothstep(.65,1.5,t)),smoothstep(duration-1.55,duration-1.05,t)*(1.-smoothstep(duration-.7,duration,t)))
			for i in 6:
				var a:=i*TAU/6.+.4
				var r:=12.+burst*20.
				_front_particle(LIME if kind=="lime_tonic" else CITRUS,Vector2(head.x*.4+cos(a)*r,-6.-burst*16.+sin(a)*r*.35),8.+burst*5.,a+t,burst*.9)
		"salt_lager":
			var u:=smoothstep(.22,1.55,t)
			var mouth:=head+Vector2(side*8.,4.)
			var center:=mouth+Vector2(side*(6.+u*13.),-u*3.)
			if t<1.88:
				var wob:=1.+.055*sin(t*16.);var r:=(7.+u*22.)*wob
				_stamp(self,BUBBLE,center,Vector2(r,r*.91),sin(t*5.)*.07,env)
				for k in 4:
					var v:=Vector2.from_angle(PI+k*.6)
					_front_particle(FOAM,center+v*r*.36,r*.29,k*.6,env*.92)
			elif t<3.12:
				var burst:=clampf((t-1.88)/.85,0.,1.)
				for i in 8:
					var a:=i*TAU/8.+.25
					var q:=center+Vector2(cos(a),sin(a)*.73)*(8.+burst*20.)+Vector2(0,-burst*7.)
					_front_particle(FOAM if i%3==0 else BUBBLE,q,10.-burst*5.,a+burst,(1.-smoothstep(.45,1.,burst))*env)
				_front_particle(FOAM,center,23.*(1.-burst),.2,(1.-burst)*env)
		"smoked_plum":
			for i in 4:
				var u:=fposmod(t*.52+i*.25,1.)
				var q:=Vector2(-side*(7.+u*30.),-6.-u*15.)
				_stamp(self,PLUM,q,Vector2(16.,13.)*(.8+u*.9),side*(.14+sin(t*2.+i)*.15),_life(u)*env*.8)
		"night_vermouth":
			var vanish:=smoothstep(.2,.82,t)*(1.-smoothstep(1.25,1.63,t));var emerge:=smoothstep(1.57,1.91,t)*(1.-smoothstep(2.3,3.55,t))
			var bloom:=maxf(vanish,emerge)
			for i in 5:
				var a:=i*TAU/5.+t*1.7;var q:=Vector2(head.x*.3+cos(a)*(12.+bloom*11.),-12.+sin(a)*9.)
				_stamp(self,VAPOUR,q,Vector2(18.,15.)*(.65+bloom*.55),a*.25,bloom*.88)
			for i in 4:
				var a:=i*TAU/4.-t;_front_particle(SPARK,Vector2(cos(a)*26.,-14.+sin(a)*12.),6.,a,bloom*.7)
		"rice_frost":
			var grow:=smoothstep(.1,.75,t);var melt:=smoothstep(3.2,4.6,t)
			var height:=maxf(28.,absf(head.y)+17.);var center:=Vector2(head.x*.4,-height*.42)
			if melt<.98:
				_stamp(self,ICE,center,Vector2(40.,height)*(Vector2(.72,.72)+Vector2.ONE*grow*.28),.025*sin(t*2.),grow*(1.-melt*.88)*env)
				if t>2.65:
					var crack:=smoothstep(2.65,3.18,t)*(1.-melt)
					var col:=Color(.88,.97,.86,crack)
					draw_polyline(PackedVector2Array([center+Vector2(-9,-height*.32),center+Vector2(-3,-8),center+Vector2(-8,2),center+Vector2(4,8),center+Vector2(1,height*.36)]),col,1.5,true)
					draw_polyline(PackedVector2Array([center+Vector2(-3,-8),center+Vector2(11,-12),center+Vector2(15,-3)]),col,1.15,true)
			if melt>.02:
				for i in 8:
					var a:=i*TAU/8.+.23
					var q:=center+Vector2(cos(a)*melt*30.,sin(a)*melt*21.+melt*melt*13.)
					_front_particle(SHARD,q,9.+melt*4.,a+melt*2.,(1.-smoothstep(.65,1.,melt))*env)
		"black_tide":
			var orbit:=smoothstep(.08,.55,t)*(1.-smoothstep(3.0,4.2,t))
			for i in 3:
				var a:=t*3.1+i*TAU/3.;var q:=head+Vector2(cos(a)*16.,-11.+sin(a)*5.)
				_front_particle(STAR,q,7.+2.*sin(a),a*.30,orbit*env)
		"sober_lager":
			for i in 6:
				var u:=fposmod(t*.9+i*.165,1.)
				_front_particle(SPARK,head+Vector2((float(i)-2.5)*5.,-4.-u*18.),6.+u*4.,u*.45,_life(u)*env)
