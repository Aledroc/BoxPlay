extends Node
## Peaceful parallel flag logistics; actual ENet leave/recovery case.
const PORT:=17990
const SEED:=777
var role:="host"
var disconnect_case:=false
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
		if id=="qa_capture_coop_expected":expected=payload.duplicate(true);received_at=Time.get_ticks_msec())
	started_at=Time.get_ticks_msec()
	var port:=PORT+int(disconnect_case)
	if role=="host":assert(network.host_game(port)==OK)
	else:assert(network.join_game("127.0.0.1",port)==OK)

func _process(_delta:float)->void:
	var now:=Time.get_ticks_msec()
	if now-started_at>110000:
		push_error(role+" capture coop timeout");get_tree().quit(1);return
	if role=="host" and first==0 and network.get_connected_peer_count()==1 and network.players_info.size()==2:
		first=1;network.start_operation(SEED,2,{1:["pistol"],2:["pistol"]})
	if not is_instance_valid(world):
		world=get_tree().current_scene as MissionWorld
		if not is_instance_valid(world):return
		world.set_process(false);world._end_intro();world.phase="station"
		for task in world.objectives:
			if task.mode=="flag":target=task;break
		assert(target!=null)
		if role=="host" and network.client_ping_requested.is_connected(world._on_client_ping_requested):
			network.client_ping_requested.disconnect(world._on_client_ping_requested)
		print(role," CAPTURE_COOP_LAN_READY index=",target.index)
	if not world.is_inside_tree():return
	world._update_capture_flag_visuals()
	if role=="host":
		if step==99:return
		if disconnect_case and step==1:
			if disconnect_started==0:disconnect_started=now
			if network.get_connected_peer_count()==0 and not target.cargo.is_empty() and not is_instance_valid(target.cargo[0].carrier) and target.cargo[0].box.visible:
				step=99;complete_after_disconnect();return
			if now-disconnect_started>22000:
				push_error("actual disconnect did not release flag");get_tree().quit(1)
			return
		if ack==step and step<6:
			step+=1;advance(step)
		elif ack==6:
			if final_at==0:final_at=now
			elif now-final_at>700:
				print("HOST_CAPTURE_COOP_RESULT samples=7 failures=",failures)
				get_tree().quit(1 if failures else 0)
	else:
		if samples==0 and expected.is_empty() and now-last_ready>700:
			last_ready=now;network.send_client_ping(Vector2(-10000.,-1.))
		if expected.is_empty() or now-received_at<2200:return
		var art:Node=target.station_prop.get_node_or_null("CaptureFlagVisual") if is_instance_valid(target.station_prop) else null
		if is_instance_valid(art) and absf(art.lift-float(expected.lift))>.03 and now-received_at<8500:return
		var local:=world._get_local_player()
		var have_cargo:=bool(local.carrying_cargo)
		var art_path:String=local.cargo_texture.resource_path if local.cargo_texture else ""
		var records:Array=world.mission_state.get("tasks",[])
		var exact:=false
		if records.size()>target.index:exact=absf(float(records[target.index][1])-float(expected.ratio))<.003
		var roles:=world._capture_role_pins()
		var roles_good:bool=roles.size()==expected.roles.size()
		for desired in expected.roles:
			var found:=false
			for r in roles:
				if int(r.role)==int(desired.role) and Vector2(r.pos).distance_to(Vector2(desired.pos))<.25:found=true;break
			roles_good=roles_good and found
		var marker_confirmed:=false
		for node in world._net_objects.values():
			if is_instance_valid(node) and node is Sprite2D and node.texture and node.texture.resource_path.ends_with("route_marker_checked.svg") and node.global_position.distance_to(Vector2(expected.site))<1.:
				marker_confirmed=true
				break
		var ok:bool=exact and roles_good and marker_confirmed==bool(expected.site_ready) and is_instance_valid(art) and bool(art.cloth.visible)==bool(expected.delivered) and absf(art.target_lift-float(expected.lift))<.005 and absf(art.lift-float(expected.lift))<.03 and target.done==bool(expected.done) and have_cargo==bool(expected.cargo) and (not have_cargo or art_path.ends_with("capture_folded.svg"))
		var received_sample:=int(expected.sample)
		print("CLIENT_CAPTURE_COOP sample=",received_sample," roles=",roles.size()," cargo=",have_cargo," site=",marker_confirmed," lift=",art.lift if is_instance_valid(art) else -1.," done=",target.done," ok=",ok)
		if not ok:failures+=1
		samples+=1;expected={}
		network.send_client_ping(Vector2(-10000.,float(received_sample)))
		if received_sample==1 and disconnect_case:
			print("CLIENT_CAPTURE_COOP_DISCONNECT carrying=",have_cargo," failures=",failures)
			await get_tree().create_timer(.25).timeout
			network.disconnect_network();get_tree().quit(0 if failures==0 else 1);return
		if received_sample==6:
			print("CLIENT_CAPTURE_COOP_RESULT samples=",samples," failures=",failures)
			await get_tree().create_timer(.7).timeout
			get_tree().quit(0 if samples==7 and failures==0 else 1)

