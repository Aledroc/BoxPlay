extends Node2D
# Reproducible scene-level stress test: real generated mission, navigation,
# actor AI, rig, status and blood effects. Only the mission director/HUD
# update is held to make the workload independent of extra spawns.
const PROFILE:=preload("res://tests/crowd_profile_probe.gd")
var render_cpu:Array[float]=[]
var render_gpu:Array[float]=[]
var setup_cpu:Array[float]=[]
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
var mode:="all"
var wound_events:=0
var initial_wound_us:=0
const SURFACE_CACHE:=preload("res://assets/characters/painted_surface_cache.gd")
const GROUND_MARKS:=preload("res://effects/blood_ground_marks.gd")
func _ready()->void:run.call_deferred()

func check(ok:bool,label:String)->void:
	print("MOVING_CROWD ",label," ok=",ok)
	if not ok:failures+=1

func run()->void:
	seed(154)
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--effects="):mode=arg.trim_prefix("--effects=")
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
	for point in chosen:
		var z:=world.spawn_zombie(point,"normal",false)
		if not is_instance_valid(z) or not z.visual_root._body_rig.is_configured():
			push_error("Actual native zombie spawn failed");get_tree().quit(1);return
		z.max_health=10000.;z.health=z.max_health
		zombies.append(z);starts.append(z.global_position)
		if mode!="clean":z.apply_status(DamageSystem.STATUS_BURN,60.)
	print("MOVING_CROWD seed=777 level=4 center=",center," initial_count=",zombies.size()," nav_iteration=",NavigationServer2D.map_get_iteration_id(nav_map)," actual_camera_zoom=",world.camera.zoom)
	if mode=="all":
		var batch:=GROUND_MARKS.new()
		batch.name="BloodGroundMarks"
		world.entities.add_child(batch)
		for i in 48:batch.add_mark(chosen[i],5.+float(i%5),Color("631513cd"))
		batch._clock=1.;batch._update_marks()
		var start:=Time.get_ticks_usec()
		for i in COUNT:
			_wound(i,"torso",Vector2(.42,.51),i%3==0)
			_wound(i,"forearm_left",Vector2(.57,.48),i%5==0)
		SURFACE_CACHE._flush()
		initial_wound_us=Time.get_ticks_usec()-start
		for i in 12:_stream(i*13)
	RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(),true)
	last_frame=Time.get_ticks_usec()
	active=true

# Cosmetic state only: apply the existing native surface update to a
# real articulated actor, preserving all prior marks.
func _wound(i:int,part:String,uv:Vector2,deep:bool)->void:
	var z:=zombies[i%COUNT]
	var rig:Node=z.visual_root._body_rig
	var art:Sprite2D=rig.get_part(part)
	if not is_instance_valid(art) or not art.texture:return
	var rect:=art.get_rect()
	var state:=z.trauma_state.duplicate()
	rig.record_hit(state,part,art.to_global(rect.position+rect.size*uv),deep,0.)
	z.sync_trauma(state,false,Vector2.ZERO)
	wound_events+=1

func _stream(i:int)->void:
	var z:=zombies[i%COUNT]
	var p:Sprite2D=z.visual_root._body_rig.get_part("forearm_left")
	var stream:=STREAM.new();stream.anchor=p;stream.actor=z;stream.local_cut=p.get_rect().get_center()
	stream.direction=Vector2.RIGHT;stream.duration=.5;stream.speed=68.;stream.volume=4.8;stream.thickness=2.2
	world.entities.add_child(stream)

