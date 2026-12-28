class_name BloodPoolEffect
extends Node2D

const LIMIT:=16
const RETIRING_LIMIT:=4
const BUDGET_FADE_SECONDS:=.36
const SIM_STEPS:=32
# Below the far shoe (-5), above the painted terrain (-8/-10).
const GROUND_Z:=-6
const VOLUME_SCALE:=.62

@export var max_radius: float = 22.0
@export var grow_duration: float = 2.6
@export var persist_duration: float = 14.0
@export var fade_duration: float = 4.0
@export var blood_color: Color = Color(1.0, 1.0, 1.0, 0.9)

var current_radius: float = 2.0
var fed_by_stream:=false

var release_delay:=0.
var elapsed:=0.
var is_fading:=false
var _budget_retiring:=false
const RELIEF:=preload("res://world/missions/surface_relief.gd")
const STEP:=3.
const NEIGHBORS:=[Vector2i.RIGHT,Vector2i.LEFT,Vector2i.UP,Vector2i.DOWN,Vector2i(1,1),Vector2i(-1,1),Vector2i(1,-1),Vector2i(-1,-1)]
var _surface:ShaderMaterial
var _flow_map:Image
var _flow_tex:ImageTexture
var _flux:Dictionary[Vector2i,Vector2]={}
var _velocity:Dictionary[Vector2i,Vector2]={}
var _room:Node
var _layer:Sprite2D
var _image:Image
var _tex:ImageTexture
var _leader:BloodPoolEffect
var _sources:Array[BloodPoolEffect]=[]
var _depth:Dictionary[Vector2i,float]={}
var _retired_layers:Array[Sprite2D]=[]
var _stain:Dictionary[Vector2i,float]={}
var _heights:Dictionary[Vector2i,float]={}
var _bounds:=Rect2i()
var _fresh:Array[Vector2i]=[]
var _ticks:=0
var _steps_left:=SIM_STEPS
var _clock:=0.
var _upload_elapsed:=0.
var _upload_interval:=.06
var _upload_phase:=0.
var _dirty:=false
var _last_blend:=-1.
var _fade:Tween
# Two visual samples per cell, keyed in world space so resizing and
# joining pools never shift the colour history.
var _goal:Dictionary[Vector2i,Vector2]={}

func _ready()->void:
	top_level=true
	z_as_relative=false
	z_index=GROUND_Z
	physics_interpolation_mode=Node.PHYSICS_INTERPOLATION_MODE_OFF
	if not _claim_budget():
		# No new allocation or abruptly erased field when the fade reserve
		# is full. This is a purely decorative effect, not actor damage.
		_budget_retiring=true
		set_process(false)
		queue_free()
		return
	_sources.append(self)
	add_to_group("spreading_pools")
	# Stable phase spreads texture uploads across frames under crowd load.
	_upload_phase=float(absi(get_instance_id())%13)/13.0*.10
	_room=get_tree().get_first_node_in_group("footstep_surface_provider")
	_layer=Sprite2D.new()
	# Texture growth changes its local origin in whole cells. The transform
	# and texture must reach the renderer in the same frame.
	_layer.physics_interpolation_mode=Node.PHYSICS_INTERPOLATION_MODE_OFF
	if not _surface:
		_surface=ShaderMaterial.new()
		_surface.shader=preload("res://effects/blood_surface.gdshader")
	_layer.material=_surface
	_layer.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR
	_layer.scale=Vector2.ONE*STEP
	_layer.centered=false
	add_child(_layer)
	modulate=blood_color

