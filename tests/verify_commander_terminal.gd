extends Node
## Three targeted fictional archive terminal scenarios, no final combat.
const SCENE:=preload("res://world/missions/mission_world.tscn")
func _ready()->void:_run.call_deferred()
func _run()->void:
	var seed_value:=-1
	for seed in [777,3,4242,1,5,42]:
		for st in MissionGenerator.generate(seed,2).get("stations",[]):
			if str(st.get("objective",{}).get("mode",""))=="boss":seed_value=seed;break
		if seed_value>=0:break
	var world:=SCENE.instantiate() as MissionWorld
	world.mission_seed=seed_value;world.difficulty_index=2
	add_child(world);await get_tree().process_frame;await get_tree().process_frame
	world.set_process(false);world._end_intro();world.phase="station"
	var obj:MissionObjective
	for task in world.objectives:
		if task.mode=="boss":obj=task;break
	if obj==null:
		print("COMMANDER_TERMINAL no objective");get_tree().quit(1);return
	var p:=world._get_local_player()
	p.global_position=obj.zone;world._tick_station(0.0)
	p.global_position=obj.checkpoint;obj.tick(2.0)
	var gate:=obj.stage==0 and obj.stage_time==0.0
	var opened:=world._open_field_terminal(p)
	var panel:Control=world._field_terminal
	var target:Array=panel.puzzle.target
	var values:Array=panel.puzzle.values
	var first:=values.find(-1)
	panel.cursor=(int(target[first])+1)%4;panel.command("confirm")
	var wrong:bool=values[first]==-1
	panel.cursor=int(target[first]);panel.command("confirm")
	world._close_field_terminal();world._open_field_terminal(p)
	var saved:bool=int(panel.puzzle.values[first])==int(target[first])
	for i in values.size():
		if int(values[i])<0:panel.cursor=int(target[i]);panel.command("confirm")
	var a:bool=gate and opened and wrong and saved and not p.input_locked
	p.global_position+=Vector2(120,120);obj.tick(18.1)
	p.global_position=obj.cargo[0].box.global_position;obj.tick(.1)
	p.global_position=obj.dropoff;obj.tick(.1)
	var b:bool=obj.stage==2 and obj.state.archive_times==[0.0,0.0,0.0] and not p.carrying_cargo
	var points:Array=obj.state.archive_points
	for i in [2,0,1]:
		p.global_position=points[i];obj.tick(7.1)
	var pending:bool=obj.stage==2 and obj.state.archive_step==3
	p.global_position=obj.zone;world._open_field_terminal(p)
	values=panel.puzzle.values;target=panel.puzzle.target
	for i in values.size():
		panel._choose_sort_tile(i);panel._choose_sort_tile(values.find(target[i]))
	panel.command("confirm");obj.tick(.1)
	var c:bool=pending and obj.stage==3 and obj.state.commander_terminal_verified and not panel.visible and not p.input_locked
	print("COMMANDER_TERMINAL entry_resume=",a," processing_and_document=",b," archive_and_registration=",c)
	obj.cleanup();obj=null;world.queue_free();await get_tree().process_frame
	get_tree().quit(0 if a and b and c else 1)
