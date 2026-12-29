extends Node
## Real ENet peers see only confirmed collectible art/markers, actual client
## pickup and cargo-drop request, and the same final objective progress.
const PORT:=17973
const SEED:=777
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
var cache_items:Array=[]
func _ready()->void:
	for arg in OS.get_cmdline_user_args():
		if arg=="--client":role="client"
	network=get_node("/root/NetworkManager")
	get_tree().current_scene=null
	network.client_weapon_action_received.connect(func(_peer,id,value):
		if id=="qa_search_sample":ack=maxi(ack,int(value)))
	network.world_event_received.connect(func(id,payload):
		if id=="qa_search_expected":
			expected=payload.duplicate(true);received_at=Time.get_ticks_msec())
	started_at=Time.get_ticks_msec()
	if role=="host":assert(network.host_game(PORT)==OK)
	else:assert(network.join_game("127.0.0.1",PORT)==OK)

func _process(_delta:float)->void:
	var now:=Time.get_ticks_msec()
	if now-started_at>105000:
		push_error(role+" search LAN timeout")
		get_tree().quit(1);return
	if role=="host" and first==0 and network.get_connected_peer_count()==1 and network.players_info.size()==2:
		first=1;network.start_operation(SEED,2,{1:["pistol"],2:["pistol"]})
	if not is_instance_valid(world):
		world=get_tree().current_scene as MissionWorld
		if not is_instance_valid(world):return
		world.set_process(false);world._end_intro();world.phase="station"
		for obj in world.objectives:
			if obj.mode=="search":
				target=obj;break
		assert(target!=null)
		print(role," SEARCH_LAN_READY index=",target.index)
	world._update_search_visuals()
	if role=="host":
		if ack==step and step<5:
			if step==2 and world.players[1].carrying_cargo:return
			step+=1;advance(step)
		elif ack==5:
			if final_at==0:final_at=now
			elif now-final_at>700:
				print("HOST_SEARCH_RESULT samples=6 failures=",failures)
				get_tree().quit(1 if failures else 0)
	else:
		if samples==0 and expected.is_empty() and now-last_ready>700:
			last_ready=now;network.send_client_weapon_action("qa_search_sample",-1)
		if expected.is_empty() or now-received_at<1200:return
		var art:=target.station_prop.get_node_or_null("SearchBeaconVisual") if is_instance_valid(target.station_prop) else null
		var count_visible:=0
		var deposited:=0
		for node in world._net_objects.values():
			if is_instance_valid(node) and node is Sprite2D and node.texture and MissionObjective.SEARCH_RECORD.is_find(node.texture.resource_path) and node.visible:
				count_visible+=1
				if node.global_position.distance_to(target.zone)<=94.0:
					deposited+=1
		var exact:=false
		var records:Array=world.mission_state.get("tasks",[])
		if records.size()>target.index:
			var record:Array=records[target.index]
			exact=absf(float(record[1])-float(expected.ratio))<.003 and Vector2(record[3]).distance_to(Vector2(expected.pin))<.1
		var local:=world._get_local_player()
		var cargo:=bool(local.carrying_cargo)
		var art_path:=local.cargo_texture.resource_path if local.cargo_texture else ""
		var ok:=is_instance_valid(art) and exact
		if ok:
			ok=absf(art.progress-float(expected.progress))<.004 and bool(target.done)==bool(expected.done)
		ok=ok and cargo==bool(expected.cargo) and (not cargo or MissionObjective.SEARCH_RECORD.is_find(art_path)) and count_visible==int(expected.visible)+int(expected.deposited) and deposited==int(expected.deposited)
		if not ok:failures+=1
		var received_sample:=int(expected.sample)
		print("CLIENT_SEARCH sample=",received_sample," visible=",count_visible," deposited=",deposited," cargo=",cargo," progress=",art.progress if is_instance_valid(art) else -1," done=",target.done," exact=",exact," ok=",ok)
		if received_sample==2:
			network.send_client_weapon_action("cargo_drop",0)
		samples+=1;expected={}
		network.send_client_weapon_action("qa_search_sample",received_sample)
		if received_sample==5:
			print("CLIENT_SEARCH_RESULT samples=",samples," failures=",failures)
			await get_tree().create_timer(.7).timeout
			get_tree().quit(0 if samples==6 and failures==0 else 1)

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
			host.global_position=target.checkpoint;target.tick(float(target.route[0][3])+.1)
			host.global_position=target.checkpoint;target.tick(float(target.route[1][3])+.1)
			assert(target.stage==2 and target.state.found==0)
			cache_items=target.cargo.duplicate()
			host.global_position=target.zone;client.global_position=target.zone
		1:
			var pos:Vector2=cache_items[0].box.global_position
			client.global_position=pos+(target.zone-pos).normalized()*100.0
			target.tick(.1)
			assert(target.state.found==1 and not client.carrying_cargo)
		2:
			client.global_position=cache_items[0].box.global_position
			target.tick(.1)
			assert(client.carrying_cargo)
		3:
			assert(not client.carrying_cargo and cache_items[0].box.visible and target.state.found==1)
		4:
			client.global_position=Vector2(cache_items[0].box.global_position)+Vector2(70,0)
			target.tick(.1)
			client.global_position=cache_items[0].box.global_position;target.tick(.1)
			assert(client.carrying_cargo and target.state.found==1)
			client.global_position=target.dropoff;target.tick(.1)
			assert(target.state.delivered==1)
		5:
			for i in range(1,cache_items.size()):
				var carrier:=host if i%2 else client
				carrier.global_position=cache_items[i].box.global_position;target.tick(.1);target.tick(.1)
				assert(carrier.carrying_cargo)
				carrier.global_position=target.dropoff;target.tick(.1)
			assert(target.done and not target.failed and target.state.found==target.state.delivered)
	world._update_search_visuals()
	world._update_station_markers()
	world._publish_mission_state(target)
	world._refresh_net_registry()
	var art:=target.station_prop.get_node("SearchBeaconVisual")
	var visible_count:=0
	for entry in target.cargo:
		if is_instance_valid(entry.box) and entry.box.visible:visible_count+=1
	network.send_world_event("qa_search_expected",{"sample":n,"ratio":target.progress_ratio(),"pin":world._objective_map_data(target.index,target).pos,"progress":art.progress,"visible":visible_count,"deposited":int(target.state.delivered),"cargo":client.carrying_cargo,"done":target.done})
	print("HOST_SEARCH sample=",n," visible=",visible_count," cargo=",client.carrying_cargo," found=",target.state.found," delivered=",target.state.delivered," progress=",art.progress," done=",target.done)
