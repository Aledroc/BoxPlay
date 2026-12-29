extends Node2D
# Reproducible scene-level stress test: real generated mission, navigation,
# actor AI, rig, status and blood effects. Only the mission director/HUD
# update is held to make the workload independent of extra spawns.
const WORLD:=preload("res://world/missions/mission_world.tscn")
const SPLAT:=preload("res://effects/blood_splat.tscn")
const STREAM:=preload("res://effects/blood_stream.gd")
const COUNT:=200
var world:MissionWorld
var actor:PlayerEntity
var zombies:Array[ZombieEntity]=[]
var starts:Array[Vector2]=[]
var samples:Array[float]=[]
var physics_samples:Array[float]=[]
var nav_map:RID
var center:=Vector2.ZERO
var last_frame:=0
var process_samples:Array[float]=[]
var frame_idx:=0
var active:=false
var failures:=0
var visible_peak:=0
var moving_peak:=0
var moving_samples:Array[int]=[]
var burning_peak:=0
var effect_tick:=0
var clock_seconds:=0.
var mode:="full"
var draw_samples:Array[float]=[]
# Fixed physics workload, not a fixed number of rendered frames.
const WARM_TICKS:=280
const MEASURE_TICKS:=960
var physics_start:=0
var last_physics:=0
var sample_physics_start:=-1
var sample_wall_start:=0
var sample_effect_start:=0
var cap_hits:=0
var total_step_samples:=0
var skipped_deadlines:=0
func _ready()->void:run.call_deferred()

func check(ok:bool,label:String)->void:
	print("MOVING_CROWD ",label," ok=",ok)
	if not ok:failures+=1

