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

static var _unit_tables_ready := false
static var _dust_unit: PackedVector2Array
static var _smoke_units: Array[PackedVector2Array] = []
static var _fire_lobe_units: Array[PackedVector2Array] = []
static var _fire_peak_units: Array[PackedVector2Array] = []
static var _fire_core_unit: PackedVector2Array
static var _spark_axes: PackedVector2Array
static var _spark_sides: PackedVector2Array

var _poly_12 := PackedVector2Array()
var _poly_9 := PackedVector2Array()
var _poly_8 := PackedVector2Array()
var _poly_6 := PackedVector2Array()
var _poly_4 := PackedVector2Array([Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO])

static func _build_unit_blob(count: int, seed_offset: float) -> PackedVector2Array:
	var pts := PackedVector2Array()
	pts.resize(count)
	for i in count:
		var a := TAU * float(i) / float(count) + seed_offset
		var variation := 0.80 + 0.20 * sin(float(i) * 2.67 + seed_offset * 7.0)
		pts[i] = Vector2(cos(a), sin(a)) * variation
	return pts

static func _ensure_unit_tables() -> void:
	if _unit_tables_ready:
		return
	_unit_tables_ready = true
	_dust_unit = _build_unit_blob(12, 0.13)
	_smoke_units.clear()
	for i in 6:
		_smoke_units.append(_build_unit_blob(8, float(i) * 0.27))
	_fire_lobe_units.clear()
	_fire_peak_units.clear()
	for i in 5:
		_fire_lobe_units.append(_build_unit_blob(9, float(i) * 0.45))
		_fire_peak_units.append(_build_unit_blob(6, float(i) * 0.33))
	_fire_core_unit = _build_unit_blob(8, 0.35)
	_spark_axes.resize(10)
	_spark_sides.resize(10)
	for i in 10:
		var a := TAU * float(i) / 10.0 + 0.25
		var axis := Vector2.from_angle(a)
		_spark_axes[i] = axis
		_spark_sides[i] = axis.orthogonal()

static func spawn(parent:Node,world_pos:Vector2,size:float=70.0)->GameArtilleryImpact:
	if not is_instance_valid(parent):return null
	var visual:=GameArtilleryImpact.new()
	visual.visual_size=clampf(size,32.,76.)
	visual.position=(parent as Node2D).to_local(world_pos) if parent is Node2D else world_pos
	parent.add_child(visual)
	visual.global_position=world_pos
	return visual

func _ready()->void:
	_ensure_unit_tables()
	_poly_12.resize(12)
	_poly_9.resize(9)
	_poly_8.resize(8)
	_poly_6.resize(6)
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

func _fill_blob(out: PackedVector2Array, unit: PackedVector2Array, center: Vector2, r: float, squash: float = 1.0) -> PackedVector2Array:
	for i in unit.size():
		var u := unit[i]
		out[i] = center + Vector2(u.x, u.y * squash) * r
	return out

