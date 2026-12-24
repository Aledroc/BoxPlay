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
static var _phase_elapsed:=150.0
static var _last_phase_update:=-10000.0
static var _last_cloudiness:=-1.0
static var _sky:Dictionary=DayNightCycle.sky_shadow_at(150.0)
static var _foliage_material:ShaderMaterial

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
		projected.append(point-anchor)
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
	# A real native 2D light occluder is a separate ground footprint, shared
	# by every player's directed chest light. It never uses the projected
	# sun silhouette or the full sprite bounding rectangle.
	var footprint_points:=PackedVector2Array()
	var support_points:=_supports(kind,tex)
	if support_points.size()>0:
		for support in support_points:
			var uv:=Vector2(support.x,support.y)
			if art.flip_h:uv.x=1.-uv.x
			if art.flip_v:uv.y=1.-uv.y
			var art_local:=art.get_rect().position+uv*Vector2(tex.get_size())
			var pt:Vector2=art_local if root==art else art.transform*art_local
			var w:=maxf(4.,r.size.x*sc.x*support.z)
			for i in range(6):footprint_points.append(pt+Vector2.from_angle(float(i)*TAU/6.)*Vector2(w*.48,w*.22))
	else:
		var w:=maxf(5.,r.size.x*sc.x*p.x)
		# Lower opaque contour compressed into the ground plane. This gives
		# the irregular footprint of rocks and fallen logs; palms use trunk
		# width rather than their aerial canopy.
		for q in contour:
			if q.y<r.end.y-r.size.y*.31:continue
			var delta:=q-Vector2(f.anchor)
			if art.flip_h:delta.x=-delta.x
			var point:=ground+Vector2(clampf(delta.x*sc.x,-w*.5,w*.5),clampf(delta.y*sc.y*.30,-w*.26,w*.12))
			footprint_points.append(point)
		for i in range(8):footprint_points.append(ground+Vector2.from_angle(float(i)*TAU/8.)*Vector2(w*.40,w*.16))
	var hull:=Geometry2D.convex_hull(footprint_points)
	if hull.size()>3 and hull[0].is_equal_approx(hull[hull.size()-1]):hull.remove_at(hull.size()-1)
	if hull.size()>=3:
		var occluder:=LightOccluder2D.new()
		occluder.name="GroundLightOccluder"
		var occlusion:=OccluderPolygon2D.new();occlusion.polygon=hull
		occluder.occluder=occlusion
		occluder.occluder_light_mask=FLASHLIGHT_MASK
		occluder.sdf_collision=false
		occluder.set_meta("ground_shadow",true)
		occluder.set_meta("ground_occluder_anchor",ground)
		occluder.set_meta("ground_kind",kind)
		root.add_child(occluder)
	var contacts:Array[Sprite2D]=[]
	var contact_z:=mini(z+1,-1 if root==art else art.z_index-1)
	if support_points.is_empty():
		var w:=maxf(5.,r.size.x*sc.x*p.x)
		contacts.append(contact_only(root,ground,w,w*.28,contact_z))
	else:
		for support in support_points:
			var uv:=Vector2(support.x,support.y)
			if art.flip_h:uv.x=1.-uv.x
			if art.flip_v:uv.y=1.-uv.y
			var art_local:=art.get_rect().position+uv*Vector2(tex.get_size())
			var ground_pt:Vector2=art_local if root==art else art.transform*art_local
			var w:=r.size.x*sc.x*support.z
			var contact:=contact_only(root,ground_pt,w,w*.34,contact_z)
			contact.name="GroundSupport_"+str(contacts.size())
			contacts.append(contact)
	return {"cast":cast,"contacts":contacts,"anchor":ground}

static func contact_only(root:Node2D,ground:Vector2,w:float,d:float,z:int=-1)->Sprite2D:
	var contact:=Sprite2D.new()
	contact.name="GroundContactShadow"
	contact.texture=CONTACT
	contact.position=ground
	contact.scale=Vector2(maxf(w,4.)/144.,maxf(d,3.)/56.)
	contact.modulate=Color(1,1,1,.80)
	contact.set_meta("ground_shadow",true)
	contact.z_index=z
	root.add_child(contact)
	return contact

