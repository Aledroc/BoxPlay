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
	if OS.get_cmdline_user_args().has("--capture"):
		world._markers.queue_redraw();await frames(2);await RenderingServer.frame_post_draw;get_viewport().get_texture().get_image().save_png("/tmp/lotus-camp-after.png")
	# Recreate cosmetic state from the ordinary side-job record; no protocol changes.
	var record:PackedByteArray=camp.pack();camp.unpack(PackedByteArray([3,3,3]));var pending:bool=not camp.done and world._side_bonus()==0
	for obj in world.objectives:obj.done=true
	world._complete_station();var free_exit:=world.phase=="extraction"
	camp.unpack(record)
	check(pending and free_exit and camp.done and camp.growths[1].texture==camp.HUSK,"optional camp never blocks extraction, completed visual state restores")
	print("OPTIONAL_CAMP_RESULT failures=",failures);get_tree().quit(1 if failures else 0)
