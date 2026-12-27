extends Node
const WORLD:=preload("res://world/missions/mission_world.tscn")
func _ready()->void:_run.call_deferred()
func _run()->void:
	var seed_value:=-1
	for seed in [3,13,22,777,7,9,1,2]:
		for entry in MissionGenerator.generate(seed,2).side_objectives:
			if entry.id=="side_jammer":seed_value=seed;break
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
		if j.id=="side_jammer":job=j;break
	if job==null:get_tree().quit(1);return
	var p:=world._get_local_player()
	job.tick(.5)
	if not job.ready:get_tree().quit(1);return
	p.global_position=job.zone;job.tick(3.1)
	var gate:bool=is_zero_approx(job.elapsed) and not job.markers[0].visible
	if not world._open_field_terminal(p):get_tree().quit(1);return
	var panel:Control=world._field_terminal
	var target:Array=panel.puzzle.target
	var glyph_map:=[2,1,3]
	var linked:bool=target==[glyph_map[job.order[0]],glyph_map[job.order[1]],glyph_map[job.order[2]]]
	panel.cursor=(int(target[0])+1)%4;panel.command("confirm")
	var wrong:bool=panel.puzzle.values[0]==-1
	panel.cursor=int(target[0]);panel.command("confirm")
	world._close_field_terminal();world._open_field_terminal(p)
	var saved:bool=panel.puzzle.values[0]==target[0]
	for i in [1,2]:panel.cursor=int(target[i]);panel.command("confirm")
	var a:bool=gate and linked and wrong and saved and job.state.transcript_terminal_started and not p.input_locked
	p.global_position+=Vector2(120,120);job.tick(2.1)
	var revealed:bool=job.stage==1 and job.note.visible
	p.global_position=job.points[job.order[1]];job.tick(3.0)
	var bad:bool=job.cursor==0
	for i in 3:
		p.global_position=job.points[job.order[i]];job.tick(2.1)
	var b:bool=revealed and bad and job.stage==2 and job.cursor==3
	if not b:get_tree().quit(1);return
	p.global_position=job.zone;job.tick(3.1)
	var pending:bool=job.stage==2 and is_zero_approx(job.elapsed)
	if not world._open_field_terminal(p):get_tree().quit(1);return
	var arcade:bool=panel.puzzle.kind=="arcade"
	var first:int=panel.puzzle.target[0]
	# Actual automatic movement: wrong lane retains the current gate.
	panel.puzzle.lane=(first+1)%3;panel._process(2.6)
	var rejected:bool=panel.puzzle.values[0]==-1
	while int(panel.puzzle.lane)<first:panel.command("down")
	while int(panel.puzzle.lane)>first:panel.command("up")
	panel._process(2.6)
	var automatic:bool=panel.puzzle.values[0]==first
	panel.command("left")
	for v in panel.puzzle.target.slice(1):
		while int(panel.puzzle.lane)<int(v):panel.command("down")
		while int(panel.puzzle.lane)>int(v):panel.command("up")
		panel.command("confirm")
	p.global_position+=Vector2(120,120);world._tick_side_objectives(3.1)
	var c:bool=arcade and rejected and automatic and pending and job.done and world._side_bonus()>=job.bonus_xp and not p.input_locked and not world._finished
	print("SIDE_TRANSCRIPT_TERMINAL entry_resume=",a," actual_order=",b," receipt_process=",c)
	world.queue_free();await get_tree().process_frame
	get_tree().quit(0 if a and b and c else 1)
