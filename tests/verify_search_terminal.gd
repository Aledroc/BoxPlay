extends Node
## Three end-to-end scenarios of ordinary fictional search documents.
const SCENE:=preload("res://world/missions/mission_world.tscn")
func _ready()->void:_run.call_deferred()

func _run()->void:
	var world:=SCENE.instantiate() as MissionWorld
	world.mission_seed=777;world.difficulty_index=2
	add_child(world);await get_tree().process_frame;await get_tree().process_frame
	world.set_process(false);world._end_intro();world.phase="station"
	var obj:MissionObjective
	for task in world.objectives:
		if task.mode=="search":obj=task;break
	if obj==null:
		print("SEARCH_TERMINAL no objective");get_tree().quit(1);return
	var p:=world._get_local_player()
	p.global_position=obj.zone;world._tick_station(0.0)
	p.global_position=obj.checkpoint;obj.tick(2.0)
	var wait_gate:=obj.stage==0 and obj.stage_time==0.0
	var opened:=world._open_field_terminal(p)
	var panel:Control=world._field_terminal
	var target:Array=panel.puzzle.target
	var values:Array=panel.puzzle.values
	var first:=values.find(-1)
	panel.cursor=(int(target[first])+1)%4;panel.command("confirm")
	var wrong:bool=values[first]==-1
	panel.cursor=int(target[first]);panel.command("confirm")
	world._close_field_terminal();world._open_field_terminal(p)
	var saved:bool=int(panel.puzzle.values[first])==int(target[first])
	for i in values.size():
		if int(values[i])<0:panel.cursor=int(target[i]);panel.command("confirm")
	var a:bool=wait_gate and opened and wrong and saved and not panel.visible and not p.input_locked
	p.global_position+=Vector2(100,100)
	obj.tick(18.1)
	p.global_position=obj.checkpoint
	var second_open:=world._open_field_terminal(p)
	target=panel.puzzle.target;values=panel.puzzle.values
	var grid:bool=panel.puzzle.kind=="grid"
	panel._grid_select((int(target[0])+1)%25);panel.command("confirm")
	var grid_wrong:bool=values[0]==-1
	for v in target:
		panel._grid_select(int(v));panel.command("confirm")
	p.global_position+=Vector2(100,100);obj.tick(18.1)
	var b:bool=second_open and grid and grid_wrong and obj.stage==2 and obj.cargo.size()==int(obj.params.count) and obj.state.found==0 and not p.input_locked
	var boxes:=obj.cargo.duplicate()
	for item in boxes:
		p.global_position=item.box.global_position;obj.tick(.1);obj.tick(.1)
		p.global_position=obj.dropoff;obj.tick(.1)
	var pending:bool=obj.cargo.is_empty() and not obj.done and int(obj.state.delivered)==int(obj.params.count)
	p.global_position=obj.zone
	world._open_field_terminal(p)
	var ledger:bool=panel.puzzle.kind=="ledger"
	for v in panel.puzzle.target:
		panel.cursor=int(v);panel.command("confirm")
	obj.tick(.1)
	var c:bool=pending and ledger and obj.done and not panel.visible and not p.input_locked
	print("SEARCH_TERMINAL entry_resume=",a," process_both=",b," collect_and_ledger=",c)
	obj.cleanup();obj=null;world.queue_free();await get_tree().process_frame
	get_tree().quit(0 if a and b and c else 1)