func _draw()->void:
	var t:=clampf(_age/maxf(.01,duration),0.,1.)
	var s:=visual_size
	var dust:=smoothstep(.02,.48,t)*(1.-smoothstep(.52,1.,t))
	# Broken ochre ground facets instead of a flat orange damage circle.
	if dust>.01:
		var ring:=_fill_blob(_poly_12,_dust_unit,Vector2.ZERO,s*lerpf(.2,1.03,t),.50)
		var ring_col:=Color(.78,.68,.43,dust*.33)
		var ring_w:=2.1*dust
		for i in ring.size():
			if i%3==1:continue
			draw_line(ring[i],ring[(i+1)%ring.size()],ring_col,ring_w,true)
	# Chunky asymmetric ink-edged smoke lobes, all visual and bounded.
	var smoke_fade:=smoothstep(.025,.20,t)*(1.-smoothstep(.60,1.,t))
	var smoke_growth:=smoothstep(.03,.72,t)
	var col_smoke_shadow:=Color(.16,.18,.14,smoke_fade*.90)
	var col_smoke_face:=Color(.36,.35,.28,smoke_fade*.86)
	var col_smoke_hi:=Color(.61,.55,.42,smoke_fade*.65)
	var col_smoke_lo:=Color(.25,.28,.22,smoke_fade*.73)
	for i in range(6):
		var a:=TAU*float(i)/6.0+.12
		var center:=Vector2.from_angle(a)*s*(.14+.52*t)+Vector2(0,-s*.40*t)
		center.y*=.82
		var r:=s*(.16+.29*smoke_growth)*(.82+.14*sin(i*1.7))
		var unit:=_smoke_units[i]
		draw_colored_polygon(_fill_blob(_poly_8,unit,center,r*1.07),col_smoke_shadow)
		var face:=_fill_blob(_poly_8,unit,center-Vector2(0,r*.045),r)
		draw_colored_polygon(face,col_smoke_face)
		_poly_4[0]=face[0]; _poly_4[1]=face[1]; _poly_4[2]=face[2]; _poly_4[3]=center+Vector2(0,-r*.14)
		draw_colored_polygon(_poly_4,col_smoke_hi)
		_poly_4[0]=face[4]; _poly_4[1]=face[5]; _poly_4[2]=face[6]; _poly_4[3]=center
		draw_colored_polygon(_poly_4,col_smoke_lo)
	# Asymmetric clustered fire lobes replace the rejected icon-like star.
	# Warm, compact faceted planes develop into the darker dust above.
	if t<.34:
		var flash:=sin(clampf(t/.34,0.,1.)*PI)
		var r:=s*(.28+.58*flash)
		var alpha:=1.-smoothstep(.10,.34,t)
		var core:=Vector2(0,-s*.13*flash)
		const OFFSETS:=[Vector2(-.43,.05),Vector2(.31,-.34),Vector2(.42,.12),Vector2(-.14,-.42),Vector2(.0,.22)]
		var col_f_shadow:=Color(.32,.23,.13,alpha*.94)
		var col_f_mid:=Color(.95,.43,.14,alpha)
		var col_f_peak:=Color(1.0,.73,.30,alpha*.93)
		for i in OFFSETS.size():
			var center:Vector2=core+OFFSETS[i]*r
			var br:=r*(.46+.085*sin(i*1.9))
			var lobe_u:=_fire_lobe_units[i]
			draw_colored_polygon(_fill_blob(_poly_9,lobe_u,center,br*1.08,1.05),col_f_shadow)
			draw_colored_polygon(_fill_blob(_poly_9,lobe_u,center-Vector2(0,br*.035),br,1.05),col_f_mid)
			var peak:=center+Vector2(-br*.14,-br*.15)
			draw_colored_polygon(_fill_blob(_poly_6,_fire_peak_units[i],peak,br*.58,.96),col_f_peak)
		draw_colored_polygon(_fill_blob(_poly_8,_fire_core_unit,core,r*.33,1.04),Color(1.,.94,.72,alpha))
	# Angular spark/dust flecks swim outward as a stylized illustrated effect.
	var spark_alpha:=1.-smoothstep(.14,.80,t)
	if spark_alpha>.01:
		var spark_col:=Color(.98,.70,.23,spark_alpha*.8)
		var dist:=s*(.20+1.05*t)
		var lift:=Vector2(0,-s*.20*sin(t*PI))
		var r:=lerpf(3.2,.7,t)
		for i in range(10):
			var axis:=_spark_axes[i]
			var side:=_spark_sides[i]
			var p:=axis*dist+lift
			_poly_4[0]=p-axis*r
			_poly_4[1]=p-side*r*.4
			_poly_4[2]=p+axis*r*1.5
			_poly_4[3]=p+side*r*.4
			draw_colored_polygon(_poly_4,spark_col)
