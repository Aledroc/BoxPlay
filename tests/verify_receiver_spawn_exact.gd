extends Node2D
class Probe extends "res://effects/blood_receivers.gd":
	var deferred_calls:=0
	func _register_id(id:int)->void:
		deferred_calls+=1
		super._register_id(id)
const ART:=preload("res://assets/missions/blackbox_record.svg")
func _ready()->void:run.call_deferred()
func frames()->void:
	await get_tree().process_frame
	await get_tree().process_frame
func run()->void:
	var root:=Node2D.new();add_child(root)
	var home:=Node2D.new();root.add_child(home)
	var far:=Node2D.new();far.position=Vector2(600,500);root.add_child(far)
	var probe:=Probe.new();root.add_child(probe)
	var failures:=0
	var start:=Time.get_ticks_usec()
	var dynamic:Array[Sprite2D]=[]
	for i in 200:
		var body:=CharacterBody2D.new()
		var visual:=Node2D.new();body.add_child(visual)
		var joints:=Node2D.new();visual.add_child(joints)
		for j in 15:
			var bone:=Node2D.new();joints.add_child(bone)
			var art:=Sprite2D.new();art.texture=ART;bone.add_child(art)
			dynamic.append(art)
		root.add_child(body)
	for i in 100:
		var art:=Sprite2D.new();art.texture=ART;art.position=Vector2(1000+i*10,1000);home.add_child(art)
	await frames()
	var elapsed:=Time.get_ticks_usec()-start
	var count:=probe.deferred_calls
	if probe._membership.size()!=100:failures+=1
	for art in dynamic:
		if probe._membership.has(art.get_instance_id()):failures+=1
	if OS.get_cmdline_user_args().has("--candidate") and count!=100:failures+=1
	# A real prop moves from scenery to dynamic body, back to scenery,
	# and then exits. No stale cells or duplicate memberships.
	var art:=Sprite2D.new();art.texture=ART;art.position=Vector2(12,20);home.add_child(art)
	await frames()
	var old:=art.global_position
	if probe.near(old).count(art)!=1:failures+=1
	art.reparent(far,true);art.global_position=far.global_position+Vector2(24,30)
	await frames()
	var p:=art.global_position
	if probe.near(p).count(art)!=1 or probe.near(old).has(art):failures+=1
	var body:=StaticBody2D.new();root.add_child(body)
	art.reparent(body,true);await frames()
	if probe._membership.has(art.get_instance_id()):failures+=1
	art.reparent(far,true);await frames()
	if probe.near(p).count(art)!=1:failures+=1
	var id:=art.get_instance_id()
	art.queue_free();await frames()
	if probe._membership.has(id) or probe._membership.size()!=100:failures+=1
	# Art may also become a static prop after first entering as an actor's
	# child. Its reparent event must register it normally.
	var promoted:=dynamic[0]
	promoted.reparent(far,true);await frames()
	if not probe._membership.has(promoted.get_instance_id()):failures+=1
	print("RECEIVER_SPAWN_EXACT deferred=",count," expected_static=100 dynamic=3000 cpu_us=",elapsed," failures=",failures)
	get_tree().quit(0 if failures==0 else 1)
