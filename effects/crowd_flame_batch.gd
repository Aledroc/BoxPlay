extends Node2D
# Common GPU flame cells; the detailed eight retain their native individual
# layering. Spatial bands preserve approximate y-sort in a crowd, cheap
# flames within a band are sorted by the actual physical anchor.
const BATCH_SHADER:=preload("res://effects/crowd_flame_batch.gdshader")
const BAND_HEIGHT:=64.
const MIN_BATCH:=32
const STRIDE:=12
var _fires:Array[Node2D]=[]
var _previous:Dictionary={}
var _current:Dictionary={}
var _bands:Dictionary={}
var _material:ShaderMaterial
var _atlas_bound:=false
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
	process_physics_priority=1000
	_material=ShaderMaterial.new()
	_material.shader=BATCH_SHADER
	_mesh=QuadMesh.new()
	_mesh.size=Vector2.ONE
	set_physics_process(false)
	set_process(false)

func register(fire:Node2D)->void:
	if not _fires.has(fire):_fires.append(fire)
	set_process(true)
	set_physics_process(true)

func unregister(fire:Node2D)->void:
	var id:=fire.get_instance_id()
	_fires.erase(fire);_previous.erase(id);_current.erase(id)
	# Remaining fire state is published in the same display frame.
	if _fires.is_empty():
		for band in _bands.values():band.mm.visible_instance_count=0
		visible_instances=0
		set_process(false);set_physics_process(false)

func _eligible(fire:Node2D)->bool:
	return is_instance_valid(fire) and not fire.is_queued_for_deletion() and fire.visible and not fire._full_active and is_instance_valid(fire._cheap) and not fire.get_parent().is_dead and fire.get_parent().z_index==0

func _transform_of(fire:Node2D)->Transform2D:
	var art:Control=fire._cheap
	var t:=art.get_global_transform()
	var x:=t.x*art.size.x
	var y:=t.y*art.size.y
	return Transform2D(x,y,t.origin+(x+y)*.5)

func _physics_process(_delta:float)->void:
	# The node server normally interpolates individual actor children.
	# Capture real consecutive physics transforms so the batch uses the
	# same interpolation rather than showing a one-tick jump.
	if _fires.size()<MIN_BATCH:return
	for fire in _fires:
		if not is_instance_valid(fire):continue
		var id:=fire.get_instance_id()
		var t:=_transform_of(fire)
		_previous[id]=_current.get(id,t)
		_current[id]=t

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

func _process(_delta:float)->void:
	if not _atlas_bound:
		# ActorBurn has already created the shared cache. Use its ready
		# texture, with the original analytic fallback until then.
		var first:Node2D=_fires[0] if not _fires.is_empty() else null
		if is_instance_valid(first) and first._cheap.material.get_shader_parameter("baked_ready"):
			_material.set_shader_parameter("baked_flames",first._cheap.material.get_shader_parameter("baked_flames"))
			_material.set_shader_parameter("baked_ready",true)
			_atlas_bound=true
	var candidates:Array[Node2D]=[]
	for fire in _fires:
		if _eligible(fire):candidates.append(fire)
	var use_batch:=candidates.size()>=MIN_BATCH
	var groups:Dictionary={}
	var fraction:=Engine.get_physics_interpolation_fraction()
	var inv:=global_transform.affine_inverse()
	for fire in _fires:
		if not is_instance_valid(fire) or not is_instance_valid(fire._cheap):continue
		var eligible:=_eligible(fire)
		fire._batch_owned=eligible and use_batch
		fire._cheap.visible=fire.visible and not fire._full_active and not fire.is_queued_for_deletion() and not fire._batch_owned
		if not fire._batch_owned:continue
		var id:=fire.get_instance_id()
		var current:Transform2D=_current[id] if _current.has(id) else _transform_of(fire)
		var previous:Transform2D=_previous.get(id,current)
		var t:=inv*previous.interpolate_with(current,fraction)
		var feet:Vector2=inv*fire.get_parent().global_position
		var key:=floori(feet.y/BAND_HEIGHT)
		if not groups.has(key):groups[key]=[]
		groups[key].append([t,fire.seed_offset,smoothstep(0.,.28,fire.age),feet.y])
	visible_instances=0
	for key in _bands:
		if not groups.has(key):_bands[key].mm.visible_instance_count=0
	for key in groups:
		var entries:Array=groups[key]
		entries.sort_custom(func(a,b):return a[3]<b[3])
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
