extends Node
## Three targeted scenarios on the actual fictional flag post.
const SCENE:=preload("res://world/missions/mission_world.tscn")
func _ready()->void:_run.call_deferred()
func _run()->void:
	var world:=SCENE.instantiate() as MissionWorld
	world.mission_seed=777;world.difficulty_index=2
	add_child(world);await get_tree().process_frame;await get_tree().process_frame
	world.set_process(false);world._end_intro();world.phase="station"
	var obj:MissionObjective
	for task in world.objectives:
		if task.mode=="flag":obj=task;break
	if obj==null:
		print("CAPTURE_TERMINAL no objective");get_tree().quit(1);return
	var p:=world._get_local_player()
	p.global_position=obj.zone;world._tick_station(0.0)
	var site:Vector2=obj.state.capture_site
	p.global_position=obj.cargo[0].box.global_position;obj.tick(.1)
	p.global_position=obj.zone;obj.tick(.1)
	p.global_position=site;obj.tick(2.0)
	var no_pass:bool=obj.state.capture_delivered and obj.state.capture_site_time==0.0 and obj.stage==0
	var opened:=world._open_field_terminal(p)
	var panel:Control=world._field_terminal
	var target:Array=panel.puzzle.target
	panel.cursor=(int(target[0])+1)%3;panel.command("confirm")
	var wrong:bool=panel.puzzle.values[0]==-1
	panel.cursor=int(target[0]);panel.command("confirm")
	world._close_field_terminal();world._open_field_terminal(p)
	var saved:bool=panel.puzzle.values[0]==target[0]
	for i in [1,2]:panel.cursor=int(target[i]);panel.command("confirm")
	var a:bool=no_pass and opened and wrong and saved and not panel.visible and not p.input_locked
	for enemy in world.enemies():enemy.queue_free()
	await get_tree().process_frame
	p.global_position=site+Vector2(120,120);obj.tick(17.1)
	var b:bool=obj.stage==2 and obj.state.capture_delivered and obj.state.capture_site_ready
	p.global_position=obj.zone
	obj.tick(2.0)
	var final_gate:bool=obj.state.progress==0.0 and not obj.state.raising
	world._open_field_terminal(p)
	var values:Array=panel.puzzle.values
	target=panel.puzzle.target
	var echo:bool=panel.puzzle.kind=="echo" and bool(panel.puzzle.preview)
	panel.command("confirm")
	panel._echo_press((int(target[0])+1)%4)
	var echo_wrong:bool=values[0]==-1
	panel._echo_press(int(target[0]))
	panel.command("confirm");panel.command("confirm")
	var echo_saved:bool=values[0]==target[0]
	for v in target.slice(1):panel._echo_press(int(v))
	for enemy in world.enemies():enemy.queue_free()
	await get_tree().process_frame
	obj.tick(2.0)
	var c:bool=echo and echo_wrong and echo_saved and final_gate and obj.state.capture_terminal_verified and obj.state.progress>0.0 and not panel.visible and not p.input_locked
	print("CAPTURE_TERMINAL ordinary_transport_and_resume=",a," automatic_prep=",b," registration_then_flag=",c)
	obj.cleanup();obj=null;world.queue_free();await get_tree().process_frame
	get_tree().quit(0 if a and b and c else 1)
