extends Node
## Three targeted terminal scenarios; route physics already covered separately.
const SCENE:=preload("res://world/missions/mission_world.tscn")
func _ready()->void:_run.call_deferred()
func _run()->void:
	var world:=SCENE.instantiate() as MissionWorld
	world.mission_seed=3;world.difficulty_index=1
	add_child(world);await get_tree().process_frame;await get_tree().process_frame
	world.set_process(false);world._end_intro();world.phase="station"
	var obj:MissionObjective
	for task in world.objectives:
		if task.mode=="escort":obj=task;break
	if obj==null:
		print("ESCORT_TERMINAL no objective");get_tree().quit(1);return
	var p:=world._get_local_player()
	p.global_position=obj.zone;world._tick_station(0.0)
	var pos:Vector2=obj.state.escort_check_pos
	p.global_position=pos;obj.tick(2.0)
	var gate:bool=obj.state.escort_check_time==0.0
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
	var duration:=float(obj.route[1][3])
	p.global_position=obj.cargo[0].box.global_position;obj.tick(.1)
	p.global_position=obj.dropoff;obj.tick(.1)
	for enemy in world.enemies():enemy.queue_free()
	await get_tree().process_frame
	p.global_position=pos+Vector2(120,120);obj.tick(duration+.1)
	var b:bool=obj.stage==2 and obj.state.escort_check_ready and obj.state.escort_cargo_ready and is_instance_valid(obj.state.jeep)
	# Controlled arrival fixture: no change to vehicle route/physics.
	var jeep:Node2D=obj.state.jeep
	p.global_position=jeep.global_position
	obj._begin_escort_unload()
	obj.tick(8.1)
	var pending:bool=obj.state.unloading and obj.state.unload_progress==1.0 and not obj.done
	world._open_field_terminal(p)
	for v in panel.puzzle.target:
		panel.cursor=int(v);panel.command("confirm")
	obj.tick(.1)
	var c:bool=pending and obj.done and obj.state.escort_terminal_received and not panel.visible and not p.input_locked
	print("ESCORT_TERMINAL open_resume=",a," automatic_paper_and_cargo=",b," arrival_fixture_unload_and_receipt=",c)
	obj.cleanup();obj=null;world.queue_free();await get_tree().process_frame
	get_tree().quit(0 if a and b and c else 1)
