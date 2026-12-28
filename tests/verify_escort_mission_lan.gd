extends Node
## Two real ENet peers. Client E input uses production keepalives and the
## host's own actor proximity check, not a local fake or test bypass.
const PORT:=17971
const SEED:=3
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
var first_obstacle_id:=-1

func _ready()->void:
	for arg in OS.get_cmdline_user_args():
		if arg=="--client":role="client"
	network=get_node("/root/NetworkManager")
	get_tree().current_scene=null
	network.client_weapon_action_received.connect(func(_peer,id,value):
		if id=="qa_escort_sample":ack=maxi(ack,int(value)))
	network.world_event_received.connect(func(id,payload):
		if id=="qa_escort_expected":
			expected=payload.duplicate(true)
			received_at=Time.get_ticks_msec())
	started_at=Time.get_ticks_msec()
	if role=="host":assert(network.host_game(PORT)==OK)
	else:assert(network.join_game("127.0.0.1",PORT)==OK)

func press(value:bool)->void:
	var event:=InputEventKey.new()
	event.keycode=KEY_E
	event.physical_keycode=KEY_E
	event.pressed=value
	Input.parse_input_event(event)
	Input.flush_buffered_events()

func _process(_delta:float)->void:
	var now:=Time.get_ticks_msec()
	if now-started_at>110000:
		push_error(role+" escort LAN timeout")
		get_tree().quit(1)
		return
	if role=="host" and first==0 and network.get_connected_peer_count()==1 and network.players_info.size()==2:
		var seed_value:=-1
		for seed in range(1,81):
			if not MissionGenerator.generate_summary(seed,1).stations.any(func(st):return st.objective.mode=="escort"):continue
			var plan:=MissionGenerator.generate(seed,1)
			if plan.stations.any(func(st):return st.objective.mode=="escort" and not plan.mission_sites.get(st.index,{}).is_empty()):seed_value=seed;break
		if seed_value<0:get_tree().quit(1);return
		first=1
		network.start_operation(seed_value,1,{1:["pistol"],2:["pistol"]})
	if not is_instance_valid(world):
		world=get_tree().current_scene as MissionWorld
		if not is_instance_valid(world):return
		world.set_process(false)
		world._end_intro()
		world.phase="station"
		for obj in world.objectives:
			if obj.mode=="escort":
				target=obj
				break
		assert(target!=null)
		var site:Dictionary=world.plan.mission_sites.get(target.index,{})
		if site.is_empty() or site.stage_points.size()!=1 or site.escort_check==Vector2.INF:failures+=1
		print("ESCORT_SITE_HASH ",hash([site.get("parts",[]),site.get("stage_points",[]),site.get("escort_check",Vector2.INF)]))
		print(role," ESCORT_LAN_READY index=",target.index)
	world._update_escort_visuals()
	if role=="host":
		if ack==step and step<6:
			if step in [0,2] and not world.escort_interactor_at(target.state.barricades[0].pos,120.0):
				return
			if step==1 and world.escort_interactor_at(target.state.barricades[0].pos,120.0):
				return
			step+=1
			advance(step)
		elif ack==6:
			if final_at==0:final_at=now
			elif now-final_at>700:
				print("HOST_ESCORT_RESULT samples=7 failures=",failures)
				get_tree().quit(1 if failures else 0)
	else:
		world._tick_escort_client_hold()
		if samples==0 and expected.is_empty() and now-last_ready>700:
			last_ready=now
			network.send_client_weapon_action("qa_escort_sample",-1)
		if expected.is_empty() or now-received_at<1400:return
		var art:=target.station_prop.get_node_or_null("EscortUnloadVisual") if is_instance_valid(target.station_prop) else null
		var barrier:Node2D=world._net_objects.get(int(expected.obstacle),null)
		var bar:=barrier.get_node_or_null("BarricadeProgress") as ColorRect if is_instance_valid(barrier) else null
		var seen_progress:=float(bar.size.x)/54.0 if is_instance_valid(bar) and bar.visible else 0.0
		var exact:=false
		var records:Array=world.mission_state.get("tasks",[])
		if records.size()>target.index:
			var record:Array=records[target.index]
			exact=absf(float(record[1])-float(expected.ratio))<.003
		var ok:=is_instance_valid(art) and exact
		if ok:
			ok=bool(art.arriving)==bool(expected.arriving) and absf(float(art.target)-float(expected.unload))<.004 and bool(target.done)==bool(expected.done)
		ok=ok and is_instance_valid(barrier)==bool(expected.barrier)
		if is_instance_valid(barrier):
			var visual:=barrier.get_node_or_null("EscortObstacleVisual")
			ok=ok and is_instance_valid(visual) and absf(seen_progress-float(expected.progress))<.02 and absf(float(visual.destination)-float(expected.progress))<.02
		var received_sample:=int(expected.sample)
		# Drive the actual Input path. Host receives identity-bound hold updates.
		if received_sample in [0,2]:
			ok=ok and world._escort_near_obstacle(world._get_local_player())
			press(true)
			world._tick_escort_client_hold()
			ok=ok and world._escort_hold_sent
		elif received_sample in [1,3]:
			press(false)
			world._tick_escort_client_hold()
			ok=ok and not world._escort_hold_sent
		if not ok:failures+=1
		print("CLIENT_ESCORT sample=",received_sample," barrier=",is_instance_valid(barrier)," progress=",seen_progress," arriving=",art.arriving if is_instance_valid(art) else false," unload=",art.target if is_instance_valid(art) else -1," done=",target.done," exact=",exact," ok=",ok)
		samples+=1
		expected={}
		network.send_client_weapon_action("qa_escort_sample",received_sample)
		if received_sample==6:
			print("CLIENT_ESCORT_RESULT samples=",samples," failures=",failures)
			await get_tree().create_timer(.7).timeout
			get_tree().quit(0 if samples==7 and failures==0 else 1)

