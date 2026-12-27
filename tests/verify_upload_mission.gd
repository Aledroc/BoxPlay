extends Node
## Real generated fictional upload task; verifies progression, absence and
## interruption without simulating any real radio equipment.
const SCENE:=preload("res://world/missions/mission_world.tscn")
var checks:=0
var failures:=0
func _ready()->void:
	_run.call_deferred()
func check(ok:bool,label:String)->void:
	checks+=1;print("UPLOAD ","PASS " if ok else "FAIL ",label)
	if not ok:failures+=1
func _run()->void:
	var seed_value:=-1
	for seed in [2,7,9,13,22,31,55,404,9876,777,3,4242]:
		var plan:=MissionGenerator.generate(seed,4)
		for st in plan.get("stations",[]):
			if str(st.get("objective",{}).get("mode",""))=="upload":
				seed_value=seed;break
		if seed_value>=0:break
	check(seed_value>=0,"upload generated")
	if seed_value<0:
		get_tree().quit(1);return
	print("UPLOAD_SEED ",seed_value)
	var world:=SCENE.instantiate() as MissionWorld
	world.mission_seed=seed_value;world.difficulty_index=4
	world.field_terminals_enabled=false # prior interaction path retained for deferred multiplayer
	add_child(world);await get_tree().process_frame;await get_tree().process_frame
	world.set_process(false);world._end_intro();world.phase="station"
	var obj:MissionObjective
	for task in world.objectives:
		if task.mode=="upload":
			obj=task;break
	check(obj!=null and is_instance_valid(obj.station_prop),"real console station")
	if obj==null:
		get_tree().quit(1);return
	for enemy in world.enemies():enemy.queue_free()
	await get_tree().process_frame
	world._update_upload_visuals()
	var art:=obj.station_prop.get_node("UploadTerminalVisual")
	check(art.art.texture.resource_path.ends_with("upload_console.svg") and not art.powered,"unique unpowered console artwork")
	var player:=world._get_local_player()
	player.global_position=obj.zone;world._tick_station(0.0)
	check(obj.state.get("started",false) and obj.stage==0 and obj.cargo.size()==1,"stage 1 activates actual battery delivery")
	var mark:Sprite2D=obj.state.upload_record_marker
	var mark_pos:Vector2=obj.state.upload_record_pos
	var duration:=float(obj.route[1][3])
	check(is_instance_valid(mark) and mark.has_node("RouteMarkerVisual") and world.is_spawn_pos_walkable(mark_pos) and mark_pos.distance_to(obj.cargo[0].box.global_position)>156.0,"separate native archive role")
	player.global_position=mark_pos;obj.tick(duration*.5);world._update_upload_visuals()
	check(obj.stage==0 and obj.cargo.size()==1 and absf(float(obj.state.upload_record_time)-duration*.5)<.001 and not art.powered,"record progresses independently, station remains unpowered")
	var ring_ok:=false
	for ring in world._collect_objective_rings():
		if Vector2(ring.x,ring.y).distance_to(mark_pos)<.001 and absf(ring.w-.5)<.001:ring_ok=true
	check(ring_ok,"early archive progress shown on ground")
	player.global_position=obj.zone;obj.tick(1.0)
	check(absf(float(obj.state.upload_record_time)-duration*.5)<.001,"leaving pauses archive progress")
	player.global_position=mark_pos;obj.tick(duration*.5+.1);world._update_upload_visuals()
	check(obj.stage==0 and obj.state.upload_record_ready and not art.powered and mark.texture.resource_path.ends_with("route_marker_checked.svg"),"record can finish first without falsely powering console")
	player.global_position=obj.cargo[0].box.global_position;obj.tick(.1)
	check(player.carrying_cargo and player.cargo_texture.resource_path.ends_with("battery.svg"),"actual battery pickup")
	player.global_position=obj.dropoff;obj.tick(.1);world._update_upload_visuals()
	check(obj.stage==2 and not player.carrying_cargo and art.powered and obj.state.upload_cargo_ready and obj.state.upload_record_ready,"both roles unlock powered console")
	check(obj.state.progress==0.0 and obj.state.packets==0,"stage 3 original fictional transfer starts only after both roles")
	player.global_position=obj.zone+Vector2(120,0);obj.tick(4.0);world._update_upload_visuals()
	check(obj.state.progress==0.0 and not art.online,"no remote progress before entering")
	player.global_position=obj.zone;obj.tick(4.0);world._update_upload_visuals()
	var p:float=obj.state.progress
	check(p>0.0 and p<1.0/3.0 and art.online and absf(art.progress-p)<.001,"real transfer and authoritative waveform state")
	player.global_position=obj.zone+Vector2(120,0);obj.tick(5.0);world._update_upload_visuals()
	check(is_equal_approx(obj.state.progress,p) and not art.online,"leaving pauses formerly active transfer")
	player.global_position=obj.zone;obj.tick(9.0);world._update_upload_visuals()
	check(absf(float(obj.state.progress)-1.0/3.0)<.001 and obj.state.packets==1 and art.acknowledge,"packet one boundary and acknowledgement")
	var before:float=obj.state.ack_delay
	player.global_position=obj.zone+Vector2(120,0);obj.tick(.8)
	check(is_equal_approx(obj.state.ack_delay,before),"acknowledgement itself pauses outside")
	player.global_position=obj.zone;obj.tick(1.3);world._update_upload_visuals()
	check(obj.state.ack_delay==0.0 and not art.acknowledge,"acknowledgement completes")
	var intruder:=world.spawn_zombie(obj.zone)
	p=float(obj.state.progress);obj.tick(2.0);world._update_upload_visuals()
	check(is_equal_approx(float(obj.state.progress),p) and obj.state.jammed and art.jammed and not art.online,"actual game interruption stops transfer")
	if is_instance_valid(intruder):intruder.queue_free()
	await get_tree().process_frame
	player.global_position=obj.zone+Vector2(120,0)
	obj.tick(2.0)
	check(is_equal_approx(float(obj.state.progress),p) and not obj.state.online,"clear zone alone never advances without operative")
	player.global_position=obj.zone;obj.tick(12.0);world._update_upload_visuals()
	check(obj.state.packets==2 and absf(float(obj.state.progress)-2.0/3.0)<.001 and art.acknowledge,"packet two acknowledged")
	obj.tick(1.3);obj.tick(12.0);world._update_upload_visuals()
	check(obj.done and not obj.failed and obj.state.packets==3 and obj.progress_ratio()==1.0 and art.progress==1.0,"all three packets, real objective completes")
	print("UPLOAD_RESULT checks=",checks," failures=",failures," seed=",seed_value)
	obj.cleanup();obj=null;world.queue_free();await get_tree().process_frame;await get_tree().process_frame
	get_tree().quit(1 if failures else 0)
