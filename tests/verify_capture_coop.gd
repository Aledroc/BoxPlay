extends Node
## Peaceful parallel preparation and sequential solo equivalence.
const SCENE:=preload("res://world/missions/mission_world.tscn")
var checks:=0
var failures:=0
func _ready()->void:_run.call_deferred()
func check(ok:bool,label:String)->void:
	checks+=1;print("CAPTURE_COOP ","PASS " if ok else "FAIL ",label)
	if not ok:failures+=1
func clear_enemies(world:MissionWorld)->void:
	for enemy in world.enemies():
		if is_instance_valid(enemy):enemy.queue_free()
	await get_tree().process_frame
func _run()->void:
	var world:=SCENE.instantiate() as MissionWorld
	world.mission_seed=777;world.difficulty_index=2
	world.field_terminals_enabled=false # prior interaction path retained for deferred multiplayer
	add_child(world);await get_tree().process_frame;await get_tree().process_frame
	world.set_process(false);world._end_intro();world.phase="station"
	var obj:MissionObjective
	for task in world.objectives:
		if task.mode=="flag":obj=task;break
	check(obj!=null and is_instance_valid(obj.station_prop),"real procedural capture station")
	if obj==null:get_tree().quit(1);return
	var p:=world._get_local_player();p.global_position=obj.zone;world._tick_station(0.)
	check(obj.state.started and obj.stage==0 and obj.cargo.size()==1,"both roles offered immediately")
	var site:Vector2=obj.state.capture_site
	var folded:Vector2=obj.cargo[0].box.global_position
	check(site.distance_to(folded)>156. and world.is_spawn_pos_walkable(site) and world.is_spawn_pos_walkable(folded),"separate accessible ordinary prep stations")
	print("CAPTURE_COOP_POS ",obj.zone," ",site," ",folded)
	check(world._capture_role_pins().size()==2,"two actual map roles")
	await clear_enemies(world)
	p.global_position=folded;obj.tick(.1)
	check(p.carrying_cargo and p.cargo_texture.resource_path.ends_with("capture_folded.svg") and obj.state.capture_site_time==0.,"solo chooses transport first")
	obj.put_down(p)
	check(not p.carrying_cargo and obj.cargo[0].box.visible,"ordinary flag drop")
	p.global_position+=Vector2(70,0);obj.tick(.1)
	p.global_position=obj.cargo[0].box.global_position;obj.tick(.1)
	check(p.carrying_cargo,"recover flag")
	p.global_position=obj.zone;obj.tick(.1);world._update_capture_flag_visuals()
	check(bool(obj.state.capture_delivered) and not p.carrying_cargo and obj.stage==0 and not obj.state.capture_site_ready,"delivery before preparation is accepted without advancing final")
	var art:Node=obj.station_prop.get_node("CaptureFlagVisual")
	check(not art.cloth.visible and world._capture_role_pins().size()==1,"remaining role stays visible; flag doesn't falsely raise")
	p.global_position=site;obj.tick(5.)
	p.global_position=site+Vector2(200,150);obj.tick(4.)
	check(is_equal_approx(float(obj.state.capture_site_time),5.) and obj.state.capture_delivered,"partial prep and accepted cargo preserved during pause")
	await clear_enemies(world)
	p.global_position=site;obj.tick(12.)
	world._update_capture_flag_visuals()
	check(obj.stage==2 and obj.state.capture_site_ready and obj.state.capture_delivered and art.cloth.visible,"solo sequential roles unlock actual flag")
	check(is_instance_valid(obj.state.capture_site_marker) and obj.state.capture_site_marker.texture.resource_path.ends_with("route_marker_checked.svg"),"confirmed marker art")
	check(world._capture_role_pins().is_empty(),"role markers cleared when main begins")
	await clear_enemies(world)
	p.global_position=obj.zone;var hold:=clampf(obj.time_limit*.45,10.,22.)
	obj.tick(hold*.45);world._update_capture_flag_visuals();art._process(2.)
	check(is_equal_approx(float(obj.state.progress),.45) and absf(art.lift-.45)<.01,"unchanged flag raising")
	p.global_position+=Vector2(200,150);obj.tick(3.)
	check(is_equal_approx(float(obj.state.progress),.45),"original raising pause")
	await clear_enemies(world)
	p.global_position=obj.zone;obj.tick(hold);await clear_enemies(world);obj.tick(14.1);world._update_capture_flag_visuals()
	check(obj.done and not obj.failed and art.completed,"original virtual completion still reachable")
	print("CAPTURE_COOP_RESULT checks=",checks," failures=",failures)
	world.queue_free();await get_tree().process_frame;await get_tree().process_frame
	get_tree().quit(1 if failures else 0)
