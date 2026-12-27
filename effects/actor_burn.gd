extends Node2D
## Tree fire scaled to the torso. No ground scorch, vegetation or damage ticks.
const FLAME := preload("res://effects/stylized_flame.gdshader")
const SMOKE := preload("res://effects/volumetric_smoke.gdshader")
const REDRAW_INTERVAL := 1.0 / 15.0
const MAX_DRAW_DIST_SQ := 750.0 * 750.0
const MAX_FULL_BURNS := 8
const ACTIVE_BURNS_GROUP := "active_actor_burns"
static var _cam_cache_frame: int = -1
static var _cached_cam_valid: bool = false
static var _cached_cam_pos: Vector2 = Vector2.ZERO
var replica_left := 0.
var age := 0.
var seed_offset := 0.
var _redraw_timer := 0.
var _origin:=""
var _arrival:Dictionary={}
var _anchors:Array[Sprite2D]=[]
var _jets:Array[ColorRect]=[]
var _fire: ShaderMaterial
var _smoke: ShaderMaterial
var _cloth: Array[Sprite2D]=[]
var _preview: Sprite2D

func _overlay(parent:Node2D, sleeve:bool, flat:bool) -> Sprite2D:
	var overlay:=Sprite2D.new()
	var mat:=ShaderMaterial.new()
	mat.shader=preload("res://effects/cloth_burn.gdshader")
	mat.set_shader_parameter("full_frame",flat)
	mat.set_shader_parameter("sleeve",sleeve)
	mat.set_shader_parameter("seed",seed_offset+_cloth.size()*1.7)
	overlay.material=mat
	overlay.centered=flat
	parent.add_child(overlay)
	_cloth.append(overlay)
	return overlay

func _sync_texture(layer:Sprite2D, tex:Texture2D) -> void:
	if layer.texture==tex:return
	layer.texture=tex
	var uv:=Vector4(0,0,1,1)
	if tex is AtlasTexture:
		var region:Rect2=tex.region
		var dims:Vector2=tex.atlas.get_size()
		uv=Vector4(region.position.x/dims.x,region.position.y/dims.y,region.size.x/dims.x,region.size.y/dims.y)
	(layer.material as ShaderMaterial).set_shader_parameter("region",uv)

func preview_frame(tex:Texture2D, height:float) -> void:
	if not _preview:_preview=_overlay(self,false,true)
	_sync_texture(_preview,tex)
	_preview.scale=Vector2.ONE*height/tex.get_size().x
	_preview.position=Vector2(-6,4-height*.31)

func _exit_tree() -> void:
	for layer in _cloth:
		if is_instance_valid(layer) and layer!=_preview:layer.queue_free()


static func attach(actor:Node2D, replica_duration:=0.,origin:="") -> void:
	var fire = actor.get_node_or_null("ActorBurn")
	if not fire:
		fire=new()
		fire._origin=origin
		fire.name="ActorBurn"
		fire.z_index=2
		fire.seed_offset=float(actor.get_instance_id()%97)*.37
		actor.add_child(fire)
	fire.replica_left=replica_duration

func _layer(shader:Shader, dims:Vector2, base_y:float, shift:=0.) -> ShaderMaterial:
	var rect:=ColorRect.new()
	rect.mouse_filter=Control.MOUSE_FILTER_IGNORE
	rect.size=dims
	rect.position=Vector2(shift-dims.x*.5,base_y-dims.y)
	var mat:=ShaderMaterial.new()
	mat.shader=shader
	rect.material=mat
	add_child(rect)
	return mat

func _ready() -> void:
	set_physics_process(false)
	add_to_group(ACTIVE_BURNS_GROUP)
	var active_count := get_tree().get_nodes_in_group(ACTIVE_BURNS_GROUP).size()
	_redraw_timer = float(absi(get_instance_id()) % 17) / 17.0 * REDRAW_INTERVAL
	if get_parent().get("monster_id")=="queen":scale=Vector2.ONE*2.2
	_smoke=_layer(SMOKE,Vector2(25,41),-14.)
	_smoke.set_shader_parameter("smoke_seed",seed_offset)
	_smoke.set_shader_parameter("warm_glow",.75)
	_fire=_layer(FLAME,Vector2(19,23),-10.,4. if sin(seed_offset)>0 else -5.)
	_fire.set_shader_parameter("fire_seed",seed_offset)
	_fire.set_shader_parameter("aspect_shape",.89)
	_fire.set_shader_parameter("turbulence",1.14)
	_fire.set_shader_parameter("asymmetry",sin(seed_offset)*.16)
	var rig:=get_parent().get_node_or_null("VisualRoot/BodyParts")
	if rig and rig.is_configured():
		if not rig.ORDER.has(_origin):_origin="shin_left" if sin(seed_offset)>0. else "shin_right"
		_arrival[_origin]=0.
		var pending:=[_origin]
		while not pending.is_empty():
			var key:String=pending.pop_front()
			for next in rig.ORDER:
				if _arrival.has(next):continue
				if rig.PARENTS[next]==key or rig.PARENTS[key]==next:
					_arrival[next]=_arrival[key]+.23
					pending.append(next)
		var crowded := active_count > MAX_FULL_BURNS
		var sources := ["torso"] if crowded else [_origin,"torso","upper_arm_left","thigh_right"]
		for key in sources:
			var art:Sprite2D=rig.get_part(key)
			if not art or art in _anchors:continue
			_anchors.append(art)
			var layer:=_overlay(art,key!="torso",false)
			layer.set_meta("delay",_arrival[key])
			if not crowded:
				var jet:=_layer(FLAME,Vector2(15,21) if key=="torso" else Vector2(10,14),0.)
				jet.set_shader_parameter("fire_seed",seed_offset+_jets.size()*1.7)
				_jets.append(get_child(-1) as ColorRect)
	show_moment(0.)

