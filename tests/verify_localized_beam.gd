extends Node2D
func _ready()->void:
	var z:=load("res://entities/zombie.tscn").instantiate() as CreatureBase
	z.position=Vector2(230,260)
	add_child(z)
	z.set_physics_process(false)
	z.health=250;z.max_health=250
	await get_tree().physics_frame
	await get_tree().physics_frame
	var rig=z.visual_root.get("_body_rig")
	var head:=rig._zones["head"] as LimbHitZone
	var p:=head.shape_node.global_position
	var rail:=WeaponRailgun.new()
	add_child(rail)
	await get_tree().physics_frame
	var fired:=rail.fire(p-Vector2(85,0),Vector2.RIGHT)
	if not fired or z.is_dead or z.has_lost_limb("head") or not is_equal_approx(z.health,100.0):
		push_error("Actual game beam must resolve x1.5 head damage without unconditional death")
		get_tree().quit(1)
		return
	rail.cooldown_timer=0.0
	await get_tree().physics_frame;await get_tree().physics_frame
	var fired_again:=rail.fire(head.shape_node.global_position-Vector2(85,0),Vector2.RIGHT)
	if not fired_again or not z.is_dead or not z.has_lost_limb("head"):
		push_error("Second head beam exceeding HP must kill")
		get_tree().quit(1)
		return
	print("PASS: actual game beam intersects anatomical head, applies bonus without unconditional kill, later lethal shot")
	get_tree().quit(0)
