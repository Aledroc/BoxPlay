extends Area2D
# QA-only feasibility experiment. No production query contract changes.
var zones:Dictionary={}
var owners:Dictionary={}
var shapes:Dictionary={}
var transforms:Dictionary={}
var enabled:Dictionary={}
func setup(rig:Node2D)->void:
	rig.add_child(self)
	collision_layer=LimbHitZone.HIT_LAYER
	collision_mask=0
	monitoring=false
	monitorable=true
	process_priority=100
	zones=rig._zones
	for part in zones:
		var zone:LimbHitZone=zones[part]
		owners[part]=create_shape_owner(zone)
		set_meta("qa_limb_actor",zone.actor)
	sync()
func _process(_delta:float)->void:
	sync()
func sync()->void:
	var inv:=global_transform.affine_inverse()
	for part in zones:
		var zone:LimbHitZone=zones[part]
		var owner:int=owners[part]
		var current:Shape2D=zone.shape_node.shape
		if shapes.get(part)!=current:
			shape_owner_clear_shapes(owner)
			shape_owner_add_shape(owner,current)
			shapes[part]=current
		var local:=inv*zone.shape_node.global_transform
		if transforms.get(part)!=local:
			shape_owner_set_transform(owner,local)
			transforms[part]=local
		if enabled.get(part)!=zone._enabled:
			shape_owner_set_disabled(owner,not zone._enabled)
			enabled[part]=zone._enabled
		# Original descriptor remains for visual rig & exact local query.
		# QA script retires only its duplicate physics object.
		if zone.collision_layer!=0:zone.collision_layer=0
		if zone.process_mode!=Node.PROCESS_MODE_DISABLED:
			zone.disable_mode=CollisionObject2D.DISABLE_MODE_REMOVE
			zone.process_mode=Node.PROCESS_MODE_DISABLED
func resolve(index:int)->LimbHitZone:
	return shape_owner_get_owner(shape_find_owner(index)) as LimbHitZone
