extends Node2D
func _ready()->void:run.call_deferred()
func settle()->void:
	await get_tree().process_frame
	await get_tree().physics_frame
	await get_tree().physics_frame
	await get_tree().process_frame
func label(zone:LimbHitZone)->String:
	return str(zone.actor.get_meta("qa_query_index",0))+":"+zone.part_id
func probe_point(zone:LimbHitZone)->Vector2:
	var s:=zone.shape_node.shape
	if s is ConvexPolygonShape2D:
		var mid:=Vector2.ZERO
		for p in s.points:mid+=p
		return zone.shape_node.to_global(mid/maxi(1,s.points.size()))
	return zone.shape_node.global_position
func keys(hits:Array[Dictionary])->Array[String]:
	var out:Array[String]=[]
	for hit in hits:
		var z:=hit.collider as LimbHitZone
		if z:out.append(label(z)+":"+str(hit.shape))
	out.sort()
	return out
func ray_result(frm:Vector2,to:Vector2,inside:bool)->Array:
	var q:=PhysicsRayQueryParameters2D.create(frm,to,LimbHitZone.HIT_LAYER)
	q.collide_with_bodies=false;q.collide_with_areas=true;q.hit_from_inside=inside
	var ex:Array[RID]=[]
	var rows:Dictionary={}
	var first:Array=[]
	for i in 32:
		q.exclude=ex
		var h:=get_world_2d().direct_space_state.intersect_ray(q)
		if h.is_empty():break
		var z:=h.collider as LimbHitZone
		if not z:break
		var row:Array=[label(z),h.position,h.normal,h.shape]
		if i==0:first=row
		rows[label(z)]=row
		ex.append(z.get_rid())
	var labels:Array=rows.keys();labels.sort()
	var all:Array=[]
	for key in labels:all.append(rows[key])
	return [first,all]
func make_actor(index:int,where:Vector2)->CreatureBase:
	var z:=load("res://entities/zombie.tscn").instantiate() as CreatureBase
	add_child(z);z.set_physics_process(false);z.visual_root.set_process(false)
	z.set_meta("qa_query_index",index)
	z.global_position=where;z.is_emerging=false
	return z
func run()->void:
	var z:=make_actor(1,Vector2(200,200))
	var z2:=make_actor(2,Vector2(217,207))
	var rig:Node2D=z.visual_root._body_rig
	var second:Node2D=z2.visual_root._body_rig
	second.update_pose(2,Vector2.DOWN,Vector2.ZERO,false,false,.033,Color.WHITE)
	var geom:=HashingContext.new();geom.start(HashingContext.HASH_SHA256)
	var outside:=HashingContext.new();outside.start(HashingContext.HASH_SHA256)
	var inside:=HashingContext.new();inside.start(HashingContext.HASH_SHA256)
	var checked:=0;var failures:=0
	var shape:=CircleShape2D.new();shape.radius=.8
	var point_q:=PhysicsPointQueryParameters2D.new()
	point_q.collision_mask=LimbHitZone.HIT_LAYER
	point_q.collide_with_bodies=false;point_q.collide_with_areas=true
	var shape_q:=PhysicsShapeQueryParameters2D.new()
	shape_q.shape=shape;shape_q.collision_mask=LimbHitZone.HIT_LAYER
	shape_q.collide_with_bodies=false;shape_q.collide_with_areas=true
	for skin in ["zombie","runner","devil","screamer","spitter","swamper","bomber","tank"]:
		if not rig.configure(skin,z.visual_root.char_sprite.scale,z.visual_root.char_sprite.offset):failures+=1;continue
		z.is_dead=false;z.apply_limb_mask(0,false);rig.reset_life_pose()
		rig.set_gait_identity(301,"normal",2)
		for state in 5:
			if state==1:z.apply_limb_mask(12,false)
			elif state==2:z.apply_limb_mask(0,false)
			elif state==3:z.is_dead=true;rig.disable_hit_zones()
			elif state==4:z.is_dead=false;rig.reset_life_pose()
			for dir in [0,2,4,6]:
				var f:=Vector2.RIGHT.rotated(dir*TAU/8.)
				rig.update_pose(dir,f,f*70.,false,false,.033,Color.WHITE)
				if state==3:rig.disable_hit_zones()
				z.global_position+=Vector2(7,3)
				z2.global_position=z.global_position+Vector2(17,7)
				await settle()
				for part in rig.ORDER:
					var zone:LimbHitZone=rig._zones[part]
					var at:=probe_point(zone)
					point_q.position=at;shape_q.transform=Transform2D(0.,at)
					var pts:=keys(get_world_2d().direct_space_state.intersect_point(point_q,64))
					var shapes:=keys(get_world_2d().direct_space_state.intersect_shape(shape_q,64))
					if pts.has(label(zone)+":0")!=zone._enabled:failures+=1
					if shapes.has(label(zone)+":0")!=zone._enabled:failures+=1
					var row:Array=[skin,state,dir,part,zone._enabled,pts,shapes]
					geom.update(var_to_bytes(row))
					var vec:=Vector2(90,47).rotated(f.angle())
					var regular:=ray_result(at-vec,at+vec,false)
					var inner:=ray_result(at,at+vec,true)
					# Every exact hit location/normal and RID exclusion set.
					geom.update(var_to_bytes([regular[1],inner[1]]))
					outside.update(var_to_bytes(regular[0]))
					inside.update(var_to_bytes(inner[0]))
					checked+=1
	print("QUERY_ONLY_EXACT checked=",checked," failures=",failures," geometry=",geom.finish().hex_encode()," outside_first=",outside.finish().hex_encode()," inside_first=",inside.finish().hex_encode())
	get_tree().quit(0 if failures==0 else 1)
