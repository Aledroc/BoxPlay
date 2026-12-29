extends Node
# Static scenery without physics bodies. Dynamic actors use the physics query.
const CELL:=96.
const Prints:=preload("res://effects/blood_print.gd")
var buckets:Dictionary={}
var _membership:Dictionary={}

func _ready()->void:
	add_to_group("blood_receivers")
	get_tree().node_added.connect(_added)
	for art in get_parent().find_children("*","Sprite2D",true,false):_register(art)
	for art in get_parent().find_children("*","AnimatedSprite2D",true,false):_register(art)

# A whole infected rig has many Sprite2D children, but dynamic
# collision bodies are handled through the space query, not this index.
# Avoid scheduling thousands of deferred callbacks on crowd construction.
func _eligible_hierarchy(art:Node)->bool:
	var root:=get_parent()
	var parent:=art.get_parent()
	while parent!=root:
		if not parent or parent is CanvasLayer or parent is Control or parent is CollisionObject2D:return false
		if parent is BloodPoolEffect or parent is DetachedLimbEffect or parent is BloodSpotDecal:return false
		parent=parent.get_parent()
	return root!=null

func _added(node:Node)->void:
	if not (node is Sprite2D or node is AnimatedSprite2D):return
	var id:=node.get_instance_id()
	# Reparented indexed props still need deferred removal/re-indexing.
	# A genuinely new dynamic art node has no static membership to remove.
	if _membership.has(id) or _eligible_hierarchy(node):_register_id.call_deferred(id)

func _register_id(id:int)->void:
	if is_instance_id_valid(id):_register(instance_from_id(id))

func _register(art:Node2D)->void:
	if not is_instance_valid(art) or not art.is_inside_tree():return
	var id:=art.get_instance_id()
	# node_added can fire again when a mission prop is reparented. Remove
	# its previous cells before accepting (or rejecting) its new position.
	_remove(id)
	if art.is_queued_for_deletion():return
	if not _eligible_hierarchy(art):return
	if "shadow" in String(art.name).to_lower() or art.has_meta("no_blood"):return
	var tex:=Prints.texture_of(art)
	if not tex:return
	var box:Rect2=art.global_transform*Prints.bounds(art,tex)
	if box.size.x>360. or box.size.y>360.:return
	var first:=Vector2i((box.position/CELL).floor())
	var last:=Vector2i((box.end/CELL).floor())
	var keys:Array[Vector2i]=[]
	for x in range(first.x,last.x+1):
		for y in range(first.y,last.y+1):
			var key:=Vector2i(x,y)
			if not buckets.has(key):buckets[key]={}
			buckets[key][id]=art
			keys.append(key)
	_membership[id]=keys
	# Connect once; the callback resolves the most recent membership, not
	# the stale cells captured by a previous registration.
	var on_exit:=_remove.bind(id)
	if not art.tree_exiting.is_connected(on_exit):
		art.tree_exiting.connect(on_exit,CONNECT_ONE_SHOT)

func _remove(id:int)->void:
	var keys:Array=_membership.get(id,[])
	_membership.erase(id)
	for key in keys:
		if not buckets.has(key):continue
		buckets[key].erase(id)
		if buckets[key].is_empty():buckets.erase(key)

func near(p:Vector2)->Array:
	var center:=Vector2i((p/CELL).floor())
	var found:={}
	for x in range(-1,2):
		for y in range(-1,2):
			found.merge(buckets.get(center+Vector2i(x,y),{}))
	return found.values()
