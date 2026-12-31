class_name GameGroundShadow
extends RefCounted

# A single light direction in world coordinates, independent of sprite facing.
const CAST_DIR:=Vector2(.86,.43)
const CONTACT:Texture2D=preload("res://assets/characters/contact_shadow.svg")
# Per-player occluder bits, with receiver layer 1 kept separately by
# each light. Environment participates in every directed flashlight.
const FLASHLIGHT_MASK:=30
const CREATURE_OCCLUDERS:="world_creature_light_occluders"
const CHEST_LIGHTS:="world_chest_shadow_lights"
const MAX_CREATURE_OCCLUDERS:=32
const FOLIAGE_SHADER:Shader=preload("res://world/missions/foliage_ground_shadow.gdshader")
const FOLIAGE_GROUP:="world_foliage_ground_cast"
const GROUP:="world_projected_cast_shadow"
static var _texture_footprints:Dictionary={}
# Actor atlas regions are reused across the crowd. Cache their numeric identity
# with region/atlas validation instead of formatting the same key per limb.
const ACTOR_OUTLINE_CACHE_LIMIT:=8192
static var _actor_outline_cache:Dictionary={}
static var _phase_elapsed:=150.0
static var _last_phase_update:=-10000.0
static var _last_cloudiness:=-1.0
static var _sky:Dictionary=DayNightCycle.sky_shadow_at(150.0)
static var _foliage_material:ShaderMaterial
static var _foliage_local_material:ShaderMaterial
const FOLIAGE_LOCAL_SHADER:Shader=preload("res://world/missions/foliage_local_shadow.gdshader")
const BEAM_ART:Texture2D=preload("res://assets/effects/chest_flashlight.svg")
const ILLUSTRATION_LIGHT:Shader=preload("res://assets/characters/illustration_light.gdshader")
const ART_LIGHTS:="world_ambient_art_lights"
static var _light_images:Dictionary={}
static var _light_frame:=-1
static var _lights:Array=[]
static var _active_lights:Array=[]
const ALPHA_SKY_SHADER:Shader=preload("res://world/missions/alpha_ground_shadow.gdshader")
const HEIGHT_MASK_SHADER:Shader=preload("res://world/missions/height_alpha_local_shadow.gdshader")
const HEIGHT_MASK_BUILDER=preload("res://world/missions/height_aware_shadow.gd")
static var _alpha_sky_material:ShaderMaterial
# Bound expensive alpha construction to two CPU workers per process.
# Only raw Images/vectors leave the main thread; scene nodes and
# ImageTexture creation stay on the main thread.
const MAX_HEIGHT_WORKERS:=2
const MAX_HEIGHT_PENDING:=12
static var force_sync_masks:=false # deterministic geometry test only
static var _height_jobs:Dictionary={}
static var _height_pending:Dictionary={}
static var _height_poll_frame:=-1
static var _height_source_images:Dictionary={}
static var _last_art_update:=-10000.0
static var _cam_rect_frame:=-1
static var _cam_rect_margin:=-1.0
static var _cached_cam_rect:=Rect2()
static var _foliage_rows_x:=PackedVector4Array()
static var _foliage_rows_y:=PackedVector4Array()
static var _foliage_origins:=PackedVector2Array()
static var _vol_poly_mech:=PackedVector2Array()
static var _vol_poly_jeep:=PackedVector2Array()
static var _vol_poly_default:=PackedVector2Array()
static var _actor_poly_crawl:=PackedVector2Array()
static var _actor_poly_stand:=PackedVector2Array()
const CONTOUR_BATCH=preload("res://world/missions/actor_contour_batch.gd")
static var _pending_actor_contours:Array=[]
static var _actor_contour_flush_pending:=false
static var _actor_contour_serial:=0
static var _actor_contour_inflight:RefCounted
static var _actor_contour_group:=-1
static var _actor_contour_jobs_inflight:Array=[]
static var actor_contour_async_wait_usec:=0
static var actor_contour_async_batches:=0
static var actor_contour_parallel_jobs:=0 # diagnostic count, no per-frame logging
# Shared shader material for sky-only infected. Per-instance fields retain
# exact local shading without merging sprites or changing painter depth.
const CROWD_FIELD_CAPACITY:=1024
static var _crowd_field_image:Image
static var _crowd_field_texture:ImageTexture
static var _crowd_field_material:ShaderMaterial
static var _crowd_field_slots:Dictionary={}
static var _crowd_field_free:Array[int]=[]
static var _crowd_field_next:=0
static var _crowd_field_pending:=false
static var _crowd_sky_field:=Vector3.INF
static var _crowd_batch_allowed:int=-1

static func crowd_batch_enabled()->bool:
	if _crowd_batch_allowed<0:
		var args:=OS.get_cmdline_user_args()
		var adapter:=RenderingServer.get_video_adapter_name().to_lower()
		# Software OpenGL was slower with the batched prototype. Keep its
		# proven original path unless explicitly running a comparison.
		var software:=adapter.is_empty() or adapter.contains("llvmpipe") or adapter.contains("swiftshader") or adapter.contains("software") or adapter.contains("softpipe")
		_crowd_batch_allowed=int(not args.has("--legacy-crowd-materials") and (args.has("--batched-crowd-materials") or not software))
	return _crowd_batch_allowed==1

static func _release_crowd_field(id:int)->void:
	if not _crowd_field_slots.has(id):return
	_crowd_field_free.append(int(_crowd_field_slots[id]))
	_crowd_field_slots.erase(id)

static func _upload_crowd_fields()->void:
	_crowd_field_pending=false
	if _crowd_field_texture and _crowd_field_image:
		_crowd_field_texture.update(_crowd_field_image)

static func _use_crowd_field(cast:Polygon2D,parts:Array,center:Vector2,extent:Vector2,mat:ShaderMaterial)->bool:
	if not crowd_batch_enabled():return false
	if not _crowd_field_material:
		_crowd_field_image=Image.create(CROWD_FIELD_CAPACITY,1,false,Image.FORMAT_RGBAF)
		_crowd_field_texture=ImageTexture.create_from_image(_crowd_field_image)
		_crowd_field_material=illustration_material()
		_crowd_field_material.set_shader_parameter("crowd_field_enabled",true)
		_crowd_field_material.set_shader_parameter("crowd_fields",_crowd_field_texture)
		_crowd_field_material.set_shader_parameter("beam_texture",BEAM_ART)
	var celestial:Vector2=-Vector2(_sky.direction)
	var strength:=lerpf(.29,.11,float(_sky.darkness))*lerpf(1.,.52,float(_sky.get("cloudiness",0.)))
	var sky_field:=Vector3(celestial.x,celestial.y,strength)
	if sky_field!=_crowd_sky_field:
		_crowd_sky_field=sky_field
		_crowd_field_material.set_shader_parameter("sky_source",celestial)
		_crowd_field_material.set_shader_parameter("sky_strength",strength)
	var id:=cast.get_instance_id()
	if not _crowd_field_slots.has(id):
		var slot:int
		if not _crowd_field_free.is_empty():slot=_crowd_field_free.pop_back()
		elif _crowd_field_next<CROWD_FIELD_CAPACITY:
			slot=_crowd_field_next
			_crowd_field_next+=1
		else:return false
		_crowd_field_slots[id]=slot
		cast.tree_exiting.connect(_release_crowd_field.bind(id),CONNECT_ONE_SHOT)
	var index:=int(_crowd_field_slots[id])
	extent=extent.max(Vector2.ONE)
	_crowd_field_image.set_pixel(index,0,Color(center.x,center.y,extent.x,extent.y))
	# Only one 16 KiB upload per updated render frame.
	if not _crowd_field_pending:
		_crowd_field_pending=true
		_upload_crowd_fields.call_deferred()
	for item in parts:
		var art:=item as Sprite2D
		if not is_instance_valid(art):continue
		if art.material==_crowd_field_material:continue
		# Do not replace bespoke materials on special art.
		if art.material!=mat:continue
		art.set_instance_shader_parameter("crowd_field_slot",index)
		art.material=_crowd_field_material
	return true

