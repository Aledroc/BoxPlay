extends Node
## Three purely fictional sample registration scenarios.
const SCENE:=preload("res://world/missions/mission_world.tscn")
func _ready()->void:_run.call_deferred()
func _run()->void:
	var seed_value:=-1
	for seed in [2,3,7,9,13,22,31,55,404,9876,777,4242]:
		for st in MissionGenerator.generate(seed,4).get("stations",[]):
			if str(st.get("objective",{}).get("mode",""))=="nests":seed_value=seed;break
		if seed_value>=0:break
	if seed_value<0:get_tree().quit(1);return
	var world:=SCENE.instantiate() as MissionWorld
	world.mission_seed=seed_value;world.difficulty_index=4
	add_child(world);await get_tree().process_frame;await get_tree().process_frame
	world.set_process(false);world._end_intro();world.phase="station"
	var obj:MissionObjective
	for task in world.objectives:
		if task.mode=="nests":obj=task;break
	if obj==null:get_tree().quit(1);return
	var p:=world._get_local_player()
	p.global_position=obj.zone;world._tick_station(0.0)
	var points:Array=obj.state.trace_points
	p.global_position=points[0];obj.tick(.1)
	var gate:bool=obj.state.traces==0
	p.global_position=obj.zone
	if not world._open_field_terminal(p):get_tree().quit(1);return
	var panel:Control=world._field_terminal
	panel.command("confirm")
	var wrong:bool=panel.visible and not obj.state.trace_terminal_started
	panel.cursor=0;panel.command("up")
	var retained:Array=panel.puzzle.values.duplicate()
	world._close_field_terminal();world._open_field_terminal(p)
	var saved:bool=panel.puzzle.values==retained
	for i in panel.puzzle.values.size():
		panel.cursor=i
		while int(panel.puzzle.values[i])!=int(panel.puzzle.target[i]):panel.command("up")
	panel.command("confirm")
	var a:bool=gate and wrong and saved and obj.state.trace_terminal_started and not p.input_locked
	for i in [2,0,1]:
		p.global_position=points[i];obj.tick(.1)
	var b:bool=obj.stage==1 and obj.state.trace_confirmed==[true,true,true] and obj.cargo.size()==1
	if not b:get_tree().quit(1);return
	p.global_position=obj.cargo[0].box.global_position;obj.tick(.1)
	var carried:=p.carrying_cargo
	p.global_position=obj.dropoff;obj.tick(.1)
	p.global_position=obj.checkpoint
	var early:=not world._open_field_terminal(p)
	for enemy in world.enemies():enemy.queue_free()
	await get_tree().process_frame
	obj.tick(16.1)
	for enemy in world.enemies():enemy.queue_free()
	await get_tree().process_frame
	obj.tick(.1)
	var pending:bool=obj.stage==2 and obj.state.trace_analysis_ready
	if not world._open_field_terminal(p):print("NESTS_TERMINAL analysis blocked");get_tree().quit(1);return
	var timing:bool=panel.puzzle.kind=="timing"
	if not timing:get_tree().quit(1);return
	panel.command("left")
	panel.command("confirm")
	var missed:bool=panel.puzzle.values[0]==-1
	for v in panel.puzzle.target:
		var center:float=(float(v)+1.)/5.
		while absf(panel._timing_position-center)>.026:
			panel.command("right" if panel._timing_position<center else "left")
		panel.command("confirm")
	obj.tick(.1)
	var c:bool=timing and missed and carried and early and pending and obj.stage==3 and obj.state.trace_terminal_verified and not obj.done and not panel.visible and not p.input_locked
	print("NESTS_TERMINAL entry_resume=",a," independent_traces=",b," analysis_registry=",c)
	obj.cleanup();obj=null;world.queue_free();await get_tree().process_frame
	get_tree().quit(0 if a and b and c else 1)