static func clear(root:Node)->void:
	for child in root.get_children():
		if child.has_meta("ground_shadow"):
			root.remove_child(child)
			child.queue_free()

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
		var lateral:=Vector2(local_dir.y,-local_dir.x)
		var sc:Vector2=node.get_meta("cast_scale")
		var profile:float=node.get_meta("cast_profile")
		var anchor:Vector2=node.get_meta("shadow_ground_anchor")
		(node as Polygon2D).transform=Transform2D(lateral*sc.x*.86,-local_dir*sc.y*length*profile,anchor)
	var c:Color=node.modulate
	c.a=float(node.get_meta("shadow_day_alpha",.2))*strength
	node.modulate=c

static func foliage_material()->ShaderMaterial:
	if not _foliage_material:
		_foliage_material=ShaderMaterial.new();_foliage_material.shader=FOLIAGE_SHADER
		_update_foliage()
	return _foliage_material

static func _update_foliage()->void:
	if not _foliage_material:return
	_foliage_material.set_shader_parameter("cast_dir",_sky.direction)
	_foliage_material.set_shader_parameter("cast_length",float(_sky.length)*.72)
	_foliage_material.set_shader_parameter("shadow_strength",lerpf(.92,.56,float(_sky.darkness))*lerpf(1.,.51,float(_sky.get("cloudiness",0.))))

static func player_light_bit(index:int)->int:
	return 1<<clampi(index,1,4)

static func volume_cast(root:Node2D,kind:String,ground:Vector2,width:float,height:float)->Polygon2D:
	var cast:=Polygon2D.new();cast.name="VolumeCelestialShadow";cast.color=Color(.075,.095,.052,1.);cast.antialiased=true;cast.z_index=-4
	if kind=="mech":
		cast.polygon=PackedVector2Array([Vector2(-.45,0),Vector2(-.42,-.33),Vector2(-.65,-.48),Vector2(-.63,-.77),Vector2(-.39,-.82),Vector2(-.32,-1),Vector2(.32,-1),Vector2(.39,-.82),Vector2(.63,-.77),Vector2(.65,-.48),Vector2(.42,-.33),Vector2(.45,0)])
	elif kind=="jeep":
		cast.polygon=PackedVector2Array([Vector2(-.47,0),Vector2(-.56,-.27),Vector2(-.48,-.48),Vector2(-.31,-.50),Vector2(-.30,-.85),Vector2(.27,-.88),Vector2(.39,-.52),Vector2(.53,-.42),Vector2(.55,-.16),Vector2(.47,0)])
	else:
		cast.polygon=PackedVector2Array([Vector2(-.50,0),Vector2(-.51,-.42),Vector2(-.36,-.65),Vector2(-.20,-.94),Vector2(.20,-.94),Vector2(.36,-.65),Vector2(.51,-.42),Vector2(.50,0)])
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
			cast.polygon=PackedVector2Array([Vector2(-.58,0),Vector2(-.65,-.42),Vector2(-.36,-.68),Vector2(.16,-.76),Vector2(.43,-1),Vector2(.60,-.78),Vector2(.64,-.33),Vector2(.35,0)])
		else:
			cast.polygon=PackedVector2Array([Vector2(-.40,0),Vector2(-.36,-.32),Vector2(-.64,-.53),Vector2(-.60,-.69),Vector2(-.38,-.72),Vector2(-.44,-.96),Vector2(-.28,-1),Vector2(.28,-1),Vector2(.45,-.96),Vector2(.41,-.73),Vector2(.60,-.69),Vector2(.64,-.53),Vector2(.37,-.32),Vector2(.40,0),Vector2(.08,0),Vector2(0,-.18),Vector2(-.08,0)])
		cast.set_meta("crawl_shape",crawl)
	cast.set_meta("cast_scale",size)
	cast.set_meta("shadow_ground_anchor",step_ground)
	_update_cast(cast,_sky)

