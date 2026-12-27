extends Node
## Three targeted terminal scenarios; existing survivor animation/path unchanged.
const SCENE:=preload("res://world/missions/mission_world.tscn")
func _ready()->void:_run.call_deferred()
func _run()->void:
	var seed_value:=-1
	for seed in [777,3,4242,1,5,42]:
		for st in MissionGenerator.generate(seed,2).get("stations",[]):
			if str(st.get("objective",{}).get("mode",""))=="rescue":seed_value=seed;break
		if seed_value>=0:break
	var world:=SCENE.instantiate() as MissionWorld
	world.mission_seed=seed_value;world.difficulty_index=2
	add_child(world);await get_tree().process_frame;await get_tree().process_frame
	world.set_process(false);world._end_intro();world.phase="station"
	var obj:MissionObjective
	for task in world.objectives:
		if task.mode=="rescue":obj=task;break
	if obj==null:
		print("RESCUE_TERMINAL no objective");get_tree().quit(1);return
	var p:=world._get_local_player()
	p.global_position=obj.zone;world._tick_station(0.0)
	p.global_position=obj.checkpoint;obj.tick(2.0)
	var gate:=obj.stage==0 and obj.stage_time==0.0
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
	for enemy in world.enemies():enemy.queue_free()
	await get_tree().process_frame
	p.global_position+=Vector2(120,120);obj.tick(28.1)
	p.global_position=obj.checkpoint;obj.tick(.1)
	p.global_position=obj.zone;obj.tick(2.1)
	var b:bool=obj.stage==2 and obj.state.cage_opened and obj.state.prisoners.size()==int(obj.params.count)
	# Controlled arrival, not a new navigation test: actual E claims and
	# original extraction condition, then the new paper receipt.
	for item in obj.state.prisoners:
		p.global_position=item.node.global_position
		world._claim_nearest_rescue(p)
		item.node.global_position=world.extract_pos
	p.global_position=world.extract_pos;obj.tick(.1)
	var pending:bool=obj.state.rescue_receipt_pending and not obj.done and int(obj.state.rescued)>0
	world._open_field_terminal(p)
	for v in panel.puzzle.target:
		panel.cursor=int(v);panel.command("confirm")
	obj.tick(.1)
	var c:bool=pending and obj.done and obj.state.rescue_terminal_received and not panel.visible and not p.input_locked
	print("RESCUE_TERMINAL enter_resume=",a," automatic_and_release=",b," arrival_fixture_and_receipt=",c)
	obj.cleanup();obj=null;world.queue_free();await get_tree().process_frame
	get_tree().quit(0 if a and b and c else 1)
