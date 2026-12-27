extends Node
## Three fictional archive scenarios; no real communications equipment.
const SCENE:=preload("res://world/missions/mission_world.tscn")
func _ready()->void:_run.call_deferred()
func _run()->void:
	var world:=SCENE.instantiate() as MissionWorld
	world.mission_seed=13;world.difficulty_index=4
	add_child(world);await get_tree().process_frame;await get_tree().process_frame
	world.set_process(false);world._end_intro();world.phase="station"
	var obj:MissionObjective
	for task in world.objectives:
		if task.mode=="upload":obj=task;break
	if obj==null:
		print("UPLOAD_TERMINAL no objective");get_tree().quit(1);return
	var p:=world._get_local_player()
	p.global_position=obj.zone;world._tick_station(0.0)
	var pos:Vector2=obj.state.upload_record_pos
	p.global_position=pos;obj.tick(3.0)
	var gate:bool=obj.state.upload_record_time==0.0
	var opened:=world._open_field_terminal(p)
	var panel:Control=world._field_terminal
	var target:Array=panel.puzzle.target
	panel.command("confirm")
	var wrong:bool=panel.visible and not bool(panel.puzzle.solved)
	panel.cursor=0
	while int(panel.puzzle.values[0])!=int(target[0]):panel.command("up")
	world._close_field_terminal();world._open_field_terminal(p)
	var saved:bool=panel.puzzle.values[0]==target[0]
	for i in [1,2]:
		panel.cursor=i
		while int(panel.puzzle.values[i])!=int(target[i]):panel.command("up")
	panel.command("confirm")
	var a:bool=gate and opened and wrong and saved and not p.input_locked
	p.global_position=obj.cargo[0].box.global_position;obj.tick(.1)
	p.global_position=obj.dropoff;obj.tick(.1)
	p.global_position=pos+Vector2(120,120);obj.tick(18.1)
	var b:bool=obj.stage==2 and obj.state.upload_record_ready and obj.state.upload_cargo_ready
	for enemy in world.enemies():enemy.queue_free()
	await get_tree().process_frame
	p.global_position=obj.zone
	for i in 3:
		obj.tick(12.0);obj.tick(1.3)
	var pending:bool=obj.state.packets==3 and not obj.done
	world._open_field_terminal(p)
	var timing:bool=panel.puzzle.kind=="timing"
	panel.command("left");panel.command("confirm")
	var rejected:bool=panel.puzzle.values[0]==-1
	for i in panel.puzzle.target.size():
		while panel._timing_position>.001:panel.command("left")
		for n in int(panel.puzzle.target[i]+1)*4:panel.command("right")
		panel.command("confirm")
	obj.tick(.1)
	var c:bool=pending and timing and rejected and obj.done and not panel.visible and not p.input_locked
	print("UPLOAD_TERMINAL entry_resume=",a," automatic_note_and_cargo=",b," transfer_and_fictional_stamp=",c)
	obj.cleanup();obj=null;world.queue_free();await get_tree().process_frame
	get_tree().quit(0 if a and b and c else 1)
