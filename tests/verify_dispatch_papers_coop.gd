extends Node
## Only fictional camp receipts and desk confirmation before existing final task.
const SCENE:=preload("res://world/missions/mission_world.tscn")
var checks:=0
var failures:=0
func _ready()->void:_run.call_deferred()
func check(ok:bool,label:String)->void:
	checks+=1;print("DISPATCH ","PASS " if ok else "FAIL ",label)
	if not ok:failures+=1
func _run()->void:
	var seed_value:=-1
	for seed in [1,2,3,7,9,13,22,31,55,404,9876,777,4242]:
		var plan:=MissionGenerator.generate(seed,2)
		for st in plan.get("stations",[]):
			if str(st.get("objective",{}).get("mode",""))=="deliver":seed_value=seed;break
		if seed_value>=0:break
	check(seed_value>=0,"generated real dispatch preparation")
	if seed_value<0:get_tree().quit(1);return
	print("DISPATCH_SEED ",seed_value)
	var world:=SCENE.instantiate() as MissionWorld
	world.mission_seed=seed_value;world.difficulty_index=2
	world.field_terminals_enabled=false # prior interaction path retained for deferred multiplayer
	add_child(world);await get_tree().process_frame;await get_tree().process_frame
	world.set_process(false);world._end_intro();world.phase="station"
	var obj:MissionObjective
	for task in world.objectives:
		if task.mode=="deliver":obj=task;break
	check(obj!=null and is_instance_valid(obj.station_prop),"actual fictional preparation")
	if obj==null:get_tree().quit(1);return
	var desk:Sprite2D=obj.state.dispatch_desk;var papers:Array=obj.state.dispatch_papers;var points:Array=obj.state.dispatch_points
	check(desk.texture.resource_path.ends_with("dispatch_desk_0.svg") and desk.has_node("DispatchDeskVisual") and papers.size()==3,"native desk and three papers")
	var min_dist:=10000.0
	for i in 3:
		for j in range(i+1,3):min_dist=minf(min_dist,Vector2(points[i]).distance_to(points[j]))
	check(min_dist>60.0,"three separate accessible game markers")
	var player:=world._get_local_player();player.global_position=obj.zone;world._tick_station(0.0)
	check(obj.state.get("started",false) and obj.stage==0,"actual quest starts")
	var peer:=world._spawn_player_for_slot(2)
	peer.set_physics_process(false)
	player.global_position=points[2]
	peer.global_position=points[0]
	obj.tick(.1)
	check(obj.state.dispatch_found==[true,false,true] and obj.state.dispatch_count==2,"two local actors independently collect two receipts")
	check(not papers[2].visible and not papers[0].visible and desk.texture.resource_path.ends_with("dispatch_desk_2.svg"),"both receipts disappear and desk updates")
	obj.tick(.1)
	check(obj.state.dispatch_count==2,"no duplicate receipt credit")
	world.players.erase(peer);peer.queue_free()
	await get_tree().process_frame
	player.global_position=points[1]
	obj.tick(.1)
	check(obj.state.dispatch_count==3 and not papers[1].visible and desk.texture.resource_path.ends_with("dispatch_desk_3.svg"),"remaining actor collects last receipt")
	check(world._objective_map_data(obj.index,obj).pos.is_equal_approx(obj.state.dispatch_base),"map points to desk when all receipts collected")
	player.global_position=obj.state.dispatch_base;obj.tick(3.0)
	player.global_position+=Vector2(120,120);obj.tick(4.0)
	check(is_equal_approx(float(obj.state.dispatch_hold),3.0),"verification pauses without operative")
	player.global_position=obj.state.dispatch_base;obj.tick(3.1)
	check(obj.stage==1 and obj.state.dispatch_verified and not obj.done,"verified paperwork reaches old final stage, stop before its actions")
	print("DISPATCH_RESULT checks=",checks," failures=",failures," seed=",seed_value)
	obj.cleanup();obj=null;world.queue_free();await get_tree().process_frame;await get_tree().process_frame
	get_tree().quit(1 if failures else 0)
