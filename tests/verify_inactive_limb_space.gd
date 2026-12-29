extends Node2D
func _ready()->void:run.call_deferred()
func settle()->void:
	await get_tree().process_frame
	await get_tree().physics_frame
	await get_tree().physics_frame
	await get_tree().process_frame
func probe_point(zone:LimbHitZone)->Vector2:
	var s:=zone.shape_node.shape
	if s is ConvexPolygonShape2D:
		var mid:=Vector2.ZERO
		for p in s.points:mid+=p
		return zone.shape_node.to_global(mid/maxi(1,s.points.size()))
	return zone.shape_node.global_position
func detected(zone:LimbHitZone)->bool:
	var q:=PhysicsPointQueryParameters2D.new()
	q.position=probe_point(zone);q.collision_mask=LimbHitZone.HIT_LAYER
	q.collide_with_bodies=false;q.collide_with_areas=true
	for hit in get_world_2d().direct_space_state.intersect_point(q,64):
		if hit.collider==zone:return true
	return false
func run()->void:
	var z:=load("res://entities/zombie.tscn").instantiate() as CreatureBase
	add_child(z);z.set_physics_process(false);z.visual_root.set_process(false)
	z.global_position=Vector2(200,200)
	z.is_emerging=false
	var rig:Node=z.visual_root._body_rig
	var failures:=0
	var checked:=0
	var retired:=0
	var candidate:=OS.get_cmdline_user_args().has("--candidate")
	for skin in ["zombie","runner","devil","screamer","spitter","swamper","bomber","tank"]:
		if not rig.configure(skin,z.visual_root.char_sprite.scale,z.visual_root.char_sprite.offset):failures+=1;continue
		z.is_dead=false;z.apply_limb_mask(0,false)
		rig.reset_life_pose()
		rig.update_pose(0,Vector2.RIGHT,Vector2.ZERO,false,false,.033,Color.WHITE)
		await settle()
		var refs:Dictionary={}
		for key in rig.ORDER:
			var zone:LimbHitZone=rig._zones[key]
			refs[key]=zone.shape_node.shape
			checked+=1
			if not zone._enabled or not PhysicsServer2D.area_get_space(zone.get_rid()).is_valid() or not detected(zone):failures+=1
		z.apply_limb_mask(12,false) # left leg, right arm
		await settle()
		for key in rig.ORDER:
			var zone:LimbHitZone=rig._zones[key]
			var off:bool=zone.limb_id in ["leg_left","arm_right"]
			var in_space:=PhysicsServer2D.area_get_space(zone.get_rid()).is_valid()
			checked+=1
			if off:
				if not in_space:retired+=1
				if zone._enabled or detected(zone) or zone.collision_layer!=0:failures+=1
				if candidate and in_space:failures+=1
			else:
				if not zone._enabled or not in_space or not detected(zone):failures+=1
			if zone.shape_node.shape!=refs[key]:failures+=1
		z.apply_limb_mask(0,false);await settle()
		for key in rig.ORDER:
			var zone:LimbHitZone=rig._zones[key]
			checked+=1
			if not zone._enabled or not PhysicsServer2D.area_get_space(zone.get_rid()).is_valid() or not detected(zone) or zone.shape_node.shape!=refs[key]:failures+=1
		z.is_dead=true;rig.disable_hit_zones();await settle()
		for zone:LimbHitZone in rig._zones.values():
			checked+=1
			if zone._enabled or detected(zone):failures+=1
			if candidate and PhysicsServer2D.area_get_space(zone.get_rid()).is_valid():failures+=1
		z.is_dead=false;rig.reset_life_pose();await settle()
		for zone:LimbHitZone in rig._zones.values():
			checked+=1
			if not zone._enabled or not PhysicsServer2D.area_get_space(zone.get_rid()).is_valid():failures+=1
	print("LIMB_SPACE_EXACT checked=",checked," retired=",retired," failures=",failures)
	get_tree().quit(0 if failures==0 else 1)
