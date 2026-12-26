extends Node
## Real ENet peers observe the actual captive cell and the same complete
## survivors, progression, movement and final evacuation result.
const PORT:=17972
const SEED:=4242
var role:="host"
var network:Node
var world:MissionWorld
var target:MissionObjective
var first:=0
var step:=-1
var ack:=-2
var failures:=0
var samples:=0
var expected:Dictionary={}
var received_at:=0
var started_at:=0
var last_ready:=0
var final_at:=0
var path:PackedVector2Array=PackedVector2Array()
var path_index:=0
var client_frames:Dictionary={}
var client_moved:=false

func _ready()->void:
	for arg in OS.get_cmdline_user_args():
		if arg=="--client":role="client"
	network=get_node("/root/NetworkManager")
	get_tree().current_scene=null
	network.client_ping_requested.connect(func(_peer,pos):
		if pos.x==-10000.:ack=maxi(ack,roundi(pos.y)))
	network.world_event_received.connect(func(id,payload):
		if id=="qa_rescue_expected":
			expected=payload.duplicate(true)
			received_at=Time.get_ticks_msec())
	started_at=Time.get_ticks_msec()
	if role=="host":assert(network.host_game(PORT)==OK)
	else:assert(network.join_game("127.0.0.1",PORT)==OK)

func _process(_delta:float)->void:
	var now:=Time.get_ticks_msec()
	if now-started_at>120000:
		push_error(role+" rescue LAN timeout")
		get_tree().quit(1)
		return
	if role=="host" and first==0 and network.get_connected_peer_count()==1 and network.players_info.size()==2:
		first=1
		network.start_operation(SEED,2,{1:["pistol"],2:["pistol"]})
	if not is_instance_valid(world):
		world=get_tree().current_scene as MissionWorld
		if not is_instance_valid(world):return
		world.set_process(false)
		world._end_intro()
		world.phase="station"
		for obj in world.objectives:
			if obj.mode=="rescue":
				target=obj
				break
		assert(target!=null)
		print(role," RESCUE_LAN_READY index=",target.index)
	world._update_rescue_visuals()
	if role=="host":
		if ack==step and step<5:
			step+=1
			advance(step)
		elif ack==5:
			if final_at==0:final_at=now
			elif now-final_at>700:
				print("HOST_RESCUE_RESULT samples=6 failures=",failures)
				get_tree().quit(1 if failures else 0)
	else:
		var walkers:=0
		var full:=true
		for node in world._net_objects.values():
			if is_instance_valid(node) and node.get_meta("mission_prop_kind","")=="prisoner":
				walkers+=1
				var walk:Node=node.get_node_or_null("RescueWalkerVisual")
				var portrait:=node.get_node_or_null("Portrait") as Sprite2D
				full=full and is_instance_valid(walk) and is_instance_valid(portrait) and portrait.texture.resource_path.ends_with("rescue_walk_atlas.svg") and portrait.region_rect.size==Vector2(144,192)
				if is_instance_valid(walk) and walk.moving:
					client_moved=true
					client_frames[str(walk.frame)+":"+str(portrait.region_rect.position.y)]=true
		if samples==0 and expected.is_empty() and now-last_ready>700:
			last_ready=now
			network.send_client_ping(Vector2(-10000.,-1.))
		if expected.is_empty() or now-received_at<1400:return
		var art:=target.station_prop.get_node_or_null("RescueGateVisual") if is_instance_valid(target.station_prop) else null
		var exact:=false
		var records:Array=world.mission_state.get("tasks",[])
		if records.size()>target.index:
			var record:Array=records[target.index]
			exact=absf(float(record[1])-float(expected.ratio))<.003
		var ok:=is_instance_valid(art) and exact
		if ok:
			ok=absf(float(art.target)-float(expected.gate))<.003 and bool(target.done)==bool(expected.done)
		ok=ok and walkers==int(expected.walkers) and full
		var received_sample:=int(expected.sample)
		if received_sample==4:
			ok=ok and client_moved and client_frames.size()>1
		if not ok:failures+=1
		print("CLIENT_RESCUE sample=",received_sample," gate=",art.target if is_instance_valid(art) else -1," walkers=",walkers," full=",full," frames=",client_frames.size()," done=",target.done," exact=",exact," ok=",ok)
		samples+=1
		expected={}
		network.send_client_ping(Vector2(-10000.,float(received_sample)))
		if received_sample==5:
			print("CLIENT_RESCUE_RESULT samples=",samples," failures=",failures," full_frames=",client_frames.size())
			await get_tree().create_timer(.7).timeout
			get_tree().quit(0 if samples==6 and failures==0 else 1)

