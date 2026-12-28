extends Node
const WORLD:=preload("res://world/missions/mission_world.tscn")
func _ready()->void:_run.call_deferred()
func _run()->void:
	var seed_value:=-1
	for seed in [3,13,22,777,7,9,1,2]:
		for entry in MissionGenerator.generate(seed,2).side_objectives:
			if entry.id=="side_cache":seed_value=seed;break
		if seed_value>=0:break
	if seed_value<0:get_tree().quit(1);return
	var world:=WORLD.instantiate() as MissionWorld
	world.mission_seed=seed_value;world.difficulty_index=2
	add_child(world);await get_tree().process_frame;await get_tree().process_frame
	world.set_process(false);world._end_intro();world.phase="station"
	var job:RefCounted
	for j in world.side_jobs:
		if j.id=="side_cache":job=j;break
	if job==null:get_tree().quit(1);return
	var p:=world._get_local_player()
	p.global_position=job.zone;job.tick(4.1)
	var gate:bool=is_zero_approx(job.elapsed) and not bool(job.flags&1)
	if not world._open_field_terminal(p):get_tree().quit(1);return
	var panel:Control=world._field_terminal
	var target:Array=panel.puzzle.target
	var pack:bool=panel.puzzle.kind=="pack" and target.size()==6
	# All six sheets in one folder must fail, without blocking edits.
	for i in target.size():panel._pack_select(i);panel._pack_assign(0)
	panel.command("confirm")
	var wrong:bool=panel.visible and not bool(job.state.get("cache_terminal_started",false)) and panel._pack_loads()[0]>panel.puzzle.capacity[0]
	# Keep a partial count through real terminal exit and return.
	panel._pack_select(0)
	if panel.puzzle.values[0]!=target[0]:panel._pack_assign(int(target[0]))
	var retained:Array=panel.puzzle.values.duplicate()
	world._close_field_terminal();world._open_field_terminal(p)
	var saved:bool=panel.puzzle.values==retained
	# Set the remainder and verify exact-capacity submission.
	for i in target.size():
		if panel.puzzle.values[i]==target[i]:continue
		panel._pack_select(i);panel._pack_assign(int(target[i]))
	if OS.get_cmdline_user_args().has("--capture"):
		world.camera.global_position=p.global_position;world.camera.reset_smoothing();world.camera.force_update_scroll();p.reset_physics_interpolation()
		for i in 6:await get_tree().process_frame
		await RenderingServer.frame_post_draw;get_viewport().get_texture().get_image().save_png("/tmp/lotus-pack/cache.png")
	panel.command("confirm")
	var a:bool=pack and gate and wrong and saved and job.state.cache_terminal_started and not p.input_locked
	p.global_position+=Vector2(120,120);job.tick(2.0)
	var working:bool=job.chest.texture.resource_path.ends_with("side_cache_half.svg")
	job.tick(2.1)
	var b:bool=working and bool(job.flags&1) and job.parcels[0].visible and job.parcels[1].visible
	p.global_position=job.points[1];job.tick(.1);job.tick(.1)
	var single:bool=job.count()==1 and not job.done
	p.global_position=job.points[0];job.tick(.1)
	var c:bool=single and job.done and world._side_bonus()>=job.bonus_xp and world.phase=="station" and not world._finished
	print("SIDE_CACHE_TERMINAL entry_resume=",a," automatic_open=",b," independent_parcels=",c)
	world.queue_free();await get_tree().process_frame
	get_tree().quit(0 if a and b and c else 1)
