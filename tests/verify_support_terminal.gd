extends Node
## Three fictional camp paper and lantern checks only.
const SCENE:=preload("res://world/missions/mission_world.tscn")
func _ready()->void:_run.call_deferred()
func _run()->void:
	var seed_value:=-1
	for seed in [1,2,3,7,9,13,22,31,55,404,9876,777,4242]:
		for st in MissionGenerator.generate(seed,4).get("stations",[]):
			if str(st.get("objective",{}).get("mode",""))=="artillery_battery":seed_value=seed;break
		if seed_value>=0:break
	if seed_value<0:get_tree().quit(1);return
	var world:=SCENE.instantiate() as MissionWorld
	world.mission_seed=seed_value;world.difficulty_index=4
	add_child(world);await get_tree().process_frame;await get_tree().process_frame
	world.set_process(false);world._end_intro();world.phase="station"
	var obj:MissionObjective
	for task in world.objectives:
		if task.mode=="artillery_battery":obj=task;break
	if obj==null:get_tree().quit(1);return
	var p:=world._get_local_player()
	p.global_position=obj.zone;world._tick_station(0.0)
	var points:Array=obj.state.support_points
	p.global_position=points[0];obj.tick(8.1)
	var gate:bool=obj.state.support_times[0]==0.0
	p.global_position=obj.state.support_base
	if not world._open_field_terminal(p):get_tree().quit(1);return
	var panel:Control=world._field_terminal
	var target:Array=panel.puzzle.target
	panel.cursor=(int(target[0])+1)%4;panel.command("confirm")
	var wrong:bool=panel.puzzle.values[0]==-1
	panel.cursor=int(target[0]);panel.command("confirm")
	world._close_field_terminal();world._open_field_terminal(p)
	var saved:bool=panel.puzzle.values[0]==target[0]
	for i in [1,2]:panel.cursor=int(target[i]);panel.command("confirm")
	var a:bool=gate and wrong and saved and obj.state.support_terminal_started and not p.input_locked
	for i in [1,0]:
		p.global_position=points[i];obj.tick(8.1)
	var b:bool=obj.stage==0 and obj.state.support_acked==[true,true] and obj.state.support_count==2
	if not b:get_tree().quit(1);return
	p.global_position=obj.state.support_base;obj.tick(9.0)
	var pending:bool=obj.stage==0 and obj.state.support_hold==0.0
	if not world._open_field_terminal(p):get_tree().quit(1);return
	for v in panel.puzzle.target:
		panel.cursor=int(v);panel.command("confirm")
	p.global_position+=Vector2(120,120);obj.tick(6.1)
	var c:bool=pending and obj.stage==1 and obj.state.support_verified and not obj.done and not panel.visible and not p.input_locked
	print("SUPPORT_TERMINAL entry_resume=",a," independent_lanterns=",b," journal_process=",c)
	obj.cleanup();obj=null;world.queue_free();await get_tree().process_frame
	get_tree().quit(0 if a and b and c else 1)
