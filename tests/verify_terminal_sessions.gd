extends Node
## A real generated civilian archive, with no network peers.
const WORLD:=preload("res://world/missions/mission_world.tscn")
func _ready()->void:_run.call_deferred()
func _run()->void:
	var seed_value:=-1
	for seed in range(1,100):
		if MissionGenerator.generate_summary(seed,4).stations.any(func(st):return st.objective.mode=="blackbox_hack"):
			seed_value=seed;break
	if seed_value<0:get_tree().quit(1);return
	var world:=WORLD.instantiate() as MissionWorld
	world.mission_seed=seed_value;world.difficulty_index=4
	add_child(world);await get_tree().process_frame;await get_tree().process_frame
	world.set_process(false);world.set_physics_process(false);world._end_intro();world.phase="station"
	var obj:MissionObjective
	for task in world.objectives:
		if task.mode=="blackbox_hack":obj=task;break
	if obj==null:get_tree().quit(1);return
	var p:=world._get_local_player();p.set_physics_process(false)
	p.global_position=obj.zone;world._tick_station(0.0)
	for point in obj.state.plane_record_points:
		p.global_position=point;obj.tick(float(obj.route[1][3])/2.0+.1)
	p.global_position=obj.cargo[0].box.global_position;obj.tick(.1)
	p.global_position=obj.dropoff;obj.tick(.1)
	p.global_position=obj.zone;obj.tick(2.0)
	if not world._open_field_terminal(p):get_tree().quit(1);return
	var panel:Control=world._field_terminal
	var target:Array=panel.puzzle.target
	var values:Array=panel.puzzle.values
	panel._choose_sort_tile(0);panel._choose_sort_tile(values.find(target[0]))
	var retained:Array=values.duplicate()
	panel.leave_requested.emit()
	var canceled:bool=not panel.visible and not p.input_locked and not obj.state.plane_terminal_started
	var reopened:=world._open_field_terminal(p)
	var a:bool=canceled and reopened and panel.puzzle.values==retained and p.input_locked
	for i in values.size():
		var j:=values.find(target[i])
		panel._choose_sort_tile(i);panel._choose_sort_tile(j)
	# Move immediately before the final GUI input, without a world tick.
	p.global_position=obj.zone+Vector2(80,0)
	panel.command("confirm")
	var rejected:bool=not obj.state.plane_terminal_started and not panel.visible and not p.input_locked and world._field_terminal_key==""
	p.global_position=obj.zone
	var reopened_solved:=world._open_field_terminal(p)
	var saved:bool=reopened_solved and panel.puzzle.values==target and bool(panel.puzzle.solved)
	if reopened_solved:panel.command("confirm")
	var b:bool=rejected and saved and obj.state.plane_terminal_started and not p.input_locked and not panel.visible
	print("TERMINAL_SESSIONS move_rejected=",rejected," solved_retained=",saved," accepted_after_return=",obj.state.plane_terminal_started)
	# Another valid actor already submitted this offer. The stale UI
	# must close even though the actor is alive, close and still locked.
	obj.tick(65.1)
	p.global_position=obj.zone
	var second_open:=world._open_field_terminal(p)
	var confirmed:=obj.confirm_field_terminal("plane_record")
	world._tick_field_terminal()
	var c:bool=second_open and confirmed and not panel.visible and not p.input_locked and world._field_terminal_key=="" and obj.state.plane_terminal_verified
	print("TERMINAL_SESSIONS partial=",a," distance_and_retry=",b," stale_offer=",c)
	get_tree().quit(0 if a and b and c else 1)
