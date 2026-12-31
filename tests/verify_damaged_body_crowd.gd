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
var mode:="plain"
var warm_frames:=35
var measured_frames:=90
var detail_peak:=0
var cheap_peak:=0
var pose_digest:=0
func _ready()->void:run.call_deferred()

func check(ok:bool,label:String)->void:
	print("MOVING_CROWD ",label," ok=",ok)
	if not ok:failures+=1

func run()->void:
	seed(154)
	var args:=OS.get_cmdline_user_args()
	mode="corpse" if args.has("--corpse") else ("burn" if args.has("--burn") else "plain")
	if mode=="corpse":warm_frames=27;measured_frames=60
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
		if mode=="burn":
			# Actual persistent visual wound maps and burn stage. This is
			# fixture-only presentation state, no hit/weapon simulation.
			var rig=z.visual_root._body_rig
			var state:Dictionary={"burn":3}
			z.apply_limb_mask(2 if zombies.size()%2==0 else 4,false)
			for key in ["head","torso","forearm_left","shin_right"]:
				var part:Sprite2D=rig.get_part(key)
				var rect:=part.get_rect()
				rig.record_hit(state,key,part.to_global(rect.position+rect.size*Vector2(.44,.55)),key=="torso",.2)
			z.sync_trauma(state,false,Vector2.ZERO)
			z.burn_exposure=3.
			z.apply_status(DamageSystem.STATUS_BURN,60.)
		if mode=="corpse":
			z.set_meta("network_visual_puppet",true);z.set_physics_process(false)
			z.facing_direction=Vector2.from_angle(float(zombies.size()%8)*TAU/8.)
			z.apply_replica_death_visual(true)
	print("MOVING_CROWD seed=777 level=4 center=",center," initial_count=",zombies.size()," nav_iteration=",NavigationServer2D.map_get_iteration_id(nav_map)," actual_camera_zoom=",world.camera.zoom)
	last_frame=Time.get_ticks_usec()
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
	var now:=Time.get_ticks_usec()
	if frame_idx>warm_frames and frame_idx<=warm_frames+measured_frames:
		samples.append((now-last_frame)/1000.)
		physics_samples.append(Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS)*1000.)
		process_samples.append(Performance.get_monitor(Performance.TIME_PROCESS)*1000.)
		var moving:=0;var burning:=0;var visible_count:=0
		for z in zombies:
			if z.velocity.length_squared()>4.:moving+=1
			if z.is_burning():burning+=1
			if z.visual_root.is_visible_in_tree() and get_viewport().get_visible_rect().has_point(z.get_global_transform_with_canvas().origin):visible_count+=1
		if mode=="burn":
			var detailed:=0;var cheap:=0
			for z in zombies:
				var flame=z.get_node_or_null("ActorBurn")
				if not is_instance_valid(flame) or not flame.visible:continue
				if flame._full_active:detailed+=1
				elif is_instance_valid(flame._cheap) and flame._cheap.visible:cheap+=1
			detail_peak=maxi(detail_peak,detailed);cheap_peak=maxi(cheap_peak,cheap)
		moving_samples.append(moving);moving_peak=maxi(moving,moving_peak);burning_peak=maxi(burning,burning_peak);visible_peak=maxi(visible_count,visible_peak)
	last_frame=now
	if frame_idx==warm_frames+measured_frames:
		active=false
		var moved:=0;var with_nav:=0
		for i in zombies.size():
			var z:=zombies[i]
			if z.global_position.distance_squared_to(starts[i])>36.:moved+=1
			if z.navigation_agent.target_position.distance_to(actor.global_position)<1.:with_nav+=1
		samples.sort();physics_samples.sort();moving_samples.sort();process_samples.sort()
		print("VISUAL_CROWD_PROFILE mode=",mode," median_ms=",samples[samples.size()/2]," p95_ms=",samples[int(samples.size()*.95)]," physics_median_ms=",physics_samples[physics_samples.size()/2]," process_median_ms=",process_samples[process_samples.size()/2]," frames=",samples.size()," tick_seconds=",clock_seconds," moving_median=",moving_samples[moving_samples.size()/2]," moving_peak=",moving_peak," displaced=",moved," nav_targets=",with_nav," visible_peak=",visible_peak," burning_peak=",burning_peak," draw_calls=",Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)," nodes=",Performance.get_monitor(Performance.OBJECT_NODE_COUNT)," detailed_peak=",detail_peak," cheap_peak=",cheap_peak)
		if mode=="corpse":
			var all_settled:=true
			var hash_rows:Array=[]
			for z in zombies:
				var rig=z.visual_root._body_rig
				all_settled=all_settled and z.is_dead and float(rig.get("_death_progress"))>=1. and rig.get_part("torso").visible
				hash_rows.append([rig.get_part("torso").global_transform,rig.get_part("torso").texture.region,rig.get_part("torso").texture.atlas.resource_path,z.visual_root.visible])
			print("VISUAL_CROWD_CORPSE_HASH ",hash(var_to_str(hash_rows)))
			check(zombies.size()==COUNT and all_settled and visible_peak>=150,"200 native presented corpses, settled pose, existing texture")
		else:
			check(zombies.size()==COUNT and moved>=160 and with_nav>=160 and moving_peak>=160 and visible_peak>=150,"200 real living actors, actual navigation and visible movement under load")
			if mode=="burn":
				check(burning_peak==COUNT and detail_peak==8 and cheap_peak>=150,"same 200 burning status and 8 detailed flame budget")
				var wounded:=0;var cold:=0;var hot:=0;var shared:=0;var actual_masks:=0
				for z in zombies:
					var rig=z.visual_root._body_rig
					if z.limb_mask in [2,4]:actual_masks+=1
					if is_instance_valid(GameGroundShadow._crowd_field_material) and rig.get_part("torso").material==GameGroundShadow._crowd_field_material:shared+=1
					if int(rig.trauma.get("burn",0))==3 and rig.trauma.has("torso@mask") and rig.trauma.has("head@mask"):wounded+=1
					for key in rig.ORDER:
						var art:Sprite2D=rig.get_part(key)
						var h:Variant=art.get_instance_shader_parameter("heat")
						if h!=null and float(h)>0.:hot+=1
						else:cold+=1
				print("DAMAGED_BODY_STATE wounded=",wounded," cold_parts=",cold," hot_parts=",hot," arm_masks=",actual_masks," shared=",shared)
				check(wounded==COUNT and cold+hot==COUNT*15 and actual_masks==COUNT,"all original full native body parts and persistent wound maps")
			else:check(burning_peak==0,"no flame in baseline visual-only mode")
		if OS.get_cmdline_user_args().has("--capture"):
			await RenderingServer.frame_post_draw
			var capture_path:=OS.get_environment("BL_CROWD_CAPTURE")
			if capture_path.is_empty():capture_path=ProjectSettings.globalize_path("user://moving_crowd_mission.png")
			DirAccess.make_dir_recursive_absolute(capture_path.get_base_dir())
			check(get_viewport().get_texture().get_image().save_png(capture_path)==OK,"actual scene screenshot saved")
		print("VISUAL_CROWD_RESULT failures=",failures)
		get_tree().quit(0 if failures==0 else 1)