static func restore_crowd_field(parts:Array,mat:ShaderMaterial)->void:
	if not _crowd_field_material:return
	var restored:=false
	for item in parts:
		var art:=item as Sprite2D
		if is_instance_valid(art) and art.material==_crowd_field_material:
			if not restored and is_instance_valid(mat):
				var data:=_crowd_field_image.get_pixel(int(art.get_instance_shader_parameter("crowd_field_slot")),0)
				set_illustration_light(mat,Vector2(data.r,data.g),Vector2(data.b,data.a),{"source":Vector2.ZERO,"light":null})
				restored=true
			art.material=mat

static func _source(art:Sprite2D)->Texture2D:
	if not art.region_enabled:return art.texture
	var t:=AtlasTexture.new();t.atlas=art.texture;t.region=art.region_rect;t.filter_clip=true
	return t

static func _key(tex:Texture2D)->String:
	if tex is AtlasTexture:return tex.atlas.resource_path+":"+str(tex.region)
	return tex.resource_path if not tex.resource_path.is_empty() else str(tex.get_rid().get_id())

# Cache the actual art footprint once per texture/atlas region, including
# transparent padding. Only the lowest solid 9% participates in contact.
static func footprint(tex:Texture2D)->Dictionary:
	var k:=_key(tex)
	if _texture_footprints.has(k):return _texture_footprints[k]
	var size:=Vector2(tex.get_size())
	var rect:=Rect2(Vector2.ZERO,size)
	var img:=tex.get_image()
	if img and not img.is_empty():
		var used:=img.get_used_rect()
		if used.size.x>0 and used.size.y>0:
			rect=Rect2(used)
	var contact_x:=rect.get_center().x
	if img and not img.is_empty():
		var sum_x:=0.0;var hits:=0
		var ymin:=maxi(0,roundi(rect.end.y-rect.size.y*.09))
		var ymax:=mini(img.get_height(),ceili(rect.end.y))
		var xmin:=maxi(0,floori(rect.position.x))
		var xmax:=mini(img.get_width(),ceili(rect.end.x))
		for y in range(ymin,ymax,3):
			for x in range(xmin,xmax,3):
				if img.get_pixel(x,y).a>.60:
					sum_x+=float(x);hits+=1
		if hits>0:contact_x=sum_x/float(hits)
	var contour:=PackedVector2Array()
	if img and not img.is_empty():
		var bitmap:=BitMap.new()
		bitmap.create_from_image_alpha(img,.35)
		var polygons:=bitmap.opaque_to_polygons(Rect2i(Vector2i.ZERO,img.get_size()),maxf(2.,rect.size.x*.012))
		for poly in polygons:
			if poly.size()>contour.size():contour=poly
	if contour.size()<3:
		contour=PackedVector2Array([rect.position,Vector2(rect.end.x,rect.position.y),rect.end,Vector2(rect.position.x,rect.end.y)])
	var result:={"anchor":Vector2(contact_x,rect.end.y-rect.size.y*.025),"rect":rect,"contour":contour}
	_texture_footprints[k]=result
	return result

static func _profile(kind:String)->Vector3:
	# contact width, height-projection length, directional shadow opacity.
	match kind:
		"palm":return Vector3(.20,.52,.23)
		"hut","tent_green","tent_hq":return Vector3(.80,.39,.22)
		"tower":return Vector3(.36,.52,.23)
		"bush","fern","bamboo_clump":return Vector3(.72,.24,.17)
		"rock":return Vector3(.76,.27,.20)
		"log","sandbags":return Vector3(.85,.18,.18)
		"artillery","jeep","radio":return Vector3(.70,.34,.23)
		"flag":return Vector3(.15,.43,.20)
		_:return Vector3(.70,.25,.19)

# Authored support points are necessary for the few objects whose feet
# occupy different isometric depth planes. Values are normalized art UVs
# plus fractional footprint width; the physics anchor is never changed.
static func _supports(kind:String,tex:Texture2D)->Array[Vector3]:
	if kind=="artillery":
		var path:=tex.resource_path
		if path.ends_with("_front.png"):
			return [Vector3(.249,.963,.21),Vector3(.741,.963,.21)]
		if path.ends_with("_left.png"):
			return [Vector3(.615,.963,.20),Vector3(.240,.788,.14),Vector3(.880,.685,.13)]
		if path.ends_with("_away.png"):
			return [Vector3(.706,.860,.20),Vector3(.290,.670,.13),Vector3(.196,.958,.14)]
		return [Vector3(.347,.963,.20),Vector3(.718,.819,.14),Vector3(.102,.685,.13)]
	if kind=="hut" and "approved_hut" in tex.resource_path:
		return [Vector3(.17,.95,.12),Vector3(.33,.965,.13),Vector3(.52,.962,.18),Vector3(.85,.875,.15)]
	return []

static func attach(root:Node2D,art:Sprite2D,kind:String,z:int=-3,shadow_name:String="ProjectedCastShadow")->Dictionary:
	var tex:=_source(art)
	if not tex:return {}
	var f:=footprint(tex)
	var r:Rect2=f.rect
	var anchor:Vector2=f.anchor
	if art.flip_h:anchor.x=float(tex.get_width())-anchor.x
	if art.flip_v:anchor.y=float(tex.get_height())-anchor.y
	var local_anchor:=art.get_rect().position+anchor
	var ground:Vector2=local_anchor if root==art else art.transform*local_anchor
	var sc:=Vector2.ONE if root==art else art.scale.abs()
	var p:=_profile(kind)
	# A finite, untextured geometric projection of the actual art's outline.
	# There is no upright or flattened copy of the object texture.
	var cast:=Polygon2D.new()
	cast.name=shadow_name
	var contour:PackedVector2Array=f.contour
	var projected:=PackedVector2Array()
	for q in contour:
		var point:=q
		if art.flip_h:point.x=float(tex.get_width())-point.x
		if art.flip_v:point.y=float(tex.get_height())-point.y
		var delta:=point-anchor
		if root!=art:delta=art.transform.basis_xform(delta)/sc.max(Vector2(.001,.001))
		projected.append(delta)
	cast.polygon=projected
	cast.color=Color(.075,.095,.052,1.)
	cast.antialiased=true
	cast.position=ground
	cast.z_index=z
	cast.set_meta("ground_shadow",true)
	cast.set_meta("shadow_day_alpha",p.z)
	cast.set_meta("shadow_ground_anchor",ground)
	cast.set_meta("cast_scale",sc)
	cast.set_meta("cast_profile",p.y)
	root.add_child(cast)
	cast.add_to_group(GROUP)
	_update_cast(cast,_sky)
	# The art contour is the only shadow source. Legacy footprint blockers
	# and constant contact blobs are intentionally not visible.
	cast.set_meta("source_art",art)
	cast.set_meta("art_rect",r)
	cast.set_meta("alpha_origin",anchor)
	var projection_basis:=Transform2D.IDENTITY
	if root!=art:projection_basis=Transform2D(art.transform.x/sc.max(Vector2(.001,.001)),art.transform.y/sc.max(Vector2(.001,.001)),Vector2.ZERO)
	cast.set_meta("alpha_basis",projection_basis)
	_attach_alpha_projection(cast,cast)
	if not art.material or (art.material is ShaderMaterial and art.material.shader and art.material.shader.resource_path=="res://assets/lobby/decor/camp_prop_matte.gdshader"):
		var matte:=.135 if art.material else 0.
		art.material=illustration_material(matte)
		cast.set_meta("art_material",art.material)
	_update_static_art(cast)
	return {"cast":cast,"contacts":[],"anchor":ground}

static func contact_only(root:Node2D,ground:Vector2,w:float,d:float,z:int=-1)->Sprite2D:
	var contact:=Sprite2D.new()
	contact.name="GroundContactShadow"
	contact.texture=CONTACT
	contact.position=ground
	contact.scale=Vector2(maxf(w,4.)/144.,maxf(d,3.)/56.)
	# Kept as a non-rendering anchor for older presentation callers.
	contact.modulate=Color(1,1,1,0.)
	contact.visible=false
	contact.set_meta("ground_shadow",true)
	contact.z_index=z
	root.add_child(contact)
	return contact

static func clear(root:Node)->void:
	for child in root.get_children():
		if child.has_meta("ground_shadow"):
			root.remove_child(child)
			child.queue_free()

