class_name GameArtilleryImpact
extends Node2D

## Cosmetic illustrated game effect. The strike/controller owns gameplay;
## this only draws faceted light, dust, smoke, and an existing terrain decal.
const CRATER_ART:Texture2D=preload("res://assets/missions/foliage/approved_crater.png")
const MAX_VISIBLE_IMPACTS:=16
const MAX_CRATER_DECALS:=28
var visual_size:=70.0
var duration:=.72
var _age:=0.0
var _light:LocalLight

static func spawn(parent:Node,world_pos:Vector2,size:float=70.0)->GameArtilleryImpact:
	if not is_instance_valid(parent):return null
	var visual:=GameArtilleryImpact.new()
	visual.visual_size=clampf(size,32.,76.)
	visual.position=(parent as Node2D).to_local(world_pos) if parent is Node2D else world_pos
	parent.add_child(visual)
	visual.global_position=world_pos
	return visual

func _ready()->void:
	top_level=true
	z_as_relative=false
	z_index=9
	set_meta("network_fx_replicated",true)
	add_to_group("game_artillery_impact_visual")
	var active:=get_tree().get_nodes_in_group("game_artillery_impact_visual")
	if active.size()>MAX_VISIBLE_IMPACTS:
		for old in active:
			if old!=self and not old.is_queued_for_deletion():
				old.queue_free();break
	_light=LocalLight.attach(self,Color(1.0,.62,.27),visual_size*1.7,1.18)
	_ground_mark()

func _ground_mark()->void:
	var parent:=get_parent()
	if not parent or not CRATER_ART:return
	var decal:=Sprite2D.new()
	decal.name="ArtilleryGroundMark"
	decal.set_meta("network_fx_replicated",true)
	decal.top_level=true
	decal.z_as_relative=false
	decal.z_index=-3
	decal.position=global_position
	decal.texture=CRATER_ART
	decal.scale=Vector2.ONE*(visual_size*1.04/maxf(float(CRATER_ART.get_width()),1.))
	decal.modulate=Color(.70,.68,.57,.72)
	parent.add_child(decal);decal.global_position=global_position
	decal.add_to_group("game_artillery_crater")
	var active:=get_tree().get_nodes_in_group("game_artillery_crater")
	if active.size()>MAX_CRATER_DECALS:
		for old in active:
			if old!=decal and not old.is_queued_for_deletion():
				old.queue_free();break
	var tween:=decal.create_tween()
	tween.tween_interval(8.)
	tween.tween_property(decal,"modulate:a",0.,3.0)
	tween.tween_callback(decal.queue_free)

func _process(dt:float)->void:
	_age+=dt
	if _light:
		var t:=clampf(_age/.46,0.,1.)
		_light.energy=1.18*pow(1.-t,1.65)
	queue_redraw()
	if _age>=duration:queue_free()

func _angular_blob(center:Vector2,r:float,count:int,seed_offset:float,squash:float=1.)->PackedVector2Array:
	var pts:=PackedVector2Array()
	for i in count:
		var a:=TAU*float(i)/count+seed_offset
		var variation:=.80+.20*sin(float(i)*2.67+seed_offset*7.0)
		var d:=Vector2(cos(a),sin(a)*squash)*r*variation
		pts.append(center+d)
	return pts

func _star(center:Vector2,r:float,count:int,stretch:float=1.)->PackedVector2Array:
	var pts:=PackedVector2Array()
	for i in count:
		var a:=TAU*float(i)/count
		var v:=r*(1.0 if i%2==0 else .44)
		pts.append(center+Vector2(cos(a),sin(a)*stretch)*v)
	return pts

func _draw()->void:
	var t:=clampf(_age/maxf(.01,duration),0.,1.)
	var s:=visual_size
	var dust:=smoothstep(.02,.48,t)*(1.-smoothstep(.52,1.,t))
	# Broken ochre ground facets instead of a flat orange damage circle.
	if dust>.01:
		var ring:=_angular_blob(Vector2.ZERO,s*lerpf(.2,1.03,t),12,.13,.50)
		for i in ring.size():
			if i%3==1:continue
			draw_line(ring[i],ring[(i+1)%ring.size()],Color(.78,.68,.43,dust*.33),2.1*dust,true)
	# Chunky asymmetric ink-edged smoke lobes, all visual and bounded.
	var smoke_fade:=smoothstep(.025,.20,t)*(1.-smoothstep(.60,1.,t))
	for i in range(6):
		var a:=TAU*float(i)/6.0+.12
		var center:=Vector2.from_angle(a)*s*(.14+.52*t)+Vector2(0,-s*.40*t)
		center.y*=.82
		var r:=s*(.16+.29*smoothstep(.03,.72,t))*(.82+.14*sin(i*1.7))
		var shadow:=_angular_blob(center,r*1.07,8,float(i)*.27)
		var face:=_angular_blob(center-Vector2(0,r*.045),r,8,float(i)*.27)
		draw_colored_polygon(shadow,Color(.16,.18,.14,smoke_fade*.90))
		draw_colored_polygon(face,Color(.36,.35,.28,smoke_fade*.86))
		draw_colored_polygon(PackedVector2Array([face[0],face[1],face[2],center+Vector2(0,-r*.14)]),Color(.61,.55,.42,smoke_fade*.65))
		draw_colored_polygon(PackedVector2Array([face[4],face[5],face[6],center]),Color(.25,.28,.22,smoke_fade*.73))
	# Asymmetric clustered fire lobes replace the rejected icon-like star.
	# Warm, compact faceted planes develop into the darker dust above.
	if t<.34:
		var flash:=sin(clampf(t/.34,0.,1.)*PI)
		var r:=s*(.28+.58*flash)
		var alpha:=1.-smoothstep(.10,.34,t)
		var core:=Vector2(0,-s*.13*flash)
		var offsets:=[Vector2(-.43,.05),Vector2(.31,-.34),Vector2(.42,.12),Vector2(-.14,-.42),Vector2(.0,.22)]
		for i in offsets.size():
			var center:Vector2=core+offsets[i]*r
			var br:=r*(.46+.085*sin(i*1.9))
			draw_colored_polygon(_angular_blob(center,br*1.08,9,float(i)*.45,1.05),Color(.32,.23,.13,alpha*.94))
			draw_colored_polygon(_angular_blob(center-Vector2(0,br*.035),br,9,float(i)*.45,1.05),Color(.95,.43,.14,alpha))
			var peak:=center+Vector2(-br*.14,-br*.15)
			draw_colored_polygon(_angular_blob(peak,br*.58,6,float(i)*.33,.96),Color(1.0,.73,.30,alpha*.93))
		draw_colored_polygon(_angular_blob(core,r*.33,8,.35,1.04),Color(1.,.94,.72,alpha))
	# Angular spark/dust flecks swim outward as a stylized illustrated effect.
	var spark_alpha:=1.-smoothstep(.14,.80,t)
	if spark_alpha>.01:
		for i in range(10):
			var a:=TAU*float(i)/10.+.25
			var axis:=Vector2.from_angle(a)
			var p:=axis*s*(.20+1.05*t)+Vector2(0,-s*.20*sin(t*PI))
			var r:=lerpf(3.2,.7,t)
			var side:=axis.orthogonal()
			draw_colored_polygon(PackedVector2Array([p-axis*r,p-side*r*.4,p+axis*r*1.5,p+side*r*.4]),Color(.98,.70,.23,spark_alpha*.8))
