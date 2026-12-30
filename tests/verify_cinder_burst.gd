extends Node2D
const ZOMBIE:=preload("res://entities/zombie.tscn")
const CINDERS:=preload("res://effects/infected_cinders.gd")
var actors:Array[ZombieEntity]=[]
var created:=0
var failures:=0
var arena:Node2D
func _ready()->void:run.call_deferred()
func check(ok:bool,label:String)->void:
	print("CINDER_BURST ",label," ok=",ok)
	if not ok:failures+=1
func run()->void:
	seed(154)
	arena=Node2D.new();add_child(arena)
	var observer:=CreatureBase.new();observer.name="Observer";observer.position=Vector2(640,360);observer.add_to_group("players");add_child(observer);observer.set_physics_process(false)
	for i in 200:
		var actor:=ZOMBIE.instantiate() as ZombieEntity
		actor.name="Z%03d"%i
		actor.position=Vector2(195+(i%20)*45,115+int(i/20)*48)
		arena.add_child(actor);actor.set_physics_process(false);actor.visual_root.set_process(false)
		actor.max_health=10000.;actor.health=actor.max_health
		actors.append(actor)
		var rig:Node=actor.visual_root._body_rig
		rig.child_entered_tree.connect(func(n:Node):if n.get_script()==CINDERS:created+=1)
	var digests:Array=[]
	var total_us:=0
	var rng:=RandomNumberGenerator.new();rng.seed=712
	for stage in range(1,4):
		var order:Array[int]=[]
		for i in actors.size():order.append(i)
		for i in range(order.size()-1,0,-1):
			var j:=rng.randi_range(0,i);var tmp:=order[i];order[i]=order[j];order[j]=tmp
		var t:=Time.get_ticks_usec()
		var old:=created
		for i in order:actors[i].sync_trauma({"burn":stage},false,Vector2.ZERO)
		var queue:=arena.get_node_or_null("InfectedCinderScheduler")
		if is_instance_valid(queue):queue.flush()
		var stage_us:=Time.get_ticks_usec()-t
		total_us+=stage_us
		await get_tree().process_frame
		await get_tree().process_frame
		var actual:Array[String]=[]
		for c in get_tree().get_nodes_in_group(CINDERS.ACTIVE_CINDERS_GROUP):
			if is_instance_valid(c) and not c.is_queued_for_deletion():actual.append(str(c.get_parent().get_parent().get_parent().name))
		var all_scorched:=true
		for actor in actors:
			var rig:Node=actor.visual_root._body_rig
			var art:Sprite2D=rig.get_part("torso")
			var wound:Vector4=art.get_instance_shader_parameter("wound")
			if int(actor.trauma_state.get("burn",0))!=stage or int(wound.w)!=stage:all_scorched=false
		check(actual.size()==12 and all_scorched,"all 200 permanent scorch stages remain, exactly 12 detailed cinders")
		digests.append(actual)
		print("CINDER_BURST_PROFILE stage=",stage," us=",stage_us," created=",created-old," survivors=",actual)
	# Queued requests must not preserve dead scene objects after teardown.
	arena.queue_free()
	await get_tree().process_frame
	check(get_tree().get_node_count_in_group(CINDERS.ACTIVE_CINDERS_GROUP)==0,"scene cleanup")
	print("CINDER_BURST_TOTAL us=",total_us," created=",created," digest=",var_to_bytes(digests).hex_encode().sha256_text())
	print("CINDER_BURST_RESULT failures=",failures)
	get_tree().quit(1 if failures else 0)
