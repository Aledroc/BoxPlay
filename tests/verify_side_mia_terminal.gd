extends Node
const WORLD:=preload("res://world/missions/mission_world.tscn")
func _ready()->void:_run.call_deferred()
func _run()->void:
	var seed_value:=-1
	for seed in [3,13,22,777,7,9,1,2]:
		for entry in MissionGenerator.generate(seed,2).side_objectives:
			if entry.id=="side_mia":seed_value=seed;break
		if seed_value>=0:break
	if seed_value<0:get_tree().quit(1);return
	var world:=WORLD.instantiate() as MissionWorld
	world.mission_seed=seed_value;world.difficulty_index=2
	add_child(world);await get_tree().process_frame;await get_tree().process_frame
	world.set_process(false);world._end_intro();world.phase="station"
	await get_tree().create_timer(.25).timeout
	await get_tree().physics_frame;await get_tree().physics_frame
	var job:RefCounted
	for j in world.side_jobs:
		if j.id=="side_mia":job=j;break
	if job==null:get_tree().quit(1);return
	var p:=world._get_local_player()
	job.tick(.5)
	if not job.ready:get_tree().quit(1);return
	p.global_position=job.trace;job.tick(3.1)
	var gate:bool=is_zero_approx(job.elapsed) and not job.scout.visible
	if not world._open_field_terminal(p):get_tree().quit(1);return
	var panel:Control=world._field_terminal
	var target:Array=panel.puzzle.target
	var blanks:Array=[]
	for i in panel.puzzle.values.size():
		if panel.puzzle.values[i]==-1:blanks.append(i)
	panel.cursor=(int(target[blanks[0]])+1)%4;panel.command("confirm")
	var wrong:bool=panel.puzzle.values[blanks[0]]==-1
	panel.cursor=int(target[blanks[0]]);panel.command("confirm")
	world._close_field_terminal();world._open_field_terminal(p)
	var saved:bool=panel.puzzle.values[blanks[0]]==target[blanks[0]]
	panel.cursor=int(target[blanks[1]]);panel.command("confirm")
	var a:bool=gate and wrong and saved and job.state.mia_terminal_started and not p.input_locked
	p.global_position+=Vector2(120,120);job.tick(3.1)
	var found:bool=job.stage==1 and job.scout.visible and not job.done
	p.global_position=job.scout.global_position
	var claimed:=world._claim_nearest_rescue(p)
	# Controlled arrival, not a new navigation test.
	p.global_position=job.meeting;job.scout.global_position=job.meeting;job.tick(.1)
	var b:bool=found and claimed and job.stage==3 and not job.done and world._side_bonus()==0
	if not b:print("SIDE_MIA_TERMINAL arrival failed ",job.stage);get_tree().quit(1);return
	if not world._open_field_terminal(p):get_tree().quit(1);return
	for v in panel.puzzle.target:
		panel.cursor=int(v);panel.command("confirm")
	world._tick_side_objectives(.1)
	var c:bool=job.done and world._side_bonus()>=job.bonus_xp and job.sign.texture==job.DONE_SIGN and not p.input_locked and not world._finished
	print("SIDE_MIA_TERMINAL entry_resume=",a," reveal_claim_and_arrival=",b," receipt=",c)
	world.queue_free();await get_tree().process_frame
	get_tree().quit(0 if a and b and c else 1)