func _claim_budget()->bool:
	var count:=0
	var oldest:BloodPoolEffect
	var settled:BloodPoolEffect
	var invisible:BloodPoolEffect
	for candidate in get_tree().get_nodes_in_group("spreading_pools"):
		var pool:=candidate as BloodPoolEffect
		if not is_instance_valid(pool) or pool.is_queued_for_deletion():continue
		count+=1
		if oldest==null:oldest=pool
		if settled==null and not pool.is_processing():settled=pool
		if invisible==null and pool._tex==null and pool._retired_layers.is_empty():invisible=pool
	if count<LIMIT:return true
	# Prefer a never-presented visual (nothing to blink), then a settled
	# pool, then the oldest still flowing pool.
	if is_instance_valid(invisible):
		invisible.remove_from_group("spreading_pools")
		invisible.set_process(false)
		invisible.queue_free()
		return true
	if get_tree().get_node_count_in_group("budget_fading_blood_pools")>=RETIRING_LIMIT:return false
	var victim:=settled if is_instance_valid(settled) else oldest
	if not is_instance_valid(victim):return false
	victim._retire_for_budget()
	return true

func _retire_for_budget()->void:
	if _budget_retiring:return
	_budget_retiring=true
	is_fading=true
	remove_from_group("spreading_pools")
	add_to_group("budget_fading_blood_pools")
	set_process(false)
	if _fade:_fade.kill()
	# Keep the already uploaded snapshot; release the large CPU-side
	# liquid grids and stop flow shader animation during its short fade.
	if is_instance_valid(_layer):_layer.set_instance_shader_parameter("moving_surface",false)
	for layer in _retired_layers:
		if is_instance_valid(layer):layer.set_instance_shader_parameter("moving_surface",false)
	_depth.clear();_stain.clear();_heights.clear();_fresh.clear()
	_goal.clear();_flux.clear();_velocity.clear()
	_image=null;_flow_map=null
	_fade=create_tween()
	_fade.tween_property(self,"modulate:a",0.,BUDGET_FADE_SECONDS)
	_fade.tween_callback(queue_free)

func can_receive_deposit()->bool:
	if _budget_retiring or is_queued_for_deletion():return false
	if is_instance_valid(_leader):return _leader.can_receive_deposit()
	return true

func _exit_tree()->void:
	for source in _sources:
		if source!=self and is_instance_valid(source) and not source.is_queued_for_deletion():
			source.queue_free()

func _height(cell:Vector2i)->float:
	if _heights.has(cell):return _heights[cell]
	var p:=Vector2(cell)*STEP
	var h:=RELIEF.height(p)*1.25
	if is_instance_valid(_room):
		if _room.has_method("elevation_at"):h+=_room.elevation_at(p)*36.
		if _room.has_method("is_ground_mark_surface") and not _room.is_ground_mark_surface(p,0.):h=10000.
	_heights[cell]=h
	return h

func deposit(world:Vector2,amount:float)->void:
	if amount<=0. or not can_receive_deposit():return
	if is_instance_valid(_leader):
		_leader.deposit(world,amount)
		return
	var cell:=Vector2i((world/STEP).round())
	if _height(cell)>=9000.:return
	_add(cell,amount)
	_wake()

func _wake()->void:
	if _fade:
		_fade.kill()
		_fade=null
		is_fading=false
		modulate=blood_color
	_steps_left=maxi(24,_steps_left)
	if not is_processing() and is_instance_valid(_layer):_layer.set_instance_shader_parameter("moving_surface",true)
	set_process(true)

func _add(cell:Vector2i,amount:float)->void:
	if not _depth.has(cell):
		_fresh.append(cell)
		var tile:=Rect2i(cell,Vector2i.ONE)
		_bounds=tile if not _bounds.has_area() else _bounds.merge(tile)
	_depth[cell]=_depth.get(cell,0.)+amount
	_stain[cell]=maxf(_stain.get(cell,0.),_depth[cell])
	_dirty=true

# Test only newly wetted cells. Adjacent edges touch, a dry gap does not.
func _join_neighbors()->void:
	if _fresh.is_empty():return
	for other in get_tree().get_nodes_in_group("spreading_pools"):
		if other==self or other.is_queued_for_deletion() or other.get_parent()!=get_parent():continue
		if not _bounds.grow(1).intersects(other._bounds):continue
		for cell in _fresh:
			if not other._bounds.grow(1).has_point(cell):continue
			var contact:bool=other._depth.has(cell)
			for j in 4:
				if other._depth.has(cell+NEIGHBORS[j]):contact=true
			if contact:
				_absorb(other)
				break
	_fresh.clear()

