extends Node2D
const GROUP:=preload("res://tests/qa_limb_group.gd")
func _ready()->void:run.call_deferred()
func settle()->void:
	await get_tree().process_frame
	await get_tree().physics_frame
	await get_tree().physics_frame
	await get_tree().process_frame
func probe(zone:LimbHitZone)->Vector2:
	var s:=zone.shape_node.shape
	if s is ConvexPolygonShape2D:
		var mid:=Vector2.ZERO
		for p in s.points:mid+=p
		return zone.shape_node.to_global(mid/maxi(1,s.points.size()))
	return zone.shape_node.global_position
func detected(zone:LimbHitZone,group:Area2D)->bool:
	var q:=PhysicsPointQueryParameters2D.new()
	q.position=probe(zone);q.collision_mask=LimbHitZone.HIT_LAYER
	q.collide_with_bodies=false;q.collide_with_areas=true
	for hit in get_world_2d().direct_space_state.intersect_point(q,64):
		if hit.collider==zone:return true
		if group!=null and hit.collider==group and group.resolve(hit.shape)==zone:return true
	return false
func run()->void:
	var z:=load("res://entities/zombie.tscn").instantiate() as CreatureBase
	add_child(z);z.set_physics_process(false);z.visual_root.set_process(false)
	z.global_position=Vector2(200,200);z.is_emerging=false
	var rig:Node2D=z.visual_root._body_rig
	var group:Area2D
	var candidate:=OS.get_cmdline_user_args().has("--candidate")
	var failures:=0
	var checked:=0
	var active_rids:=0
	for skin in ["zombie","runner","devil","screamer","spitter","swamper","bomber","tank"]:
		if not rig.configure(skin,z.visual_root.char_sprite.scale,z.visual_root.char_sprite.offset):failures+=1;continue
		z.is_dead=false;z.apply_limb_mask(0,false);rig.reset_life_pose()
		if candidate and group==null:
			group=GROUP.new()
			group.setup(rig)
		for state in 5:
			if state==1:z.apply_limb_mask(12,false)
			elif state==2:z.apply_limb_mask(0,false)
			elif state==3:z.is_dead=true;rig.disable_hit_zones()
			elif state==4:z.is_dead=false;rig.reset_life_pose()
			for dir in [0,2,4,6]:
				var f:=Vector2.RIGHT.rotated(dir*TAU/8.)
				rig.update_pose(dir,f,f*70.,false,false,.033,Color.WHITE)
				if state==3:rig.disable_hit_zones()
				z.global_position+=Vector2(11,7)
				if candidate:group.sync()
				await settle()
				for part in rig.ORDER:
					var zone:LimbHitZone=rig._zones[part]
					checked+=1
					if detected(zone,group)!=zone._enabled:failures+=1
					if candidate:
						var owner:int=group.owners[part]
						if group.shape_owner_get_shape(owner,0)!=zone.shape_node.shape:failures+=1
						var expected:=zone.shape_node.global_transform
						var actual:Transform2D=group.global_transform*group.shape_owner_get_transform(owner)
						if not expected.is_equal_approx(actual):failures+=1
						if PhysicsServer2D.area_get_space(zone.get_rid()).is_valid():failures+=1
					elif PhysicsServer2D.area_get_space(zone.get_rid()).is_valid():active_rids+=1
	print("GROUPED_LIMB_EXACT checked=",checked," candidate=",candidate," legacy_active_rid_checks=",active_rids," failures=",failures)
	get_tree().quit(0 if failures==0 else 1)
