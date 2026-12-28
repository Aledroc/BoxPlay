extends Node
const AUDIT:=preload("res://tests/audit_puzzle_driver.gd")
var world:MissionWorld
var failures:=0
func frames(n:int=4)->void:
	for i in n:await get_tree().physics_frame
	await get_tree().process_frame
func check(ok:bool,label:String)->void:
	print("MEDICAL_CAMP ",label," ok=",ok)
	if not ok:failures+=1
func _ready()->void:_run.call_deferred()
func _run()->void:
	world=load("res://world/missions/mission_world.tscn").instantiate();world.mission_seed=22;world.difficulty_index=4;add_child(world)
	var start:=Time.get_ticks_msec()
	while world.phase=="landing" and Time.get_ticks_msec()-start<60000:await get_tree().process_frame
	await frames(12)
	var camp:RefCounted
	for job in world.side_jobs:
		if job.id=="side_medical_camp":camp=job;break
	if not is_instance_valid(camp):check(false,"generated");get_tree().quit(1);return
	var summary:=MissionGenerator.generate_summary(22,4)
	var routes:=true
	for p in camp.points+[camp.desk_pos]:routes=routes and world.is_spawn_pos_walkable(p,8.)
	check(summary.side_objective_count==world.side_jobs.size() and routes and world._side_bonus()==0,"generated, accessible, optional")
	var player:=world._get_local_player();world.set_process(false);world.set_physics_process(false);player.set_physics_process(false)
	player.global_position=camp.zone+Vector2(46,125.)
	world.camera.global_position=camp.zone+Vector2(0,20);world.camera.reset_physics_interpolation();world.camera.force_update_scroll();await frames(4)
	if OS.get_cmdline_user_args().has("--capture"):
		await RenderingServer.frame_post_draw;get_viewport().get_texture().get_image().save_png("/tmp/lotus-medical-before.png")
	camp.tick(8.);var not_near:bool=camp.count()==0
	player.global_position=camp.points[0];camp.tick(2.6);var first:bool=camp.count()==1 and camp.cots[0].texture==camp.CHECKED
	player.global_position=camp.points[1];camp.tick(2.6)
	var both:bool=camp.count()==2 and camp.stage==1 and not camp.done
	player.global_position=camp.desk_pos;camp.tick(10.)
	var blocked:bool=not camp.done and camp.final_elapsed==0.
	var opened:bool=world._open_field_terminal(player)
	if not opened:check(false,"terminal opened");get_tree().quit(1);return
	var panel:Control=world._field_terminal
	if OS.get_cmdline_user_args().has("--capture"):
		await frames(2);await RenderingServer.frame_post_draw;get_viewport().get_texture().get_image().save_png("/tmp/lotus-medical-terminal.png")
	panel.command("confirm")
	var audit_wrong:bool=panel.visible and not bool(camp.state.get("record_sorted",false))
	var audit_solved:bool=AUDIT.solve(panel,true)
	var unlocked:bool=audit_wrong and audit_solved and not player.input_locked and not panel.visible and bool(camp.state.record_sorted)
	camp.tick(1.0);var waited:bool=not camp.done
	camp.tick(2.1)
	check(not_near and first and both and blocked and unlocked and waited and camp.done and world._side_bonus()==camp.bonus_xp,"two inspections, real panel solved, wait, award once")
	if OS.get_cmdline_user_args().has("--capture"):
		player.global_position=camp.zone+Vector2(46,125.);world._markers.queue_redraw();await frames(2);await RenderingServer.frame_post_draw;get_viewport().get_texture().get_image().save_png("/tmp/lotus-medical-after.png")
	var record:PackedByteArray=camp.pack();camp.unpack(PackedByteArray([0,0,0,0]));var pending:bool=not camp.done and world._side_bonus()==0
	for obj in world.objectives:obj.done=true
	world._complete_station();var free_exit:=world.phase=="extraction"
	camp.unpack(record)
	check(pending and free_exit and camp.done and camp.desk.texture==camp.OPEN_DESK,"unfinished doesn't block extraction, completion art restored")
	print("MEDICAL_CAMP_RESULT failures=",failures);get_tree().quit(1 if failures else 0)