func clear_enemies()->void:
	for enemy in world.enemies():
		if is_instance_valid(enemy):enemy.queue_free()
	await get_tree().process_frame

func approach(index:int,actor:PlayerEntity)->void:
	var jeep:Node2D=target.state.jeep
	for k in 800:
		actor.global_position=jeep.global_position
		target.tick(.25)
		if target.state.blocked_by_barricade:break
	assert(target.state.blocked_by_barricade and jeep.global_position.distance_to(Vector2(target.state.barricades[index].pos))<=90.1)

func advance(n:int)->void:
	var host:=world.players[0] as PlayerEntity
	var client:=world.players[1] as PlayerEntity
	await clear_enemies()
	match n:
		0:
			host.global_position=target.zone
			world._tick_station(0.0)
			assert(target.state.get("started",false))
			client.global_position=target.cargo[0].box.global_position
			target.tick(.1)
			client.global_position=target.dropoff
			target.tick(.1)
			host.global_position=target.state.escort_check_pos
			assert(world._open_field_terminal(host))
			var panel:Control=world._field_terminal
			for v in panel.puzzle.target:
				panel.cursor=int(v);panel.command("confirm")
			host.global_position+=Vector2(120,120)
			target.tick(float(target.route[1][3])+.1)
			assert(target.stage==2)
			approach(0,host)
			client.global_position=target.state.barricades[0].pos
			host.global_position=Vector2(target.state.barricades[0].pos)+Vector2(200,0)
		1:
			assert(world.escort_interactor_at(target.state.barricades[0].pos,120.0))
			target.tick(1.5)
			assert(absf(float(target.state.barricades[0].progress)-.5)<.001)
		2:
			assert(not world.escort_interactor_at(target.state.barricades[0].pos,120.0))
			target.tick(.5)
			assert(absf(float(target.state.barricades[0].progress)-.5)<.001)
		3:
			assert(world.escort_interactor_at(target.state.barricades[0].pos,120.0))
			target.tick(1.5)
			assert(bool(target.state.barricades[0].cleared))
			await get_tree().process_frame
		4:
			approach(1,host)
			host.global_position=target.state.barricades[1].pos
			press(true)
			await get_tree().process_frame
			target.tick(3.0)
			press(false)
			await get_tree().process_frame
			assert(bool(target.state.barricades[1].cleared))
			for k in 1600:
				host.global_position=target.state.jeep.global_position
				target.tick(.25)
				if target.state.get("unloading",false) or target.failed:break
			assert(bool(target.state.unloading) and not target.done)
			client.global_position=target.state.jeep.global_position
			host.global_position=Vector2(target.state.jeep.global_position)+Vector2(120,0)
		5:
			target.tick(4.0)
			assert(is_equal_approx(float(target.state.unload_progress),.5))
		6:
			client.global_position=Vector2(target.state.jeep.global_position)+Vector2(120,0)
			target.tick(1.0)
			assert(is_equal_approx(float(target.state.unload_progress),.5))
			client.global_position=target.state.jeep.global_position
			target.tick(4.0)
			assert(target.state.unload_progress==1.0 and not target.done)
			host.global_position=target.state.jeep.global_position
			assert(world._open_field_terminal(host))
			var panel:Control=world._field_terminal
			for v in panel.puzzle.target:
				panel.cursor=int(v);panel.command("confirm")
			target.tick(.1)
			assert(target.done and not target.failed)
	world._update_escort_visuals()
	world._update_station_markers()
	world._publish_mission_state(target)
	world._refresh_net_registry()
	var entry:Dictionary=target.state.barricades[0]
	if n==0:first_obstacle_id=int(entry.node.get_meta("net_id"))
	var art:=target.station_prop.get_node("EscortUnloadVisual")
	network.send_world_event("qa_escort_expected",{"sample":n,"obstacle":first_obstacle_id,"barrier":is_instance_valid(entry.node),"progress":float(entry.progress),"ratio":target.progress_ratio(),"arriving":art.arriving,"unload":art.target,"done":target.done})
	print("HOST_ESCORT sample=",n," progress=",entry.progress," arriving=",art.arriving," unload=",art.target," done=",target.done)