func run()->void:
	seed(154)
	var args:=OS.get_cmdline_user_args()
	if args.has("--no-rigs"):mode="no-rigs"
	elif args.has("--no-fx"):mode="no-fx"
	world=WORLD.instantiate() as MissionWorld
	world.mission_seed=777;world.difficulty_index=4;add_child(world)
	var timeout:=Time.get_ticks_msec()+65000
	while world.phase!="station" and Time.get_ticks_msec()<timeout:await get_tree().process_frame
	if world.phase!="station":push_error("Mission never reached station");get_tree().quit(1);return
	world.set_process(false);world.set_physics_process(false)
	actor=world._get_local_player();actor.set_physics_process(false)
	actor.max_health=10000.;actor.health=actor.max_health
	for old in world.enemies():old.queue_free()
	await get_tree().physics_frame
	await get_tree().physics_frame
	nav_map=world.current_room.nav_region.get_navigation_map()
	if not nav_map.is_valid() or NavigationServer2D.map_get_iteration_id(nav_map)<=0:
		push_error("Mission navmesh not ready");get_tree().quit(1);return
	var candidates:Array[Vector2]=[world.landing_pos]
	for offset in [Vector2(260,0),Vector2(-260,0),Vector2(0,200),Vector2(0,-200)]:candidates.append(world.landing_pos+offset)
	for st in world.plan.stations:candidates.append(Vector2(st.pos))
	var chosen:Array[Vector2]=[]
	for candidate in candidates:
		var target:=NavigationServer2D.map_get_closest_point(nav_map,candidate)
		if target.distance_to(candidate)>30. or not world.is_spawn_pos_walkable(target,16.):continue
		var grid:Array[Vector2]=[]
		for y in range(-9,10):
			for x in range(-14,15):
				var point:=target+Vector2(x*35,y*35)
				if point.distance_squared_to(target)<100.*100.:continue
				if world.is_spawn_pos_walkable(point,14.) and NavigationServer2D.map_get_closest_point(nav_map,point).distance_to(point)<3.:
					grid.append(point)
		if grid.size()<COUNT:continue
		# Shuffle independent of the global game random stream; all samples
		# use the same spatial workload.
		var rng:=RandomNumberGenerator.new();rng.seed=154
		for i in range(grid.size()-1,0,-1):
			var j:=rng.randi_range(0,i);var tmp:=grid[i];grid[i]=grid[j];grid[j]=tmp
		for point in grid:
			var route:=NavigationServer2D.map_get_path(nav_map,point,target,true)
			if route.size()>1 and route[-1].distance_to(target)<5.:chosen.append(point)
			if chosen.size()==COUNT:break
		if chosen.size()==COUNT:center=target;break
		chosen.clear()
	if chosen.size()!=COUNT:
		push_error("Could not place 200 reachable actors on real terrain");get_tree().quit(1);return
	actor.global_position=center
	actor.reset_physics_interpolation()
	world.camera.global_position=center;world.camera.zoom=Vector2.ONE*.72
	world.camera.reset_smoothing();world.camera.force_update_scroll()
	world._hud.set_insertion_hud_alpha(1.);world._hud.command_surface.set_reveal(1.)
	var spawn_start:=Time.get_ticks_usec()
	for point in chosen:
		var z:=world.spawn_zombie(point,"normal",false)
		if not is_instance_valid(z) or not z.visual_root._body_rig.is_configured():
			push_error("Actual native zombie spawn failed");get_tree().quit(1);return
		z.max_health=10000.;z.health=z.max_health
		zombies.append(z);starts.append(z.global_position)
		z.apply_status(DamageSystem.STATUS_BURN,60.)
		if mode!="full":
			var f:=z.get_node_or_null("ActorBurn") as CanvasItem
			if is_instance_valid(f):
				f.hide();f.set_process(false)
				f.remove_from_group("active_actor_burns")
		if mode=="no-rigs":
			z.visual_root.hide();z.visual_root.set_process(false)
	var spawn_direct:=Time.get_ticks_usec()-spawn_start
	await get_tree().process_frame
	var atlases:Dictionary={}
	for z in zombies:
		for art in z.visual_root._body_rig.illustration_sprites():
			var tex:=art.texture as AtlasTexture
			if tex and tex.atlas:atlases[tex.atlas.get_instance_id()]=tex.atlas.get_size()
	var atlas_bytes:=0
	for dims in atlases.values():atlas_bytes+=int(dims.x*dims.y*4)
	print("R219_ATLAS active_textures=",atlases.size()," decoded_active_bytes=",atlas_bytes," reported_texture_bytes=",Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED))
	print("SPAWN_PROFILE direct_us=",spawn_direct," with_first_deferred_us=",Time.get_ticks_usec()-spawn_start)
	print("RENDER_DIAGNOSTIC texture_size=",get_viewport().get_texture().get_size()," logical_rect=",get_viewport().get_visible_rect()," camera_zoom=",world.camera.zoom," visible_world=",get_viewport().get_visible_rect().size/world.camera.zoom," batch=",GameGroundShadow.crowd_batch_enabled())
	print("MOVING_CROWD seed=777 level=4 center=",center," initial_count=",zombies.size()," nav_iteration=",NavigationServer2D.map_get_iteration_id(nav_map)," actual_camera_zoom=",world.camera.zoom)
	if mode=="full":
		for i in 12:_stream(i*13)
	last_frame=Time.get_ticks_usec()
	physics_start=Engine.get_physics_frames();last_physics=physics_start
	active=true

func _stream(i:int)->void:
	var z:=zombies[i%COUNT]
	var p:Sprite2D=z.visual_root._body_rig.get_part("forearm_left")
	var stream:=STREAM.new();stream.anchor=p;stream.actor=z;stream.local_cut=p.get_rect().get_center()
	stream.direction=Vector2.RIGHT;stream.duration=.5;stream.speed=68.;stream.volume=4.8;stream.thickness=2.2
	world.entities.add_child(stream)

