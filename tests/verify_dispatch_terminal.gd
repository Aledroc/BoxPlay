extends Node
## Three fictional paper-only scenarios. No final-device activity.
const SCENE:=preload("res://world/missions/mission_world.tscn")
func _ready()->void:_run.call_deferred()
func _run()->void:
	var world:=SCENE.instantiate() as MissionWorld
	world.mission_seed=3;world.difficulty_index=2
	add_child(world);await get_tree().process_frame;await get_tree().process_frame
	world.set_process(false);world._end_intro();world.phase="station"
	var obj:MissionObjective
	for task in world.objectives:
		if task.mode=="deliver":obj=task;break
	if obj==null:
		print("DISPATCH_TERMINAL no objective");get_tree().quit(1);return
	var p:=world._get_local_player()
	p.global_position=obj.zone;world._tick_station(0.0)
	var points:Array=obj.state.dispatch_points
	p.global_position=points[0];obj.tick(2.0)
	var gate:bool=obj.state.dispatch_count==0
	p.global_position=obj.state.dispatch_base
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
		p.global_position=points[i];obj.tick(.1)
	p.global_position=obj.state.dispatch_base;obj.tick(2.0)
	var b:bool=obj.stage==0 and obj.state.dispatch_count==3 and obj.state.dispatch_hold==0.0
	world._open_field_terminal(p)
	for v in panel.puzzle.target:panel.cursor=int(v);panel.command("confirm")
	p.global_position+=Vector2(120,120);obj.tick(6.1)
	var c:bool=obj.stage==1 and obj.state.dispatch_verified and not obj.done and not panel.visible and not p.input_locked
	print("DISPATCH_TERMINAL entry_resume=",a," collect_then_gate=",b," verify_and_process=",c)
	obj.cleanup();obj=null;world.queue_free();await get_tree().process_frame
	get_tree().quit(0 if a and b and c else 1)
