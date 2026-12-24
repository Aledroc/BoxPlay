extends Node2D
var failures:Array[String]=[]
func check(ok:bool,msg:String)->void:
	if not ok:failures.append(msg)
func _ready()->void:
	var z1=load("res://entities/zombie.tscn").instantiate()
	var z2=load("res://entities/zombie.tscn").instantiate()
	add_child(z1);z1.position=Vector2(100,100);z1.set_physics_process(false);z1.visual_root.set_process(false)
	add_child(z2);z2.position=Vector2(220,100);z2.set_physics_process(false);z2.visual_root.set_process(false)
	await get_tree().process_frame
	var r1=z1.visual_root._body_rig
	var r2=z2.visual_root._body_rig
	for d in range(8):
		r1._set_direction(d);r2._set_direction(d)
		for p in r1._zones:
			var a:LimbHitZone=r1._zones[p]
			var b:LimbHitZone=r2._zones[p]
			check(a.shape_node!=b.shape_node,"independent shape nodes")
			check(a.shape_node.shape==b.shape_node.shape,"immutable resource reused")
			check(a.shape_node.position==b.shape_node.position,"equal local positions")
			var resource:=a.shape_node.shape
			var prev:=a.shape_node.position
			r1._set_direction((d+1)%8)
			check(b.shape_node.shape==resource and b.shape_node.position==prev,"switch on one actor leaves other intact")
			r1._set_direction(d)
			check(a.shape_node.shape==resource and a.shape_node.position==prev,"return to direction reuses exact shape")
	var arm1:LimbHitZone=r1._zones["forearm_left"]
	var arm2:LimbHitZone=r2._zones["forearm_left"]
	arm1.set_active(false)
	await get_tree().physics_frame
	check(arm1.collision_layer==0 and arm2.collision_layer==32,"individual lost limb collision mask")
	z1.queue_free();z2.queue_free()
	var atm:=AtmosphereLayer.new()
	add_child(atm)
	atm.configure([{"pos":Vector2(350,310),"radius":120.}],"jungle",4000,4000,11,false)
	atm.set_night_enabled(true)
	var cam:=Camera2D.new();cam.enabled=true;add_child(cam)
	cam.position=atm._firefly_origins[0];cam.reset_physics_interpolation();cam.force_update_scroll()
	await get_tree().physics_frame
	await get_tree().physics_frame
	cam.force_update_scroll()
	await get_tree().process_frame
	atm._process(.02)
	check(not atm._firefly_lights.is_empty() and atm._firefly_lights[0].enabled,"visible firefly remains enabled")
	cam.position=Vector2(3900,3900);cam.reset_physics_interpolation();cam.force_update_scroll()
	await get_tree().physics_frame
	await get_tree().physics_frame
	cam.force_update_scroll()
	await get_tree().process_frame
	atm._process(.02)
	check(atm._firefly_lights.is_empty(),"offscreen firefly lights release budget")
	cam.position=atm._firefly_origins[0];cam.reset_physics_interpolation();cam.force_update_scroll()
	await get_tree().physics_frame
	await get_tree().physics_frame
	cam.force_update_scroll()
	await get_tree().process_frame
	atm._process(.02)
	check(not atm._firefly_lights.is_empty() and atm._firefly_lights[0].enabled,"returning light reappears")
	atm.set_night_enabled(false);atm._process(.02)
	check(atm._firefly_lights.is_empty(),"daytime releases lights")
	for msg in failures:push_error(msg)
	if failures.is_empty():print("PASS: direction shapes share immutable resource, independent hit layers across actors, viewport firefly culling and return/day transition")
	get_tree().quit(0 if failures.is_empty() else 1)
