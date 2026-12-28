extends Node
## Three targeted fictional survey/registry scenarios; no final combat.
const SCENE:=preload("res://world/missions/mission_world.tscn")
func _ready()->void:_run.call_deferred()
func _run()->void:
	var world:=SCENE.instantiate() as MissionWorld
	world.mission_seed=2;world.difficulty_index=2
	add_child(world);await get_tree().process_frame;await get_tree().process_frame
	world.set_process(false);world._end_intro();world.phase="station"
	var obj:MissionObjective
	for task in world.objectives:
		if task.mode=="clear":obj=task;break
	if obj==null:
		print("CLEAR_TERMINAL no objective");get_tree().quit(1);return
	var p:=world._get_local_player()
	p.global_position=obj.zone;world._tick_station(0.0)
	var points:Array=obj.state.survey_points
	p.global_position=points[0];obj.tick(18.1)
	var gate:bool=obj.state.survey_count==0 and obj.state.survey_times[0]==0.0
	p.global_position=obj.zone
	var opened:=world._open_field_terminal(p)
	var panel:Control=world._field_terminal
	var target:Array=panel.puzzle.target
	panel.cursor=(int(target[0])+1)%3;panel.command("confirm")
	var wrong:bool=panel.puzzle.values[0]==-1
	panel.cursor=int(target[0]);panel.command("confirm")
	world._close_field_terminal();world._open_field_terminal(p)
	var saved:bool=panel.puzzle.values[0]==target[0]
	for i in [1,2]:panel.cursor=int(target[i]);panel.command("confirm")
	var a:bool=gate and opened and wrong and saved and not p.input_locked
	for i in [2,0,1]:
		for enemy in world.enemies():enemy.queue_free()
		await get_tree().process_frame
		p.global_position=points[i];obj.tick(float(obj.state.survey_durations[i])+.1)
	var b:bool=obj.stage==0 and obj.state.survey_count==3 and obj.state.survey_confirmed==[true,true,true]
	p.global_position=obj.zone;world._open_field_terminal(p)
	var stamps:bool=panel.puzzle.kind=="stamps"
	if not stamps:get_tree().quit(1);return
	for v in panel.puzzle.scramble.duplicate():panel._stamp_press(int(v))
	obj.tick(.1)
	var c:bool=obj.stage==1 and obj.state.survey_terminal_verified and not obj.done and not panel.visible and not p.input_locked
	print("CLEAR_TERMINAL entry_resume=",a," independent_sites=",b," final_registry=",c)
	obj.cleanup();obj=null;world.queue_free();await get_tree().process_frame
	get_tree().quit(0 if a and b and c else 1)
