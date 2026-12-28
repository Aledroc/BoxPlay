extends Node
## Confirm fictional trail marker render, client sample receipt, and controlled virtual final state.
const PORT:=17978
const SEED:=7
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
		if id=="qa_nests_sample":ack=maxi(ack,int(value)))
	network.world_event_received.connect(func(id,payload):
		if id=="qa_nests_expected":
			expected=payload.duplicate(true);received_at=Time.get_ticks_msec())
	started_at=Time.get_ticks_msec()
	if role=="host":assert(network.host_game(PORT)==OK)
	else:assert(network.join_game("127.0.0.1",PORT)==OK)

func _process(_delta:float)->void:
	var now:=Time.get_ticks_msec()
	if now-started_at>110000:
		push_error(role+" nests LAN timeout")
		get_tree().quit(1);return
	if role=="host" and first==0 and network.get_connected_peer_count()==1 and network.players_info.size()==2:
		var seed_value:=-1
		for seed in range(1,81):
			if not MissionGenerator.generate_summary(seed,4).stations.any(func(st):return st.objective.mode=="nests"):continue
			var plan:=MissionGenerator.generate(seed,4)
			if plan.stations.any(func(st):return st.objective.mode=="nests" and not plan.mission_sites.get(st.index,{}).is_empty()):seed_value=seed;break
		if seed_value<0:get_tree().quit(1);return
		first=1;network.start_operation(seed_value,4,{1:["pistol"],2:["pistol"]})
	if not is_instance_valid(world):
		world=get_tree().current_scene as MissionWorld
		if not is_instance_valid(world):return
		world.set_process(false);world._end_intro();world.phase="station"
		for obj in world.objectives:
			if obj.mode=="nests":
				target=obj;break
		assert(target!=null)
		var site:Dictionary=world.plan.mission_sites.get(target.index,{})
		if site.is_empty() or site.trace_points.size()!=3:failures+=1
		print("NEST_FOREST_HASH ",hash([site.get("parts",[]),site.get("trace_points",[]),site.get("access_path",[])]))
		print(role," NESTS_LAN_READY index=",target.index)
	if role=="host":
		if ack==step and step<6:
			step+=1;advance(step)
		elif ack==6:
			if final_at==0:final_at=now
			elif now-final_at>700:
				print("HOST_NESTS_RESULT samples=7 failures=",failures)
				get_tree().quit(1 if failures else 0)
	else:
		if samples==0 and expected.is_empty() and now-last_ready>700:
			last_ready=now;network.send_client_weapon_action("qa_nests_sample",-1)
		if expected.is_empty() or now-received_at<1200:return
		var paths:Dictionary={}
		var marks:=0
		for node in world._net_objects.values():
			if not is_instance_valid(node):continue
			if node is Sprite2D and node.texture and node.texture.resource_path.ends_with("spore_trace_checked.svg") and node.visible:marks+=1
			var scene:Node=node.get_node_or_null("NestSceneVisual")
			if is_instance_valid(scene):paths[scene.art.texture.resource_path]=true
		var records:Array=world.mission_state.get("tasks",[])
		var exact:=false
		if records.size()>target.index:
			var record:Array=records[target.index]
			exact=absf(float(record[1])-float(expected.ratio))<.003 and Vector2(record[3]).distance_to(Vector2(expected.pin))<.1
		var local:=world._get_local_player()
		var cargo:=bool(local.carrying_cargo)
		var cargo_path:=local.cargo_texture.resource_path if local.cargo_texture else ""
		var ok:=exact and marks==int(expected.marks) and paths.size()==int(expected.variants) and cargo==bool(expected.cargo) and (not cargo or cargo_path.ends_with("sample.svg")) and bool(target.done)==bool(expected.done)
		var received_sample:=int(expected.sample)
		print("CLIENT_NESTS sample=",received_sample," marks=",marks," variants=",paths.size()," cargo=",cargo," done=",target.done," exact=",exact," ok=",ok)
		if not ok:failures+=1
		samples+=1;expected={}
		network.send_client_weapon_action("qa_nests_sample",received_sample)
		if received_sample==6:
			print("CLIENT_NESTS_RESULT samples=",samples," failures=",failures)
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
	var points:Array=target.state.trace_points
	match n:
		0:
			host.global_position=target.zone
			world._tick_station(0.0)
			assert(target.state.get("started",false))
			client.global_position=points[2];target.tick(.1)
			assert(target.state.traces==0)
			host.global_position=target.zone
			assert(world._open_field_terminal(host))
			var panel:Control=world._field_terminal
			for i in panel.puzzle.values.size():
				panel.cursor=i
				while int(panel.puzzle.values[i])!=int(panel.puzzle.target[i]):panel.command("up")
			panel.command("confirm")
			assert(target.state.trace_terminal_started)
		1:
			client.global_position=points[0];target.tick(.1)
			assert(target.state.traces==1)
		2:
			client.global_position=points[1];target.tick(.1)
			assert(target.state.traces==2)
		3:
			client.global_position=points[2];target.tick(.1)
			assert(target.state.traces==3 and target.stage==1 and target.cargo.size()==1)
		4:
			client.global_position=target.cargo[0].box.global_position;target.tick(.1)
			assert(client.carrying_cargo and client.cargo_texture.resource_path.ends_with("sample.svg"))
		5:
			client.global_position=target.dropoff;target.tick(.1)
			await clear_enemies()
			host.global_position=target.checkpoint;target.tick(float(target.route[2][3])+.1)
			await clear_enemies()
			target.tick(.1)
			assert(target.stage==2 and target.state.trace_analysis_ready)
			assert(world._open_field_terminal(host))
			var panel:Control=world._field_terminal
			for v in panel.puzzle.target:
				var center:float=(float(v)+1.)/5.
				while absf(panel._timing_position-center)>.026:
					panel.command("right" if panel._timing_position<center else "left")
				panel.command("confirm")
			target.tick(.1)
			assert(target.stage==3 and not client.carrying_cargo)
		6:
			# Controlled fictional state: no shooting, damage or strike calls.
			for nest in target.state.nests:
				nest.destroyed=true
				nest.node.queue_free()
			await get_tree().process_frame
			target.tick(.1)
			assert(target.done and not target.failed)
	world._update_station_markers();world._publish_mission_state(target);world._refresh_net_registry()
	var pin:Vector2=world._objective_map_data(target.index,target).pos
	network.send_world_event("qa_nests_expected",{"sample":n,"ratio":target.progress_ratio(),"pin":pin,"marks":target.state.traces,"variants":0 if target.done else 3,"cargo":client.carrying_cargo,"done":target.done})
	print("HOST_NESTS sample=",n," marks=",target.state.traces," cargo=",client.carrying_cargo," done=",target.done)