func _process(delta:float)->void:
	if not active:return
	frame_idx+=1;clock_seconds+=delta
	if frame_idx==35:PROFILE.enabled=true
	# Fixed simulation-time schedule, not number of render frames.
	var tick:=int(clock_seconds/.25)
	if mode=="all" and tick>effect_tick:
		effect_tick=tick
		for i in 8:
			var z:=zombies[(tick*7+i*19)%COUNT]
			var fx:=SPLAT.instantiate() as BloodSplatEffect
			fx.victim=z;fx.floor_point=z.global_position;fx.particle_count=18
			world.entities.add_child(fx);fx.global_position=z.global_position
		for i in 4:_stream((tick*17+i*29)%COUNT)
		if tick%4==0:
			for i in 20:_wound((tick*7+i*19)%COUNT,"torso",Vector2(.33+float(i%5)*.11,.41+float(i%3)*.10),i%2==0)
	var now:=Time.get_ticks_usec()
	if frame_idx>35 and frame_idx<=155:
		samples.append((now-last_frame)/1000.)
		render_cpu.append(RenderingServer.viewport_get_measured_render_time_cpu(get_viewport().get_viewport_rid()))
		render_gpu.append(RenderingServer.viewport_get_measured_render_time_gpu(get_viewport().get_viewport_rid()))
		setup_cpu.append(RenderingServer.get_frame_setup_time_cpu())
		physics_samples.append(Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS)*1000.)
		process_samples.append(Performance.get_monitor(Performance.TIME_PROCESS)*1000.)
		var moving:=0;var burning:=0;var visible_count:=0
		for z in zombies:
			if z.velocity.length_squared()>4.:moving+=1
			if z.is_burning():burning+=1
			if z.visual_root.is_visible_in_tree() and get_viewport().get_visible_rect().has_point(z.get_global_transform_with_canvas().origin):visible_count+=1
		moving_samples.append(moving);moving_peak=maxi(moving,moving_peak);burning_peak=maxi(burning,burning_peak);visible_peak=maxi(visible_count,visible_peak)
	last_frame=now
	if frame_idx==155:
		active=false
		PROFILE.enabled=false
		render_cpu.sort();render_gpu.sort();setup_cpu.sort()
		print("CROWD_RENDER_TIMES cpu_ms=",render_cpu[render_cpu.size()/2]," gpu_ms=",render_gpu[render_gpu.size()/2]," setup_cpu_ms=",setup_cpu[setup_cpu.size()/2])
		PROFILE.report(samples.size())
		var moved:=0;var with_nav:=0
		for i in zombies.size():
			var z:=zombies[i]
			if z.global_position.distance_squared_to(starts[i])>36.:moved+=1
			if z.navigation_agent.target_position.distance_to(actor.global_position)<1.:with_nav+=1
		samples.sort();physics_samples.sort();moving_samples.sort();process_samples.sort()
		print("MOVING_CROWD_PROFILE mode=",mode," median_ms=",samples[samples.size()/2]," p95_ms=",samples[int(samples.size()*.95)]," physics_median_ms=",physics_samples[physics_samples.size()/2]," process_median_ms=",process_samples[process_samples.size()/2]," frames=",samples.size()," tick_seconds=",clock_seconds," moving_median=",moving_samples[moving_samples.size()/2]," moving_peak=",moving_peak," displaced=",moved," nav_targets=",with_nav," visible_peak=",visible_peak," burning_peak=",burning_peak," draw_calls=",Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)," wound_events=",wound_events," initial_wound_us=",initial_wound_us," active_pools=",get_tree().get_node_count_in_group("spreading_pools")," settled_pools=",get_tree().get_node_count_in_group("settled_blood_pools"))
		check(zombies.size()==COUNT and burning_peak==(0 if mode=="clean" else COUNT) and moved>=160 and with_nav>=160 and moving_peak>=160 and visible_peak>=150,"200 real living actors, actual navigation and visible movement under load")
		if mode=="all":check(wound_events>=420 and SURFACE_CACHE._slots.size()>=400,"hundreds of persistent native body masks plus active streams and ground blood")
		if OS.get_cmdline_user_args().has("--capture"):
			await RenderingServer.frame_post_draw
			var capture_path:=OS.get_environment("BL_CROWD_CAPTURE")
			if capture_path.is_empty():capture_path=ProjectSettings.globalize_path("user://moving_crowd_mission.png")
			DirAccess.make_dir_recursive_absolute(capture_path.get_base_dir())
			check(get_viewport().get_texture().get_image().save_png(capture_path)==OK,"actual scene screenshot saved")
		print("MOVING_CROWD_RESULT failures=",failures)
		get_tree().quit(0 if failures==0 else 1)
