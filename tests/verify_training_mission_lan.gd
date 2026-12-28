extends Node
## Confirm abstract fictional board states, client pickup, and controlled virtual completion.
const PORT:=17980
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
func _ready()->void:
	for arg in OS.get_cmdline_user_args():
		if arg=="--client":role="client"
	network=get_node("/root/NetworkManager")
	get_tree().current_scene=null
	network.client_weapon_action_received.connect(func(_peer,id,value):
		if id=="qa_training_sample":ack=maxi(ack,int(value)))
	network.world_event_received.connect(func(id,payload):
		if id=="qa_training_expected":
			expected=payload.duplicate(true);received_at=Time.get_ticks_msec())
	started_at=Time.get_ticks_msec()
	if role=="host":assert(network.host_game(PORT)==OK)
	else:assert(network.join_game("127.0.0.1",PORT)==OK)

func _process(_delta:float)->void:
	var now:=Time.get_ticks_msec()
	if now-started_at>110000:
		push_error(role+" training LAN timeout")
		get_tree().quit(1);return
	if role=="host" and first==0 and network.get_connected_peer_count()==1 and network.players_info.size()==2:
		var seed_value:=-1
		for seed in range(1,81):
			if not MissionGenerator.generate_summary(seed,2).stations.any(func(st):return st.objective.mode=="defuse"):continue
			var plan:=MissionGenerator.generate(seed,2)
			if plan.stations.any(func(st):return st.objective.mode=="defuse" and not plan.mission_sites.get(st.index,{}).is_empty()):seed_value=seed;break
		if seed_value<0:get_tree().quit(1);return
		first=1;network.start_operation(seed_value,2,{1:["pistol"],2:["pistol"]})
	if not is_instance_valid(world):
		world=get_tree().current_scene as MissionWorld
		if not is_instance_valid(world):return
		world.set_process(false);world._end_intro();world.phase="station"
		for obj in world.objectives:
			if obj.mode=="defuse":
				target=obj;break
		assert(target!=null)
		var site:Dictionary=world.plan.mission_sites.get(target.index,{})
		if site.is_empty() or site.stage_points.size()!=3:failures+=1
		print("TRAINING_SITE_HASH ",hash([site.get("parts",[]),site.get("stage_points",[])]))
		print(role," TRAINING_LAN_READY index=",target.index)
	if role=="host":
		if ack==step and step<6:
			step+=1;advance(step)
		elif ack==6:
			if final_at==0:final_at=now
			elif now-final_at>700:
				print("HOST_TRAINING_RESULT samples=7 failures=",failures)
				get_tree().quit(1 if failures else 0)
	else:
		if samples==0 and expected.is_empty() and now-last_ready>700:
			last_ready=now;network.send_client_weapon_action("qa_training_sample",-1)
		if expected.is_empty() or now-received_at<1200:return
		var states:Array[int]=[]
		var visuals:=0
		for node in world._net_objects.values():
			if not is_instance_valid(node) or not node is Sprite2D:continue
			if node.texture and node.texture.resource_path.begins_with("res://assets/missions/training_board_"):
				states.append(int(node.texture.resource_path.get_file().get_basename().get_slice("_",2)))
				if is_instance_valid(node.get_node_or_null("TrainingBoardVisual")):visuals+=1
		states.sort()
		var records:Array=world.mission_state.get("tasks",[])
		var exact:=false
		if records.size()>target.index:
			var record:Array=records[target.index]
			exact=absf(float(record[1])-float(expected.ratio))<.003 and Vector2(record[3]).distance_to(Vector2(expected.pin))<.1
		var local:=world._get_local_player()
		var cargo:=bool(local.carrying_cargo)
		var cargo_path:=local.cargo_texture.resource_path if local.cargo_texture else ""
		var ok:bool=exact and states==expected.states and visuals==states.size() and cargo==bool(expected.cargo) and (not cargo or cargo_path.ends_with("scanner.svg")) and bool(target.done)==bool(expected.done)
		var received_sample:=int(expected.sample)
		print("CLIENT_TRAINING sample=",received_sample," states=",states," visuals=",visuals," cargo=",cargo," done=",target.done," exact=",exact," ok=",ok)
		if not ok:failures+=1
		samples+=1;expected={}
		network.send_client_weapon_action("qa_training_sample",received_sample)
		if received_sample==6:
			print("CLIENT_TRAINING_RESULT samples=",samples," failures=",failures)
			await get_tree().create_timer(.7).timeout
			get_tree().quit(0 if samples==7 and failures==0 else 1)

func clear_enemies()->void:
	for enemy in world.enemies():
		if is_instance_valid(enemy):enemy.queue_free()
	await get_tree().process_frame

func advance(n:int)->void:
	var host:=world.players[0] as PlayerEntity
	var client:=world.players[1] as PlayerEntity
	await clear_enemies()
	match n:
		0:
			# Isolate purely fictional symbol exercise, no projectile or device test.
			for node in target.state.get("mines",[]):
				if is_instance_valid(node):node.queue_free()
			await get_tree().process_frame
			host.global_position=target.zone
			world._tick_station(0.0)
			assert(target.state.get("started",false))
			client.global_position=target.cargo[0].box.global_position;target.tick(.1)
			assert(client.carrying_cargo)
		1:
			client.global_position=target.dropoff;target.tick(.1)
			assert(target.stage==1 and not client.carrying_cargo)
			host.global_position=target.zone
		2:
			client.global_position=target.state.training_terminal_pos;target.tick(2.5)
			assert(target.stage_time==0.0)
		3:
			host.global_position=target.state.training_terminal_pos
			assert(world._open_field_terminal(host))
			var panel:Control=world._field_terminal
			for i in panel.puzzle.target.size():
				panel.cursor=int(panel.puzzle.target[i]);panel.command("confirm")
			host.global_position+=Vector2(120,120);target.tick(12.1)
			assert(target.state.training_step==2)
		4:
			target.tick(6.1)
			assert(target.stage==2 and target.state.training_step==0)
		5:
			host.global_position=target.state.training_terminal_pos
			assert(world._open_field_terminal(host))
			var panel:Control=world._field_terminal
			for i in panel.puzzle.values.size():
				panel.cursor=i
				while int(panel.puzzle.values[i])!=int(panel.puzzle.target[i]):panel.command("up")
			panel.command("confirm")
			host.global_position+=Vector2(120,120);target.tick(18.1)
			assert(target.stage==3 and not target.done)
		6:
			target.tick(.1)
			assert(target.done and not target.failed)
	world._update_station_markers();world._publish_mission_state(target);world._refresh_net_registry()
	var pin:Vector2=world._objective_map_data(target.index,target).pos
	var states:Array[int]=[]
	for node in target.state.get("training_boards",[]):
		if is_instance_valid(node):states.append(int(node.texture.resource_path.get_file().get_basename().get_slice("_",2)))
	states.sort()
	network.send_world_event("qa_training_expected",{"sample":n,"ratio":target.progress_ratio(),"pin":pin,"states":states,"cargo":client.carrying_cargo,"done":target.done})
	print("HOST_TRAINING sample=",n," states=",states," cargo=",client.carrying_cargo," done=",target.done)
