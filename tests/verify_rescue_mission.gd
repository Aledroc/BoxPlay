extends Node
## Real generated rescue mission: existing painted cell, actual free
## survivors, complete moving character frames and navigable escort.
const SCENE:=preload("res://world/missions/mission_world.tscn")
var checks:=0
var failures:=0
func _ready()->void:
	_run.call_deferred()
func check(ok:bool,label:String)->void:
	checks+=1
	print("RESCUE ","PASS " if ok else "FAIL ",label)
	if not ok:failures+=1
func _run()->void:
	var seed_value:=-1
	for seed in [777,3,4242,1,5,42,17,103,99]:
		var plan:=MissionGenerator.generate(seed,2)
		for st in plan.get("stations",[]):
			if str(st.get("objective",{}).get("mode",""))=="rescue":
				seed_value=seed
				break
		if seed_value>=0:break
	check(seed_value>=0,"rescue generated")
	if seed_value<0:
		get_tree().quit(1)
		return
	print("RESCUE_SEED ",seed_value)
	var world:=SCENE.instantiate() as MissionWorld
	world.mission_seed=seed_value
	world.difficulty_index=2
	world.field_terminals_enabled=false # prior interaction path retained for deferred multiplayer
	add_child(world)
	await get_tree().process_frame
	await get_tree().physics_frame
	await get_tree().physics_frame
	world.set_process(false)
	world._end_intro()
	world.phase="station"
	var obj:MissionObjective
	for task in world.objectives:
		if task.mode=="rescue":
			obj=task
			break
	check(obj!=null and is_instance_valid(obj.station_prop),"real cage station")
	if obj==null:
		get_tree().quit(1)
		return
	var player:=world._get_local_player()
	for enemy in world.enemies():enemy.queue_free()
	await get_tree().process_frame
	world._update_rescue_visuals()
	var gate:=obj.station_prop.get_node("RescueGateVisual")
	player.global_position=obj.zone
	world._tick_station(0.0)
	check(obj.state.get("started",false) and obj.stage==0 and obj.instruction().begins_with("1/4"),"stage 1 activates")
	player.global_position=obj.checkpoint
	obj.tick(float(obj.route[0][3])+.1)
	check(obj.stage==1 and obj.instruction().begins_with("2/4"),"stage 2 existing key station")
	player.global_position=obj.checkpoint
	obj.tick(.1)
	check(obj.stage==2 and obj.instruction().begins_with("3/4"),"stage 3 real captive cell")
	player.global_position=obj.zone
	obj.tick(1.0)
	world._update_rescue_visuals()
	gate._process(1.0)
	check(absf(float(obj.state.open_progress)-.5)<.001 and absf(gate.fraction-.5)<.001 and gate.overlay.self_modulate.a<1.0,"half progress animated decorative gate")
	player.global_position=obj.zone+Vector2(70,0)
	obj.tick(.8)
	check(absf(float(obj.state.open_progress)-.5)<.001,"leaving pauses opening")
	player.global_position=obj.zone
	obj.tick(1.0)
	world._update_rescue_visuals()
	gate._process(1.0)
	var prisoners:Array=obj.state.prisoners
	var expected:=int(obj.params.get("count",2))
	check(obj.state.cage_opened and prisoners.size()==expected and gate.fraction==1.0 and gate.overlay.self_modulate.a==0.0,"actual cell open and survivors spawned")
	var complete_frames:=true
	for item in prisoners:
		var actor:Node2D=item.node
		var walker:=actor.get_node("RescueWalkerVisual")
		var portrait:=actor.get_node("Portrait") as Sprite2D
		complete_frames=complete_frames and portrait.texture.resource_path.ends_with("rescue_walk_atlas.svg") and portrait.region_rect.size==Vector2(144,192) and portrait.visible and walker.variant in [0,1]
	check(complete_frames,"each survivor uses full-body animated atlas")
	for item in prisoners:
		player.global_position=item.node.global_position
		check(world._claim_nearest_rescue(player),"ordinary E claim of each survivor")
	player.global_position=obj.zone
	check(Vector2(world._objective_map_data(obj.index,obj).pos).distance_to(world.extract_pos)<.001,"active task marker now points to safe area")
	var nav:=world.current_room.nav_region.get_navigation_map()
	var path:=NavigationServer2D.map_get_path(nav,player.global_position,world.extract_pos,true)
	check(path.size()>1,"real walkable navigation route to safe zone")
	var frame_samples:Dictionary={}
	var are_walkable:=true
	var moved:=false
	for point in path:
		for k in 1000:
			if player.global_position.distance_to(point)<3.0 or obj.done or obj.failed:break
			player.global_position=player.global_position.move_toward(point,12.0)
			obj.tick(.12)
			for item in prisoners:
				if item.get("rescued",false) or item.get("dead",false) or not is_instance_valid(item.node):continue
				var actor:Node2D=item.node
				are_walkable=are_walkable and world.rescue_point_walkable(actor.global_position)
				var walker:=actor.get_node("RescueWalkerVisual")
				walker._process(.12)
				if walker.moving:
					moved=true
					frame_samples[str(walker.frame)+":"+str(walker.portrait.region_rect.position.y)]=true
			if k%40==0:await get_tree().process_frame
		if obj.done or obj.failed:break
	for k in 1200:
		if obj.done or obj.failed:break
		player.global_position=world.extract_pos
		obj.tick(.12)
		for item in prisoners:
			if item.get("rescued",false) or item.get("dead",false) or not is_instance_valid(item.node):continue
			var actor:Node2D=item.node
			are_walkable=are_walkable and world.rescue_point_walkable(actor.global_position)
			var walker:=actor.get_node("RescueWalkerVisual")
			walker._process(.12)
			if walker.moving:
				moved=true;frame_samples[str(walker.frame)+":"+str(walker.portrait.region_rect.position.y)]=true
		if k%40==0:await get_tree().process_frame
	check(moved and frame_samples.size()>=4,"real movement drives distinct full-body walking frames")
	check(are_walkable,"survivor centers stay on navigable ground, outside water and solid jungle interior")
	for item in prisoners:
		if not item.get("rescued",false) and is_instance_valid(item.node):
			var route:PackedVector2Array=item.get("nav_path",PackedVector2Array())
			var idx:int=item.get("nav_index",0)
			var pos:Vector2=item.node.global_position
			print("RESCUE_UNDELIVERED pos=",pos," dist=",pos.distance_to(world.extract_pos)," path_size=",route.size()," index=",idx," next=",route[idx] if idx<route.size() else pos)
	check(obj.done and not obj.failed and int(obj.state.rescued)==expected,"all actual survivors reach safe zone")
	print("RESCUE_RESULT checks=",checks," failures=",failures," seed=",seed_value," frames=",frame_samples.size()," rescued=",obj.state.rescued," expected=",expected)
	world.queue_free()
	await get_tree().process_frame
	get_tree().quit(1 if failures else 0)
