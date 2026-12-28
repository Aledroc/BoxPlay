extends Node
const INSPECT:=preload("res://tests/inspect_puzzle_driver.gd")
## Three targeted fictional stock record scenarios.
const SCENE:=preload("res://world/missions/mission_world.tscn")
func _ready()->void:_run.call_deferred()
func _run()->void:
	var world:=SCENE.instantiate() as MissionWorld
	world.mission_seed=1;world.difficulty_index=2
	add_child(world);await get_tree().process_frame;await get_tree().process_frame
	world.set_process(false);world._end_intro();world.phase="station"
	var obj:MissionObjective
	for task in world.objectives:
		if task.mode=="destroy":obj=task;break
	if obj==null:
		print("WAREHOUSE_TERMINAL no objective");get_tree().quit(1);return
	var p:=world._get_local_player()
	p.global_position=obj.zone;world._tick_station(0.0)
	var points:Array=obj.state.inventory_points
	p.global_position=points[0];obj.tick(5.1)
	var gate:bool=obj.state.inventory_confirmed==0
	p.global_position=obj.zone
	var opened:=world._open_field_terminal(p)
	var panel:Control=world._field_terminal
	var target:Array=panel.puzzle.target
	var packing:bool=panel.puzzle.kind=="pack"
	if not packing:get_tree().quit(1);return
	panel.command("confirm")
	var wrong:bool=panel.visible and not bool(obj.state.warehouse_terminal_started)
	panel._pack_select(0);panel._pack_assign(int(target[0]))
	var retained:Array=panel.puzzle.values.duplicate()
	world._close_field_terminal();world._open_field_terminal(p)
	var saved:bool=panel.puzzle.values==retained
	for i in range(1,target.size()):panel._pack_select(i);panel._pack_assign(int(target[i]))
	panel.command("confirm")
	var a:bool=gate and opened and wrong and saved and not p.input_locked
	for i in [2,0,1]:
		p.global_position=points[i];obj.tick(5.1)
	var inspected:bool=obj.state.inventory_confirmed==3 and obj.stage==0
	p.global_position=obj.cargo[0].box.global_position;obj.tick(.1)
	p.global_position=obj.dropoff;obj.tick(.1);obj.tick(.1)
	var b:bool=inspected and obj.stage==2 and obj.cargo.is_empty()
	p.global_position=obj.zone;obj.tick(2.0)
	var wait_gate:=obj.stage==2 and obj.stage_time==0.0
	world._open_field_terminal(p)
	var inspected_final:bool=INSPECT.partial(panel) and INSPECT.solve(panel)
	p.global_position+=Vector2(120,120);obj.tick(18.1)
	var c:bool=inspected_final and wait_gate and obj.stage==3 and not obj.done and not panel.visible and not p.input_locked
	print("WAREHOUSE_TERMINAL entry_resume=",a," inspect_and_deliver=",b," verify_and_process=",c)
	obj.cleanup();obj=null;world.queue_free();await get_tree().process_frame
	get_tree().quit(0 if a and b and c else 1)
