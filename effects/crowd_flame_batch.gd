extends Node2D
# Common GPU flame cells; the detailed eight retain their native individual
# layering. Spatial bands preserve approximate y-sort in a crowd, cheap
# flames within a band are sorted by the actual physical anchor.
const BATCH_SHADER:=preload("res://effects/crowd_flame_batch.gdshader")
const BAND_HEIGHT:=64.
const MIN_BATCH:=32
const STRIDE:=12
var _fires:Array[Node2D]=[]
var _groups:Dictionary={}
var _used_groups:Array[int]=[]
var _candidates:Array[Node2D]=[]
var _bands:Dictionary={}
var _material:ShaderMaterial
var _field_view:SubViewport
var _field_ready:=false
var _mesh:QuadMesh
var visible_instances:=0

static func register_fire(fire:Node2D)->Node2D:
	var actor:=fire.get_parent()
	if not is_instance_valid(actor) or not actor.is_inside_tree() or DisplayServer.get_name()=="headless":return null
	var arena:=actor.get_parent() as Node2D
	if not is_instance_valid(arena):return null
	var manager:=arena.get_node_or_null("CrowdFlameBatch") as Node2D
	if not manager:
		manager=new()
		manager.name="CrowdFlameBatch"
		arena.add_child(manager)
	manager.register(fire)
	return manager

func _ready()->void:
	y_sort_enabled=true
	physics_interpolation_mode=Node.PHYSICS_INTERPOLATION_MODE_OFF
	process_priority=1000
	_material=ShaderMaterial.new()
	_material.shader=BATCH_SHADER
	_mesh=QuadMesh.new()
	_mesh.size=Vector2.ONE
	set_process(false)

func register(fire:Node2D)->void:
	if not _fires.has(fire):
		_fires.append(fire)
		fire.get_parent()._flame_batch_tracking=true
	set_process(true)

func unregister(fire:Node2D)->void:
	_fires.erase(fire)
	var actor=fire.get_parent()
	if is_instance_valid(actor):actor._flame_batch_tracking=false
	# Remaining fire state is published in the same display frame.
	if _fires.is_empty():
		for band in _bands.values():band.mm.visible_instance_count=0
		visible_instances=0
		if is_instance_valid(_field_view):_field_view.render_target_update_mode=SubViewport.UPDATE_DISABLED
		set_process(false)

func _eligible(fire:Node2D)->bool:
	if not is_instance_valid(fire) or fire.is_queued_for_deletion() or not fire.visible or fire._full_active or not is_instance_valid(fire._cheap):return false
	var actor=fire.get_parent()
	if not is_instance_valid(actor) or actor.is_dead or actor.z_index!=0 or bool(actor.get_meta("network_visual_puppet",false)):return false
	# Special movement that does not use a normal zombie physics tick
	# keeps its original individually interpolated canvas child.
	return actor._flame_previous_frame==Engine.get_physics_frames() or actor.velocity.length_squared()<.001

func _sort_y(a:Array,b:Array)->bool:
	return a[3]<b[3]

func _get_band(key:int,count:int)->Dictionary:
	var band:Dictionary=_bands.get(key,{})
	if band.is_empty():
		var node:=MultiMeshInstance2D.new()
		node.name="FlameBand_%d"%key
		node.material=_material
		node.z_as_relative=false
		node.z_index=2
		node.position=Vector2(0.,(float(key)+.99)*BAND_HEIGHT)
		node.physics_interpolation_mode=Node.PHYSICS_INTERPOLATION_MODE_OFF
		var mm:=MultiMesh.new()
		mm.transform_format=MultiMesh.TRANSFORM_2D
		mm.use_custom_data=true
		mm.mesh=_mesh
		node.multimesh=mm
		add_child(node)
		band={"node":node,"mm":mm,"capacity":0,"buffer":PackedFloat32Array()}
		_bands[key]=band
	if int(band.capacity)<count:
		var cap:=maxi(16,maxi(count,int(band.capacity)*2))
		band.capacity=cap
		band.mm.instance_count=cap
		var buffer:=PackedFloat32Array()
		buffer.resize(cap*STRIDE)
		band.buffer=buffer
	return band