func clear_enemies()->void:
	for enemy in world.enemies():
		if is_instance_valid(enemy):enemy.queue_free()
	await get_tree().process_frame

func complete_after_disconnect()->void:
	var host:=world.players[0] as PlayerEntity
	var site:Vector2=target.state.capture_site
	var partial:bool=is_equal_approx(float(target.state.capture_site_time),5.)
	var drop:Vector2=target.cargo[0].box.global_position
	print("HOST_CAPTURE_COOP_DISCONNECTED peers=",network.get_connected_peer_count()," dropped=",drop," site=",target.state.capture_site_time)
	host.global_position=drop;target.tick(.1)
	var recovered:bool=host.carrying_cargo
	host.global_position=target.zone;target.tick(.1)
	await clear_enemies();host.global_position=site;target.tick(12.)
	var advanced:bool=target.stage==2 and target.state.capture_delivered and target.state.capture_site_ready
	await clear_enemies();host.global_position=target.zone;target.tick(clampf(target.time_limit*.45,10.,22.))
	await clear_enemies();target.tick(14.1)
	var good:bool=partial and recovered and advanced and target.done and not host.carrying_cargo
	print("HOST_CAPTURE_COOP_DISCONNECT_RESULT partial=",partial," recovered=",recovered," advanced=",advanced," done=",target.done," ok=",good)
	get_tree().quit(0 if good else 1)

func advance(n:int)->void:
	var host:=world.players[0] as PlayerEntity
	var client:=world.players[1] as PlayerEntity
	var far:=target.zone+Vector2(200,150)
	await clear_enemies()
	var site:Vector2=target.state.capture_site
	host.global_position=far;client.global_position=far
	match n:
		0:
			host.global_position=target.zone;world._tick_station(0.)
			assert(target.state.started and target.cargo.size()==1)
		1:
			host.global_position=site;client.global_position=target.cargo[0].box.global_position
			target.tick(5.)
			assert(is_equal_approx(float(target.state.capture_site_time),5.) and client.carrying_cargo and target.stage==0)
		2:
			client.global_position=target.zone;target.tick(.1)
			assert(bool(target.state.capture_delivered) and target.stage==0 and is_equal_approx(float(target.state.capture_site_time),5.))
		3:
			host.global_position=site;target.tick(12.)
			assert(target.stage==2 and target.state.capture_site_ready and target.state.capture_delivered)
		4:
			client.global_position=target.zone;target.tick(clampf(target.time_limit*.45,10.,22.)*.45)
			assert(is_equal_approx(float(target.state.progress),.45))
		5:
			target.tick(4.)
			assert(is_equal_approx(float(target.state.progress),.45))
		6:
			host.global_position=target.zone;target.tick(clampf(target.time_limit*.45,10.,22.))
			await clear_enemies();target.tick(14.1);assert(target.done)
	world._update_capture_flag_visuals();world._update_station_markers();world._publish_mission_state(target);world._refresh_net_registry()
	var art:Node=target.station_prop.get_node("CaptureFlagVisual")
	network.send_world_event("qa_capture_coop_expected",{"sample":n,"roles":world._capture_role_pins(),"site":site,"site_ready":target.state.capture_site_ready,"ratio":target.progress_ratio(),"lift":art.target_lift,"delivered":art.delivered,"done":target.done,"cargo":client.carrying_cargo})
	print("HOST_CAPTURE_COOP sample=",n," roles=",world._capture_role_pins().size()," site=",target.state.capture_site_time," delivered=",target.state.capture_delivered," lift=",art.target_lift)
