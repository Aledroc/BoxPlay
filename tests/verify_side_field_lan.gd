extends Node
## Peaceful field diary handoff and a separate real disconnect case.
const PORT:=17988
const SEED:=3
var role:="host"
var disconnect_case:=false
var network:Node
var world:MissionWorld
var target:RefCounted
var job_index:=-1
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
var disconnect_started:=0
func _ready()->void:
	for arg in OS.get_cmdline_user_args():
		if arg=="--client":role="client"
		if arg=="--disconnect":disconnect_case=true
	network=get_node("/root/NetworkManager")
	get_tree().current_scene=null
	network.client_ping_requested.connect(func(_peer,target_pos):
		if target_pos.x==-10000.:ack=maxi(ack,roundi(target_pos.y)))
	network.world_event_received.connect(func(id,payload):
		if id=="qa_field_expected":expected=payload.duplicate(true);received_at=Time.get_ticks_msec())
	started_at=Time.get_ticks_msec()
	var port:=PORT+int(disconnect_case)
	if role=="host":assert(network.host_game(port)==OK)
	else:assert(network.join_game("127.0.0.1",port)==OK)

func _process(_delta:float)->void:
	var now:=Time.get_ticks_msec()
	if now-started_at>110000:
		push_error(role+" field LAN timeout");get_tree().quit(1);return
	if role=="host" and first==0 and network.get_connected_peer_count()==1 and network.players_info.size()==2:
		first=1;network.start_operation(SEED,2,{1:["pistol"],2:["pistol"]})
	if not is_instance_valid(world):
		world=get_tree().current_scene as MissionWorld
		if not is_instance_valid(world):return
		world.set_process(false);world._end_intro();world.phase="station"
		for i in world.side_jobs.size():
			var job=world.side_jobs[i]
			if job.id=="side_sam":target=job;job_index=i;break
		assert(target!=null)
		if role=="host" and network.client_ping_requested.is_connected(world._on_client_ping_requested):
			network.client_ping_requested.disconnect(world._on_client_ping_requested)
		print(role," SIDE_FIELD_LAN_READY index=",job_index)
	if role=="host":
		if disconnect_case and step==3:
			if disconnect_started==0:disconnect_started=now
			if network.get_connected_peer_count()==0 and target.carrier_slot==0 and target.book.visible:
				complete_after_disconnect();return
			if now-disconnect_started>22000:
				push_error("actual disconnect did not release diary");get_tree().quit(1)
			return
		if ack==step and step<6:
			step+=1;advance(step)
		elif ack==6:
			if final_at==0:final_at=now
			elif now-final_at>700:
				print("HOST_SIDE_FIELD_RESULT samples=7 failures=",failures)
				get_tree().quit(1 if failures else 0)
	else:
		if samples==0 and expected.is_empty() and now-last_ready>700:
			last_ready=now;network.send_client_ping(Vector2(-10000.,-1.))
		if expected.is_empty() or now-received_at<1450:return
		var packet:PackedByteArray=world.mission_state.get("opt",PackedByteArray())
		var row:Dictionary=world._hud.optional_rows[job_index]
		var total_size:=0
		for job in world.side_jobs:total_size+=int(job.wire_size())
		var pin:Vector2=target.pin()
		var carried_ok:=true
		if target.carrier_slot>0:
			var carrier:=world._get_player_by_index(target.carrier_slot)
			carried_ok=is_instance_valid(carrier) and carrier.carrying_cargo and not carrier.carrying_shell and carrier.cargo_texture!=null and carrier.cargo_texture.resource_path.ends_with("side_field_diary.svg")
		var ok:bool=packet.size()==total_size and target.ready and target.stage==int(expected.stage) and target.carrier_slot==int(expected.carrier) and target.done==bool(expected.done) and row.done==target.done and target.rings().size()==int(expected.rings) and pin.distance_to(expected.pin)<.3 and absf(float(target.progress())-float(expected.progress))<.004 and target.book.visible==bool(expected.visible) and target.desk.texture.resource_path.get_file()==str(expected.art) and carried_ok
		var received_sample:=int(expected.sample)
		print("CLIENT_SIDE_FIELD sample=",received_sample," stage=",target.stage," carrier=",target.carrier_slot," book=",target.book.visible," held_art=",carried_ok," ok=",ok)
		if not ok:failures+=1
		samples+=1;expected={}
		network.send_client_ping(Vector2(-10000.,float(received_sample)))
		if received_sample==3:
			if disconnect_case:
				print("CLIENT_SIDE_FIELD_DISCONNECT carrying=",carried_ok," failures=",failures)
				await get_tree().create_timer(.25).timeout
				network.disconnect_network()
				get_tree().quit(0 if failures==0 else 1);return
			var event:=InputEventKey.new();event.keycode=KEY_G;event.pressed=true
			var local:=world._get_local_player()
			assert(local.carrying_cargo and local.cargo_texture.resource_path.ends_with("side_field_diary.svg"))
			world._unhandled_input(event)
		if received_sample==6:
			print("CLIENT_SIDE_FIELD_RESULT samples=",samples," failures=",failures)
			await get_tree().create_timer(.7).timeout
			get_tree().quit(0 if samples==7 and failures==0 else 1)

