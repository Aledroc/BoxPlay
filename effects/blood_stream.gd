extends Node2D
const PERF_HOTSPOT=preload("res://tests/perf_hotspots.gd")
# Each sample carries volume and a world-space trajectory. Only the
# newest end of the continuous ribbon follows the moving wound.
const STEP:=1./45.
const GRAVITY:=530.
const LIMIT:=12
const REDRAW_INTERVAL:=1./45.
const MAX_DRAW_DIST_SQ:=850.*850.

var _redraw_timer:=0.
var anchor:Node2D
var actor:Node2D
var local_cut:=Vector2.ZERO
var direction:=Vector2.RIGHT
var duration:=1.15
var volume:=14.
var speed:=118.
var thickness:=3.6
var loose:=false
var _phase:=0.
var _time:=0.
var _next:=0.
var _pool:BloodPoolEffect
var _pool_retry_at:=0.
var _fluid:Array[Dictionary]=[]
var _path:=PackedVector2Array()
var _width:=0.
var _contact:=Vector2.ZERO
var _contact_time:=-1.
var _previous:=Vector2.ZERO

func _ready()->void:
	top_level=true
	global_transform=Transform2D.IDENTITY
	z_index=BloodPoolEffect.GROUND_Z
	z_as_relative=false
	physics_interpolation_mode=Node.PHYSICS_INTERPOLATION_MODE_OFF
	_previous=anchor.to_global(local_cut)
	_phase=randf_range(0.,TAU)
	add_to_group("blood_streams")
	var active:=get_tree().get_nodes_in_group("blood_streams")
	var excess:=active.size()-LIMIT
	for i in active.size():
		if excess<=0:break
		var old:Node=active[i]
		if old!=self and is_instance_valid(old) and not old.is_queued_for_deletion():
			old.queue_free()
			excess-=1

func _land(p:Vector2,amount:float)->void:
	var started:=PERF_HOTSPOT.begin()
	_perf_original__land(p,amount)
	PERF_HOTSPOT.finish("stream_land",started)

func _perf_original__land(p:Vector2,amount:float)->void:
	if not is_instance_valid(_pool) or not _pool.can_receive_deposit() or _pool.global_position.distance_to(p)>83.:
		if _time<_pool_retry_at:return
		_pool=BloodPoolEffect.new()
		_pool.fed_by_stream=true
		_pool.grow_duration=duration+1.6
		get_parent().add_child(_pool)
		_pool.global_position=p
		if not _pool.can_receive_deposit():
			# Avoid constructing a rejected node for each fluid sample
			# while the small retirement reserve is full.
			_pool_retry_at=_time+.12
			return
	_pool.deposit(p,amount)

func _process(delta:float)->void:
	var started:=PERF_HOTSPOT.begin()
	_perf_original__process(delta)
	PERF_HOTSPOT.finish("stream_process",started)

func _perf_original__process(delta:float)->void:
	_time+=delta
	var emitting:=is_instance_valid(anchor) and is_instance_valid(actor) and anchor.is_inside_tree() and _next<duration
	if emitting and anchor is Sprite2D and not anchor.is_visible_in_tree():emitting=false
	var cut:=_previous
	if emitting:
		cut=anchor.to_global(local_cut)
		var floor_y:float=actor._ground_position.y if loose else actor.blood_ground().y
		while _next<=_time and _next<duration:
			var u:=_next/duration
			var pressure:=(1.-u)*(.85+.15*cos(16.*_next))
			var origin:=_previous.lerp(cut,clampf(1.-(_time-_next)/maxf(delta,.0001),0.,1.))
			var axis:=direction.rotated(.085*sin(_phase+_next*12.))
			var velocity:=axis*speed*pressure
			if loose:velocity+=Vector2(actor.travel)*.42
			_fluid.append({"start":origin,"velocity":velocity,"height":maxf(0.,floor_y-origin.y),"lift":pressure*speed*.42,"born":_next,"amount":BloodPoolEffect.VOLUME_SCALE*volume*(2.*(1.-u)*STEP/duration)})
			_next+=STEP
		_previous=cut
	var path:=PackedVector2Array()
	if emitting:path.append(cut)
	for j in range(_fluid.size()-1,-1,-1):
		var sample:=_fluid[j]
		var t:float=_time-sample.born
		var lift:float=sample.lift
		var impact:float=(lift+sqrt(lift*lift+2.*GRAVITY*sample.height))/GRAVITY
		var flight:=minf(t,impact)
		var p:Vector2=sample.start+sample.velocity*flight+Vector2.DOWN*(.5*GRAVITY*flight*flight-lift*flight)
		if t>=impact:
			if _time>_contact_time:
				_contact=p
				_contact_time=_time
			_land(p,sample.amount)
			_fluid.remove_at(j)
		elif path.is_empty() or path[-1].distance_squared_to(p)>.001:
			path.append(p)
	if not path.is_empty() and _time-_contact_time<.045 and path[-1].distance_to(_contact)<12.:
		path.append(_contact)
	if path.size()<2 and not emitting and _fluid.is_empty():
		queue_free()
		return
	_width=thickness*(1.-.77*smoothstep(duration*.18,duration+.18,_time))
	_path=path
	_redraw_timer-=delta
	if _redraw_timer<=0.:
		_redraw_timer=REDRAW_INTERVAL
		var vp:=get_viewport()
		var cam:=vp.get_camera_2d() if vp else null
		var draw_near:=not is_instance_valid(cam) or vp.get_visible_rect().grow(120.).has_point(get_global_transform_with_canvas()*cut)
		# Suppress stale offscreen ribbon draw commands, but fluid continues
		# to deposit wherever its trajectory lands.
		visible=draw_near
		if draw_near:queue_redraw()

