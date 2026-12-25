extends Node
## A real ENet pair receives the host's fictional upload state: actual client
## battery pickup, presence, pause, acknowledgement, interruption and finish.
const PORT:=17974
const SEED:=13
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
		if id=="qa_upload_sample":ack=maxi(ack,int(value)))
	network.world_event_received.connect(func(id,payload):
		if id=="qa_upload_expected":
			expected=payload.duplicate(true);received_at=Time.get_ticks_msec())
	started_at=Time.get_ticks_msec()
	if role=="host":assert(network.host_game(PORT)==OK)
	else:assert(network.join_game("127.0.0.1",PORT)==OK)

func _process(_delta:float)->void:
	var now:=Time.get_ticks_msec()
	if now-started_at>110000:
		push_error(role+" upload LAN timeout")
		get_tree().quit(1);return
	if role=="host" and first==0 and network.get_connected_peer_count()==1 and network.players_info.size()==2:
		first=1;network.start_operation(SEED,4,{1:["pistol"],2:["pistol"]})
	if not is_instance_valid(world):
		world=get_tree().current_scene as MissionWorld
		if not is_instance_valid(world):return
		world.set_process(false);world._end_intro();world.phase="station"
		for obj in world.objectives:
			if obj.mode=="upload":
				target=obj;break
		assert(target!=null)
		print(role," UPLOAD_LAN_READY index=",target.index)
	world._update_upload_visuals()
	if role=="host":
		if ack==step and step<7:
			step+=1;advance(step)
		elif ack==7:
			if final_at==0:final_at=now
			elif now-final_at>700:
				print("HOST_UPLOAD_RESULT samples=8 failures=",failures)
				get_tree().quit(1 if failures else 0)
	else:
		if samples==0 and expected.is_empty() and now-last_ready>700:
			last_ready=now;network.send_client_weapon_action("qa_upload_sample",-1)
		if expected.is_empty() or now-received_at<1200:return
		var art:=target.station_prop.get_node_or_null("UploadTerminalVisual") if is_instance_valid(target.station_prop) else null
		var exact:=false
		var records:Array=world.mission_state.get("tasks",[])
		if records.size()>target.index:
			var record:Array=records[target.index]
			exact=absf(float(record[1])-float(expected.ratio))<.003
		var local:=world._get_local_player()
		var cargo:=bool(local.carrying_cargo)
		var art_path:=local.cargo_texture.resource_path if local.cargo_texture else ""
		var ok:=is_instance_valid(art) and exact
		if ok:
			ok=bool(art.powered)==bool(expected.powered) and absf(art.progress-float(expected.progress))<.004 and bool(art.online)==bool(expected.online) and bool(art.jammed)==bool(expected.jammed) and bool(art.acknowledge)==bool(expected.confirm) and bool(target.done)==bool(expected.done)
		ok=ok and cargo==bool(expected.cargo) and (not cargo or art_path.ends_with("battery.svg"))
		if not ok:failures+=1
		var received_sample:=int(expected.sample)
		print("CLIENT_UPLOAD sample=",received_sample," cargo=",cargo," progress=",art.progress if is_instance_valid(art) else -1," online=",art.online if is_instance_valid(art) else false," jam=",art.jammed if is_instance_valid(art) else false," ack=",art.acknowledge if is_instance_valid(art) else false," done=",target.done," exact=",exact," ok=",ok)
		samples+=1;expected={}
		network.send_client_weapon_action("qa_upload_sample",received_sample)
		if received_sample==7:
			print("CLIENT_UPLOAD_RESULT samples=",samples," failures=",failures)
			await get_tree().create_timer(.7).timeout
			get_tree().quit(0 if samples==8 and failures==0 else 1)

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
			host.global_position=target.zone
			world._tick_station(0.0)
			assert(target.state.get("started",false))
			client.global_position=target.cargo[0].box.global_position;target.tick(.1)
			assert(client.carrying_cargo)
		1:
			client.global_position=target.dropoff;target.tick(.1)
			host.global_position=target.checkpoint;target.tick(float(target.route[1][3])+.1)
			host.global_position=target.zone+Vector2(120,0);client.global_position=host.global_position
			assert(target.stage==2 and target.state.progress==0.0)
		2:
			client.global_position=target.zone;target.tick(4.0)
			assert(target.state.online and target.state.progress>0)
		3:
			client.global_position=target.zone+Vector2(120,0)
			var before:float=target.state.progress;target.tick(5.0)
			assert(is_equal_approx(float(target.state.progress),before) and not target.state.online)
		4:
			client.global_position=target.zone;target.tick(10.0)
			assert(target.state.packets==1 and target.state.ack_delay>0)
		5:
			var intruder:=world.spawn_zombie(target.zone)
			var before:float=target.state.progress;target.tick(2.0)
			assert(target.state.jammed and is_equal_approx(float(target.state.progress),before))
			if is_instance_valid(intruder):intruder.queue_free()
		6:
			client.global_position=target.zone;target.tick(1.3);target.tick(12.0)
			assert(target.state.packets==2 and target.state.ack_delay>0)
		7:
			client.global_position=target.zone;target.tick(1.3);target.tick(12.0)
			assert(target.done and not target.failed and target.state.packets==3)
	world._update_upload_visuals();world._update_station_markers();world._publish_mission_state(target);world._refresh_net_registry()
	var art:=target.station_prop.get_node("UploadTerminalVisual")
	network.send_world_event("qa_upload_expected",{"sample":n,"ratio":target.progress_ratio(),"progress":art.progress,"powered":art.powered,"online":art.online,"jammed":art.jammed,"confirm":art.acknowledge,"cargo":client.carrying_cargo,"done":target.done})
	print("HOST_UPLOAD sample=",n," progress=",art.progress," online=",art.online," jam=",art.jammed," ack=",art.acknowledge," cargo=",client.carrying_cargo," done=",target.done)