func clear_enemies()->void:
	for enemy in world.enemies():
		if is_instance_valid(enemy):enemy.queue_free()
	await get_tree().process_frame

func travel(ticks:int,realtime:bool=false)->void:
	var host:=world.players[0] as PlayerEntity
	var client:=world.players[1] as PlayerEntity
	for k in ticks:
		if target.done or target.failed:break
		if path_index<path.size():
			var point:=path[path_index]
			if host.global_position.distance_to(point)<3.0:
				path_index+=1
				continue
			host.global_position=host.global_position.move_toward(point,12.0)
		else:
			host.global_position=world.extract_pos
		client.global_position=host.global_position
		target.tick(.12)
		for item in target.state.prisoners:
			if not item.get("rescued",false) and is_instance_valid(item.node):
				assert(world.rescue_point_walkable(item.node.global_position))
		if realtime:await get_tree().create_timer(.08).timeout
		elif k%40==0:await get_tree().process_frame

func advance(n:int)->void:
	var host:=world.players[0] as PlayerEntity
	var client:=world.players[1] as PlayerEntity
	await clear_enemies()
	match n:
		0:
			host.global_position=target.zone
			world._tick_station(0.0)
			assert(target.state.get("started",false))
			host.global_position=target.checkpoint
			target.tick(float(target.route[0][3])+.1)
			host.global_position=target.checkpoint
			target.tick(.1)
			assert(target.stage==2)
		1:
			client.global_position=target.zone
			target.tick(1.0)
			assert(absf(float(target.state.open_progress)-.5)<.001)
		2:
			host.global_position=target.zone+Vector2(100,0)
			client.global_position=host.global_position
			target.tick(.8)
			assert(absf(float(target.state.open_progress)-.5)<.001)
		3:
			client.global_position=target.zone
			target.tick(1.0)
			assert(target.state.cage_opened and target.state.prisoners.size()==int(target.params.count))
			for item in target.state.prisoners:
				host.global_position=item.node.global_position
				assert(world._claim_nearest_rescue(host))
			host.global_position=target.zone
			var nav:=world.current_room.nav_region.get_navigation_map()
			path=NavigationServer2D.map_get_path(nav,host.global_position,world.extract_pos,true)
			assert(path.size()>1)
		4:
			var before:Vector2=target.state.prisoners[0].node.global_position
			await travel(35,true)
			assert(target.state.prisoners[0].node.global_position.distance_to(before)>40.0)
		5:
			await travel(2500)
			if not target.done or target.failed or int(target.state.rescued)!=int(target.params.count):
				print("HOST_RESCUE_FAIL elapsed=",target.elapsed," max=",target.time_limit," path=",path_index,"/",path.size()," players=",host.global_position," ",client.global_position," rescued=",target.state.rescued," lost=",target.state.lost," failed=",target.failed)
				for item in target.state.prisoners:
					if is_instance_valid(item.node):print("HOST_RESCUE_UNDELIVERED ",item.node.global_position," dist=",item.node.global_position.distance_to(world.extract_pos)," path_index=",item.get("nav_index",0)," path_size=",item.get("nav_path",PackedVector2Array()).size())
				get_tree().quit(1)
				return
	world._update_rescue_visuals()
	world._update_station_markers()
	world._publish_mission_state(target)
	world._refresh_net_registry()
	var art:=target.station_prop.get_node("RescueGateVisual")
	var walkers:=0
	for item in target.state.get("prisoners",[]):
		if not item.get("rescued",false) and not item.get("dead",false) and is_instance_valid(item.node):walkers+=1
	network.send_world_event("qa_rescue_expected",{"sample":n,"ratio":target.progress_ratio(),"gate":art.target,"walkers":walkers,"done":target.done})
	print("HOST_RESCUE sample=",n," gate=",art.target," walkers=",walkers," done=",target.done)