static func illustration_material(matte:float=0.)->ShaderMaterial:
	var mat:=ShaderMaterial.new();mat.shader=ILLUSTRATION_LIGHT
	mat.set_shader_parameter("matte_strength",matte)
	preload("res://assets/characters/painted_surface_cache.gd").bind_material(mat)
	return mat

# Sample the alpha of existing, already rendered light art. This is purely
# the decorative light field; it does not inspect game aiming or collision.
static func sample_art_light(tree:SceneTree,world:Vector2)->Dictionary:
	var frame:=Engine.get_process_frames()
	if frame!=_light_frame:
		_light_frame=frame
		_lights=tree.get_nodes_in_group(CHEST_LIGHTS)+tree.get_nodes_in_group(ART_LIGHTS)
		_active_lights.clear()
		for c in _lights:
			if not is_instance_valid(c) or not c is PointLight2D:continue
			var l:=c as PointLight2D
			if l.enabled and l.is_visible_in_tree() and l.energy>.01 and l.texture:_active_lights.append(l)
	if _active_lights.is_empty():
		return {"source":Vector2.ZERO,"origin":world,"strength":0.,"light":null}
	var best:=0.;var source:=Vector2.ZERO;var origin:=world
	var chosen:PointLight2D
	var nearby:PointLight2D
	var nearest:=INF
	for candidate in _active_lights:
		if not is_instance_valid(candidate):continue
		var light:=candidate as PointLight2D
		var toward:=light.global_position-world
		var distance_sq:=toward.length_squared()
		if distance_sq<64. or distance_sq>420.*420.:continue
		if distance_sq<nearest:nearest=distance_sq;nearby=light
		var size:=Vector2(light.texture.get_size())
		var local:=light.to_local(world)
		var uv:=(local-light.offset)/maxf(.01,light.texture_scale)/size+Vector2(.5,.5)
		if uv.x<0. or uv.y<0. or uv.x>=1. or uv.y>=1.:continue
		var k:=_key(light.texture)
		if not _light_images.has(k):_light_images[k]=light.texture.get_image()
		var img:=_light_images[k] as Image
		if not img or img.is_empty():continue
		var w:=img.get_width();var h:=img.get_height()
		var alpha:=img.get_pixel(clampi(int(uv.x*w),0,w-1),clampi(int(uv.y*h),0,h-1)).a
		var amount:=clampf(alpha*light.energy*2.0,0.,1.)
		if amount>best:best=amount;chosen=light
	if not is_instance_valid(chosen):chosen=nearby
	if is_instance_valid(chosen):origin=chosen.global_position;source=(origin-world).normalized()
	return {"source":source,"origin":origin,"strength":best,"light":chosen}

static func _set_param(mat:ShaderMaterial,key:String,val:Variant)->void:
	if mat.get_shader_parameter(key)==val:return
	mat.set_shader_parameter(key,val)

static func _camera_rect(tree:SceneTree,margin:float=260.0)->Rect2:
	var frame:=Engine.get_process_frames()
	if frame==_cam_rect_frame and _cam_rect_margin==margin:return _cached_cam_rect
	var vp:=tree.root.get_viewport() if tree and tree.root else null
	if not vp:return Rect2()
	var cam:=vp.get_camera_2d()
	if not is_instance_valid(cam):return Rect2()
	var half:=(vp.get_visible_rect().size/cam.zoom.max(Vector2(.01,.01)))*.5
	var center:=cam.get_screen_center_position()
	_cached_cam_rect=Rect2(center-half-Vector2(margin,margin),half*2.+Vector2(margin*2.,margin*2.))
	_cam_rect_frame=frame
	_cam_rect_margin=margin
	return _cached_cam_rect

static func set_beam_mask(mat:ShaderMaterial,sample:Dictionary)->void:
	if not mat:return
	var light:=sample.get("light",null) as PointLight2D
	if not is_instance_valid(light) or not light.texture:
		_set_param(mat,"beam_energy",0.)
		_set_param(mat,"beam_texture",BEAM_ART)
		return
	var inverse:=light.global_transform.affine_inverse()
	var size:=Vector2(light.texture.get_size())*maxf(.01,light.texture_scale)
	_set_param(mat,"beam_texture",light.texture)
	_set_param(mat,"beam_uv_x",Vector3(inverse.x.x/size.x,inverse.y.x/size.x,(inverse.origin.x-light.offset.x)/size.x+.5))
	_set_param(mat,"beam_uv_y",Vector3(inverse.x.y/size.y,inverse.y.y/size.y,(inverse.origin.y-light.offset.y)/size.y+.5))
	_set_param(mat,"beam_energy",clampf(light.energy*2.,0.,2.))


static func set_illustration_light(mat:ShaderMaterial,center:Vector2,extent:Vector2,sample:Dictionary)->void:
	if not mat:return
	var celestial:Vector2=-Vector2(_sky.direction)
	var strength:=lerpf(.29,.11,float(_sky.darkness))*lerpf(1.,.52,float(_sky.get("cloudiness",0.)))
	_set_param(mat,"art_center",center)
	_set_param(mat,"art_half_extent",extent.max(Vector2.ONE))
	_set_param(mat,"sky_source",celestial)
	_set_param(mat,"sky_strength",strength)
	_set_param(mat,"local_source",Vector2(sample.source))
	_set_param(mat,"local_strength",.38)
	set_beam_mask(mat,sample)

# Bound the projected alpha silhouette's aspect in the ground plane.
# Broad bushes must not become a one-pixel ribbon when the light moves
# sideways, and tall props must not stretch into a needle.
static func _finite_projection(cast:Polygon2D,direction:Vector2,scale_xy:Vector2,stretch:float,anchor:Vector2)->Transform2D:
	var minimum:=Vector2(INF,INF);var maximum:=Vector2(-INF,-INF)
	for q in cast.polygon:minimum=minimum.min(q);maximum=maximum.max(q)
	var span:=(maximum-minimum).max(Vector2(.01,.01))
	var side_scale:=scale_xy.x*.72
	var width:=maxf(.1,span.x*absf(side_scale))
	var length:=clampf(span.y*absf(scale_xy.y)*stretch,width*.42,width*1.95)
	var lateral:=Vector2(-direction.y,direction.x)
	return Transform2D(lateral*side_scale,-direction*(length/span.y),anchor)

# Draw the original texture's real alpha under the silhouette node. The
# contour remains for bounds/diagnostics; its solid fill is not rendered
# for single sprites, so gaps between tower legs or leaves stay empty.
# Make a deformable textured projection. The bottom of every visible
# support stays in the original sprite's ground plane; only elevated art
# turns toward the light's cast direction. Transparent gaps stay transparent.
static func _attach_alpha_projection(target:Polygon2D,source:Polygon2D)->void:
	if not source.has_meta("source_art"):return
	var art:=source.get_meta("source_art") as Sprite2D
	if not is_instance_valid(art):return
	var projected:=MeshInstance2D.new();projected.name="AlphaProjection"
	var tex:=_source(art);var key:=_key(tex)
	var footprint_data:=footprint(tex)
	# A standalone cropped texture makes atlas UVs unambiguous in the mesh.
	if not footprint_data.has("projection_texture"):
		var image:=tex.get_image()
		footprint_data["projection_texture"]=ImageTexture.create_from_image(image)
		_texture_footprints[key]=footprint_data
	projected.texture=footprint_data.projection_texture
	projected.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR
	if not _alpha_sky_material:_alpha_sky_material=ShaderMaterial.new();_alpha_sky_material.shader=ALPHA_SKY_SHADER
	projected.material=_alpha_sky_material
	target.color.a=0.
	target.add_child(projected)
	# Cache a lower opaque envelope by displayed column, not collision/AI.
	if not source.has_meta("foundation_profile"):
		var img:=tex.get_image()
		var r:Rect2=footprint_data.rect
		var columns:=clampi(ceili(float(img.get_width())/9.),12,40)
		var supports:=PackedFloat32Array();supports.resize(columns+1);supports.fill(-1.)
		for i in columns+1:
			var px:=clampi(roundi(float(i)*float(img.get_width()-1)/columns),0,img.get_width()-1)
			if art.flip_h:px=img.get_width()-1-px
			var displayed_bottom:=float(img.get_height())-r.position.y if art.flip_v else r.end.y
			for y in range(mini(img.get_height()-1,ceili(displayed_bottom)-1),maxi(-1,floori(displayed_bottom-r.size.y*.32)-1),-1):
				var sy:=img.get_height()-1-y if art.flip_v else y
				if img.get_pixel(px,sy).a>.35:
					supports[i]=float(y)
					break
		var actual:=supports.duplicate()
		for i in supports.size():
			if supports[i]>=0.:continue
			var left:=i-1;var right:=i+1
			while left>=0 and actual[left]<0.:left-=1
			while right<actual.size() and actual[right]<0.:right+=1
			if left>=0 and right<actual.size():supports[i]=lerpf(actual[left],actual[right],float(i-left)/float(right-left))
			elif left>=0:supports[i]=actual[left]
			elif right<actual.size():supports[i]=actual[right]
			else:supports[i]=r.end.y-1.
		source.set_meta("foundation_profile",supports)
		source.set_meta("foundation_actual",actual)
		var start:=INF
		for y in actual:
			if y>=0.:start=minf(start,y)
		source.set_meta("foundation_start",start if start<INF else r.end.y-1.)
		source.set_meta("foundation_band",maxf(2.,r.size.y*.34))
	_update_alpha_foundation(target,source)

