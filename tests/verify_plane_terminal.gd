extends Node
## Three targeted scenarios on the actual fictional archive mission.
const SCENE:=preload("res://world/missions/mission_world.tscn")
func _ready()->void:_run.call_deferred()
func _run()->void:
	var world:=SCENE.instantiate() as MissionWorld
	world.mission_seed=22;world.difficulty_index=4
	add_child(world);await get_tree().process_frame;await get_tree().process_frame
	world.set_process(false);world._end_intro();world.phase="station"
	var obj:MissionObjective
	for task in world.objectives:
		if task.mode=="blackbox_hack":obj=task;break
	if obj==null:
		print("PLANE_TERMINAL no mission");get_tree().quit(1);return
	var p:=world._get_local_player()
	p.global_position=obj.zone;world._tick_station(0.0)
	var early:=not world._open_field_terminal(p)
	for point in obj.state.plane_record_points:
		p.global_position=point;obj.tick(float(obj.route[1][3])/2.0+.1)
	p.global_position=obj.cargo[0].box.global_position;obj.tick(.1)
	p.global_position=obj.dropoff;obj.tick(.1)
	p.global_position=obj.zone
	obj.tick(2.0)
	var idle:bool=obj.state.progress==0.0 and not obj.state.reading
	var opened:=world._open_field_terminal(p)
	var panel:Control=world._field_terminal
	var a:bool=early and idle and opened and panel.puzzle.kind=="sort" and p.input_locked
	# Wrong solution and leaving keep the current order; select and swap
	# through the actual terminal UI callbacks.
	panel.command("confirm")
	var wrong:bool=panel.visible and not obj.state.plane_terminal_started
	var target:Array=panel.puzzle.target
	var values:Array=panel.puzzle.values
	for i in values.size():
		var j:=values.find(target[i])
		panel._choose_sort_tile(i);panel._choose_sort_tile(j)
	var retained:Array=panel.puzzle.values.duplicate()
	world._close_field_terminal();world._open_field_terminal(p)
	var resumed:bool=panel.puzzle.values==retained
	panel.command("confirm")
	var b:bool=wrong and resumed and not panel.visible and not p.input_locked and obj.state.plane_terminal_started
	# The original processing time advances away from the screen, but the
	# document isn't obtainable until the separate fictional verification.
	p.global_position=obj.zone+Vector2(120,120)
	obj.tick(20.0)
	var working:bool=obj.state.progress>0.0 and obj.state.progress<1.0 and obj.state.reading
	obj.tick(45.1)
	var waiting:bool=obj.state.plane_terminal_read_complete and not obj.state.data_retrieved and obj.cargo.is_empty() and not obj.state.fog_active
	p.global_position=obj.zone
	world._open_field_terminal(p)
	for v in panel.puzzle.target:
		panel.cursor=int(v);panel.command("confirm")
	obj.tick(.1)
	var ready:bool=obj.state.data_retrieved and obj.cargo.size()==1
	if ready:
		p.global_position=obj.cargo[0].box.global_position;obj.tick(.1)
		p.global_position=obj.dropoff;obj.tick(.1)
	var c:bool=working and waiting and ready and obj.done and not panel.visible and not p.input_locked
	print("PLANE_TERMINAL opens_after_preparation=",a," wrong_exit_resume=",b," process_verify_deliver=",c)
	obj.cleanup();obj=null;world.queue_free();await get_tree().process_frame
	get_tree().quit(0 if a and b and c else 1)
