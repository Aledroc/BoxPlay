extends Node
## Generated fictional archive mission: controlled travel and actual pickups.
const SCENE:=preload("res://world/missions/mission_world.tscn")
var checks:=0
var failures:=0
func _ready()->void:
	_run.call_deferred()
func check(ok:bool,label:String)->void:
	checks+=1;print("PLANE ","PASS " if ok else "FAIL ",label)
	if not ok:failures+=1
func _run()->void:
	var seed_value:=-1
	for seed in [2,3,7,9,13,22,31,55,404,9876,777,4242]:
		var plan:=MissionGenerator.generate(seed,4)
		for st in plan.get("stations",[]):
			if str(st.get("objective",{}).get("mode",""))=="blackbox_hack":
				seed_value=seed;break
		if seed_value>=0:break
	check(seed_value>=0,"generated plane station")
	if seed_value<0:get_tree().quit(1);return
	print("PLANE_SEED ",seed_value)
	var world:=SCENE.instantiate() as MissionWorld
	world.mission_seed=seed_value;world.difficulty_index=4
	add_child(world);await get_tree().process_frame;await get_tree().process_frame
	world.set_process(false);world._end_intro();world.phase="station"
	var obj:MissionObjective
	for task in world.objectives:
		if task.mode=="blackbox_hack":obj=task;break
	check(obj!=null and is_instance_valid(obj.station_prop),"real wreck")
	if obj==null:get_tree().quit(1);return
	for enemy in world.enemies():enemy.queue_free()
	await get_tree().process_frame
	world._update_plane_wreck_visuals()
	var art:=obj.station_prop.get_node("PlaneWreckVisual")
	check(art.art.texture.resource_path.ends_with("wreck_scene.svg") and not art.powered,"unique actual imported wreck")
	var player:=world._get_local_player()
	player.global_position=obj.zone;world._tick_station(0.0)
	check(obj.state.get("started",false) and obj.stage==0 and obj.cargo.size()==1,"active module delivery")
	player.global_position=obj.cargo[0].box.global_position;obj.tick(.1)
	check(player.carrying_cargo and player.cargo_texture.resource_path.ends_with("memory.svg"),"real module pickup")
	player.global_position=obj.dropoff;obj.tick(.1);world._update_plane_wreck_visuals()
	check(obj.stage==1 and not player.carrying_cargo and art.powered,"module received")
	player.global_position=obj.checkpoint;obj.tick(float(obj.route[1][3])+.1)
	check(obj.stage==2 and obj.state.progress==0.0,"recording ready")
	player.global_position=obj.zone+Vector2(120,0);obj.tick(5.0);world._update_plane_wreck_visuals()
	check(obj.state.progress==0.0 and not obj.state.fog_active and not art.reading,"no remote progress")
	player.global_position=obj.zone;obj.tick(18.0);world._update_plane_wreck_visuals()
	var before:float=obj.state.progress
	check(before>0 and before<1 and obj.state.fog_active and bool(world._station_fog_mask()&(1<<obj.index)) and art.reading,"reading enables local fog and matching art")
	player.global_position=obj.zone+Vector2(120,0);obj.tick(8.0);world._update_plane_wreck_visuals()
	check(is_equal_approx(float(obj.state.progress),before) and not art.reading,"leaving pauses reading")
	player.global_position=obj.zone;obj.tick(45.0);world._update_plane_wreck_visuals()
	check(obj.state.data_retrieved and not obj.done and obj.cargo.size()==1 and art.retrieved and art.progress==1.0,"reading recovers archive but does not complete")
	check(not obj.state.fog_active and not art.reading,"task fog and reading terminate")
	var item:Dictionary=obj.cargo[0]
	check(item.box.texture.resource_path.ends_with("blackbox_record.svg") and item.box.visible,"new native record art")
	check(obj.dropoff.distance_to(obj.zone)>80 and world.archive_relay_reachable(obj.zone,obj.dropoff),"separate reachable relay marker")
	check(world._objective_map_data(obj.index,obj).pos.is_equal_approx(item.box.global_position),"map points to archive before pickup")
	player.global_position=item.box.global_position;obj.tick(.1)
	check(player.carrying_cargo and player.cargo_texture.resource_path.ends_with("blackbox_record.svg") and not item.box.visible,"actual archive carried")
	check(world._objective_map_data(obj.index,obj).pos.is_equal_approx(obj.dropoff),"map points to relay after pickup")
	player.global_position=obj.dropoff;obj.tick(.1);world._update_plane_wreck_visuals()
	check(obj.done and not obj.failed and obj.state.delivered==1 and not player.carrying_cargo and obj.progress_ratio()==1.0,"record delivered and actual mission completed")
	check(item.box.get_parent()==obj.state.relay_prop and item.box.visible,"accepted archive remains in scene")
	print("PLANE_RESULT checks=",checks," failures=",failures," seed=",seed_value)
	obj.cleanup();obj=null;world.queue_free();await get_tree().process_frame;await get_tree().process_frame
	get_tree().quit(1 if failures else 0)