# Linear shear along one ground vector, not a twisting interpolation
# from a rotated upright cutout. All elevated points in a column travel
# parallel to the same direction from their actual visible support.
static func _ground_ray(axis:Vector2)->Vector2:
	var length:=axis.length()
	if length<.001:return Vector2(.001,.001)
	if absf(axis.y)<length*.24:
		axis.y=length*.24*(1. if axis.y>=0. else -1.)
		axis=axis.normalized()*length
	return axis

static func _update_alpha_foundation(target:Polygon2D,source:Polygon2D)->void:
	var mesh_node:=target.get_node_or_null("AlphaProjection") as MeshInstance2D
	if not is_instance_valid(mesh_node) or not source.has_meta("foundation_profile"):return
	var art:=source.get_meta("source_art") as Sprite2D
	if not is_instance_valid(art):return
	if mesh_node.has_meta("last_projection_transform") and mesh_node.get_meta("last_projection_transform").is_equal_approx(target.transform) and mesh_node.get_meta("last_art_transform").is_equal_approx(art.transform):return
	mesh_node.set_meta("last_projection_transform",target.transform)
	mesh_node.set_meta("last_art_transform",art.transform)
	var profile:PackedFloat32Array=source.get_meta("foundation_profile")
	var actual:PackedFloat32Array=source.get_meta("foundation_actual")
	var rect:=art.get_rect()
	var size:=Vector2(mesh_node.texture.get_size())
	var inv:=target.transform.affine_inverse()
	var root:=source.get_parent() as Node2D
	var ray:=_ground_ray(-target.transform.y)
	var vertices:=PackedVector2Array();var coords:=PackedVector2Array();var indices:=PackedInt32Array()
	var support_pairs:Array=[]
	const ROWS:=3
	for col in profile.size():
		var u:=float(col)/float(profile.size()-1)
		var x:=u*size.x
		var base_y:=clampf(profile[col],0.,size.y)
		var base_q:=rect.position+Vector2(x,base_y)
		var ground:=base_q if root==art else art.transform*base_q
		var ys:=[0.,base_y,size.y]
		for row_i in ys.size():
			var y:float=ys[row_i]
			var q:=Vector2(x,y)
			var original:=rect.position+q if root==art else art.transform*(rect.position+q)
			var joined:=ground+ray*(base_y-y) if y<=base_y else original
			vertices.append(inv*joined)
			coords.append(Vector2(1.-u if art.flip_h else u,1.-y/size.y if art.flip_v else y/size.y))
			if row_i==1 and actual[col]>=0.:support_pairs.append([original,joined,vertices.size()-1])
		if col>0:
			for row in ROWS-1:
				var a:=(col-1)*ROWS+row;var b:=col*ROWS+row
				indices.append_array(PackedInt32Array([a,b,b+1,a,b+1,a+1]))
	var arrays:=[];arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX]=vertices;arrays[Mesh.ARRAY_TEX_UV]=coords;arrays[Mesh.ARRAY_INDEX]=indices
	var mesh:=ArrayMesh.new();mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	mesh_node.mesh=mesh
	mesh_node.set_meta("foundation_support_pairs",support_pairs)
	mesh_node.set_meta("linear_ray",ray)

# Joint the lower part of the posed silhouette to its actual feet/ground
# points. Use a single antialiased fill, without borders or contact blobs.
static func _actor_foundation(target:Polygon2D,source:Polygon2D)->void:
	if not source.has_meta("pose_silhouette"):return
	var projected:=target.get_node_or_null("ActorFoundation") as Polygon2D
	if not is_instance_valid(projected):
		projected=Polygon2D.new();projected.name="ActorFoundation";projected.antialiased=true
		projected.color=Color(.075,.095,.052,1.)
		target.add_child(projected)
		target.color.a=0.
		target.set_meta("actor_foundation",true)
	var sc:Vector2=source.get_meta("cast_scale")
	var anchor:Vector2=source.get_meta("shadow_ground_anchor")
	var shape:=source.polygon
	if Geometry2D.triangulate_polygon(shape).is_empty():
		shape=Geometry2D.convex_hull(shape)
		if shape.size()>3 and shape[0]==shape[-1]:shape.remove_at(shape.size()-1)
	var bottom:=-INF;var top:=INF
	for q in shape:bottom=maxf(bottom,q.y);top=minf(top,q.y)
	var band:=maxf(.08,(bottom-top)*.34)
	var feet:=PackedVector2Array()
	for q in shape:
		if q.y>=bottom-band*.7:feet.append(q)
	if feet.is_empty():return
	var left:=feet[0];var right:=feet[0]
	for foot in feet:
		if foot.x<left.x:left=foot
		if foot.x>right.x:right=foot
	# One straight line through the visible left and right support points.
	# The resulting transform is affine, so the contour cannot self-twist.
	var slope:=(right.y-left.y)/maxf(.001,right.x-left.x)
	var intercept:=left.y-slope*left.x
	var rail:=Vector2(sc.x,slope*sc.y)
	var ray:=_ground_ray(-target.transform.y)
	var normal:=rail.orthogonal().normalized()
	if absf(ray.dot(normal))<ray.length()*.22:
		ray=(ray+normal*ray.length()*.25*(1. if ray.dot(normal)>=0. else -1.)).normalized()*ray.length()
	var inv:=target.transform.affine_inverse();var out:=PackedVector2Array();var pairs:Array=[]

	for q in shape:
		var support:=q.x*slope+intercept
		var original:=anchor+q*sc
		var height:=support-q.y
		var joined:=anchor+Vector2(q.x,support)*sc+ray*height
		out.append(inv*joined)
		if q.is_equal_approx(left) or q.is_equal_approx(right):pairs.append([original,joined,out.size()-1])
	projected.polygon=out
	projected.set_meta("foundation_support_pairs",pairs)
