extends Node
## Three fictional archive scenarios only, stop before the original final.
const SCENE:=preload("res://world/missions/mission_world.tscn")
func _ready()->void:_run.call_deferred()
func _run()->void:
	var seed_value:=-1
	for seed in [1,2,3,7,9,13,22,31,55,404,9876,777,4242]:
		for st in MissionGenerator.generate(seed,2).get("stations",[]):
			if str(st.get("objective",{}).get("mode",""))=="demolition":seed_value=seed;break
		if seed_value>=0:break
	if seed_value<0:get_tree().quit(1);return
	var world:=SCENE.instantiate() as MissionWorld
	world.mission_seed=seed_value;world.difficulty_index=2
	add_child(world);await get_tree().process_frame;await get_tree().process_frame
	world.set_process(false);world._end_intro();world.phase="station"
	var obj:MissionObjective
	for task in world.objectives:
		if task.mode=="demolition":obj=task;break
	if obj==null:get_tree().quit(1);return
	var p:=world._get_local_player()
	p.global_position=obj.zone;world._tick_station(0.0)
	p.global_position=obj.checkpoint;obj.tick(7.0)
	var gate:=is_zero_approx(obj.stage_time)
	var opened:=world._open_field_terminal(p)
	if not opened:get_tree().quit(1);return
	var panel:Control=world._field_terminal
	panel.command("confirm")
	var wrong:bool=panel.visible and not obj.state.depot_terminal_started
	var target:Array=panel.puzzle.target
	var values:Array=panel.puzzle.values
	for i in values.size():
		var j:=values.find(target[i])
		panel._choose_sort_tile(i);panel._choose_sort_tile(j)
	var retained:Array=panel.puzzle.values.duplicate()
	world._close_field_terminal();world._open_field_terminal(p)
	var saved:bool=panel.puzzle.values==retained
	panel.command("confirm")
	var a:bool=gate and wrong and saved and obj.state.depot_terminal_started and not p.input_locked
	var desk_pos:Vector2=obj.state.receipt_pos
	p.global_position=desk_pos;obj.tick(12.1)
	var auto:bool=obj.stage==0 and obj.stage_time>=12.0 and obj.state.receipt_prepared_time>=12.0
	for enemy in world.enemies():enemy.queue_free()
	await get_tree().process_frame
	obj.tick(7.1)
	for enemy in world.enemies():enemy.queue_free()
	await get_tree().process_frame
	obj.tick(.1)
	var b:bool=auto and obj.stage==1 and obj.state.archive_secured and obj.cargo.size()==1
	if not b:print("DEPOT_TERMINAL failed archive ",obj.stage);get_tree().quit(1);return
	p.global_position=obj.cargo[0].box.global_position;obj.tick(.1)
	var carry:=p.carrying_cargo
	p.global_position=obj.dropoff;obj.tick(.1)
	p.global_position=desk_pos;obj.tick(10.0)
	var pending:bool=obj.stage==2 and obj.state.archive_received and not obj.state.get("archive_verified",false) and is_equal_approx(obj.stage_time,12.0)
	var final_open:=world._open_field_terminal(p)
	if not final_open:get_tree().quit(1);return
	for v in panel.puzzle.target:
		panel.cursor=int(v);panel.command("confirm")
	p.global_position=desk_pos+Vector2(120,120)
	obj.tick(6.1)
	var c:bool=carry and pending and obj.stage==3 and obj.state.archive_verified and not obj.done and not panel.visible and not p.input_locked
	print("DEPOT_TERMINAL entry_resume=",a," automatic_and_independent=",b," paper_receipt=",c)
	obj.cleanup();obj=null;world.queue_free();await get_tree().process_frame
	get_tree().quit(0 if a and b and c else 1)
