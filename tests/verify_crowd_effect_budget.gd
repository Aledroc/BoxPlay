extends Node2D
# Real zombie rigs, real status clocks and real blood VFX. Stationary layout
# isolates effect/pose load from pathfinding and level generation.
const ZOMBIE:=preload("res://entities/zombie.tscn")
const SPLAT:=preload("res://effects/blood_splat.tscn")
const STREAM:=preload("res://effects/blood_stream.gd")
const COUNT:=200
var actors:Array[ZombieEntity]=[]
var cam:Camera2D
var samples:Array[float]=[]
var frame_count:=0
var last_frame:=0
var first_health:=0.
var active:=false
var failures:=0
var phase:=0
func _ready()->void:
	seed(154)
	cam=Camera2D.new();cam.position=Vector2(640,360);add_child(cam)
	var observer:=CreatureBase.new();observer.name="Observer";observer.position=cam.position;observer.add_to_group("players");add_child(observer);observer.set_physics_process(false)
	for i in COUNT:
		var actor:=ZOMBIE.instantiate() as ZombieEntity
		actor.position=Vector2(195+(i%20)*45,115+(i/20)*48)
		# Normal zombie rig and status system. Keep enemies alive for fixed-duration profiling.
		add_child(actor);actor.set_physics_process(false)
		actor.max_health=10000.;actor.health=actor.max_health
		if not actor.visual_root or not actor.visual_root.get("_body_rig") or not actor.visual_root._body_rig.is_configured():
			push_error("Missing native actor rig");get_tree().quit(1);return
		actors.append(actor)
		actor.apply_status(DamageSystem.STATUS_BURN,60.)
	first_health=actors[0].health
	for i in 12:_stream(i*13)
	last_frame=Time.get_ticks_usec()
	active=true
func _stream(i:int)->void:
	var actor:=actors[i%COUNT]
	var p:Sprite2D=actor.visual_root._body_rig.get_part("forearm_left")
	var stream:=STREAM.new();stream.anchor=p;stream.actor=actor;stream.local_cut=p.get_rect().get_center()
	stream.direction=Vector2.RIGHT;stream.duration=.5;stream.speed=68.;stream.volume=4.8;stream.thickness=2.2
	add_child(stream)
func _process(delta:float)->void:
	if not active:return
	frame_count+=1
	# Maintain bleeding events while all 200 creatures burn.
	if frame_count%12==1:
		for i in 8:
			var actor:=actors[(frame_count*7+i*19)%COUNT]
			var fx:=SPLAT.instantiate() as BloodSplatEffect
			fx.position=actor.position;fx.victim=actor;fx.floor_point=actor.position
			fx.particle_count=18;add_child(fx)
		for i in 4:_stream((frame_count*17+i*29)%COUNT)
	var now:=Time.get_ticks_usec()
	if frame_count>35 and frame_count<=155:samples.append((now-last_frame)/1000.)
	last_frame=now
	if frame_count==155:
		samples.sort()
		print("CROWD_PROFILE median_ms=",samples[samples.size()/2]," p95_ms=",samples[int(samples.size()*.95)]," frames=",samples.size()," fires=",get_tree().get_nodes_in_group("active_actor_burns").size()," pools=",get_tree().get_nodes_in_group("spreading_pools").size()," live_splats=",get_tree().get_nodes_in_group("active_blood_splats").size())
		print("CROWD_PROFILE nodes=",get_tree().get_node_count()," draw_calls=",Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
		if OS.get_cmdline_user_args().has("--capture"):
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png("/tmp/lotus-crowd/"+("after" if OS.get_cmdline_user_args().has("--after") else "before")+".png")
		if OS.get_cmdline_user_args().has("--after"):
			_check_after()
		else:
			get_tree().quit(0)
func _physics_process(delta:float)->void:
	if not active:return
	for actor in actors:actor._update_statuses(delta)
func _check_after()->void:
	var before:=actors[0].health
	cam.position=Vector2(3200,3200);cam.reset_smoothing();cam.force_update_scroll()
	for i in 20:await get_tree().process_frame
	var hidden:=true
	for actor in actors:
		var f:=actor.get_node_or_null("ActorBurn")
		hidden=hidden and is_instance_valid(f) and not f.visible
		if is_instance_valid(f):
			for cloth in f._cloth:
				if is_instance_valid(cloth):hidden=hidden and not cloth.visible
	check(hidden and actors[0].health<before,"offscreen visuals hidden, actual status ticks continue")
	var field_batch=get_node_or_null("CrowdFlameBatch")
	check(is_instance_valid(field_batch) and field_batch.visible_instances==0 and field_batch._field_view.render_target_update_mode==SubViewport.UPDATE_DISABLED,"no shared field render while all fires offscreen")
	cam.position=Vector2(640,360);cam.reset_smoothing();cam.force_update_scroll()
	for i in 20:await get_tree().process_frame
	var visible_count:=0
	var full_count:=0
	var cheap_count:=0
	for actor in actors:
		var f:=actor.get_node_or_null("ActorBurn")
		if is_instance_valid(f) and f.visible:
			visible_count+=1
			if f._full_active:full_count+=1
			elif (f._cheap.visible or f._batch_owned) and f._cheap.get_instance_shader_parameter("strength")>.95:cheap_count+=1
	check(visible_count==COUNT and actors[0].health<first_health,"all 200 visible fires return without losing status")
	check(full_count<=8 and full_count+cheap_count==COUNT,"all flames shown with bounded detailed effects")
	var batch=get_node_or_null("CrowdFlameBatch")
	check(is_instance_valid(batch) and batch.visible_instances==cheap_count and batch._field_view.render_target_update_mode==SubViewport.UPDATE_ALWAYS,"one shared batch holds all eligible cheap flames after camera return")
	print("CROWD_PROFILE tiers full=",full_count," cheap=",cheap_count," batched=",batch.visible_instances if is_instance_valid(batch) else -1)
	print("CROWD_PROFILE_RESULT failures=",failures)
	get_tree().quit(0 if failures==0 else 1)
func check(ok:bool,label:String)->void:
	print("CROWD_PROFILE ",label," ok=",ok)
	if not ok:failures+=1
