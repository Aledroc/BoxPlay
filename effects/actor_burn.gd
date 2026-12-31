extends Node2D
## Tree fire scaled to the torso. No ground scorch, vegetation or damage ticks.
const FLAME := preload("res://effects/stylized_flame.gdshader")
const SMOKE := preload("res://effects/volumetric_smoke.gdshader")
const REDRAW_INTERVAL := 1.0 / 15.0
const CROWD_FLAME:=preload("res://effects/crowd_actor_flame.gdshader")
const PRESENTATION_MARGIN:=70.0
const BUDGET_INTERVAL_MS:=220
const MAX_FULL_BURNS := 8
const ACTIVE_BURNS_GROUP := "active_actor_burns"
static var _cam_cache_frame: int = -1
static var _cached_cam_valid: bool = false
static var _cached_cam_pos: Vector2 = Vector2.ZERO
static var _cached_view_rect:Rect2
static var _cached_view_id:int=-1
static var _budget_view_id:int=-1
static var _budget_until:int=0
static var _selected:Dictionary={}
static var _crowd_mat:ShaderMaterial
static var _shared_field_view:SubViewport
static var _shared_field_started:=false
static var _shared_field_frame:=-1
static var _shared_field_required:=false
var _cheap:ColorRect
var _fire_rect:ColorRect
var _smoke_rect:ColorRect
var _full_active:=false
var _demoted_at:=0
var _preview_mode:=false
var _cheap_warmed:=false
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

# Every cheap flame samples one common animated 336x58 field. Eight
# phase buckets keep the crowd varied; the existing per-actor ColorRect
# remains for exact y-sort, physics interpolation and individual fade.
# No extra per-actor transform or physics loop.
static func _touch_field_frame()->void:
	var frame:=Engine.get_process_frames()
	if frame==_shared_field_frame:return
	_shared_field_frame=frame
	_shared_field_required=false
	_update_shared_field_mode.call_deferred()

static func _update_shared_field_mode()->void:
	if not is_instance_valid(_shared_field_view):return
	var mode:=SubViewport.UPDATE_ALWAYS if _shared_field_required else SubViewport.UPDATE_DISABLED
	if _shared_field_view.render_target_update_mode!=mode:_shared_field_view.render_target_update_mode=mode

static func _request_shared_field(context:Node)->void:
	_shared_field_required=true
	if _shared_field_started or DisplayServer.get_name()=="headless" or not context.is_inside_tree():return
	_shared_field_started=true
	_create_shared_field.call_deferred(context.get_tree())

static func _create_shared_field(tree:SceneTree)->void:
	if not is_instance_valid(tree) or not is_instance_valid(tree.root):return
	var view:=SubViewport.new()
	view.name="SharedCrowdFlameField"
	view.size=Vector2i(336,58)
	view.disable_3d=true
	view.transparent_bg=true
	view.world_2d=World2D.new()
	view.render_target_update_mode=SubViewport.UPDATE_DISABLED
	tree.root.add_child(view)
	_shared_field_view=view
	var source:=ColorRect.new();source.size=Vector2(view.size)
	source.mouse_filter=Control.MOUSE_FILTER_IGNORE
	var mat:=ShaderMaterial.new();mat.shader=preload("res://effects/shared_flame_field.gdshader")
	source.material=mat;view.add_child(source)
	view.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	await RenderingServer.frame_post_draw
	if not is_instance_valid(view):return
	_crowd_mat.set_shader_parameter("flame_field",view.get_texture())
	_crowd_mat.set_shader_parameter("field_ready",true)
	print("SHARED_FLAME_FIELD_READY size=",view.size)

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
	if not _preview_mode and is_instance_valid(_shared_field_view) and is_inside_tree() and get_tree().get_node_count_in_group(ACTIVE_BURNS_GROUP)<=1:
		_shared_field_view.render_target_update_mode=SubViewport.UPDATE_DISABLED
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
	_preview_mode=not get_parent() is CreatureBase
	if not _preview_mode:add_to_group(ACTIVE_BURNS_GROUP)
	_redraw_timer=float(absi(get_instance_id())%17)/17.0*REDRAW_INTERVAL
	if not _preview_mode and get_parent().get("monster_id")=="queen":scale=Vector2.ONE*2.2
	if _preview_mode:
		_create_full()
		show_moment(0.)
		return
	if not _crowd_mat:
		_crowd_mat=ShaderMaterial.new();_crowd_mat.shader=CROWD_FLAME
	_cheap=ColorRect.new();_cheap.mouse_filter=Control.MOUSE_FILTER_IGNORE
	_cheap.size=Vector2(29,47);_cheap.position=Vector2(-14.5,-56.)
	if get_parent().get("monster_id")=="sov_dog":
		_cheap.size=Vector2(57,36);_cheap.position=Vector2(-28.5,-40.)
	_cheap.material=_crowd_mat;add_child(_cheap)
	_cheap.set_instance_shader_parameter("fire_seed",seed_offset)
	_cheap.set_instance_shader_parameter("strength",0.)

