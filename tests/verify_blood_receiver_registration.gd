extends Node2D
const Receivers=preload("res://effects/blood_receivers.gd")
func _ready()->void:run.call_deferred()
func frames()->void:
	await get_tree().process_frame
	await get_tree().process_frame
func check_unique(index:Node,art:Sprite2D,at:Vector2)->bool:
	return index.near(at).count(art)==1 and index._membership.has(art.get_instance_id()) and art.tree_exiting.get_connections().size()==1
func run()->void:
	var world:=Node2D.new();add_child(world)
	var home:=Node2D.new();world.add_child(home)
	var far:=Node2D.new();far.position=Vector2(600.,500.);world.add_child(far)
	var art:=Sprite2D.new();art.texture=preload("res://assets/missions/blackbox_record.svg");art.position=Vector2(12.,20.);home.add_child(art)
	var index:=Receivers.new();world.add_child(index)
	await frames()
	var old:=art.global_position
	# Simulate a queued node_added arriving after the initial tree scan.
	index._register_id(art.get_instance_id())
	index._register_id(art.get_instance_id())
	var initial:=check_unique(index,art,old)
	print("BLOOD_RECEIVER registration once=",initial)
	# Real reparent, followed by new coordinates (as in cargo delivery).
	art.reparent(far,true);art.global_position=far.global_position+Vector2(24.,30.)
	await frames()
	var current:=art.global_position
	var moved:=check_unique(index,art,current) and not index.near(old).has(art)
	# Reparent to an excluded actor body: it must leave the static index.
	var body:=StaticBody2D.new();world.add_child(body)
	art.reparent(body,true);await frames()
	var excluded:bool=not index.near(current).has(art) and not index._membership.has(art.get_instance_id())
	# Return to scenery, then remove it through a real tree exit.
	art.reparent(far,true);await frames()
	var returned:=check_unique(index,art,current)
	var id:=art.get_instance_id()
	art.queue_free();await frames()
	var cleaned:bool=not index._membership.has(id) and index.near(current).is_empty() and index.buckets.is_empty()
	var moved_and_cleaned:bool=moved and excluded and returned and cleaned
	print("BLOOD_RECEIVER reparent and cleanup=",moved_and_cleaned," moved=",moved," excluded=",excluded," returned=",returned," cleaned=",cleaned)
	get_tree().quit(0 if initial and moved_and_cleaned else 1)