# Original displayed art plus its actual world transform. For the posed
# character use a single original visible outline rendered to a small alpha
# source image; no collision or hitbox is part of the picture.
static func _height_source(cast:Polygon2D)->Dictionary:
	if cast.has_meta("source_art"):
		var art:=cast.get_meta("source_art") as Sprite2D
		if not is_instance_valid(art):return {}
		var tex:=_source(art);var key:=_key(tex)+":"+str(art.flip_h)+":"+str(art.flip_v)
		if not _height_source_images.has(key):
			var image:=tex.get_image()
			if not image:return {}
			if art.flip_h:image.flip_x()
			if art.flip_v:image.flip_y()
			_height_source_images[key]=image
		var img:=_height_source_images[key] as Image
		var rect:=art.get_rect();var o:=art.to_global(rect.position)
		return {"image":img,"corner":o,"u":art.to_global(rect.position+Vector2(rect.size.x,0.))-o,"v":art.to_global(rect.position+Vector2(0.,rect.size.y))-o,"depth":-1.}
	if not cast.has_meta("pose_silhouette"):return {}
	var root:=cast.get_parent() as Node2D;var sc:Vector2=cast.get_meta("cast_scale");var anchor:Vector2=cast.get_meta("shadow_ground_anchor")
	var silhouette:=PackedVector2Array();var lo:=Vector2(INF,INF);var hi:=Vector2(-INF,-INF)
	for q in cast.polygon:
		var world:=root.to_global(anchor+q*sc);silhouette.append(world);lo=lo.min(world);hi=hi.max(world)
	var span:=(hi-lo).max(Vector2(2.,2.));var width:=clampi(ceili(span.x),4,96);var height:=clampi(ceili(span.y),4,96)
	var img:=Image.create(width,height,false,Image.FORMAT_RGBA8)
	for y in height:
		for x in width:
			var q:=lo+Vector2((float(x)+.5)/width,(float(y)+.5)/height)*span
			if Geometry2D.is_point_in_polygon(q,silhouette):img.set_pixel(x,y,Color.WHITE)
	return {"image":img,"corner":lo,"u":Vector2(span.x,0.),"v":Vector2(0.,span.y),"depth":.18}

static func _apply_height_result(mask:Sprite2D,data:Dictionary,origin:Vector2,ground:Vector2,pose_key:int)->void:
	if not is_instance_valid(mask) or data.is_empty():return
	mask.texture=ImageTexture.create_from_image(data.image)
	mask.set_meta("height_data",data);mask.set_meta("light_origin",origin);mask.set_meta("ground_world",ground);mask.set_meta("pose_key",pose_key)

# Render nodes can disappear while background raster work is queued or
# completing (for example during a confirmed client scene transition).
# Never cast a freed object; keep only a weak reference to the node.
static func _height_job_mask(job:Dictionary)->Sprite2D:
	var handle:Variant=job.get("mask",null)
	if not is_instance_valid(handle):return null
	var candidate:Variant=handle.get_ref() if handle is WeakRef else handle
	if not is_instance_valid(candidate) or not candidate is Sprite2D:return null
	if candidate.is_queued_for_deletion() or not candidate.is_inside_tree():return null
	return candidate as Sprite2D

static func _poll_height_jobs()->void:
	var frame:=Engine.get_process_frames()
	if frame==_height_poll_frame:return
	_height_poll_frame=frame
	var uploaded:=0
	for id in _height_jobs.keys():
		if uploaded>=1:break
		var job:Dictionary=_height_jobs[id]
		if not WorkerThreadPool.is_task_completed(int(job.task)):continue
		WorkerThreadPool.wait_for_task_completion(int(job.task))
		var mask:=_height_job_mask(job)
		if is_instance_valid(mask):
			_apply_height_result(mask,job.holder.get("data",{}),job.origin,job.ground,job.pose)
			uploaded+=1
		_height_jobs.erase(id)
	for id in _height_pending.keys():
		if _height_jobs.size()>=MAX_HEIGHT_WORKERS:break
		var job:Dictionary=_height_pending[id];_height_pending.erase(id)
		var mask:=_height_job_mask(job)
		if not is_instance_valid(mask):continue
		var parent:=mask.get_parent() as CanvasItem
		if not is_instance_valid(parent) or not parent.is_visible_in_tree() or parent.is_queued_for_deletion():continue
		var art:Dictionary=job.art;var holder:Dictionary={}
		# Dedicated immutable image and pure CPU projection. No scene-tree
		# or RenderingServer access in the task.
		var input:Image=(art.image as Image).duplicate()
		var corner:Vector2=art.corner;var u:Vector2=art.u;var v:Vector2=art.v;var origin:Vector2=job.origin;var depth:float=art.depth
		job["task"]=WorkerThreadPool.add_task(func():holder["data"]=HEIGHT_MASK_BUILDER.build(input,corner,u,v,origin,depth),false,"Height-aware illustrated shadow")
		job["holder"]=holder;job.erase("art");_height_jobs[id]=job

static func _update_height_mask(local:Polygon2D,source:Polygon2D,sample:Dictionary)->void:
	var mask:=local.get_node_or_null("HeightAlphaProjection") as Sprite2D
	if not is_instance_valid(mask):
		mask=Sprite2D.new();mask.name="HeightAlphaProjection";mask.centered=false
		mask.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR
		var mat:=ShaderMaterial.new();mat.shader=HEIGHT_MASK_SHADER;mask.material=mat
		local.add_child(mask);local.color.a=0.
	var light_origin:=Vector2(sample.origin)
	var pose_key:=hash(source.polygon) if source.has_meta("pose_silhouette") else 0
	var root:=source.get_parent() as Node2D
	var ground_world:=root.to_global(Vector2(source.get_meta("shadow_ground_anchor")))
	# Rotating a stationary light has no raster work. Physical movement of
	# the visual source updates only after a small world-space increment.
	var refresh:=not mask.has_meta("height_data") or Vector2(mask.get_meta("light_origin",Vector2.INF)).distance_to(light_origin)>10. or Vector2(mask.get_meta("ground_world",Vector2.INF)).distance_to(ground_world)>6. or int(mask.get_meta("pose_key",-1))!=pose_key
	if refresh:
		var id:=mask.get_instance_id()
		if not _height_jobs.has(id) and not _height_pending.has(id) and _height_pending.size()<MAX_HEIGHT_PENDING:
			var art:=_height_source(source)
			if not art.is_empty():
				if force_sync_masks:
					var data:=HEIGHT_MASK_BUILDER.build(art.image,art.corner,art.u,art.v,light_origin,float(art.depth))
					_apply_height_result(mask,data,light_origin,ground_world,pose_key)
				else:_height_pending[id]={"mask":weakref(mask),"art":art,"origin":light_origin,"ground":ground_world,"pose":pose_key}
		_poll_height_jobs()
	if not mask.has_meta("height_data"):mask.hide();return
	var data:Dictionary=mask.get_meta("height_data")
	var unit:=float(data.unit)
	# A walking illustrated actor keeps its cached shadow anchored to its
	# current feet while a fresh pose-projection is prepared in background.
	var correction:=ground_world-Vector2(mask.get_meta("ground_world")) if source.has_meta("pose_silhouette") else Vector2.ZERO
	mask.global_transform=Transform2D(Vector2(unit,0.),Vector2(0.,unit),Vector2(data.origin)+correction)
	var mat:=mask.material as ShaderMaterial
	_set_param(mat,"source_min",Vector2(data.source_min)+correction);_set_param(mat,"source_extent",Vector2(data.source_extent))
	set_beam_mask(mat,sample)
	mask.show()

static func _local_cast(cast:Polygon2D,sample:Dictionary)->void:
	var local:=cast.get_meta("local_art_cast") as Polygon2D if cast.has_meta("local_art_cast") else null
	# Celestial cast remains exclusively controlled by day/night. The
	# local light's mask is an independent, temporary render layer.
	if not is_instance_valid(sample.get("light",null)) or float(sample.strength)<.012 or not cast.visible or not cast.has_meta("cast_scale"):
		if is_instance_valid(local):local.hide()
		return
	if not is_instance_valid(local):
		local=Polygon2D.new();local.name=str(cast.name)+"LocalArtProjection"
		local.antialiased=true;local.color=Color(.025,.032,.019,1.)
		local.z_index=cast.z_index;local.set_meta("ground_shadow",true)

		cast.get_parent().add_child(local)
		cast.set_meta("local_art_cast",local)
	local.polygon=cast.polygon
	var root:=cast.get_parent() as Node2D
	var anchor:Vector2=cast.get_meta("shadow_ground_anchor")
	var away:=root.to_global(anchor)-Vector2(sample.get("origin",root.to_global(anchor)+Vector2(sample.source)*16.))
	if away.length_squared()<.01:away=-Vector2(sample.source)
	var direction:=root.global_transform.basis_xform_inv(away).normalized()
	var sc:Vector2=cast.get_meta("cast_scale")
	# A low local source yields a substantial but finite projected image;
	# the bound is artistic and is not a real-world light simulation.
	var stretch:=lerpf(.88,.65,smoothstep(35.,205.,away.length()))
	local.transform=_finite_projection(cast,direction,sc,stretch,anchor)
	_update_height_mask(local,cast,sample)
	local.modulate.a=1.
	local.set_meta("beam_source_origin",Vector2(sample.origin))
	local.set_meta("beam_source_id",sample.light.get_instance_id())
	local.show()

