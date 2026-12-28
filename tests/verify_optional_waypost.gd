extends Node
var world:MissionWorld
var failures:=0
func frames(n:int=4)->void:
	for i in n:await get_tree().physics_frame
	await get_tree().process_frame
func check(ok:bool,label:String)->void:
	print("WAYPOST ",label," ok=",ok)
	if not ok:failures+=1
func _ready()->void:_run.call_deferred()
func _run()->void:
	var seed_value:=-1
	for level in [4,5,8]:
		var found:=false
		for seed in range(1,81):
			if not "side_waypost" in MissionGenerator.generate_summary(seed,level).side_types:continue
			var plan:=MissionGenerator.generate(seed,level)
			for entry in plan.side_objectives:
				if entry.id!="side_waypost":continue
				var site:Dictionary=plan.mission_side_sites.get(entry.index,{})
				if site.is_empty():continue
				found=site.parts.any(func(part):return part.role=="waypost_shelter" and float(part.width)>=140.) and site.parcel_points.size()==4 and site.parts.size()==4
				print("WAYPOST_SITE_PLAN seed=",seed," level=",level," ok=",found)
				if found and level==4:seed_value=seed
				if found:break
			if found:break
		if not found:get_tree().quit(1);return
	world=load("res://world/missions/mission_world.tscn").instantiate();world.mission_seed=seed_value;world.difficulty_index=4;add_child(world)
	var start:=Time.get_ticks_msec()
	while world.phase=="landing" and Time.get_ticks_msec()-start<60000:await get_tree().process_frame
	await frames(12)
	var post:RefCounted
	for job in world.side_jobs:
		if job.id=="side_waypost":post=job;break
	if not is_instance_valid(post):check(false,"generated");get_tree().quit(1);return
	var summary:=MissionGenerator.generate_summary(seed_value,4)
	var entry:Dictionary={}
	for candidate in world.plan.side_objectives:
		if candidate.id=="side_waypost" and Vector2(candidate.pos)==post.zone:entry=candidate;break
	var site:Dictionary=world.plan.mission_side_sites.get(entry.get("index",-1),{})
	var reachable:bool=not site.is_empty() and post.map_pos==site.parcel_points[0] and post.radio_pos==site.parcel_points[1] and site.parts.all(func(part):return not world.is_spawn_pos_walkable(part.pos,0.))
	var nav:=world.current_room.nav_region.get_navigation_map()
	for p in [post.map_pos,post.radio_pos]:
		var route:=NavigationServer2D.map_get_path(nav,world.landing_pos,p,true)
		reachable=reachable and world.is_spawn_pos_walkable(p,8.) and not route.is_empty() and route[-1].distance_to(p)<16.
	check(summary.side_objective_count==world.side_jobs.size() and reachable and world._side_bonus()==0,"generated real site, both points reachable, optional")
	if not reachable:get_tree().quit(1);return
	var player:=world._get_local_player();world.set_process(false);world.set_physics_process(false);player.set_physics_process(false)
	world._hud.set_insertion_hud_alpha(1.);world._hud.command_surface.set_reveal(1.)
	player.global_position=post.map_pos+Vector2(0,20.)
	world.camera.zoom=Vector2(.86,.86);world.camera.global_position=post.zone+Vector2(0,-65);world.camera.reset_physics_interpolation();world.camera.force_update_scroll();await frames(4)
	if OS.get_cmdline_user_args().has("--capture"):
		await RenderingServer.frame_post_draw;get_viewport().get_texture().get_image().save_png("/tmp/bl-waypost/capture.png")
	player.global_position=post.radio_pos;post.tick(20.)
	var blocked:bool=post.stage==0 and post.elapsed==0.
	player.global_position=post.map_pos;var opened:bool=world._open_field_terminal(player)
	if not opened:check(false,"terminal opened");get_tree().quit(1);return
	var panel:Control=world._field_terminal
	if OS.get_cmdline_user_args().has("--capture"):
		await frames(2);await RenderingServer.frame_post_draw;get_viewport().get_texture().get_image().save_png("/tmp/lotus-waypost-terminal.png")
	for v in panel.puzzle.target:panel.cursor=int(v);panel.command("confirm")
	var solved:bool=not player.input_locked and not panel.visible and post.stage==1
	player.global_position=post.zone+Vector2(-160,120);post.tick(12.)
	var not_started:bool=post.elapsed==0. and not post.done and post.status()=="ПОДОЙТИ К РАДИО" and post.rings().size()==1
	player.global_position=post.radio_pos;post.tick(.001)
	var first_packet:PackedByteArray=post.pack()
	var preserved:bool=first_packet[1]>0 and post.background_processing() and post.rings().is_empty()
	post.tick(3.999)
	var waited:bool=is_equal_approx(post.elapsed,4.) and not post.done
	var partial:PackedByteArray=post.pack();post.unpack(partial)
	var restored:bool=post.background_processing() and post.status().contains("МОЖНО УЙТИ")
	player.global_position=post.zone+Vector2(-160,120);post.tick(7.)
	var reward:int=world._side_bonus();post.tick(20.)
	check(blocked and solved and not_started and preserved and waited and restored and post.done and reward==post.bonus_xp and world._side_bonus()==reward,"visit radio once, recording continues away, bonus once")
	if OS.get_cmdline_user_args().has("--capture"):
		player.global_position=post.zone+Vector2(45,133.);world._markers.queue_redraw();await frames(3);await RenderingServer.frame_post_draw;get_viewport().get_texture().get_image().save_png("/tmp/lotus-waypost-after.png")
	var saved:PackedByteArray=post.pack();post.unpack(PackedByteArray([0,0]));var pending:bool=not post.done and world._side_bonus()==0
	for obj in world.objectives:obj.done=true
	world._complete_station();var free_exit:=world.phase=="extraction"
	post.unpack(saved)
	check(pending and free_exit and post.done and post.lamp.texture==post.LAMP_DONE and post.progress()==1.,"skip doesn't block extraction, completion art restored")
	print("WAYPOST_RESULT failures=",failures);get_tree().quit(1 if failures else 0)