func _create_full()->void:
	if is_instance_valid(_fire_rect):return
	_smoke=_layer(SMOKE,Vector2(25,41),-14.)
	_smoke_rect=get_child(-1) as ColorRect
	_smoke.set_shader_parameter("smoke_seed",seed_offset)
	_smoke.set_shader_parameter("warm_glow",.75)
	var dog:bool=get_parent() is CreatureBase and get_parent().get("monster_id")=="sov_dog"
	_fire=_layer(FLAME,Vector2(46,27) if dog else Vector2(19,23),-3. if dog else -10.,0. if dog else (4. if sin(seed_offset)>0 else -5.))
	_fire_rect=get_child(-1) as ColorRect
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
		for key in [_origin,"torso","upper_arm_left","thigh_right"]:
			var art:Sprite2D=rig.get_part(key)
			if not art or art in _anchors:continue
			_anchors.append(art)
			var layer:=_overlay(art,key!="torso",false)
			layer.set_meta("delay",_arrival[key])
			var jet:=_layer(FLAME,Vector2(15,21) if key=="torso" else Vector2(10,14),0.)
			jet.set_shader_parameter("fire_seed",seed_offset+_jets.size()*1.7)
			_jets.append(get_child(-1) as ColorRect)
	_full_active=true

func _set_full(on:bool)->void:
	if not on and not is_instance_valid(_fire_rect):return
	if on:
		_create_full()
		_full_active=true
		_smoke_rect.show();_fire_rect.show()
		for cloth in _cloth:
			if is_instance_valid(cloth):cloth.show()
		return
	if _full_active:
		_full_active=false;_demoted_at=Time.get_ticks_msec();queue_redraw()
	if is_instance_valid(_fire_rect):_fire_rect.hide();_smoke_rect.hide()
	for jet in _jets:
		if is_instance_valid(jet):jet.hide()
	for cloth in _cloth:
		if is_instance_valid(cloth):cloth.hide()
	# Off-body cloth parents require explicit visibility. Free demoted
	# expensive resources after a short grace period to avoid churn.
	if is_instance_valid(_fire_rect) and Time.get_ticks_msec()-_demoted_at>1000:
		_fire_rect.queue_free();_smoke_rect.queue_free()
		_fire_rect=null;_smoke_rect=null;_fire=null;_smoke=null
		for jet in _jets:jet.queue_free()
		for cloth in _cloth:cloth.queue_free()
		_jets.clear();_cloth.clear();_anchors.clear();_arrival.clear()

func _refresh_camera()->void:
	var frame:=Engine.get_process_frames()
	var vp:=get_viewport()
	var vid:=vp.get_instance_id()
	if frame==_cam_cache_frame and vid==_cached_view_id:return
	_cam_cache_frame=frame;_cached_view_id=vid
	var cam:=vp.get_camera_2d()
	_cached_cam_valid=is_instance_valid(cam)
	_cached_cam_pos=cam.global_position if _cached_cam_valid else Vector2.ZERO
	_cached_view_rect=vp.get_visible_rect().grow(PRESENTATION_MARGIN)

