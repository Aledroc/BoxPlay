extends Node
## Confirm fictional camp receipts and desk states in real ENet; no final-device actions.
const PORT:=17983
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
		if id=="qa_dispatch_sample":ack=maxi(ack,int(value)))
	network.world_event_received.connect(func(id,payload):
		if id=="qa_dispatch_expected":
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
			if obj.mode=="deliver":
				target=obj;break
		assert(target!=null)
		print(role," DISPATCH_LAN_READY index=",target.index)
	if role=="host":
		if ack==step and step<6:
			step+=1;advance(step)
		elif ack==6:
			if final_at==0:final_at=now
			elif now-final_at>700:
				print("HOST_DISPATCH_RESULT samples=7 failures=",failures)
				get_tree().quit(1 if failures else 0)
	else:
		if samples==0 and expected.is_empty() and now-last_ready>700:
			last_ready=now;network.send_client_weapon_action("qa_dispatch_sample",-1)
		if expected.is_empty() or now-received_at<1200:return
		var desk:=""
		var papers:=0
		var visual:=false
		for node in world._net_objects.values():
			if not is_instance_valid(node) or not node is Sprite2D or not node.texture:continue
			var path:String=node.texture.resource_path
			if path.begins_with("res://assets/missions/dispatch_desk_"):
				desk=path.get_file()
				visual=is_instance_valid(node.get_node_or_null("DispatchDeskVisual"))
			if path.begins_with("res://assets/missions/dispatch_ticket") and node.visible:papers+=1
		var records:Array=world.mission_state.get("tasks",[])
		var exact:=false
		if records.size()>target.index:
			var record:Array=records[target.index]
			exact=absf(float(record[1])-float(expected.ratio))<.003 and Vector2(record[3]).distance_to(Vector2(expected.pin))<.1
		var ok:bool=exact and desk==str(expected.desk) and papers==int(expected.papers) and visual and not target.done
		var received_sample:=int(expected.sample)
		print("CLIENT_DISPATCH sample=",received_sample," desk=",desk," papers=",papers," visual=",visual," exact=",exact," ok=",ok)
		if not ok:failures+=1
		samples+=1;expected={}
		network.send_client_weapon_action("qa_dispatch_sample",received_sample)
		if received_sample==6:
			print("CLIENT_DISPATCH_RESULT samples=",samples," failures=",failures)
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
	var points:Array=target.state.dispatch_points
	match n:
		0:
			host.global_position=target.zone
			world._tick_station(0.0)
			assert(target.state.get("started",false) and target.state.dispatch_count==0)
		1:
			client.global_position=points[2];world._perform_dispatch_action(client,target.index*4+3)
			assert(target.state.dispatch_count==1)
		2:
			client.global_position=points[2];world._perform_dispatch_action(client,target.index*4+3)
			assert(target.state.dispatch_count==1)
		3:
			host.global_position=points[0];world._perform_dispatch_action(host,target.index*4+1)
			assert(target.state.dispatch_count==2)
		4:
			client.global_position=points[1];world._perform_dispatch_action(client,target.index*4+2)
			assert(target.state.dispatch_count==3)
		5:
			host.global_position=target.zone;client.global_position=target.state.dispatch_base
			assert(world._perform_dispatch_action(client,target.index*4))
			assert(target.confirm_field_terminal("dispatch_receipts"))
			client.global_position+=Vector2(120,120);target.tick(3.0)
			assert(is_equal_approx(float(target.state.dispatch_hold),3.0))
		6:
			client.global_position=target.state.dispatch_base;target.tick(3.1)
			assert(target.stage==1 and target.state.dispatch_verified and not target.done)
	world._update_station_markers();world._publish_mission_state(target);world._refresh_net_registry()
	var pin:Vector2=world._objective_map_data(target.index,target).pos
	var desk:Sprite2D=target.state.dispatch_desk
	network.send_world_event("qa_dispatch_expected",{"sample":n,"ratio":target.progress_ratio(),"pin":pin,"desk":desk.texture.resource_path.get_file(),"papers":3-int(target.state.dispatch_count)})
	print("HOST_DISPATCH sample=",n," receipts=",target.state.dispatch_count," stage=",target.stage)