func complete_after_disconnect()->void:
	var host:=world.players[0] as PlayerEntity
	var drop:Vector2=target.book_pos
	print("HOST_SIDE_FIELD_DISCONNECTED peers=",network.get_connected_peer_count()," dropped=",drop," visible=",target.book.visible)
	host.global_position=drop;world._tick_side_objectives(.1)
	var recovered:bool=target.carrier==host and host.carrying_cargo
	host.global_position=target.receiver_pos;world._tick_side_objectives(.1)
	world._tick_side_objectives(2.1)
	var completed:bool=target.done and not host.carrying_cargo
	world._evacuated_slots.clear();world._evacuated_slots.append(host.player_index)
	var summary:=world.build_mission_summary(true,false)
	var good:bool=recovered and completed and int(summary.xp_breakdown.side_bonus)==200
	print("HOST_SIDE_FIELD_DISCONNECT_RESULT recovered=",recovered," completed=",completed," xp=",summary.xp_breakdown.side_bonus," ok=",good)
	get_tree().quit(0 if good else 1)

func advance(n:int)->void:
	var host:=world.players[0] as PlayerEntity
	var client:=world.players[1] as PlayerEntity
	var far:Vector2=target.zone+Vector2(220,180)
	for enemy in world.enemies():
		if is_instance_valid(enemy):enemy.queue_free()
	await get_tree().process_frame
	if n!=4:
		host.global_position=far;client.global_position=far
	match n:
		0:
			await get_tree().create_timer(.3).timeout
			world._tick_side_objectives(.5)
			assert(target.ready)
		1:
			client.global_position=target.zone;world._tick_side_objectives(2.)
			client.global_position=far;world._tick_side_objectives(4.)
			assert(target.stage==0 and target.elapsed==2.)
		2:
			host.global_position=target.zone;world._tick_side_objectives(2.)
			assert(target.stage==1 and target.book.visible)
		3:
			client.global_position=target.book_pos;world._tick_side_objectives(.1)
			assert(target.carrier==client and client.carrying_cargo)
		4:
			await get_tree().create_timer(.45).timeout
			assert(target.carrier_slot==0 and target.book.visible and not client.carrying_cargo)
			host.global_position=target.book_pos;world._tick_side_objectives(.1)
			assert(target.carrier==host and host.carrying_cargo)
		5:
			host.global_position=target.receiver_pos;world._tick_side_objectives(.1)
			assert(target.stage==2 and target.book.visible and not host.carrying_cargo)
			world._tick_side_objectives(1.)
		6:
			client.global_position=target.receiver_pos;world._tick_side_objectives(1.)
			assert(target.done and target.stage==3)
			world._evacuated_slots.clear();world._evacuated_slots.append(client.player_index)
			world.build_mission_summary(true,false)
			var result:=world.network_mission_result()
			var good:bool=int(result.xp_by_slot[client.player_index].side_bonus)==200 and int(result.xp_by_slot[host.player_index].side_bonus)==0
			print("HOST_SIDE_FIELD reward host=",result.xp_by_slot[host.player_index].side_bonus," client=",result.xp_by_slot[client.player_index].side_bonus," ok=",good)
			if not good:failures+=1
	world._apply_side_rows();world._publish_mission_state(null)
	network.send_world_event("qa_field_expected",{"sample":n,"stage":target.stage,"done":target.done,"visible":target.book.visible,"art":target.desk.texture.resource_path.get_file(),"carrier":target.carrier_slot,"rings":target.rings().size(),"pin":target.pin(),"progress":target.progress()})
	print("HOST_SIDE_FIELD sample=",n," stage=",target.stage," carrier=",target.carrier_slot," progress=",target.progress())
