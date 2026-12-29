class_name BloodSplatEffect
extends Node2D
const PERF_HOTSPOT=preload("res://tests/perf_hotspots.gd")


@export var particle_count: int = 12
@export var min_speed: float = 70.0
@export var max_speed: float = 210.0
@export var lifetime: float = 0.35
@export var blood_color: Color = Color(.62,.10,.08,1.0)
@export var leave_decal: bool = true
@export var intense_splat: bool = false
const MAX_ACTIVE_SPLATS:=18
const MAX_LIVE_PARTICLES:=360
static var _spray_budget_frame:int=-1
static var _spray_budget_count:int=0
static var _spray_query:PhysicsShapeQueryParameters2D
static var _spray_shape:CircleShape2D
static var _poly6:=PackedVector2Array([Vector2.ZERO,Vector2.ZERO,Vector2.ZERO,Vector2.ZERO,Vector2.ZERO,Vector2.ZERO])
static var _poly4:=PackedVector2Array([Vector2.ZERO,Vector2.ZERO,Vector2.ZERO,Vector2.ZERO])
@export var origin_offset:Vector2=Vector2(0,-8)

var particles: Array[Dictionary] = []
var _landed:=0
var _jets:PackedFloat32Array=[]
const PrintLayer:=preload("res://effects/blood_print.gd")
const GroundMarks:=preload("res://effects/blood_ground_marks.gd")
var victim:Node2D
var floor_point:=Vector2.INF
var elapsed: float = 0.0
var splat_direction: Vector2 = Vector2.ZERO


func _ready() -> void:
	top_level = true
	z_as_relative = false
	z_index=BloodPoolEffect.GROUND_Z
	z_as_relative=false
	physics_interpolation_mode=Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_to_group("active_blood_splats")
	if get_tree().get_node_count_in_group("active_blood_splats")>MAX_ACTIVE_SPLATS:
		var active:=get_tree().get_nodes_in_group("active_blood_splats")
		var count:=0
		for old in active:
			if not old.is_queued_for_deletion():count+=1
		# Legacy direct callers can still exceed the admission budget.
		# Existing particles complete rather than be cut off mid-fade.
		if count>MAX_ACTIVE_SPLATS:
			queue_free()
			set_process(false)
			return
	_init_particles()
	if leave_decal:call_deferred("_spray")
	if not floor_point.is_finite():floor_point=global_position


func init_splat(dir: Vector2 = Vector2.ZERO, color_override: Color = Color.TRANSPARENT) -> void:
	splat_direction = dir.normalized() if dir.length_squared() > 0.001 else Vector2.ZERO
	if color_override != Color.TRANSPARENT:
		blood_color = color_override


func _spray()->void:
	var started:=PERF_HOTSPOT.begin()
	_perf_original__spray()
	PERF_HOTSPOT.finish("splat_spray",started)

func _perf_original__spray()->void:
	if not is_inside_tree():return
	var frame:=Engine.get_process_frames()
	if frame!=_spray_budget_frame:
		_spray_budget_frame=frame
		_spray_budget_count=0
	if _spray_budget_count>=4:return
	_spray_budget_count+=1
	var origin:=global_position+origin_offset
	var axis:=splat_direction if not splat_direction.is_zero_approx() else Vector2.RIGHT
	var reach:=58. if intense_splat else 32.
	var seen:={}
	if is_instance_valid(victim):
		seen[victim]=true
		_stamp_node(victim,origin,axis,reach,true)
	if not _spray_query:
		_spray_query=PhysicsShapeQueryParameters2D.new()
		_spray_shape=CircleShape2D.new()
		_spray_query.shape=_spray_shape
		_spray_query.collide_with_areas=true
	_spray_shape.radius=reach*.78
	_spray_query.transform=Transform2D(0.,origin+axis*reach*.45)
	for hit in get_world_2d().direct_space_state.intersect_shape(_spray_query,40):
		var obj=hit.collider
		if obj is LimbHitZone:obj=obj.actor
		if not obj is Node2D or seen.has(obj):continue
		seen[obj]=true
		_stamp_node(obj,origin,axis,reach,false)
		if seen.size()>=8:break
	var scenery:=get_tree().get_first_node_in_group("blood_receivers")
	if scenery:
		for art in scenery.near(origin):
			if is_instance_valid(art):_stamp_node(art,origin,axis,reach,false)

func _stamp_node(obj:Node2D,origin:Vector2,axis:Vector2,reach:float,direct:bool)->void:
	var art_list:Array=[]
	var rig:=obj.get_node_or_null("VisualRoot/BodyParts")
	if rig and rig.is_configured():
		for key in rig.ORDER:art_list.append(rig.get_part(key))
	else:
		var pending:=[obj]
		var count:=0
		while not pending.is_empty() and count<38:
			var child:Node=pending.pop_back()
			count+=1
			if child is Sprite2D or child is AnimatedSprite2D:
				if not "shadow" in String(child.name).to_lower():art_list.append(child)
			elif child is Node2D and not child is CollisionShape2D:
				for sub in child.get_children():
					if sub is Node2D and not sub is CollisionObject2D:pending.append(sub)
	var hits:=0
	for art in art_list:
		if not art or not art.is_visible_in_tree():continue
		var tex:=PrintLayer.texture_of(art)
		if not tex:continue
		var rect:=PrintLayer.bounds(art,tex)
		var center:Vector2=art.to_global(rect.get_center())
		var along:=clampf((center-origin).dot(axis),0.,reach)
		var ray:=origin+axis*along
		var nearest:Vector2=art.to_local(ray).clamp(rect.position,rect.end)
		var contact:Vector2=art.to_global(nearest)
		var width:float=(9. if direct else 2.5)+along*.38
		if contact.distance_to(ray)>width:continue
		if direct and contact.distance_to(origin)>(22. if intense_splat else 12.):continue
		var point:=contact.lerp(center,.32) if rig else contact
		var radius:float=(4.6 if intense_splat else 2.8)*randf_range(.66,1.14)
		PrintLayer.place(art,point+axis.orthogonal()*randf_range(-1.,1.),axis,radius)
		hits+=1
		if hits>=(5 if direct else 3):break

