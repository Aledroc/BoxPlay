extends Node
## Three scenarios on actual generated fictional training panels.
const SCENE:=preload("res://world/missions/mission_world.tscn")
func _ready()->void:_run.call_deferred()
func _run()->void:
	var world:=SCENE.instantiate() as MissionWorld
	world.mission_seed=3;world.difficulty_index=2
	add_child(world);await get_tree().process_frame;await get_tree().process_frame
	world.set_process(false);world._end_intro();world.phase="station"
	var obj:MissionObjective
	for task in world.objectives:
		if task.mode=="defuse":obj=task;break
	if obj==null:
		print("TERMINAL no training mission");get_tree().quit(1);return
	var p:=world._get_local_player()
	p.global_position=obj.zone;world._tick_station(0.0)
	p.global_position=obj.cargo[0].box.global_position;obj.tick(.1)
	p.global_position=obj.dropoff;obj.tick(.1)
	var board_position:Vector2=obj.state.training_terminal_pos
	p.global_position=board_position+Vector2(120,120)
	var remote_blocked:=not world._open_field_terminal(p)
	p.global_position=board_position
	var opened:=world._open_field_terminal(p)
	var panel:Control=world._field_terminal
	var a:=remote_blocked and opened and p.input_locked and panel.visible and not bool(obj.state.training_terminal_running)
	# A wrong choice cannot progress; correct first symbol persists on exit.
	var target:Array=panel.puzzle.target
	panel.cursor=(int(target[0])+1)%4;panel.command("confirm")
	var wrong:bool=panel.puzzle.values==[-1,-1,-1]
	panel.cursor=int(target[0]);panel.command("confirm")
	world._close_field_terminal()
	var exit_ok:bool=not p.input_locked and not panel.visible and panel.puzzle.values[0]==target[0]
	world._open_field_terminal(p)
	var b:bool=wrong and exit_ok and panel.puzzle.values[0]==target[0]
	for i in [1,2]:panel.cursor=int(target[i]);panel.command("confirm")
	var solved_first:=not panel.visible and not p.input_locked and bool(obj.state.training_terminal_running)
	p.global_position=board_position+Vector2(120,120);obj.tick(7.0)
	var working:bool=obj.stage==1 and obj.state.training_step==1
	obj.tick(11.1)
	var second:bool=obj.stage==2 and not obj.state.training_terminal_running
	p.global_position=obj.state.training_terminal_pos;world._open_field_terminal(p)
	var rotating:bool=panel.puzzle.kind=="rotate"
	for i in 3:
		panel.cursor=i
		while int(panel.puzzle.values[i])!=int(panel.puzzle.target[i]):panel.command("up")
	panel.command("confirm")
	p.global_position+=Vector2(120,120);obj.tick(18.1)
	var c:bool=solved_first and working and second and rotating and obj.stage==3 and not obj.done and not panel.visible and not p.input_locked
	print("FIELD_TERMINAL open=",a," wrong_exit_resume=",b," both_panels_process=",c)
	obj.cleanup();obj=null;world.queue_free();await get_tree().process_frame
	get_tree().quit(0 if a and b and c else 1)
