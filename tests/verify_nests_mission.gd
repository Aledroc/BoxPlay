extends Node
## Verify fictional trail and scene variants, with a controlled virtual ending.
const SCENE:=preload("res://world/missions/mission_world.tscn")
var checks:=0
var failures:=0
func _ready()->void:_run.call_deferred()
func check(ok:bool,label:String)->void:
	checks+=1;print("NESTS ","PASS " if ok else "FAIL ",label)
	if not ok:failures+=1
func _run()->void:
	var seed_value:=-1
	for seed in [2,3,7,9,13,22,31,55,404,9876,777,4242]:
		var plan:=MissionGenerator.generate(seed,4)
		for st in plan.get("stations",[]):
			if str(st.get("objective",{}).get("mode",""))=="nests":seed_value=seed;break
		if seed_value>=0:break
	check(seed_value>=0,"generated real nest objective")
	if seed_value<0:get_tree().quit(1);return
	print("NESTS_SEED ",seed_value)
	var world:=SCENE.instantiate() as MissionWorld
	world.mission_seed=seed_value;world.difficulty_index=4;world.field_terminals_enabled=false
	add_child(world);await get_tree().process_frame;await get_tree().process_frame
	world.set_process(false);world._end_intro();world.phase="station"
	var obj:MissionObjective
	for task in world.objectives:
		if task.mode=="nests":obj=task;break
	check(obj!=null and is_instance_valid(obj.station_prop),"actual objective analyzer")
	if obj==null:get_tree().quit(1);return
	var nodes:Array=obj.state.nests
	var paths:Dictionary={}
	for nest in nodes:
		var art:Node=nest.node.get_node("NestSceneVisual")
		paths[art.art.texture.resource_path]=true
	check(nodes.size()>=3 and paths.size()==3,"three distinct imported artwork variants")
	var visual:Node=nodes[0].node.get_node("NestSceneVisual")
	var before:Vector2=visual.art.scale
	for i in 12:visual._process(.05)
	check(before.distance_to(visual.art.scale)>.001,"native art breathing moves")
	var player:=world._get_local_player()
	player.global_position=obj.zone;world._tick_station(0.0)
	var points:Array=obj.state.trace_points
	var traces:Array=obj.state.trace_props
	check(obj.state.get("started",false) and obj.stage==0 and points.size()==3,"actual three trace trail")
	check(points[0].distance_to(points[1])>60 and points[1].distance_to(points[2])>60 and points[2].distance_to(points[0])>60,"distinct path markers")
	var ring_total:=0
	for r in world._collect_objective_rings():
		for p in points:
			if Vector2(r.x,r.y).distance_to(p)<.01 and is_equal_approx(r.z,34.0):ring_total+=1
	check(ring_total==3,"all three outstanding traces show native ground markers")
	var peer:=world._spawn_player_for_slot(2)
	peer.set_physics_process(false)
	player.global_position=points[2]
	peer.global_position=points[0]
	obj.tick(.1)
	check(obj.state.traces==2 and obj.state.trace_confirmed==[true,false,true],"two actual local operatives confirm separate traces in arbitrary order")
	check(traces[2].texture.resource_path.ends_with("spore_trace_checked.svg") and traces[0].texture.resource_path.ends_with("spore_trace_checked.svg"),"both actual trace visuals acknowledge")
	check(traces[2].self_modulate.g>1.0,"confirmation animation starts on real trace art")
	obj.tick(.1)
	check(obj.state.traces==2,"standing still cannot duplicate confirmation")
	world.players.erase(peer);peer.queue_free()
	await get_tree().process_frame
	check(world._objective_map_data(obj.index,obj).pos.is_equal_approx(points[1]),"remaining map marker is the actual unfinished trace")
	var remaining:=0
	for r in world._collect_objective_rings():
		for p in points:
			if Vector2(r.x,r.y).distance_to(p)<.01 and is_equal_approx(r.z,34.0):remaining+=1
	check(remaining==1,"only the unfinished ground marker remains")
	player.global_position=points[1];obj.tick(.1)
	check(obj.state.traces==3 and traces[1].texture.resource_path.ends_with("spore_trace_checked.svg"),"remaining actor completes last trace without repeating cleared ones")
	check(obj.stage==1 and obj.cargo.size()==1,"trail opens sample stage")
	player.global_position=obj.cargo[0].box.global_position;obj.tick(.1)
	check(player.carrying_cargo and player.cargo_texture.resource_path.ends_with("sample.svg"),"actual fictional sample pickup")
	player.global_position=obj.dropoff;obj.tick(.1)
	check(obj.stage==2 and not player.carrying_cargo,"sample delivered")
	for enemy in world.enemies():enemy.queue_free()
	await get_tree().process_frame
	player.global_position=obj.checkpoint;obj.tick(float(obj.route[2][3])+.1)
	check(obj.stage==3,"analysis reaches existing final virtual task")
	var rings:=world._collect_objective_rings()
	var ring_count:=0;var bad_trace:=false
	for r in rings:
		for nest in nodes:
			if Vector2(r.x,r.y).distance_to(nest.pos)<.01 and is_equal_approx(r.z,22.0):ring_count+=1
		for p in points:
			if Vector2(r.x,r.y).distance_to(p)<.01 and is_equal_approx(r.z,22.0):bad_trace=true
	check(ring_count==nodes.size() and not bad_trace,"only remaining nest objects highlighted, not collected traces")
	# Controlled fictional state only: no shooting, damage or strike calls.
	for nest in nodes:
		nest.destroyed=true
		nest.node.queue_free()
	await get_tree().process_frame
	obj.tick(.1)
	check(obj.done and not obj.failed and obj.progress_ratio()==1.0,"controlled final virtual state completes")
	print("NESTS_RESULT checks=",checks," failures=",failures," seed=",seed_value)
	obj.cleanup();obj=null;world.queue_free();await get_tree().process_frame;await get_tree().process_frame
	get_tree().quit(1 if failures else 0)