func _process(delta:float)->void:
	if not active:return
	frame_idx+=1;clock_seconds+=delta
	var physics_frame:=Engine.get_physics_frames()
	var ticks:=physics_frame-physics_start
	var steps:=physics_frame-last_physics
	last_physics=physics_frame
	# All scheduled effect batches at 15 physics tick intervals; no dropped
	# work even if a single render passes several deadlines.
	var tick:=int(ticks/15)
	if mode=="full" and tick>effect_tick:
		if tick-effect_tick>1:skipped_deadlines+=tick-effect_tick-1
		while effect_tick<tick:
			effect_tick+=1
			for i in 8:
				var z:=zombies[(effect_tick*7+i*19)%COUNT]
				var fx:=SPLAT.instantiate() as BloodSplatEffect
				fx.victim=z;fx.floor_point=z.global_position;fx.particle_count=18
				world.entities.add_child(fx);fx.global_position=z.global_position
			for i in 4:_stream((effect_tick*17+i*29)%COUNT)
	var now:=Time.get_ticks_usec()
	if sample_physics_start<0 and ticks>=WARM_TICKS:
		sample_physics_start=physics_frame
		sample_wall_start=now
		sample_effect_start=effect_tick
	elif sample_physics_start>=0:
		total_step_samples+=steps
		if steps>=Engine.max_physics_steps_per_frame:cap_hits+=1
		samples.append((now-last_frame)/1000.)
		physics_samples.append(Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS)*1000.)
		process_samples.append(Performance.get_monitor(Performance.TIME_PROCESS)*1000.)
		draw_samples.append(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
		var moving:=0;var burning:=0;var visible_count:=0
		for z in zombies:
			if z.velocity.length_squared()>4.:moving+=1
			if z.is_burning():burning+=1
			if z.visual_root.is_visible_in_tree() and get_viewport().get_visible_rect().has_point(z.get_global_transform_with_canvas().origin):visible_count+=1
		moving_samples.append(moving);moving_peak=maxi(moving,moving_peak);burning_peak=maxi(burning,burning_peak);visible_peak=maxi(visible_count,visible_peak)
	last_frame=now
	if sample_physics_start>=0 and physics_frame-sample_physics_start>=MEASURE_TICKS:
		active=false
		var moved:=0;var with_nav:=0
		for i in zombies.size():
			var z:=zombies[i]
			if z.global_position.distance_squared_to(starts[i])>36.:moved+=1
			if z.navigation_agent.target_position.distance_to(actor.global_position)<1.:with_nav+=1
		samples.sort();physics_samples.sort();moving_samples.sort();process_samples.sort();draw_samples.sort()
		var sim_seconds:=float(physics_frame-sample_physics_start)/float(Engine.physics_ticks_per_second)
		var wall_seconds:=float(now-sample_wall_start)/1000000.
		var expected_batches:=int((physics_frame-physics_start)/15)-int((sample_physics_start-physics_start)/15)
		print("PERF_WORKLOAD ticks=",physics_frame-sample_physics_start," measured_steps=",total_step_samples," physics_hz=",Engine.physics_ticks_per_second," cap=",Engine.max_physics_steps_per_frame," cap_hits=",cap_hits," frames=",samples.size()," effect_batches=",effect_tick-sample_effect_start," expected_batches=",expected_batches," recovered_deadlines=",skipped_deadlines," sim_seconds=",sim_seconds," wall_seconds=",wall_seconds," sim_ratio=",sim_seconds/maxf(wall_seconds,.00001))
		check(mode!="full" or effect_tick-sample_effect_start==expected_batches,"all scheduled effect batches emitted")
		print("PERF_PROFILE mode=",mode," render=",RenderingServer.get_video_adapter_name()," median_ms=",samples[samples.size()/2]," p95_ms=",samples[int(samples.size()*.95)]," physics_median_ms=",physics_samples[physics_samples.size()/2]," process_median_ms=",process_samples[process_samples.size()/2]," frames=",samples.size()," tick_seconds=",clock_seconds," moving_median=",moving_samples[moving_samples.size()/2]," moving_peak=",moving_peak," displaced=",moved," nav_targets=",with_nav," visible_peak=",visible_peak," burning_peak=",burning_peak," draw_calls_median=",draw_samples[draw_samples.size()/2]," nodes=",get_tree().get_node_count())
		check(zombies.size()==COUNT and burning_peak==COUNT and moved>=160 and with_nav>=160 and moving_peak>=160 and (mode=="no-rigs" or visible_peak>=150),"200 actual living actors, paths, statuses and intended view")
		if OS.get_cmdline_user_args().has("--capture"):
			await RenderingServer.frame_post_draw
			var capture_path:=OS.get_environment("BL_CROWD_CAPTURE")
			if capture_path.is_empty():capture_path=ProjectSettings.globalize_path("user://moving_crowd_mission.png")
			DirAccess.make_dir_recursive_absolute(capture_path.get_base_dir())
			check(get_viewport().get_texture().get_image().save_png(capture_path)==OK,"actual scene screenshot saved")
		print("PERF_RESULT mode=",mode," failures=",failures)
		get_tree().quit(0 if failures==0 else 1)
