extends Node
const WORLD:=preload("res://world/missions/mission_world.tscn")
var checks:=0
var failures:=0
func _ready()->void:_run.call_deferred()
func check(ok:bool,label:String)->void:
	checks+=1;print("SIDE_TRANSCRIPT ","PASS " if ok else "FAIL ",label)
	if not ok:failures+=1
func press_e(w:MissionWorld)->void:
	var e:=InputEventKey.new();e.keycode=KEY_E;e.pressed=true;w._input(e)
func _run()->void:
	var seed_value:=-1
	for seed in [3,13,22,777,7,9,1,2]:
		if "side_jammer" in MissionGenerator.generate_summary(seed,2).side_types:seed_value=seed;break
	if seed_value<0:get_tree().quit(1);return
	var world:=WORLD.instantiate() as MissionWorld
	world.mission_seed=seed_value;world.difficulty_index=2;world.field_terminals_enabled=false
	add_child(world);await get_tree().process_frame;await get_tree().process_frame
	world.set_process(false);world.set_physics_process(false);world._end_intro();world.phase="station"
	await get_tree().create_timer(.25).timeout
	await get_tree().physics_frame;await get_tree().physics_frame
	var job:RefCounted
	var index:=-1
	for i in world.side_jobs.size():
		if world.side_jobs[i].id=="side_jammer":job=world.side_jobs[i];index=i;break
	if job==null:get_tree().quit(1);return
	var p:=world._get_local_player();p.set_physics_process(false)
	for i in 30:
		job.tick(.5)
		if job.ready:break
		await get_tree().physics_frame
	var nav_ok:=true
	for point in [job.zone]+job.points:nav_ok=nav_ok and world.archive_relay_reachable(world.landing_pos,point)
	p.global_position=job.zone;press_e(world);p.global_position+=Vector2(180,180);job.tick(2.1)
	check(job.ready and nav_ok and job.stage==1 and job.markers[0].visible and job.markers[1].visible and job.markers[2].visible,"actual accessible archive and visible native records")
	for i in [2,0,1]:
		p.global_position=job.points[i];press_e(world);p.global_position=job.zone;job.tick(.1)
	check(job.stage==2 and job.cursor==3 and job.ownership==[5,5,5] and not p.carrying_cargo and job.note.text.contains("3/3"),"all papers returned in freely chosen order, no panel needed")
	p.global_position=job.zone;job.tick(3.1);world._apply_side_rows()
	world._evacuated_slots.clear();var no_evac:=world.build_mission_summary(true,false)
	world._evacuated_slots.append(p.player_index);var success:=world.build_mission_summary(true,false)
	check(job.done and world._hud.optional_rows[index].done and int(no_evac.xp_breakdown.side_bonus)==0 and int(success.xp_breakdown.side_bonus)==180,"optional completion, no XP before evacuation, 180 on success")
	print("SIDE_TRANSCRIPT_RESULT checks=",checks," failures=",failures)
	world.queue_free();await get_tree().process_frame;get_tree().quit(1 if failures else 0)