func _absorb(other:BloodPoolEffect)->void:
	for cell:Vector2i in other._depth:
		_depth[cell]=_depth.get(cell,0.)+other._depth[cell]
		_stain[cell]=maxf(_depth[cell],maxf(_stain.get(cell,0.),other._stain[cell]))
	_bounds=_bounds.merge(other._bounds)
	_heights.merge(other._heights)
	_goal.merge(other._goal)
	_velocity.merge(other._velocity)
	_flux.merge(other._flux)
	other._flux.clear()
	other._velocity.clear()
	other._flow_map=null
	other._flow_tex=null
	other._surface=null
	other._goal.clear()
	for source in other._sources:
		source._leader=self
		_sources.append(source)
	other._sources.clear()
	other.remove_from_group("spreading_pools")
	other.set_process(false)
	if other._fade:other._fade.kill()
	# Do not erase the old field before a new texture actually covers it.
	# Preserve its world transform (also if the leader is offscreen).
	for layer in other._retired_layers:
		if is_instance_valid(layer):
			layer.reparent(self,true)
			_retired_layers.append(layer)
	other._retired_layers.clear()
	if is_instance_valid(other._layer):
		if other._layer.texture:
			other._layer.reparent(self,true)
			_retired_layers.append(other._layer)
		else:other._layer.queue_free()
	other._depth.clear()
	other._stain.clear()
	other._heights.clear()
	other._fresh.clear()
	other._image=null
	other._tex=null
	_dirty=true
	_wake()

func _step()->void:
	for cell:Vector2i in _depth.keys():
		if _depth[cell]<.055:continue
		var level:=_height(cell)+_depth[cell]
		var best:=cell
		var drop:=.018
		for j in 8:
			var dest:Vector2i=cell+NEIGHBORS[j]
			var slope:=level-_height(dest)-float(_depth.get(dest,.09))
			if j>=4:slope*=.707
			if slope>drop:
				best=dest
				drop=slope
		if best==cell:continue
		var amount:=minf(_depth[cell]-.052,drop*.46)
		var movement:=Vector2(best-cell)*amount
		_flux[cell]=_flux.get(cell,Vector2.ZERO)+movement
		_flux[best]=_flux.get(best,Vector2.ZERO)+movement
		_depth[cell]-=amount
		_add(best,amount)
	_steps_left-=1

func _render()->void:
	if _depth.is_empty() or not _dirty:return
	_dirty=false
	_upload_elapsed=0.
	var size:=_bounds.size+Vector2i(4,4)
	var resize:=not _image or _image.get_size()!=size
	if resize:
		_image=Image.create(size.x,size.y,false,Image.FORMAT_RGBA8)
		_image.fill(Color(0.,0.,0.,0.))
		_flow_map=Image.create(size.x,size.y,false,Image.FORMAT_RGBA8)
		_flow_map.fill(Color(.5,.5,.5,.5))
	var start:=_bounds.position-Vector2i(2,2)
	_layer.set_instance_shader_parameter("grid_origin",Vector2(start))
	_layer.global_position=(Vector2(start)-Vector2(.5,.5))*STEP
	for cell:Vector2i in _depth:
		# RG = previous depth and coverage, BA = next depth and coverage.
		var depth:=_depth[cell]
		var density:=depth/(depth+.32)
		var wet:=minf(1.,depth*2.)
		var edge:=clampf(_stain[cell]*9.,0.,1.)
		var prev:Vector2=_goal.get(cell,Vector2.ZERO)
		var target:=Vector2(density,edge*(.68+.32*wet))
		var next:=prev.lerp(target,.42) if _steps_left>0 else target
		_goal[cell]=next
		# Average incoming and outgoing transport, damping alternating cell exchanges.
		var old:Vector2=_velocity.get(cell,Vector2.ZERO)
		var flux:Vector2=_flux.get(cell,Vector2.ZERO)
		var motion:=old.lerp((flux/maxf(.16,depth)).limit_length(),.24)
		motion*=smoothstep(0.,10.,float(_steps_left))
		_velocity[cell]=motion
		_flow_map.set_pixelv(cell-start,Color(.5+.5*old.x,.5+.5*old.y,.5+.5*motion.x,.5+.5*motion.y))
		_image.set_pixelv(cell-start,Color(prev.x,prev.y,next.x,next.y))
	_flux.clear()
	if resize:
		_flow_tex=ImageTexture.create_from_image(_flow_map)
		_surface.set_shader_parameter("flow_map",_flow_tex)
		_tex=ImageTexture.create_from_image(_image)
		_layer.texture=_tex
	else:
		_tex.update(_image)
		_flow_tex.update(_flow_map)
	current_radius=Vector2(_bounds.size).length()*STEP*.5
	# Both texture uploads are complete in this frame, then retire previous
	# canvases together. No frame with an empty patch during pool joins.
	for layer in _retired_layers:
		if is_instance_valid(layer):
			layer.hide()
			layer.queue_free()
	_retired_layers.clear()

