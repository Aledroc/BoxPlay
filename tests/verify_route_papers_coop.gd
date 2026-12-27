extends Node
## Verify only fictional route markers and courier, with virtual final state.
const SCENE:=preload("res://world/missions/mission_world.tscn")
var checks:=0
var failures:=0
func _ready()->void:_run.call_deferred()
func check(ok:bool,label:String)->void:
	checks+=1;print("ROUTE ","PASS " if ok else "FAIL ",label)
	if not ok:failures+=1
func _ring_count(world:MissionWorld,points:Array)->int:
	var count:=0
	for r in world._collect_objective_rings():
		for p in points:
			if Vector2(r.x,r.y).distance_to(p)<.01 and is_equal_approx(r.z,78.0):count+=1
	return count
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
	# Only ordinary fictitious waypoint and paper activities are exercised.
	var player:=world._get_local_player()
	player.global_position=obj.zone;world._tick_station(0.0)
	check(obj.state.get("started",false) and obj.stage==0,"actual marker stage")
	var points:Array=obj.state.route_points
	var marks:Array=obj.state.route_markers
	check(points.size()==2 and points[0].distance_to(points[1])>100.0,"two distinct generated locations")
	check(marks.size()==2 and marks[0].has_node("RouteMarkerVisual") and marks[1].has_node("RouteMarkerVisual"),"both actual animated paper marker sprites ready")
	check(_ring_count(world,points)==2,"both unfinished waypoint rings visible")
	for marker in marks:
		var anim:Node=marker.get_node("RouteMarkerVisual")
		var before:float=anim.phase;anim._process(.5)
		check(anim.phase!=before,"decorative pennant moves")
	var peer:=world._spawn_player_for_slot(2)
	peer.set_physics_process(false)
	player.global_position=points[1]
	peer.global_position=points[0]
	obj.tick(5.0)
	check(obj.state.route_times==[5.0,5.0],"two local actors independently progress both markers")
	peer.global_position=points[1];obj.tick(2.0)
	check(obj.state.route_times==[5.0,7.0],"two at one marker cannot double its timer")
	check(absf(obj.progress_ratio()-12.0/72.0)<.001,"aggregate progress matches both timers")
	world.players.erase(peer);peer.queue_free()
	await get_tree().process_frame
	player.global_position=obj.zone;obj.tick(2.0)
	check(obj.state.route_times==[5.0,7.0],"partial notes retained when both leave")
	# Fixture: quiet paper interaction area, not combat or damage.
	for enemy in world.enemies():enemy.queue_free()
	await get_tree().process_frame
	player.global_position=points[1];obj.tick(11.1)
	check(obj.stage==1 and obj.state.route_checked==[false,true] and marks[1].texture.resource_path.ends_with("route_marker_checked.svg"),"second confirmed first with real checked art")
	check(not folio.visible and obj.cargo.is_empty(),"paper stays hidden until both confirmed")
	check(_ring_count(world,points)==1 and world._objective_map_data(obj.index,obj).pos.is_equal_approx(points[0]),"only remaining waypoint stays on map and ground")
	player.global_position=points[0];obj.tick(13.1)
	check(obj.stage==2 and obj.state.route_checked==[true,true] and marks[0].texture.resource_path.ends_with("route_marker_checked.svg"),"remaining actor completes first marker")
	check(obj.cargo.size()==1 and folio.visible,"paper opens after both")
	player.global_position=folio.global_position;obj.tick(.1)
	check(player.carrying_cargo and player.cargo_texture.resource_path.ends_with("breach_route_sheet.svg") and not folio.visible,"actual paper pickup")
	player.global_position=obj.dropoff;obj.tick(.1)
	check(obj.stage==3 and not player.carrying_cargo and not obj.done,"paper received before unchanged final stage")
	print("ROUTE_RESULT checks=",checks," failures=",failures," seed=",seed_value)
	obj.cleanup();obj=null;world.queue_free();await get_tree().process_frame;await get_tree().process_frame
	get_tree().quit(1 if failures else 0)
