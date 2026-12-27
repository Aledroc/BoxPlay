extends Node
## Only fictional camp readiness preparation, no final-device actions.
const SCENE:=preload("res://world/missions/mission_world.tscn")
var checks:=0
var failures:=0
func _ready()->void:_run.call_deferred()
func check(ok:bool,label:String)->void:
	checks+=1;print("SUPPORT ","PASS " if ok else "FAIL ",label)
	if not ok:failures+=1
func _run()->void:
	var seed_value:=-1
	for seed in [1,2,3,7,9,13,22,31,55,404,9876,777,4242]:
		var plan:=MissionGenerator.generate(seed,4)
		for st in plan.get("stations",[]):
			if str(st.get("objective",{}).get("mode",""))=="artillery_battery":seed_value=seed;break
		if seed_value>=0:break
	check(seed_value>=0,"generated real camp readiness quest")
	if seed_value<0:get_tree().quit(1);return
	print("SUPPORT_SEED ",seed_value)
	var world:=SCENE.instantiate() as MissionWorld
	world.mission_seed=seed_value;world.difficulty_index=4;world.field_terminals_enabled=false
	add_child(world);await get_tree().process_frame;await get_tree().process_frame
	world.set_process(false);world._end_intro();world.phase="station"
	var obj:MissionObjective
	for task in world.objectives:
		if task.mode=="artillery_battery":obj=task;break
	check(obj!=null and is_instance_valid(obj.station_prop),"actual fictional preparation")
	if obj==null:get_tree().quit(1);return
	var points:Array=obj.state.support_points;var posts:Array=obj.state.support_posts;var board:Sprite2D=obj.state.support_board
	check(points.size()==2 and Vector2(points[0]).distance_to(points[1])>88 and posts.size()==2,"separate actual readiness markers")
	check(board.texture.resource_path.ends_with("support_board_0.svg") and posts[0].texture.resource_path.ends_with("support_lantern_idle.svg"),"native artwork")
	var visual:Node=posts[0].get_node("SupportReadinessVisual");var previous:float=visual.phase;visual._process(.5)
	check(visual.phase!=previous,"purely decorative light animation")
	var p:=world._get_local_player();p.global_position=obj.zone;world._tick_station(0.0)
	check(obj.state.get("started",false) and obj.stage==0,"actual preparation activated")
	var peer:=world._spawn_player_for_slot(2)
	peer.set_physics_process(false)
	p.global_position=points[1];peer.global_position=points[0];obj.tick(3.0)
	check(obj.state.support_times==[3.0,3.0],"two local actors independently progress both decorative markers")
	peer.global_position=points[1];obj.tick(2.0)
	check(obj.state.support_times==[3.0,5.0],"two actors at one marker cannot double timer")
	world.players.erase(peer);peer.queue_free()
	await get_tree().process_frame
	p.global_position=obj.zone;obj.tick(2.0)
	check(obj.state.support_times==[3.0,5.0],"both partial states persist")
	p.global_position=points[1];obj.tick(3.1)
	check(obj.state.support_acked==[false,true] and posts[1].texture.resource_path.ends_with("support_lantern_checked.svg") and board.texture.resource_path.ends_with("support_board_1.svg"),"second marker confirmed first, visible state")
	check(world._objective_map_data(obj.index,obj).pos.is_equal_approx(points[0]),"map points to remaining marker")
	p.global_position=points[0];obj.tick(5.1)
	check(obj.state.support_acked==[true,true] and posts[0].texture.resource_path.ends_with("support_lantern_checked.svg"),"remaining actor completes other marker")
	check(obj.state.support_count==2 and board.texture.resource_path.ends_with("support_board_2.svg"),"both artistic statuses on common board")
	check(world._objective_map_data(obj.index,obj).pos.is_equal_approx(obj.state.support_base),"map points to common journal")
	p.global_position=obj.state.support_base;obj.tick(3.0)
	p.global_position+=Vector2(120,120);obj.tick(4.0)
	check(is_equal_approx(float(obj.state.support_hold),3.0) and is_equal_approx(obj.stage_time,19.0),"journal pauses without losing progress")
	p.global_position=obj.state.support_base;obj.tick(3.1)
	check(obj.stage==1 and obj.state.support_verified and not obj.done,"verified journal reaches untouched final; stop before its actions")
	print("SUPPORT_RESULT checks=",checks," failures=",failures," seed=",seed_value)
	obj.cleanup();obj=null;world.queue_free();await get_tree().process_frame;await get_tree().process_frame
	get_tree().quit(1 if failures else 0)
