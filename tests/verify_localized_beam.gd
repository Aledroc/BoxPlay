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
	if not fired or not z.is_dead or not z.has_lost_limb("head"):
		push_error("Actual penetrating railgun must resolve a head hit through anatomical collision layer")
		get_tree().quit(1)
		return
	print("PASS: actual game beam intersects and resolves penetrating anatomical head damage")
	get_tree().quit(0)