static func _update_static_art(cast:Polygon2D)->void:
	var art:=cast.get_meta("source_art") as Sprite2D if cast.has_meta("source_art") else null
	if not is_instance_valid(art) or not art.is_visible_in_tree():
		if cast.has_meta("source_art"):cast.hide();_local_cast(cast,{"source":Vector2.ZERO,"strength":0.})
		return
	cast.show()
	var r:Rect2=cast.get_meta("art_rect")
	var center:=art.to_global(art.get_rect().position+r.get_center())
	var art_sample:=sample_art_light(cast.get_tree(),center)
	var ground:Vector2=cast.get_parent().to_global(Vector2(cast.get_meta("shadow_ground_anchor")))
	var sample:=sample_art_light(cast.get_tree(),ground)
	var visual_extent:=r.size*art.global_scale.abs()
	for delta in [Vector2(-visual_extent.x*.30,0.),Vector2(visual_extent.x*.30,0.),Vector2(0.,-visual_extent.y*.25)]:
		var candidate:=sample_art_light(cast.get_tree(),ground+delta)
		if float(candidate.strength)>float(sample.strength):sample=candidate
	var mat:=cast.get_meta("art_material") as ShaderMaterial if cast.has_meta("art_material") else null
	if mat:
		set_illustration_light(mat,center,r.size*art.global_scale.abs()*.5,art_sample)
	_local_cast(cast,sample)

# Snapshot each posed silhouette on the main thread. For sky-only crowd
# updates the previous exact silhouette remains attached while pure worker
# polygon unions overlap the rendered frame. Join before the next process
# frame; first silhouettes and local-light paths still run synchronously.
static func _apply_actor_contour(cast:Polygon2D,contour:PackedVector2Array)->void:
	if contour.size()<3:return
	cast.polygon=contour;cast.set_meta("pose_silhouette",true);_update_cast(cast,_sky)

static func _finish_actor_contours()->void:
	if _actor_contour_group<0:return
	var start:=Time.get_ticks_usec()
	WorkerThreadPool.wait_for_group_task_completion(_actor_contour_group)
	actor_contour_async_wait_usec+=Time.get_ticks_usec()-start
	var result:Array=_actor_contour_inflight.get("outputs")
	var entries:=_actor_contour_jobs_inflight
	_actor_contour_group=-1
	_actor_contour_inflight=null
	_actor_contour_jobs_inflight=[]
	for i in entries.size():
		var entry:Array=entries[i]
		var cast:=entry[0] as Polygon2D if is_instance_valid(entry[0]) else null
		# Actor may have died, gone offscreen, or already received a
		# new synchronous flashlight/pose outline. Never apply stale work.
		if not is_instance_valid(cast) or not cast.is_inside_tree() or not cast.is_visible_in_tree() or int(cast.get_meta("actor_contour_serial",-1))!=int(entry[1]):continue
		_apply_actor_contour(cast,result[i])

static func _flush_actor_contours()->void:
	_actor_contour_flush_pending=false
	if _actor_contour_group>=0:_finish_actor_contours()
	var entries:=_pending_actor_contours
	_pending_actor_contours=[]
	var jobs:Array=[]
	var valid:Array=[]
	for entry in entries:
		var cast:=entry[0] as Polygon2D if is_instance_valid(entry[0]) else null
		if not is_instance_valid(cast) or not cast.is_inside_tree() or not cast.is_visible_in_tree() or int(cast.get_meta("actor_contour_serial",-1))!=int(entry[1]):continue
		valid.append(entry)
		jobs.append([entry[2],entry[3]])
	if jobs.is_empty():return
	var workers:=mini(4,maxi(1,ceili(float(OS.get_processor_count())*.5)))
	var batch:=CONTOUR_BATCH.new()
	if jobs.size()>=4 and workers>=2:
		_actor_contour_inflight=batch
		_actor_contour_jobs_inflight=valid
		_actor_contour_group=batch.start_group(jobs,workers)
		actor_contour_parallel_jobs+=jobs.size()
		actor_contour_async_batches+=1
		var tree:SceneTree=valid[0][0].get_tree()
		if not tree.process_frame.is_connected(_finish_actor_contours):
			tree.process_frame.connect(_finish_actor_contours,CONNECT_ONE_SHOT)
		return
	var result:Array=batch.run(jobs,workers)
	for i in valid.size():
		var cast:=valid[i][0] as Polygon2D
		if is_instance_valid(cast):_apply_actor_contour(cast,result[i])

# Immutable geometry values remain exact; atlas mutation invalidates this
# faster lookup, and the original footprint cache remains the source of truth.
static func actor_part_outline(part:Sprite2D,inv:Transform2D,ground:Vector2,size:Vector2)->PackedVector2Array:
	var tex:=part.texture
	var outline:PackedVector2Array
	var local_points:PackedVector2Array
	var rect:=part.get_rect()
	var flip_h:=part.flip_h
	var flip_v:=part.flip_v
	if tex is AtlasTexture and tex.atlas:
		var id:=tex.get_instance_id()
		var region:Rect2=tex.region
		var atlas_id:int=tex.atlas.get_instance_id()
		var cached:Array=_actor_outline_cache.get(id,[])
		if cached.size()>=3 and cached[0]==region and cached[1]==atlas_id:
			outline=cached[2]
		else:
			outline=footprint(tex).contour
			if _actor_outline_cache.size()>=ACTOR_OUTLINE_CACHE_LIMIT:_actor_outline_cache.clear()
			cached=[region,atlas_id,outline]
			_actor_outline_cache[id]=cached
		# The rect-relative point and mirroring are independent of pose.
		# Preserve the original floating-point operations and order; only
		# reuse their identical input to the live affine transform.
		if cached.size()==7 and cached[3]==rect and cached[4]==flip_h and cached[5]==flip_v:
			local_points=cached[6]
		else:
			for q in outline:
				if flip_h:q.x=rect.size.x-q.x
				if flip_v:q.y=rect.size.y-q.y
				local_points.append(rect.position+q)
			cached.resize(7)
			cached[3]=rect
			cached[4]=flip_h
			cached[5]=flip_v
			cached[6]=local_points
		var xf:=inv*part.global_transform
		var poly:=PackedVector2Array()
		for q in local_points:
			poly.append((xf*q-ground)/size)
		return poly
	# Non-atlas textures retain the original path.
	outline=footprint(tex).contour
	var xf:=inv*part.global_transform
	var poly:=PackedVector2Array()
	for q in outline:
		if flip_h:q.x=rect.size.x-q.x
		if flip_v:q.y=rect.size.y-q.y
		poly.append((xf*(rect.position+q)-ground)/size)
	return poly

