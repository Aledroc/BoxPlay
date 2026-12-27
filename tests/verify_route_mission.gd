extends Node
## Verify only fictional route markers and courier, with virtual final state.
const SCENE:=preload("res://world/missions/mission_world.tscn")
var checks:=0
var failures:=0
func _ready()->void:_run.call_deferred()
func check(ok:bool,label:String)->void:
	checks+=1;print("ROUTE ","PASS " if ok else "FAIL ",label)
	if not ok:failures+=1
func _run()->void:
	var seed_value:=-1
	for seed in [1,2,3,7,9,13,22,31,55,404,9876,777,4242]:
		var plan:=MissionGenerator.generate(seed,2)
		for st in plan.get("stations",[]):
			if str(st.get("objective",{}).get("mode",""))=="breach":seed_value=seed;break
		if seed_value>=0:break
	check(seed_value>=0,"generated real route quest")
	if seed_value<0:get_tree().quit(1);return
	print("ROUTE_SEED ",seed_value)
	var world:=SCENE.instantiate() as MissionWorld
	world.mission_seed=seed_value;world.difficulty_index=2;world.field_terminals_enabled=false
	add_child(world);await get_tree().process_frame;await get_tree().process_frame
	world.set_process(false);world._end_intro();world.phase="station"
	var obj:MissionObjective
	for task in world.objectives:
		if task.mode=="breach":obj=task;break
	check(obj!=null,"actual objective")
	if obj==null:get_tree().quit(1);return
	var folio:Sprite2D=obj._stage_props[2]
	check(is_instance_valid(folio) and not folio.visible and folio.texture.resource_path.ends_with("breach_route_sheet.svg"),"future paper hidden until route confirmed")
	# Isolate purely fictional marker and courier QA; no explosions or damage.
	for node in obj.state.get("wall",[]):
		if is_instance_valid(node):node.queue_free()
	await get_tree().process_frame
	var player:=world._get_local_player()
	player.global_position=obj.zone;world._tick_station(0.0)
	check(obj.state.get("started",false) and obj.stage==0,"actual marker stage")
	for stage in [0,1]:
		var mark:Sprite2D=obj.checkpoint_prop
		check(mark.texture.resource_path.ends_with("route_marker_idle.svg") and mark.has_node("RouteMarkerVisual"),"marker %d native visual" % stage)
		var anim:Node=mark.get_node("RouteMarkerVisual");var before:float=anim.phase;anim._process(.5)
		check(anim.phase!=before,"marker %d decorative pennant moves" % stage)
		player.global_position=obj.checkpoint;obj.tick(5.0)
		player.global_position=obj.checkpoint+Vector2(120,120);obj.tick(4.0)
		check(is_equal_approx(obj.stage_time,5.0),"partial route confirmation retained")
		for enemy in world.enemies():enemy.queue_free()
		await get_tree().process_frame
		player.global_position=obj.checkpoint;obj.tick(18.1)
		check(obj.stage==stage+1 and mark.texture.resource_path.ends_with("route_marker_checked.svg") and int(obj.state.route_confirmed)==stage+1,"actual marker %d confirmed" % stage)
		check(folio.visible==(stage==1),"paper reveal matches the two confirmations")
	check(obj.cargo.size()==1 and folio.visible,"material route sheet now available")
	player.global_position=folio.global_position;obj.tick(.1)
	check(player.carrying_cargo and player.cargo_texture.resource_path.ends_with("breach_route_sheet.svg") and not folio.visible,"actual paper pickup")
	player.global_position=obj.dropoff;obj.tick(.1)
	check(obj.stage==3 and not player.carrying_cargo and not obj.done,"paper received before existing virtual final stage")
	obj.tick(.1)
	check(obj.done and not obj.failed and obj.progress_ratio()==1.0,"controlled virtual completion only")
	print("ROUTE_RESULT checks=",checks," failures=",failures," seed=",seed_value)
	obj.cleanup();obj=null;world.queue_free();await get_tree().process_frame;await get_tree().process_frame
	get_tree().quit(1 if failures else 0)
