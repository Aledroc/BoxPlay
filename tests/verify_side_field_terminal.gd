extends Node
const AUDIT:=preload("res://tests/audit_puzzle_driver.gd")
const WORLD:=preload("res://world/missions/mission_world.tscn")
func _ready()->void:_run.call_deferred()
func _run()->void:
	var seed_value:=-1
	for seed in [3,13,22,777,7,9,1,2]:
		for entry in MissionGenerator.generate(seed,2).side_objectives:
			if entry.id=="side_sam":seed_value=seed;break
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
		if j.id=="side_sam":job=j;break
	if job==null:get_tree().quit(1);return
	var p:=world._get_local_player()
	job.tick(.5)
	if not job.ready:get_tree().quit(1);return
	p.global_position=job.zone;job.tick(4.1)
	var gate:bool=is_zero_approx(job.elapsed) and not job.book.visible
	if not world._open_field_terminal(p):get_tree().quit(1);return
	var panel:Control=world._field_terminal
	panel.command("confirm")
	var wrong:bool=panel.visible and not bool(job.state.get("field_terminal_started",false))
	var target:Array=panel.puzzle.target
	var values:Array=panel.puzzle.values
	for i in values.size():
		var j:=values.find(target[i])
		panel._choose_sort_tile(i);panel._choose_sort_tile(j)
	var retained:Array=panel.puzzle.values.duplicate()
	world._close_field_terminal();world._open_field_terminal(p)
	var saved:bool=panel.puzzle.values==retained
	panel.command("confirm")
	var a:bool=gate and wrong and saved and job.state.field_terminal_started and not p.input_locked
	p.global_position+=Vector2(120,120);job.tick(4.1)
	var revealed:bool=job.stage==1 and job.book.visible
	p.global_position=job.book_pos;job.tick(.1)
	var carried:=p.carrying_cargo
	job.put_down(p)
	var dropped:bool=not p.carrying_cargo and job.book.visible
	var drop:Vector2=job.book_pos
	p.global_position=drop+Vector2(80,0);job.tick(.1)
	p.global_position=drop;job.tick(.1)
	var picked:=p.carrying_cargo
	p.global_position=job.receiver_pos;job.tick(.1)
	var b:bool=revealed and carried and dropped and picked and job.stage==2 and not p.carrying_cargo
	if not b:get_tree().quit(1);return
	job.tick(2.1)
	var pending:bool=job.stage==2 and is_zero_approx(job.elapsed)
	if not world._open_field_terminal(p):get_tree().quit(1);return
	var audit_unique:bool=AUDIT.unique_solution(panel).size()==4
	panel.command("confirm")
	var audit_wrong:bool=panel.visible and not bool(job.state.get("field_terminal_received",false))
	panel.command("right")
	var audit_partial:Array=panel.puzzle.values.duplicate()
	world._close_field_terminal();world._open_field_terminal(p)
	var audit_retained:bool=panel.puzzle.values==audit_partial
	var audit_solved:bool=AUDIT.solve(panel)
	p.global_position+=Vector2(120,120);world._tick_side_objectives(2.1)
	var c:bool=audit_unique and audit_wrong and audit_retained and audit_solved and pending and job.done and world._side_bonus()>=job.bonus_xp and job.desk.texture==job.RECEIVED and not p.input_locked and not world._finished
	print("SIDE_FIELD_TERMINAL entry_resume=",a," delivery_drop_and_pick=",b," receipt_process=",c)
	world.queue_free();await get_tree().process_frame
	get_tree().quit(0 if a and b and c else 1)