func _process(delta:float) -> void:
	var actor=get_parent()
	replica_left=maxf(0.,replica_left-delta)
	if actor.is_dead or (replica_left<=0. and not actor.is_burning()):
		name="ExpiredBurn"
		queue_free()
		return
	show_moment(age+delta, delta)

func show_moment(t:float, delta:float=-1.) -> void:
	age=t
	if t<0.:
		visible=false
		return
	if delta >= 0.:
		var frame := Engine.get_process_frames() if is_inside_tree() else -1
		if frame >= 0 and frame != _cam_cache_frame:
			_cam_cache_frame = frame
			var cam := get_viewport().get_camera_2d()
			_cached_cam_valid = is_instance_valid(cam)
			_cached_cam_pos = cam.global_position if _cached_cam_valid else Vector2.ZERO
		if _cached_cam_valid and global_position.distance_squared_to(_cached_cam_pos) > MAX_DRAW_DIST_SQ:
			visible=false
			return
		visible=true
		_redraw_timer -= delta
		if _redraw_timer > 0.:
			return
		_redraw_timer = REDRAW_INTERVAL
	else:
		visible=true
	for layer in _cloth:
		if layer!=_preview:
			var art:=layer.get_parent() as Sprite2D
			_sync_texture(layer,art.texture)
			layer.offset=art.offset
		(layer.material as ShaderMaterial).set_shader_parameter("age",maxf(0.,age-float(layer.get_meta("delay",0.))))
	var wind:=.12+.09*sin(t*2.+seed_offset)
	var smoke_base:=Vector2.ZERO
	var weight:=0.
	for i in _jets.size():
		var jet:=_jets[i]
		var art:=_anchors[i]
		var local_age:=t-float(_cloth[i].get_meta("delay"))
		jet.visible=local_age>=0. and art.is_visible_in_tree() and art.texture!=null
		if not jet.visible:continue
		var point:=to_local(art.to_global(art.get_rect().get_center()))
		jet.position=point-jet.size*Vector2(.5,.83)
		var power:=smoothstep(0.,.26,local_age)*(.81 if i==0 else .65)
		var mat:=jet.material as ShaderMaterial
		mat.set_shader_parameter("flame_time",local_age)
		mat.set_shader_parameter("flame_intensity",power)
		mat.set_shader_parameter("wind_lean",wind)
		smoke_base+=point*power
		weight+=power
	if not _jets.is_empty():
		(get_child(0) as ColorRect).position=smoke_base/maxf(.001,weight)-Vector2(12.5,41.)
		(get_child(1) as ColorRect).hide()
	_fire.set_shader_parameter("flame_time",t)
	_fire.set_shader_parameter("flame_intensity",.82*smoothstep(0.,.18,t))
	_fire.set_shader_parameter("wind_lean",wind)
	_smoke.set_shader_parameter("smoke_time",t)
	_smoke.set_shader_parameter("smoke_density",.43*smoothstep(0.,.4,t))
	_smoke.set_shader_parameter("wind_lean",wind)
	if _jets.is_empty() and is_visible_in_tree():
		queue_redraw()

func _draw() -> void:
	if not _jets.is_empty():return
	for i in 2:
		var u:=fposmod(age*.97+i*.38+seed_offset,1.)
		var p:=Vector2(sin(age*4.+i*2.)*5.+u*4.,-14.-u*21.)
		var alpha:float=sin(PI*u)*smoothstep(0.,.25,age)
		draw_circle(p,1.6,Color(1.,.34,.06,alpha*.3))
		draw_circle(p,.78,Color(1.,.8,.24,alpha))