func _init_particles() -> void:
	particles.clear()
	var base_angle := splat_direction.angle() if splat_direction != Vector2.ZERO else randf() * TAU

	if intense_splat:
		var count:=randi_range(2,7)
		var spread:=randf_range(.27,.86)
		var skew:=randf_range(-.24,.24)
		for j in count:
			var angle:=skew+spread*(2.*(j+randf_range(.08,.92))/count-1.)
			_jets.append(angle)
	var cone:=randf_range(.33,1.04)
	var bias:=randf_range(-.24,.24)
	var cluster:=randf_range(.2,.82)
	for i in mini(particle_count,6 if intense_splat else 3):
		var angle: float
		if splat_direction != Vector2.ZERO:
			angle=base_angle+bias+randf_range(-cone,cone)
			if not _jets.is_empty() and randf()<cluster:
				angle=base_angle+_jets[randi()%_jets.size()]+randf_range(-.115,.115)

		else:
			angle = randf() * TAU

		var spd := randf_range(min_speed, max_speed)
		var vel := Vector2.from_angle(angle) * spd
		if intense_splat and i%8==0:vel*=-.23
		var size := randf_range(1.4, 3.1) if intense_splat else randf_range(.9, 2.)
		var p_life := randf_range(lifetime * 0.55, lifetime)

		particles.append({
			"stretch":randf_range(.52,1.85),
			"pos": origin_offset,
			"start_vel":vel,
			"vel": vel,
			"size": size,
			"lifetime": p_life,
			"age": 0.0,
			"alpha": 1.0
		})


func _process(delta:float)->void:
	var started:=PERF_HOTSPOT.begin()
	_perf_original__process(delta)
	PERF_HOTSPOT.finish("splat_process",started)

func _perf_original__process(delta: float) -> void:
	elapsed += delta
	var all_dead := true

	for p in particles:
		p.age += delta
		if p.age < p.lifetime:
			all_dead = false
			var u:float=p.age/p.lifetime
			var start:Vector2=p.start_vel
			var ground:=floor_point-global_position
			var lift:=9. if intense_splat else 4.
			p.pos=origin_offset.lerp(ground,u*u)+start*p.lifetime*u*(1.-.55*u)+Vector2.UP*4.*lift*u*(1.-u)
			p.vel=start*(1.-1.1*u)+((ground-origin_offset)*2.*u+Vector2.DOWN*4.*lift*(2.*u-1.))/p.lifetime
			p.alpha=1.-.55*u
		else:
			if p.alpha>0. and leave_decal:_land(p)
			p.alpha = 0.0

	var vp:=get_viewport()
	var cam:=vp.get_camera_2d() if vp else null
	visible=not is_instance_valid(cam) or vp.get_visible_rect().grow(180.).has_point(get_global_transform_with_canvas().origin)
	if visible:queue_redraw()

	if all_dead or elapsed >= lifetime:
		queue_free()


func _draw()->void:
	var started:=PERF_HOTSPOT.begin()
	_perf_original__draw()
	PERF_HOTSPOT.finish("splat_draw",started)

func _perf_original__draw() -> void:
	for p in particles:
		if p.alpha > 0.01:
			var c := blood_color
			c.a *= p.alpha
			var len:float=float(p.size)*(.31+.30*p.alpha)
			if p.stretch<.86:len*=.52
			var d:Vector2=Vector2(p.vel).normalized() if Vector2(p.vel).length_squared()>.01 else Vector2.RIGHT
			var side:=d.orthogonal()
			var v:Vector2=p.pos
			if intense_splat and p.alpha>.48:
				draw_line(v-d*len*2.35,v,Color(.32,.021,.017,c.a),len*.54)
				draw_circle(v+side*len*.21,len*.27,Color(.99,.33,.16,c.a))
			var edge:=side*len*.66
			var nose:Vector2=d*len*.58*p.stretch
			_poly6[0]=v-nose*3.
			_poly6[1]=v-edge
			_poly6[2]=v+nose-edge*.6
			_poly6[3]=v+nose*1.4
			_poly6[4]=v+nose*.62+edge
			_poly6[5]=v+edge
			draw_colored_polygon(_poly6,Color(.19,.048,.036,c.a))
			_poly4[0]=v-nose*2.
			_poly4[1]=v-edge*.71
			_poly4[2]=v+nose
			_poly4[3]=v+edge*.69
			draw_colored_polygon(_poly4,Color(.65,.105,.067,c.a))
			if len>2.:draw_line(v+edge*.28,v+edge*.28+nose*.65,Color(.97,.51,.29,c.a),.38)


func _land(p:Dictionary)->void:
	var landing:Vector2=floor_point+p.start_vel*p.lifetime*.45
	if _landed>=(10 if intense_splat else 4) or p.size<2.8:return
	_landed+=1
	var parent:=get_parent()
	if not is_instance_valid(parent) or parent.is_queued_for_deletion():return
	var batch=parent.get_node_or_null("BloodGroundMarks")
	if not is_instance_valid(batch):
		batch=GroundMarks.new()
		batch.name="BloodGroundMarks"
		parent.add_child(batch)
	batch.add_mark(landing,float(p.size)*.56,Color("631513cd"))