# Paint a connected silhouette, varying the banks independently. Facets
# travel away from the cut with the liquid instead of flickering in place.
func _draw()->void:
	var started:=PERF_HOTSPOT.begin()
	_perf_original__draw()
	PERF_HOTSPOT.finish("stream_draw",started)

func _perf_original__draw()->void:
	if _path.size()<2:return
	if _time-_contact_time<.055:
		var w:=maxf(.9,_width)
		var splash:=PackedVector2Array()
		for p in [Vector2(-1.6,.15),Vector2(-.8,-.25),Vector2(-1.18,-.82),Vector2(.1,-.28),Vector2(1.48,-.64),Vector2(.98,-.1),Vector2(1.8,.26),Vector2(.2,.6)]:
			splash.append(_contact+p*w)
		draw_colored_polygon(splash,Color("621f18"))
		draw_line(_contact-Vector2(w*.5,.1),_contact+Vector2(w*.42,.22),Color("be482c"),w*.42)
	var upper:=PackedVector2Array()
	var lower:=PackedVector2Array()
	var dist:=0.
	var lit:=PackedFloat32Array()
	for i in _path.size():
		var a:=_path[maxi(0,i-1)]
		var b:=_path[mini(_path.size()-1,i+1)]
		var normal:=(b-a).normalized().orthogonal()
		dist+=a.distance_to(_path[i])
		var wave:=dist*.47-_time*19.+_phase
		var u:=float(i)/(_path.size()-1)
		var pulse:=maxf(0.,sin(wave)+.31*cos(2.4*wave))
		var radius:=_width*lerpf(.88,.28,u)*(.73+.59*pulse)
		var center:=_path[i]+normal*(sin(wave*1.7)*radius*.22)
		upper.append(center+normal*radius*(1.+.27*sin(wave*2.)))
		lower.append(center-normal*radius*(1.+.36*cos(wave*1.6)))
		lit.append(pulse)
	# Retain the same three illustrated banks. Submit their quads as one
	# triangle array rather than one canvas command per segment and layer.
	var vertices:=PackedVector2Array()
	var colors:=PackedColorArray()
	var indices:=PackedInt32Array()
	var highlights:=PackedVector2Array()
	for layer in 3:
		for i in range(1,upper.size()):
			var j:=i-1
			var a:=upper[j]
			var b:=upper[i]
			var c:=lower[i]
			var d:=lower[j]
			var tone:=Color("281612")
			if layer==1:
				tone=Color("86271e")
				a=a.lerp(d,.17)
				b=b.lerp(c,.17)
				d=d.lerp(a,.26)
				c=c.lerp(b,.26)
			elif layer==2:
				if lit[i]<.24 and lit[j]<.24:continue
				tone=Color("c14a2c")
				c=b.lerp(c,.23+.34*lit[i])
				d=a.lerp(d,.23+.34*lit[j])
				a=a.lerp(d,.53)
				b=b.lerp(c,.53)
			var offset:=vertices.size()
			vertices.append(a);vertices.append(b);vertices.append(c);vertices.append(d)
			for k in 4:colors.append(tone)
			indices.append(offset);indices.append(offset+1);indices.append(offset+2)
			indices.append(offset);indices.append(offset+2);indices.append(offset+3)
			if layer==2 and lit[i]>1.03 and _width>2.:
				highlights.append(a);highlights.append(b)
	if not indices.is_empty():
		RenderingServer.canvas_item_add_triangle_array(get_canvas_item(),indices,vertices,colors)
	for j in range(0,highlights.size(),2):
		draw_line(highlights[j],highlights[j+1],Color("f1a569"),.39,true)
