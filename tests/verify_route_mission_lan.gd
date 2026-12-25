extends Node
## Confirm fictional route markers and courier art, with controlled virtual final state.
const PORT:=17981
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
		if id=="qa_route_sample":ack=maxi(ack,int(value)))
	network.world_event_received.connect(func(id,payload):
		if id=="qa_route_expected":
			expected=payload.duplicate(true);received_at=Time.get_ticks_msec())
	started_at=Time.get_ticks_msec()
	if role=="host":assert(network.host_game(PORT)==OK)
	else:assert(network.join_game("127.0.0.1",PORT)==OK)

func _process(_delta:float)->void:
	var now:=Time.get_ticks_msec()
	if now-started_at>110000:
		push_error(role+" route LAN timeout")
		get_tree().quit(1);return
	if role=="host" and first==0 and network.get_connected_peer_count()==1 and network.players_info.size()==2:
		first=1;network.start_operation(SEED,2,{1:["pistol"],2:["pistol"]})
	if not is_instance_valid(world):
		world=get_tree().current_scene as MissionWorld
		if not is_instance_valid(world):return
		world.set_process(false);world._end_intro();world.phase="station"
		for obj in world.objectives:
			if obj.mode=="breach":
				target=obj;break
		assert(target!=null)
		print(role," ROUTE_LAN_READY index=",target.index)
	if role=="host":
		if ack==step and step<6:
			step+=1;advance(step)
		elif ack==6:
			if final_at==0:final_at=now
			elif now-final_at>700:
				print("HOST_ROUTE_RESULT samples=7 failures=",failures)
				get_tree().quit(1 if failures else 0)
	else:
		if samples==0 and expected.is_empty() and now-last_ready>700:
			last_ready=now;network.send_client_weapon_action("qa_route_sample",-1)
		if expected.is_empty() or now-received_at<1200:return
		var confirmed:=0
		var visuals:=0
		var visible_folio:=0
		for node in world._net_objects.values():
			if not is_instance_valid(node) or not node is Sprite2D:continue
			if node.texture and (node.texture.resource_path.ends_with("route_marker_idle.svg") or node.texture.resource_path.ends_with("route_marker_checked.svg")):
				if is_instance_valid(node.get_node_or_null("RouteMarkerVisual")):visuals+=1
				if node.texture.resource_path.ends_with("route_marker_checked.svg"):confirmed+=1
			if node.texture and node.texture.resource_path.ends_with("breach_route_sheet.svg") and node.visible:visible_folio+=1
		var records:Array=world.mission_state.get("tasks",[])
		var exact:=false
		if records.size()>target.index:
			var record:Array=records[target.index]
			exact=absf(float(record[1])-float(expected.ratio))<.003 and Vector2(record[3]).distance_to(Vector2(expected.pin))<.1
		var local:=world._get_local_player()
		var cargo:=bool(local.carrying_cargo)
		var cargo_path:=local.cargo_texture.resource_path if local.cargo_texture else ""
		var ok:bool=exact and confirmed==int(expected.confirmed) and visuals==int(expected.visuals) and visible_folio==int(expected.folio) and cargo==bool(expected.cargo) and (not cargo or cargo_path.ends_with("breach_route_sheet.svg")) and bool(target.done)==bool(expected.done)
		var received_sample:=int(expected.sample)
		print("CLIENT_ROUTE sample=",received_sample," confirmed=",confirmed," visuals=",visuals," folio=",visible_folio," cargo=",cargo," done=",target.done," exact=",exact," ok=",ok)
		if not ok:failures+=1
		samples+=1;expected={}
		network.send_client_weapon_action("qa_route_sample",received_sample)
		if received_sample==6:
			print("CLIENT_ROUTE_RESULT samples=",samples," failures=",failures)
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
			# Isolate purely fictional marker and courier QA; no explosions.
			for node in target.state.get("wall",[]):
				if is_instance_valid(node):node.queue_free()
			await get_tree().process_frame
			host.global_position=target.zone
			world._tick_station(0.0)
			assert(target.state.get("started",false) and not target._stage_props[2].visible)
		1:
			client.global_position=target.checkpoint;target.tick(5.0)
			client.global_position+=Vector2(120,120);target.tick(4.0)
			assert(is_equal_approx(target.stage_time,5.0))
		2:
			client.global_position=target.checkpoint;target.tick(18.1)
			assert(target.stage==1 and target.state.route_confirmed==1 and not target._stage_props[2].visible)
		3:
			client.global_position=target.checkpoint;target.tick(18.1)
			assert(target.stage==2 and target.state.route_confirmed==2 and target._stage_props[2].visible)
		4:
			client.global_position=target.cargo[0].box.global_position;target.tick(.1)
			assert(client.carrying_cargo)
		5:
			client.global_position=target.dropoff;target.tick(.1)
			assert(target.stage==3 and not client.carrying_cargo and not target.done)
		6:
			target.tick(.1)
			assert(target.done and not target.failed)
	world._update_station_markers();world._publish_mission_state(target);world._refresh_net_registry()
	var pin:Vector2=world._objective_map_data(target.index,target).pos
	var folio:Node=target._stage_props[2]
	network.send_world_event("qa_route_expected",{"sample":n,"ratio":target.progress_ratio(),"pin":pin,"confirmed":int(target.state.get("route_confirmed",0)),"visuals":target.state.get("route_markers",[]).size(),"folio":int(is_instance_valid(folio) and folio.visible),"cargo":client.carrying_cargo,"done":target.done})
	print("HOST_ROUTE sample=",n," confirmed=",target.state.get("route_confirmed",0)," cargo=",client.carrying_cargo," done=",target.done)
