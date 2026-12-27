class_name TerrainSurface
extends RefCounted

# Passable terrain zones affect creature locomotion independently of cargo,
# mission modifier and hazard multipliers. Track overlapping areas by id;
# leaving one zone cannot clear a different overlapping zone's slowdown.
static func configure(area:Area2D,kind:String,multiplier:float)->void:
	area.collision_layer=0
	area.collision_mask=2|4 # player and creatures, not walls/projectiles
	area.monitorable=false
	var id:=area.get_instance_id()
	area.body_entered.connect(func(body:Node2D)->void:_enter(body,id,kind,multiplier))
	area.body_exited.connect(func(body:Node2D)->void:_leave(body,id))
	area.tree_exiting.connect(func()->void:
		for body in area.get_overlapping_bodies():_leave(body,id))

static func _enter(body:Node2D,id:int,kind:String,multiplier:float)->void:
	if not body is CreatureBase:return
	var zones:Dictionary=body.get_meta("terrain_zones",{})
	zones[id]={"kind":kind,"multiplier":multiplier};body.set_meta("terrain_zones",zones);_refresh(body,zones)

static func _leave(body:Node2D,id:int)->void:
	if not is_instance_valid(body) or not body is CreatureBase:return
	var zones:Dictionary=body.get_meta("terrain_zones",{})
	zones.erase(id)
	if zones.is_empty():body.remove_meta("terrain_zones")
	else:body.set_meta("terrain_zones",zones)
	_refresh(body,zones)

static func _refresh(body:CreatureBase,zones:Dictionary)->void:
	var value:=1.0;var kinds:Dictionary={}
	var raised:=false
	for entry in zones.values():
		if entry.kind=="marsh_boardwalk":raised=true
	for entry in zones.values():
		var kind:String=entry.kind
		if raised and kind in ["swamp","marsh_mud"]:continue
		kinds[kind]=true
		# Aquatic mutant retains its swamp adaptation without letting other
		# overlapping terrain kinds disappear.
		if body.monster_id=="swamper" and kind in ["swamp","marsh_mud"]:continue
		value=minf(value,float(entry.multiplier))
	body.set_meta("terrain_move_mult",value)
	for kind in ["swamp","river_ford","rice_paddy","deep_water"]:
		var flag:String="in_"+str(kind)
		if kinds.has(kind):body.set_meta(flag,true)
		elif body.has_meta(flag):body.remove_meta(flag)
