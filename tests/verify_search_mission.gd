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
	world.field_terminals_enabled=false # prior interaction path retained for deferred multiplayer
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
	var guide:=world.search_guidance(obj,player)
	check(hidden_marker and guide.area and Vector2(world._objective_map_data(obj.index,obj).pos).distance_to(Vector2(guide.target))<.01 and guide.pins.size()==boxes.size(),"coarse sectors disclosed, no exact undiscovered item markers")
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
	check(player.carrying_cargo and MissionObjective.SEARCH_RECORD.is_find(player.cargo_texture.resource_path) and not item.box.visible,"actual pickup")
	obj.put_down(player);check(not player.carrying_cargo and item.box.visible,"drop retains discovery")
	player.global_position=pos+Vector2(0,70);obj.tick(.1)
	player.global_position=item.box.global_position;obj.tick(.1)
	check(player.carrying_cargo and obj.state.found==1,"recovery never duplicates discovery credit")
	# A second living game actor discovers and carries a separate document.
	# This is a local authority fixture, not a real LAN disconnect.
	check(boxes.size()>=2,"two independent document roles exist")
	if boxes.size()<2:get_tree().quit(1);return
	var peer:=world._spawn_player_for_slot(2)
	peer.set_physics_process(false)
	var second:Dictionary=boxes[1]
	var second_origin:Vector2=second.box.global_position
	peer.global_position=second_origin
	obj.tick(.1)
	check(item.carrier==player and second.carrier==peer and obj.state.found==2 and obj.state.delivered==0,"two different actors independently carry documents")
	var recovery_point:=second_origin
	for radius in [85.0,65.0,45.0]:
		for angle in 12:
			var candidate:=second_origin+Vector2.from_angle(float(angle)*TAU/12.0)*float(radius)
			if candidate.distance_to(obj.dropoff)>180.0 and world.is_spawn_pos_walkable(candidate,0.0):
				recovery_point=candidate;break
		if recovery_point!=second_origin:break
	check(recovery_point.distance_to(second_origin)>=45.0,"accessible recovery point is not original cache")
	peer.global_position=recovery_point
	obj.tick(.1)
	player.global_position=obj.dropoff;obj.tick(.1)
	check(obj.state.delivered==1 and obj.state.found==2 and not player.carrying_cargo and second.carrier==peer,"first delivery leaves second role intact")
	world.players.erase(peer)
	peer.queue_free()
	await get_tree().process_frame
	obj.tick(.1)
	check(second.carrier==null and second.box.visible and second.box.global_position.distance_to(recovery_point)<.001 and obj.state.found==2 and obj.state.delivered==1,"departed actor leaves discovered document at last accessible carrying point")
	var recovered_ring:=false
	for ring in world._collect_objective_rings():
		if Vector2(ring.x,ring.y).distance_to(recovery_point)<.01 and is_equal_approx(ring.z,32.0):recovered_ring=true
	check(recovered_ring,"recovery ring follows recoverable document")
	check(obj.instruction().contains("Найдено 2/%d"%boxes.size()) and obj.instruction().contains("сдано 1/%d"%boxes.size()) and obj.status_text().contains("Сдано 1/%d"%boxes.size()),"both independent counters remain readable")
	world._update_search_visuals()
	check(absf(art.progress-(.25*2.0+.75)/float(obj.params.count))<.001,"beacon retains found and delivered progress")
	player.global_position=recovery_point;obj.tick(.1)
	check(player.carrying_cargo and obj.state.found==2 and second.carrier==player,"remaining actor recovers without duplicate discovery")
	player.global_position=obj.dropoff;obj.tick(.1);obj.tick(.1)
	check(not player.carrying_cargo and obj.state.delivered==2 and obj.state.found==2,"recovered document accepted exactly once")
	for i in range(2,boxes.size()):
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