static func update_actor_art_light(cast:Polygon2D,rig:Node2D,parts:Array,mat:ShaderMaterial,height:float,width:float,ground:Vector2,update_shape:bool,crowd_eligible:bool=false,damaged_material_eligible:bool=false)->void:
	if not is_instance_valid(cast):return
	var root:=cast.get_parent() as Node2D
	var center:=root.to_global(ground-Vector2(0,height*.50))
	var cam_rect:=_camera_rect(cast.get_tree(),260.0)
	if cam_rect.size.x>0. and not cam_rect.has_point(center):
		cast.visible=false
		return
	cast.visible=true
	var sample:=sample_art_light(cast.get_tree(),center)
	var extent:=Vector2(width*.65,height*.50)
	# Exact original private material for flashlight beams, spawn clipping,
	# special rendering, or normal sparse crowds. Only identical sky-only
	# illumination is batched; all art and relative z layers stay in place.
	# Material batching and contour scheduling are independent. Remaining
	# native parts can batch after an arm/leg is missing; the old exact
	# contour path below still uses only the original crowd_eligible flag.
	var using_shared:bool=(crowd_eligible or damaged_material_eligible) and not is_instance_valid(sample.get("light")) and _use_crowd_field(cast,parts,center,extent,mat)
	if not using_shared:
		restore_crowd_field(parts,mat)
		set_illustration_light(mat,center,extent,sample)
	elif damaged_material_eligible and not crowd_eligible:
		# A detached illustration keeps the actor's private material. Its
		# field continues to follow the exact old private-light updates.
		set_illustration_light(mat,center,extent,sample)
	# With no active lights the second sample cannot replace the first.
	if not _active_lights.is_empty():
		var ground_sample:=sample_art_light(cast.get_tree(),root.to_global(ground))
		if float(ground_sample.strength)>float(sample.strength):sample=ground_sample
	if update_shape and is_instance_valid(rig):
		# Compose the actual alpha outlines of visible art parts into one
		# projected silhouette. No hitboxes or navigation geometry are used.
		var polys:Array[PackedVector2Array]=[]
		var all_points:=PackedVector2Array()
		var inv:=root.global_transform.affine_inverse()
		var size:Vector2=cast.get_meta("cast_scale",Vector2(width,height))
		for item in parts:
			var part:=item as Sprite2D
			if not is_instance_valid(part) or not part.is_visible_in_tree() or not part.texture:continue
			var poly:=actor_part_outline(part,inv,ground,size)
			if poly.size()<3:continue
			all_points.append_array(poly)
			polys.append(poly)
		_actor_contour_serial+=1
		cast.set_meta("actor_contour_serial",_actor_contour_serial)
		if all_points.size()>=3:
			# Preserve synchronous first silhouettes and every local-light
			# projection. Sky-only crowd silhouettes use the identical union.
			if crowd_eligible and cast.has_meta("pose_silhouette") and not is_instance_valid(sample.get("light")) and OS.get_processor_count()>=4:
				_pending_actor_contours.append([cast,_actor_contour_serial,polys,all_points])
				if not _actor_contour_flush_pending:
					_actor_contour_flush_pending=true
					_flush_actor_contours.call_deferred()
			else:_apply_actor_contour(cast,CONTOUR_BATCH.combine(polys,all_points))
	_local_cast(cast,sample)

# Legacy frame animation (including the existing custom animated boss art)
# uses its actual current alpha frame, not an actor-sized substitute.
static func update_frame_art_light(cast:Polygon2D,art:AnimatedSprite2D,mat:ShaderMaterial,ground:Vector2,update_shape:bool)->void:
	if not is_instance_valid(art) or not art.sprite_frames or not art.sprite_frames.has_animation(art.animation):return
	var tex:=art.sprite_frames.get_frame_texture(art.animation,art.frame)
	if not tex:return
	var f:=footprint(tex)
	var rect:Rect2=f.rect
	var offset:=art.offset-Vector2(tex.get_size())*.5 if art.centered else art.offset
	var center:=art.to_global(offset+rect.get_center())
	var extent:=rect.size*art.global_scale.abs()*.5
	var sample:=sample_art_light(cast.get_tree(),center)
	set_illustration_light(mat,center,extent,sample)
	var ground_sample:=sample_art_light(cast.get_tree(),(cast.get_parent() as Node2D).to_global(ground))
	if float(ground_sample.strength)>float(sample.strength):sample=ground_sample
	var size:=Vector2(maxf(6.,extent.x*2.),maxf(8.,extent.y*2.))
	cast.set_meta("cast_scale",size)
	if update_shape:
		var root:=cast.get_parent() as Node2D
		var xf:=root.global_transform.affine_inverse()*art.global_transform
		var poly:=PackedVector2Array()
		for q in f.contour:
			if art.flip_h:q.x=tex.get_width()-q.x
			if art.flip_v:q.y=tex.get_height()-q.y
			poly.append((xf*(offset+q)-ground)/size)
		if poly.size()>=3:
			cast.polygon=poly;cast.set_meta("pose_silhouette",true)
	_update_cast(cast,_sky)
	_local_cast(cast,sample)

static func hide_actor_local_cast(cast:Polygon2D)->void:
	if is_instance_valid(cast):_local_cast(cast,{"source":Vector2.ZERO,"strength":0.})

static func _update_cast(node:CanvasItem,sky:Dictionary)->void:
	var direction:Vector2=sky.direction
	var length:float=sky.length
	var strength:float=sky.strength
	if node.has_meta("bridge_footprint"):
		var corners:PackedVector2Array=node.get_meta("bridge_footprint")
		var parent:=node.get_parent() as Node2D
		var shift:=direction.rotated(-parent.global_rotation)*length*13.
		var polygon:=PackedVector2Array()
		for q in corners:polygon.append(q);polygon.append(q+shift)
		(node as Polygon2D).polygon=Geometry2D.convex_hull(polygon)
	elif node.has_meta("cast_scale"):
		var parent:=node.get_parent() as Node2D
		var local_dir:=parent.global_transform.basis_xform_inv(direction).normalized()
		var sc:Vector2=node.get_meta("cast_scale")
		var profile:float=node.get_meta("cast_profile")
		var anchor:Vector2=node.get_meta("shadow_ground_anchor")
		(node as Polygon2D).transform=_finite_projection(node as Polygon2D,local_dir,sc,length*profile,anchor)
	if node is Polygon2D:
		if node.has_meta("source_art"):_update_alpha_foundation(node,node)
		elif node.has_meta("pose_silhouette"):_actor_foundation(node,node)
	var c:Color=node.modulate
	c.a=float(node.get_meta("shadow_day_alpha",.2))*strength
	node.modulate=c

static func foliage_material()->ShaderMaterial:
	if not _foliage_material:
		_foliage_material=ShaderMaterial.new();_foliage_material.shader=FOLIAGE_SHADER
		_update_foliage()
	return _foliage_material

static func foliage_local_material()->ShaderMaterial:
	if not _foliage_local_material:
		_foliage_local_material=ShaderMaterial.new();_foliage_local_material.shader=FOLIAGE_LOCAL_SHADER
		_foliage_local_material.set_shader_parameter("beam_texture",BEAM_ART)
	return _foliage_local_material

const LOCAL_FOLIAGE := &"local_foliage_shadows"

static func _update_foliage_local(tree:SceneTree)->void:
	if not _foliage_local_material:return
	if _foliage_rows_x.size()!=4:
		_foliage_rows_x.resize(4);_foliage_rows_y.resize(4);_foliage_origins.resize(4)
	var count:=0
	for candidate in tree.get_nodes_in_group(CHEST_LIGHTS):
		if count>=4:break
		if not candidate is PointLight2D or not candidate.enabled or not candidate.is_visible_in_tree() or candidate.energy<=.01:continue
		var light:=candidate as PointLight2D
		if light.texture!=BEAM_ART:continue
		var inverse:=light.global_transform.affine_inverse()
		var size:=Vector2(light.texture.get_size())*maxf(.01,light.texture_scale)
		_foliage_rows_x[count]=Vector4(inverse.x.x/size.x,inverse.y.x/size.x,(inverse.origin.x-light.offset.x)/size.x+.5,light.energy*2.)
		_foliage_rows_y[count]=Vector4(inverse.x.y/size.y,inverse.y.y/size.y,(inverse.origin.y-light.offset.y)/size.y+.5,1.)
		_foliage_origins[count]=light.global_position;count+=1
	# No flashlight means the entire local pass is transparent.
	for layer in tree.get_nodes_in_group(LOCAL_FOLIAGE):
		layer.visible = count > 0
	_set_param(_foliage_local_material,"beam_count",count)
	_set_param(_foliage_local_material,"beam_rows_x",_foliage_rows_x)
	_set_param(_foliage_local_material,"beam_rows_y",_foliage_rows_y)
	_set_param(_foliage_local_material,"beam_origins",_foliage_origins)

static func _update_foliage()->void:
	if not _foliage_material:return
	_set_param(_foliage_material,"cast_dir",_sky.direction)
	_set_param(_foliage_material,"cast_length",clampf(float(_sky.length)*.52,.20,.63))
	_set_param(_foliage_material,"shadow_strength",lerpf(.92,.56,float(_sky.darkness))*lerpf(1.,.51,float(_sky.get("cloudiness",0.))))

static func player_light_bit(index:int)->int:
	return 1<<clampi(index,1,4)