func _apply_blend()->void:
	if not _tex:return
	var value:=minf(1.,_upload_elapsed/_upload_interval)
	if absf(value-_last_blend)>=.02 or (value==1. and _last_blend!=1.):
		_last_blend=value
		_layer.set_instance_shader_parameter("blend_step",value)

func _process(delta:float)->void:
	if release_delay>0.:
		release_delay-=delta
		return
	var pending:=false
	for source in _sources:
		if source._ticks>=64:continue
		source.elapsed+=delta
		var target:=mini(64,1+int(source.elapsed*64./maxf(.01,source.grow_duration)))
		if not source.fed_by_stream and source._ticks<14:
			var count:=mini(14,target)-source._ticks
			if count>0:deposit(source.global_position,count*VOLUME_SCALE*PI*pow(source.max_radius/STEP,2.)*.40/14.)
		source._ticks=target
		pending=pending or target<64
	# Retire completed automatic emitters after their volume has transferred.
	for j in range(_sources.size()-1,0,-1):
		var old:=_sources[j]
		if old._ticks>=64 and not old.fed_by_stream:
			_sources.remove_at(j)
			old.queue_free()
	_clock+=delta
	var interval:=maxf(.06,grow_duration/float(SIM_STEPS))
	_upload_elapsed+=delta
	var crowded:=get_tree().get_node_count_in_group("spreading_pools")>=8
	# CPU flow still takes precisely the old steps. Coalesce only two
	# visual texture uploads at a time; the shader interpolates between them.
	_upload_interval=maxf(interval,.20)+_upload_phase if crowded else interval
	if _clock<interval:
		_apply_blend()
		return
	for n in mini(2,int(_clock/interval)):
		_clock-=interval
		if _steps_left>0:_step()
	_join_neighbors()
	if _dirty:
		var vp:=get_viewport() if is_inside_tree() else null
		var cam:=vp.get_camera_2d() if vp else null
		var world_rect:=Rect2(Vector2(_bounds.position)*STEP,Vector2(_bounds.size)*STEP).grow(STEP*4.)
		var canvas_rect:Rect2=get_canvas_transform()*world_rect
		var cam_near:=not is_instance_valid(cam) or vp.get_visible_rect().grow(200.).intersects(canvas_rect)
		# Let the renderer cull the actual mesh; never hide a merged field
		# merely because its original source point left the camera.
		var limit:=_upload_interval
		if cam_near and (_tex==null or _upload_elapsed>=limit):
			_render()
	_apply_blend()
	if _steps_left<=0 and not pending:
		if _dirty:_render()
		_layer.show() # renderer handles settled world-space viewport culling
		_layer.set_instance_shader_parameter("blend_step",1.)
		_last_blend=1.
		_layer.set_instance_shader_parameter("moving_surface",false)
		set_process(false)
		_fade=create_tween()
		_fade.tween_interval(persist_duration)
		_fade.tween_callback(func():is_fading=true)
		_fade.tween_property(self,"modulate:a",0.,fade_duration)
		_fade.tween_callback(queue_free)
