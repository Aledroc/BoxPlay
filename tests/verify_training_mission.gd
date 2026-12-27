extends Node
## Test only abstract symbol boards and fictional quest pickup; no device actions.
const SCENE:=preload("res://world/missions/mission_world.tscn")
var checks:=0
var failures:=0
func _ready()->void:_run.call_deferred()
func check(ok:bool,label:String)->void:
	checks+=1;print("TRAINING ","PASS " if ok else "FAIL ",label)
	if not ok:failures+=1
func _run()->void:
	var seed_value:=-1
	for seed in [1,2,3,7,9,13,22,31,55,404,9876,777,4242]:
		var plan:=MissionGenerator.generate(seed,2)
		for st in plan.get("stations",[]):
			if str(st.get("objective",{}).get("mode",""))=="defuse":seed_value=seed;break
		if seed_value>=0:break
	check(seed_value>=0,"generated real training quest")
	if seed_value<0:get_tree().quit(1);return
	print("TRAINING_SEED ",seed_value)
	var world:=SCENE.instantiate() as MissionWorld
	world.mission_seed=seed_value;world.difficulty_index=2
	world.field_terminals_enabled=false # legacy interaction path retained for deferred multiplayer
	add_child(world);await get_tree().process_frame;await get_tree().process_frame
	world.set_process(false);world._end_intro();world.phase="station"
	var obj:MissionObjective
	for task in world.objectives:
		if task.mode=="defuse":obj=task;break
	check(obj!=null and is_instance_valid(obj.station_prop),"actual training station")
	if obj==null:get_tree().quit(1);return
	# Isolate fictional puzzle from unrelated pre-existing game objects.
	# Only the final already-existing virtual completion count is exercised.
	var legacy:Array=obj.state.get("mines",[])
	for n in legacy:
		if is_instance_valid(n):n.queue_free()
	await get_tree().process_frame
	var player:=world._get_local_player()
	player.global_position=obj.zone;world._tick_station(0.0)
	check(obj.state.get("started",false) and obj.stage==0 and obj.cargo.size()==1,"actual card stage")
	player.global_position=obj.cargo[0].box.global_position;obj.tick(.1)
	check(player.carrying_cargo and player.cargo_texture.resource_path.ends_with("scanner.svg"),"actual fictional card pickup")
	player.global_position=obj.dropoff;obj.tick(.1)
	check(obj.stage==1 and not player.carrying_cargo,"card delivered and first board active")
	for stage in [1,2]:
		var points:Array=obj.state.training_points
		var board:Sprite2D=obj.checkpoint_prop
		check(points.size()==3 and board.texture.resource_path.ends_with("training_board_0.svg") and board.has_node("TrainingBoardVisual"),"board %d has imported artwork and animation" % stage)
		player.global_position=points[0]+Vector2(120,120);obj.tick(3.0)
		check(float(obj.state.training_hold)==0.0,"no remote symbol progress")
		player.global_position=points[0];obj.tick(2.5)
		player.global_position=points[0]+Vector2(120,120);obj.tick(4.0)
		check(is_equal_approx(float(obj.state.training_hold),2.5),"partial symbol retained on exit")
		for j in 3:
			check(world._objective_map_data(obj.index,obj).pos.is_equal_approx(points[j]),"actual board %d symbol %d map pin" % [stage,j])
			player.global_position=points[j];obj.tick(6.1)
			check(board.texture.resource_path.ends_with("training_board_%d.svg" % (j+1)),"board %d symbol %d confirmed texture" % [stage,j])
		check(obj.stage==stage+1,"board advances actual quest stage")
	check(obj.stage==3 and not obj.done and obj.state.training_boards.size()==2,"both boards complete before existing finish")
	obj.tick(.1)
	check(obj.done and not obj.failed and obj.progress_ratio()==1.0,"controlled virtual final condition completes")
	print("TRAINING_RESULT checks=",checks," failures=",failures," seed=",seed_value)
	obj.cleanup();obj=null;world.queue_free();await get_tree().process_frame;await get_tree().process_frame
	get_tree().quit(1 if failures else 0)