static func body_occluder(root:Node2D,mask:int=FLASHLIGHT_MASK)->LightOccluder2D:
	var occ:=LightOccluder2D.new();occ.name="BodyLightOccluder"
	occ.occluder=OccluderPolygon2D.new()
	occ.occluder_light_mask=mask;occ.sdf_collision=false;occ.visible=false
	occ.set_meta("occluder_alive",true)
	root.add_child(occ);occ.add_to_group(CREATURE_OCCLUDERS)
	return occ

static func update_body_occluder(occ:LightOccluder2D,ground:Vector2,width:float,depth:float,mask:int,alive:bool)->void:
	var step_ground:=Vector2(roundf(ground.x*4.)*.25,roundf(ground.y*4.)*.25)
	if occ.position!=step_ground:occ.position=step_ground
	if occ.occluder_light_mask!=mask:occ.occluder_light_mask=mask
	if occ.get_meta("occluder_alive",not alive)!=alive:occ.set_meta("occluder_alive",alive)
	if not alive:occ.visible=false
	var dims:=Vector2(roundf(width),roundf(depth))
	if occ.get_meta("occluder_dims",Vector2.ZERO)==dims:return
	occ.set_meta("occluder_dims",dims)
	var polygon:=PackedVector2Array()
	for i in 8:polygon.append(Vector2.from_angle(float(i)*TAU/8.)*Vector2(maxf(3.,dims.x)*.5,maxf(3.,dims.y)*.5))
	occ.occluder.polygon=polygon

static func _update_body_visibility(tree:SceneTree)->void:
	var origins:Array[Vector2]=[]
	if float(_sky.darkness)>.15:
		for light in tree.get_nodes_in_group(CHEST_LIGHTS):
			if light is PointLight2D and light.enabled:origins.append(light.global_position)
	var ranked:Array[Dictionary]=[]
	for occ in tree.get_nodes_in_group(CREATURE_OCCLUDERS):
		if not occ.get_meta("occluder_alive",false) or origins.is_empty():
			occ.visible=false;continue
		var distance:=INF
		for origin in origins:distance=minf(distance,occ.global_position.distance_squared_to(origin))
		if distance>350.*350.:occ.visible=false
		else:ranked.append({"node":occ,"d":distance})
	ranked.sort_custom(func(a:Dictionary,b:Dictionary)->bool:return float(a.d)<float(b.d))
	for i in ranked.size():ranked[i].node.visible=i<MAX_CREATURE_OCCLUDERS

static func current_sky()->Dictionary:
	return _sky

static func apply_phase(tree:SceneTree,elapsed:float,force:bool=false,cloudiness:float=0.0)->void:
	_phase_elapsed=elapsed
	var cloud:=clampf(cloudiness,0.,1.)
	# Re-evaluate only on a phase increment or actual cloud transition.
	# Rain/fog diffuse the direct sky component; the genuine native local
	# light occluders and contact footprints are deliberately not changed.
	if not force and absf(elapsed-_last_phase_update)<.35 and absf(cloud-_last_cloudiness)<.045:return
	_last_phase_update=elapsed
	_last_cloudiness=cloud
	_sky=DayNightCycle.sky_shadow_at(elapsed)
	_sky["cloudiness"]=cloud
	_sky["strength"]=float(_sky.strength)*lerpf(1.,.30,cloud)
	_sky["length"]=float(_sky.length)*lerpf(1.,.72,cloud)
	for node in tree.get_nodes_in_group(GROUP):
		if node is CanvasItem:_update_cast(node,_sky)
	_update_foliage()
	_update_body_visibility(tree)

static func apply_darkness(tree:SceneTree,darkness:float)->void:
	apply_phase(tree,450. if darkness>=.5 else 150.,true)