static func volume_cast(root:Node2D,kind:String,ground:Vector2,width:float,height:float)->Polygon2D:
	var cast:=Polygon2D.new();cast.name="VolumeCelestialShadow";cast.color=Color(.075,.095,.052,1.);cast.antialiased=true;cast.z_index=-4
	if kind=="mech":
		if _vol_poly_mech.is_empty():
			_vol_poly_mech=PackedVector2Array([Vector2(-.45,0),Vector2(-.42,-.33),Vector2(-.65,-.48),Vector2(-.63,-.77),Vector2(-.39,-.82),Vector2(-.32,-1),Vector2(.32,-1),Vector2(.39,-.82),Vector2(.63,-.77),Vector2(.65,-.48),Vector2(.42,-.33),Vector2(.45,0)])
		cast.polygon=_vol_poly_mech
	elif kind=="jeep":
		if _vol_poly_jeep.is_empty():
			_vol_poly_jeep=PackedVector2Array([Vector2(-.47,0),Vector2(-.56,-.27),Vector2(-.48,-.48),Vector2(-.31,-.50),Vector2(-.30,-.85),Vector2(.27,-.88),Vector2(.39,-.52),Vector2(.53,-.42),Vector2(.55,-.16),Vector2(.47,0)])
		cast.polygon=_vol_poly_jeep
	else:
		if _vol_poly_default.is_empty():
			_vol_poly_default=PackedVector2Array([Vector2(-.50,0),Vector2(-.51,-.42),Vector2(-.36,-.65),Vector2(-.20,-.94),Vector2(.20,-.94),Vector2(.36,-.65),Vector2(.51,-.42),Vector2(.50,0)])
		cast.polygon=_vol_poly_default
	cast.set_meta("shadow_day_alpha",.23);cast.set_meta("cast_profile",.48)
	cast.set_meta("cast_scale",Vector2(width,height));cast.set_meta("shadow_ground_anchor",ground)
	root.add_child(cast);cast.add_to_group(GROUP);_update_cast(cast,_sky)
	return cast

static func refresh_cast(cast:Polygon2D)->void:
	if is_instance_valid(cast):_update_cast(cast,_sky)

static func actor_cast(root:Node2D)->Polygon2D:
	var cast:=Polygon2D.new()
	cast.name="ActorCelestialShadow";cast.color=Color(.075,.095,.052,1.);cast.antialiased=true;cast.z_index=-4
	cast.set_meta("shadow_day_alpha",.24)
	cast.set_meta("cast_profile",.48)
	root.add_child(cast);cast.add_to_group(GROUP)
	return cast

static func update_actor_cast(cast:Polygon2D,ground:Vector2,width:float,height:float,crawl:bool=false)->void:
	var size:=Vector2(roundf(maxf(width,5.)*2.)*.5,roundf(maxf(height,8.)*2.)*.5)
	var step_ground:=Vector2(roundf(ground.x*4.)*.25,roundf(ground.y*4.)*.25)
	if cast.get_meta("cast_scale",Vector2.ZERO)==size and cast.get_meta("shadow_ground_anchor",Vector2.INF)==step_ground and cast.get_meta("crawl_shape",not crawl)==crawl:return
	if not cast.has_meta("crawl_shape") or cast.get_meta("crawl_shape")!=crawl:
		if crawl:
			if _actor_poly_crawl.is_empty():
				_actor_poly_crawl=PackedVector2Array([Vector2(-.58,0),Vector2(-.65,-.42),Vector2(-.36,-.68),Vector2(.16,-.76),Vector2(.43,-1),Vector2(.60,-.78),Vector2(.64,-.33),Vector2(.35,0)])
			cast.polygon=_actor_poly_crawl
		else:
			if _actor_poly_stand.is_empty():
				_actor_poly_stand=PackedVector2Array([Vector2(-.40,0),Vector2(-.36,-.32),Vector2(-.64,-.53),Vector2(-.60,-.69),Vector2(-.38,-.72),Vector2(-.44,-.96),Vector2(-.28,-1),Vector2(.28,-1),Vector2(.45,-.96),Vector2(.41,-.73),Vector2(.60,-.69),Vector2(.64,-.53),Vector2(.37,-.32),Vector2(.40,0),Vector2(.08,0),Vector2(0,-.18),Vector2(-.08,0)])
			cast.polygon=_actor_poly_stand
		cast.set_meta("crawl_shape",crawl)
	cast.set_meta("cast_scale",size)
	cast.set_meta("shadow_ground_anchor",step_ground)
	_update_cast(cast,_sky)

static func body_occluder(root:Node2D,mask:int=FLASHLIGHT_MASK)->LightOccluder2D:
	var occ:=LightOccluder2D.new();occ.name="BodyLightOccluder"
	occ.occluder=OccluderPolygon2D.new()
	occ.occluder_light_mask=0;occ.sdf_collision=false;occ.visible=false
	occ.set_meta("occluder_alive",true)
	root.add_child(occ);occ.add_to_group(CREATURE_OCCLUDERS)
	return occ

static func update_body_occluder(occ:LightOccluder2D,ground:Vector2,width:float,depth:float,mask:int,alive:bool)->void:
	var step_ground:=Vector2(roundf(ground.x*4.)*.25,roundf(ground.y*4.)*.25)
	if occ.position!=step_ground:occ.position=step_ground
	if occ.occluder_light_mask!=0:occ.occluder_light_mask=0
	if occ.get_meta("occluder_alive",not alive)!=alive:occ.set_meta("occluder_alive",alive)
	occ.visible=false
	var dims:=Vector2(roundf(width),roundf(depth))
	if occ.get_meta("occluder_dims",Vector2.ZERO)==dims:return
	occ.set_meta("occluder_dims",dims)
	var polygon:=PackedVector2Array()
	for i in 8:polygon.append(Vector2.from_angle(float(i)*TAU/8.)*Vector2(maxf(3.,dims.x)*.5,maxf(3.,dims.y)*.5))
	occ.occluder.polygon=polygon

static func _update_body_visibility(tree:SceneTree)->void:
	# Legacy non-rendering placeholders: only projected art casts shadow.
	for occ in tree.get_nodes_in_group(CREATURE_OCCLUDERS):occ.visible=false

static func current_sky()->Dictionary:
	return _sky

static func apply_phase(tree:SceneTree,elapsed:float,force:bool=false,cloudiness:float=0.0)->void:
	_phase_elapsed=elapsed
	_poll_height_jobs()
	if force:_light_frame=-1
	var cloud:=clampf(cloudiness,0.,1.)
	var sky_due:=force or absf(elapsed-_last_phase_update)>=.75 or absf(cloud-_last_cloudiness)>=.045
	if sky_due:
		_last_phase_update=elapsed;_last_cloudiness=cloud
		_sky=DayNightCycle.sky_shadow_at(elapsed)
		_sky["cloudiness"]=cloud
		_sky["strength"]=float(_sky.strength)*lerpf(1.,.30,cloud)
		_sky["length"]=float(_sky.length)*lerpf(1.,.72,cloud)
		_update_foliage()
		_update_body_visibility(tree)
	# Only the authored projections follow a moving visible local light.
	# At clear daytime the static props update only with the celestial clock.
	var local_due:=absf(DayNightCycle.difference(elapsed,_last_art_update))>=.25 and (float(_sky.darkness)>.12 or not tree.get_nodes_in_group(ART_LIGHTS).is_empty())
	if sky_due or local_due:
		_last_art_update=elapsed
		var cam_rect:=_camera_rect(tree,260.0)
		var has_cam:=not force and cam_rect.size.x>0.0
		for node in tree.get_nodes_in_group(GROUP):
			if not node is Polygon2D:continue
			if has_cam:
				var in_view:=cam_rect.has_point(node.global_position)
				node.visible=in_view
				if not in_view:
					if node.has_meta("local_art_cast"):
						var local_c:=node.get_meta("local_art_cast") as Polygon2D
						if is_instance_valid(local_c):local_c.hide()
					continue
			else:
				node.visible=true
			if sky_due:_update_cast(node,_sky)
			if node.has_meta("source_art"):
				_update_static_art(node)
		_update_foliage_local(tree)

static func apply_darkness(tree:SceneTree,darkness:float)->void:
	apply_phase(tree,450. if darkness>=.5 else 150.,true)