# The field exists only while a crowded flame group needs it. Render eight
# native shapes once, not one shape per zombie. No large texture atlas.
func _ensure_field()->void:
	if is_instance_valid(_field_view):
		if _field_view.render_target_update_mode!=SubViewport.UPDATE_ALWAYS:_field_view.render_target_update_mode=SubViewport.UPDATE_ALWAYS
		return
	var view:=SubViewport.new()
	view.name="SharedFlameField"
	view.size=Vector2i(336,58)
	view.disable_3d=true
	view.transparent_bg=true
	view.world_2d=World2D.new()
	view.render_target_update_mode=SubViewport.UPDATE_DISABLED
	add_child(view)
	_field_view=view
	var source:=ColorRect.new();source.size=Vector2(view.size)
	source.mouse_filter=Control.MOUSE_FILTER_IGNORE
	var mat:=ShaderMaterial.new();mat.shader=preload("res://effects/shared_flame_field.gdshader")
	source.material=mat;view.add_child(source)
	view.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	await RenderingServer.frame_post_draw
	if not is_instance_valid(view):return
	_material.set_shader_parameter("flame_field",view.get_texture())
	_field_ready=true
	print("SHARED_FLAME_FIELD_READY size=",view.size)

func _process(_delta:float)->void:
	_candidates.clear()
	for key in _used_groups:_groups[key].clear()
	_used_groups.clear()
	for fire in _fires:
		if not is_instance_valid(fire) or not is_instance_valid(fire._cheap):continue
		if _eligible(fire):
			_candidates.append(fire)
		else:
			fire._batch_owned=false
			fire._cheap.visible=fire.visible and not fire._full_active and not fire.is_queued_for_deletion()
	var wants_batch:=_candidates.size()>=MIN_BATCH
	if wants_batch:_ensure_field()
	elif is_instance_valid(_field_view) and _field_view.render_target_update_mode!=SubViewport.UPDATE_DISABLED:_field_view.render_target_update_mode=SubViewport.UPDATE_DISABLED
	var use_batch:=wants_batch and _field_ready
	var fraction:=Engine.get_physics_interpolation_fraction()
	var physics_frame:=Engine.get_physics_frames()
	var inv:=global_transform.affine_inverse()
	for fire in _candidates:
		fire._batch_owned=use_batch
		fire._cheap.visible=not use_batch
		if not use_batch:continue
		var actor=fire.get_parent()
		var root:=fire.global_transform
		var size:Vector2=fire._cheap.size
		var center:Vector2=fire._cheap.position+size*.5
		var feet:Vector2=actor.global_position
		var correction:=Vector2.ZERO
		if actor._flame_previous_frame==physics_frame:
			correction=(actor._flame_previous_pos-feet)*(1.-fraction)
		var t:=inv*Transform2D(root.x*size.x,root.y*size.y,root*center+correction)
		var local_feet:=inv*(feet+correction)
		var key:=floori(local_feet.y/BAND_HEIGHT)
		if not _groups.has(key):_groups[key]=[]
		if _groups[key].is_empty():_used_groups.append(key)
		var entry:Array=fire._batch_record
		entry[0]=t;entry[1]=clampf(roundf(fire.seed_offset/4.5),0.,7.);entry[2]=smoothstep(0.,.28,fire.age);entry[3]=local_feet.y
		_groups[key].append(entry)
	visible_instances=0
	for key in _bands:
		if not _groups.has(key) or _groups[key].is_empty():_bands[key].mm.visible_instance_count=0
	for key in _used_groups:
		var entries:Array=_groups[key]
		entries.sort_custom(_sort_y)
		var band:=_get_band(key,entries.size())
		var buffer:PackedFloat32Array=band.buffer
		var local_y:float=band.node.position.y
		for i in entries.size():
			var entry:Array=entries[i]
			var t:Transform2D=entry[0]
			var j:=i*STRIDE
			buffer[j]=t.x.x;buffer[j+1]=t.y.x;buffer[j+2]=0.;buffer[j+3]=t.origin.x
			buffer[j+4]=t.x.y;buffer[j+5]=t.y.y;buffer[j+6]=0.;buffer[j+7]=t.origin.y-local_y
			buffer[j+8]=entry[1];buffer[j+9]=entry[2];buffer[j+10]=0.;buffer[j+11]=0.
		band.buffer=buffer
		band.mm.buffer=buffer
		band.mm.visible_instance_count=entries.size()
		visible_instances+=entries.size()
