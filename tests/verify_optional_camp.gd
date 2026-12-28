extends Node
## Three gameplay scenarios in the real generated mission, with no network peers.
var world:MissionWorld
var failures:=0
func frames(n:int=4)->void:
	for i in n:await get_tree().physics_frame
	await get_tree().process_frame
func check(ok:bool,label:String)->void:
	print("OPTIONAL_CAMP ",label," ok=",ok)
	if not ok:failures+=1
func _ready()->void:_run.call_deferred()
func _run()->void:
	world=load("res://world/missions/mission_world.tscn").instantiate();world.mission_seed=13;world.difficulty_index=4;add_child(world)
	var start:=Time.get_ticks_msec()
	while world.phase=="landing" and Time.get_ticks_msec()-start<60000:await get_tree().process_frame
	await frames(12)
	var camp:RefCounted
	for job in world.side_jobs:
		if job.id=="side_infected_camp":camp=job;break
	if not is_instance_valid(camp):check(false,"camp generated");get_tree().quit(1);return
	var summary:=MissionGenerator.generate_summary(13,4)
	var routes:=true
	for p in camp.points:routes=routes and world.is_spawn_pos_walkable(p,8.)
	check(summary.side_objective_count==world.side_jobs.size() and camp.points.size()==3 and routes and world._side_bonus()==0,"generated real camp with valid three growth points, no premature reward")
	check(not camp.rest_available() and not camp.rest_lamp.visible and not world.ambient_camp_rest_for_region([camp.zone]),"no respite before actual completion")
	var player:=world._get_local_player();player.global_position=camp.zone+Vector2(0,125.)
	world.set_process(false);world.set_physics_process(false);player.set_physics_process(false)
	world.camera.global_position=camp.zone+Vector2(0,22);world.camera.reset_physics_interpolation();world.camera.force_update_scroll();await frames(4)
	# Capture real scenery before and after the existing game-object interaction.
	if OS.get_cmdline_user_args().has("--capture"):
		await RenderingServer.frame_post_draw;get_viewport().get_texture().get_image().save_png("/tmp/lotus-camp-before.png")
	var one:=ProjectileBase.new();world.projectiles.add_child(one);one.set_physics_process(false);one.global_position=camp.points[0]
	camp.tick(0.01);camp.tick(0.01);var once:bool=camp.remaining[0]==camp.GAME_HITS-1;one.queue_free();await frames(1)
	for i in camp.points.size():
		for attempt in camp.GAME_HITS:
			if camp.remaining[i]<=0:break
			var marker:=ProjectileBase.new();world.projectiles.add_child(marker);marker.set_physics_process(false);marker.global_position=camp.points[i];camp.tick(.01);marker.queue_free();await frames(1)
	check(once and camp.done and camp.progress()==1. and world._side_bonus()==camp.bonus_xp and camp.growths[0].texture==camp.HUSK,"unique game contacts and all growths collapse, bonus granted once")
	check(camp.rest_available() and camp.rest_seconds()==35 and camp.rest_lamp.visible and world.ambient_camp_rest_for_region([camp.zone,camp.zone+Vector2(0,125.)]),"clear grants a finite local respite and visible native marker")
	check(not world.ambient_camp_rest_for_region([camp.zone,camp.zone+Vector2(500,0)]),"not a shield for a partially outside group")
	for enemy in world.enemies():
		if is_instance_valid(enemy):enemy.queue_free()
	await frames(2)
	player.global_position=camp.zone+Vector2(0,125.)
	var d:SpawnDirector=world.spawn_director
	var survivor:=world.spawn_zombie(camp.zone+Vector2(-20,110),"normal",false)
	survivor.set_physics_process(false)
	var before:=d.alive_count(world);d.last_spawn_region=Vector2.INF
	d._spawn_pacing_wave(world,[player.global_position],true)
	check(d.alive_count(world)==before and is_instance_valid(survivor) and not survivor.is_dead and d.last_spawn_region==Vector2.INF,"new ambient wave suppressed, existing infected remains")
	survivor.queue_free();await frames(2)
	# Choose a real, distant existing station or landing point; both groups
	# remain actual avatars and the spawn director uses normal positions.
	var other:=Vector2.INF
	var camera:=d._get_camera_world_rect(world,player.global_position)
	var candidates:Array[Vector2]=[world.landing_pos]
	for task in world.objectives:candidates.append(task.zone)
	for candidate in candidates:
		if candidate.distance_to(camp.zone)<=1000. or not world.is_spawn_pos_walkable(candidate,0.):continue
		var regions:=d.pressure_regions([player.global_position,candidate],world)
		if regions.size()!=2:continue
		var selected:Dictionary={}
		for region in regions:
			if Vector2(region.center).distance_to(candidate)<1.:selected=region;break
		if not selected.is_empty() and d._safe_anchor(world,selected,[player.global_position,candidate],camera).is_finite():
			other=candidate;break
	check(other.is_finite(),"real distant second region available")
	if not other.is_finite():get_tree().quit(1);return
	var helper:=world._spawn_player_for_slot(2);helper.set_physics_process(false);helper.input_locked=false;helper.global_position=other
	d.last_spawn_region=Vector2.INF
	d._spawn_pacing_wave(world,[player.global_position,helper.global_position],true)
	check(d.last_spawn_region.distance_to(other)<1. and d.alive_count(world)>0,"separated outside group still receives ordinary director wave")
	for enemy in world.enemies():
		if is_instance_valid(enemy):enemy.queue_free()
	await frames(2)
	d.last_spawn_region=Vector2.INF
	var queued:=d.spawn_queued_enemy(world,"normal",player.global_position)
	check(queued and d.last_spawn_region.distance_to(player.global_position)<1.,"existing explicit mission queue is not suppressed by respite")
	world._refresh_side_intel();world._update_minimap(1.)
	world._hud.set_optional_state(world.side_jobs.find(camp),camp.done,camp.status(),camp.progress())
	world._hud.set_tracked_side(world.side_jobs.find(camp))
	check(world._hud.tracked_side().get("resource_kind","")=="rest" and int(world._hud.tracked_side().get("resource_count",0))==35,"completed respite is routeable and has exact remaining time")
	if OS.get_cmdline_user_args().has("--capture"):
		world._hud.set_insertion_hud_alpha(1.);world._hud.command_surface.set_reveal(1.)
		world._markers.queue_redraw();await frames(2);await RenderingServer.frame_post_draw
		var dest:=OS.get_environment("BL_CROWD_CAPTURE")
		get_viewport().get_texture().get_image().save_png(dest if not dest.is_empty() else "/tmp/lotus-camp-after.png")
	camp.tick(10.)
	var rest_record:PackedByteArray=camp.pack()
	camp.unpack(PackedByteArray([3,3,3]));camp.unpack(rest_record)
	check(camp.rest_seconds()==25 and camp.rest_lamp.visible and world.ambient_camp_rest_for_region([player.global_position]),"packed countdown restores exact remaining seconds")
	var old_phase:=world.phase;var old_exit:=world.extract_pos
	world.phase="extraction";world.extract_pos=camp.zone
	check(not world.ambient_camp_rest_for_region([player.global_position]),"no shelter advantage for evacuation region")
	world.phase=old_phase;world.extract_pos=old_exit
	camp.tick(25.1);camp.mark_growth(0);world._update_minimap(1.)
	check(camp.done and not camp.rest_available() and not camp.rest_lamp.visible and not world.ambient_camp_rest_for_region([player.global_position]) and world._hud.tracked_side_index==-1 and world._side_bonus()==camp.bonus_xp,"respite expires once, no repeat award, route removed")
	# Recreate cosmetic state from the ordinary side-job record.
	var record:PackedByteArray=camp.pack();camp.unpack(PackedByteArray([3,3,3]));var pending:bool=not camp.done and world._side_bonus()==0
	for obj in world.objectives:obj.done=true
	world._complete_station();var free_exit:=world.phase=="extraction"
	camp.unpack(record)
	check(pending and free_exit and camp.done and camp.growths[1].texture==camp.HUSK,"optional camp never blocks extraction, completed visual state restores")
	print("OPTIONAL_CAMP_RESULT failures=",failures);get_tree().quit(1 if failures else 0)
