extends Node
## Peaceful optional search/escort on two actual ENet processes.
const PORT:=17991
const INSPECT:=preload("res://tests/inspect_puzzle_driver.gd")
const AUDIT:=preload("res://tests/audit_puzzle_driver.gd")
const SEED:=3
var role:="host"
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
func _ready()->void:
	for arg in OS.get_cmdline_user_args():
		if arg=="--client":role="client"
	network=get_node("/root/NetworkManager")
	get_tree().current_scene=null
	network.client_ping_requested.connect(func(_peer,target_pos):
		if target_pos.x==-10000.:ack=maxi(ack,roundi(target_pos.y)))
	network.world_event_received.connect(func(id,payload):
		if id=="qa_mia_expected":expected=payload.duplicate(true);received_at=Time.get_ticks_msec())
	started_at=Time.get_ticks_msec()
	if role=="host":assert(network.host_game(PORT)==OK)
	else:assert(network.join_game("127.0.0.1",PORT)==OK)

func _process(_delta:float)->void:
	var now:=Time.get_ticks_msec()
	if now-started_at>110000:
		push_error(role+" MIA LAN timeout");get_tree().quit(1);return
	if role=="host" and first==0 and network.get_connected_peer_count()==1 and network.players_info.size()==2:
		first=1;network.start_operation(2,2,{1:["pistol"],2:["pistol"]})
	if not is_instance_valid(world):
		world=get_tree().current_scene as MissionWorld
		if not is_instance_valid(world):return
		world.set_process(false);world._end_intro();world.phase="station"
		for i in world.side_jobs.size():
			var job=world.side_jobs[i]
			if job.id=="side_mia":target=job;job_index=i;break
		assert(target!=null)
		if role=="host" and network.client_ping_requested.is_connected(world._on_client_ping_requested):
			network.client_ping_requested.disconnect(world._on_client_ping_requested)
		var entry:Dictionary={}
		for candidate_entry in world.plan.side_objectives:
			if candidate_entry.id=="side_mia" and Vector2(candidate_entry.pos)==target.zone:entry=candidate_entry;break
		var site:Dictionary=world.plan.mission_side_sites.get(entry.get("index",-1),{})
		if site.is_empty() or site.parcel_points.size()!=2:failures+=1
		print("MIA_SITE_HASH ",hash([site.get("parts",[]),site.get("parcel_points",[])]))
		print(role," SIDE_MIA_LAN_READY index=",job_index)
	if role=="host":
		if ack==step and step<6:
			step+=1;advance(step)
		elif ack==6:
			if final_at==0:final_at=now
			elif now-final_at>700:
				print("HOST_SIDE_MIA_RESULT samples=7 failures=",failures)
				get_tree().quit(1 if failures else 0)
	else:
		if samples==0 and expected.is_empty() and now-last_ready>700:
			last_ready=now;network.send_client_ping(Vector2(-10000.,-1.))
		if expected.is_empty() or now-received_at<1400:return
		var art:String=target.sign.texture.resource_path.get_file()
		var portrait:=target.scout.get_node("Portrait") as Sprite2D
		var packet:PackedByteArray=world.mission_state.get("opt",PackedByteArray())
		var row:Dictionary=world._hud.optional_rows[job_index]
		var total_size:=0
		for job in world.side_jobs:total_size+=int(job.wire_size())
		var pin:Vector2=target.pin()
		var ok:bool=packet.size()==total_size and target.ready and target.stage==int(expected.stage) and target.scout.visible==bool(expected.visible) and target.done==bool(expected.done) and art==str(expected.art) and row.done==target.done and target.rings().size()==int(expected.rings) and pin.distance_to(expected.pin)<.3 and absf(float(target.progress())-float(expected.progress))<.004 and portrait.texture.resource_path.ends_with("rescue_walk_atlas.svg") and portrait.region_rect.size==Vector2(144,192)
		var received_sample:=int(expected.sample)
		print("CLIENT_SIDE_MIA sample=",received_sample," stage=",target.stage," pos=",target.scout.global_position," pin=",pin," visible=",target.scout.visible," row=",row.status.text," ok=",ok)
		if not ok:failures+=1
		samples+=1;expected={}
		network.send_client_ping(Vector2(-10000.,float(received_sample)))
		if received_sample==6:
			print("CLIENT_SIDE_MIA_RESULT samples=",samples," failures=",failures)
			await get_tree().create_timer(.7).timeout
			get_tree().quit(0 if samples==7 and failures==0 else 1)

func advance(n:int)->void:
	var host:=world.players[0] as PlayerEntity
	var client:=world.players[1] as PlayerEntity
	var far:Vector2=target.zone+Vector2(220,180)
	for enemy in world.enemies():
		if is_instance_valid(enemy):enemy.queue_free()
	await get_tree().process_frame
	host.global_position=far;client.global_position=far
	match n:
		0:
			await get_tree().create_timer(.3).timeout
			world._tick_side_objectives(.5)
			assert(target.ready)
		1:
			host.global_position=target.trace
			assert(world._open_field_terminal(host))
			var panel:Control=world._field_terminal
			assert(INSPECT.solve(panel,true))
			world._tick_side_objectives(1.5)
			assert(target.stage==0 and target.elapsed==1.5)
		2:
			host.global_position=target.trace;world._tick_side_objectives(1.5)
			assert(target.stage==1 and target.scout.visible)
		3:
			client.global_position=target.scout.global_position;world._tick_side_objectives(3.)
			assert(target.stage==1)
			assert(world._claim_nearest_rescue(client))
			assert(target.stage==2)
		4:
			var before:Vector2=target.scout.global_position
			client.input_locked=true;world._tick_side_objectives(4.);client.input_locked=false
			assert(target.scout.global_position==before)
		5:
			var before:Vector2=target.scout.global_position
			client.global_position=target.meeting
			world._tick_side_objectives(.8)
			assert(target.scout.global_position.distance_to(before)>10. and not target.done)
		6:
			for i in 150:
				client.global_position=target.meeting
				world._tick_side_objectives(.15)
				if target.stage==3:break
			assert(target.stage==3 and not target.done)
			host.global_position=target.meeting
			assert(world._open_field_terminal(host))
			assert(AUDIT.solve(world._field_terminal))
			world._tick_side_objectives(.1)
			assert(target.done and target.stage==3)
			world._evacuated_slots.clear();world._evacuated_slots.append(host.player_index)
			world.build_mission_summary(true,false)
			var result:=world.network_mission_result()
			var good:bool=int(result.xp_by_slot[client.player_index].side_bonus)==0 and int(result.xp_by_slot[host.player_index].side_bonus)==150
			print("HOST_SIDE_MIA reward host=",result.xp_by_slot[host.player_index].side_bonus," client=",result.xp_by_slot[client.player_index].side_bonus," ok=",good)
			if not good:failures+=1
	world._apply_side_rows();world._publish_mission_state(null)
	network.send_world_event("qa_mia_expected",{"sample":n,"stage":target.stage,"done":target.done,"visible":target.scout.visible,"art":target.sign.texture.resource_path.get_file(),"rings":target.rings().size(),"pin":target.pin(),"progress":target.progress()})
	print("HOST_SIDE_MIA sample=",n," stage=",target.stage," progress=",target.progress()," pos=",target.scout.global_position)