func _is_on_camera()->bool:
	return not _cached_cam_valid or _cached_view_rect.has_point(get_global_transform_with_canvas().origin)

# Select the same nearest full-detail fires without sorting the entire crowd.
# In the rare case of an equal distance in the selected prefix, preserve
# the old sort's exact tie result rather than introducing a new tie rule.
func _nearest_full_burns(candidates:Array,center:Vector2,limit:int)->Array:
	if limit<=0:return []
	var nearest:Array=[]
	var distances:Array[float]=[]
	var tied:=false
	for fire in candidates:
		var distance:float=fire.global_position.distance_squared_to(center)
		if distances.size()==limit:
			if distance>distances.back():continue
			if distance==distances.back():
				tied=true
				continue
		var idx:=distances.size()
		while idx>0 and distance<distances[idx-1]:idx-=1
		if idx>0 and distance==distances[idx-1]:tied=true
		nearest.insert(idx,fire)
		distances.insert(idx,distance)
		if nearest.size()>limit:
			nearest.pop_back()
			distances.pop_back()
	if tied:
		candidates.sort_custom(func(a,b):return a.global_position.distance_squared_to(center)<b.global_position.distance_squared_to(center))
		return candidates.slice(0,mini(limit,candidates.size()))
	return nearest

func _select_full_budget()->void:
	var now:=Time.get_ticks_msec()
	if _budget_view_id==_cached_view_id and now<_budget_until:return
	_budget_view_id=_cached_view_id;_budget_until=now+BUDGET_INTERVAL_MS
	_selected.clear()
	var candidates:Array=[]
	for fire in get_tree().get_nodes_in_group(ACTIVE_BURNS_GROUP):
		if not is_instance_valid(fire) or fire.is_queued_for_deletion() or fire.get_viewport()!=get_viewport():continue
		if fire._is_on_camera() and not fire.get_parent().is_dead:
			candidates.append(fire)
	for fire in _nearest_full_burns(candidates,_cached_cam_pos,MAX_FULL_BURNS):_selected[fire.get_instance_id()]=true

func _process(delta:float) -> void:
	if not _preview_mode:_touch_field_frame()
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
	if delta>=0. and not _preview_mode:
		_refresh_camera()
		_select_full_budget()
		if not _is_on_camera():
			visible=false;_set_full(false)
			return
		visible=true
		var full:=_selected.has(get_instance_id())
		_cheap.visible=not full
		if not full:
			_request_shared_field(self)
			_set_full(false)
			if not _cheap_warmed:
				_cheap.set_instance_shader_parameter("strength",smoothstep(0.,.28,t))
				_cheap_warmed=t>=.28
			return
		if not _full_active:
			_set_full(true)
			_redraw_timer=0.
		_redraw_timer-=delta
		if _redraw_timer>0.:return
		_redraw_timer=REDRAW_INTERVAL
	else:
		visible=true
		if not _preview_mode:
			_create_full()
			_cheap.hide()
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
		_smoke_rect.position=smoke_base/maxf(.001,weight)-Vector2(12.5,41.)
		_fire_rect.hide()
	_fire.set_shader_parameter("flame_time",t)
	_fire.set_shader_parameter("flame_intensity",.82*smoothstep(0.,.18,t))
	_fire.set_shader_parameter("wind_lean",wind)
	_smoke.set_shader_parameter("smoke_time",t)
	_smoke.set_shader_parameter("smoke_density",.43*smoothstep(0.,.4,t))
	_smoke.set_shader_parameter("wind_lean",wind)
	if _jets.is_empty() and is_visible_in_tree():
		queue_redraw()

func _draw() -> void:
	if not _full_active or not _jets.is_empty():return
	for i in 2:
		var u:=fposmod(age*.97+i*.38+seed_offset,1.)
		var p:=Vector2(sin(age*4.+i*2.)*5.+u*4.,-14.-u*21.)
		var alpha:float=sin(PI*u)*smoothstep(0.,.25,age)
		draw_circle(p,1.6,Color(1.,.34,.06,alpha*.3))
		draw_circle(p,.78,Color(1.,.8,.24,alpha))
