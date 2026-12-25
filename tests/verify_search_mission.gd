extends Node
## Real generated document hunt. Discovery, visibility, map markers,
## pickup/drop/delivery and complete objective state are checked.
const SCENE:=preload("res://world/missions/mission_world.tscn")
var checks:=0
var failures:=0
func _ready()->void:
	_run.call_deferred()
func check(ok:bool,label:String)->void:
	checks+=1;print("SEARCH ","PASS " if ok else "FAIL ",label)
	if not ok:failures+=1
func _run()->void:
	var seed_value:=-1
	for seed in [777,3,4242,1,5,42,17,103,99]:
		var plan:=MissionGenerator.generate(seed,2)
		for st in plan.get("stations",[]):
			if str(st.get("objective",{}).get("mode",""))=="search":
				seed_value=seed;break
		if seed_value>=0:break
	check(seed_value>=0,"search generated")
	if seed_value<0:
		get_tree().quit(1);return
	print("SEARCH_SEED ",seed_value)
	var world:=SCENE.instantiate() as MissionWorld
	world.mission_seed=seed_value
	world.difficulty_index=2
	add_child(world)
	await get_tree().process_frame
	await get_tree().process_frame
	world.set_process(false);world._end_intro();world.phase="station"
	var obj:MissionObjective
	for task in world.objectives:
		if task.mode=="search":
			obj=task;break
	check(obj!=null and is_instance_valid(obj.station_prop),"real beacon station")
	if obj==null:
		get_tree().quit(1);return
	world._update_search_visuals()
	var art:=obj.station_prop.get_node("SearchBeaconVisual")
	check(art.art.texture.resource_path.ends_with("search_beacon.png"),"approved beacon art")
	var hidden:=true
	for box in obj._main_cargo_boxes:
		hidden=hidden and not box.visible
	check(hidden and not obj._main_cargo_boxes.is_empty(),"cache art not visible before task")
	for enemy in world.enemies():enemy.queue_free()
	await get_tree().process_frame
	var player:=world._get_local_player()
	player.global_position=obj.zone;world._tick_station(0.0)
	check(obj.state.get("started",false) and obj.stage==0 and obj.instruction().begins_with("1/3"),"stage 1 activates")
	player.global_position=obj.checkpoint;obj.tick(float(obj.route[0][3])+.1)
	check(obj.stage==1 and obj.instruction().begins_with("2/3"),"stage 2 clue acquired")
	player.global_position=obj.checkpoint;obj.tick(float(obj.route[1][3])+.1)
	check(obj.stage==2 and obj.cargo.size()==int(obj.params.count) and obj.state.found==0,"stage 3 real undiscovered game items")
	var boxes:=obj.cargo.duplicate()
	var hidden_marker:=true
	for ring in world._collect_objective_rings():
		for item in boxes:
			if Vector2(ring.x,ring.y).distance_to(item.box.global_position)<.01:hidden_marker=false
	check(hidden_marker and Vector2(world._objective_map_data(obj.index,obj).pos).distance_to(obj.dropoff)<.01,"no undiscovered item markers or exact map pin")
	var item:Dictionary=boxes[0]
	var pos:Vector2=item.box.global_position
	player.global_position=pos+(obj.zone-pos).normalized()*100.0
	obj.tick(.1)
	world._update_search_visuals()
	check(item.get("revealed",false) and item.box.visible and not player.carrying_cargo and obj.state.found==1,"real discovery before pickup")
	var visible_marker:=false
	for ring in world._collect_objective_rings():
		if Vector2(ring.x,ring.y).distance_to(pos)<.01 and is_equal_approx(ring.z,32.0):visible_marker=true
	check(visible_marker and Vector2(world._objective_map_data(obj.index,obj).pos).distance_to(pos)<.01,"found cache marker appears")
	check(absf(art.progress-(.25/float(obj.params.count)))<.001,"beacon tracks found progress")
	player.global_position=pos;obj.tick(.1)
	check(player.carrying_cargo and player.cargo_texture.resource_path.ends_with("search_cache.svg") and not item.box.visible,"actual pickup")
	obj.put_down(player);check(not player.carrying_cargo and item.box.visible,"drop retains discovery")
	player.global_position=pos+Vector2(0,70);obj.tick(.1)
	player.global_position=item.box.global_position;obj.tick(.1)
	check(player.carrying_cargo and obj.state.found==1,"recovery never duplicates discovery credit")
	player.global_position=obj.dropoff;obj.tick(.1)
	check(obj.state.delivered==1 and obj.state.found==1 and not player.carrying_cargo,"first real delivery")
	for i in range(1,boxes.size()):
		var entry:Dictionary=boxes[i]
		player.global_position=entry.box.global_position;obj.tick(.1)
		obj.tick(.1)
		check(player.carrying_cargo and entry.get("revealed",false),"cache %d discovered and carried"%(i+1))
		player.global_position=obj.dropoff;obj.tick(.1)
		check(not player.carrying_cargo,"cache %d accepted"%(i+1))
	world._update_search_visuals()
	check(obj.done and not obj.failed and obj.state.found==boxes.size() and obj.state.delivered==boxes.size() and obj.progress_ratio()==1.0,"all actual game collectibles delivered")
	print("SEARCH_RESULT checks=",checks," failures=",failures," seed=",seed_value," found=",obj.state.found," delivered=",obj.state.delivered)
	obj.cleanup()
	boxes.clear()
	item={}
	obj=null
	world.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame
	get_tree().quit(1 if failures else 0)
