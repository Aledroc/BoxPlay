extends Node
## Confirm separate real co-op checkpoint states, synchronized rings and cosmetic signals.
const PORT:=17979
const SEED:=2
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
		if id=="qa_clear_sample":ack=maxi(ack,int(value)))
	network.world_event_received.connect(func(id,payload):
		if id=="qa_clear_expected":
			expected=payload.duplicate(true);received_at=Time.get_ticks_msec())
	started_at=Time.get_ticks_msec()
	if role=="host":assert(network.host_game(PORT)==OK)
	else:assert(network.join_game("127.0.0.1",PORT)==OK)

func _process(_delta:float)->void:
	var now:=Time.get_ticks_msec()
	if now-started_at>110000:
		push_error(role+" clear LAN timeout")
		get_tree().quit(1);return
	if role=="host" and first==0 and network.get_connected_peer_count()==1 and network.players_info.size()==2:
		first=1;network.start_operation(SEED,2,{1:["pistol"],2:["pistol"]})
	if not is_instance_valid(world):
		world=get_tree().current_scene as MissionWorld
		if not is_instance_valid(world):return
		world.set_process(false);world._end_intro();world.phase="station"
		for obj in world.objectives:
			if obj.mode=="clear":
				target=obj;break
		assert(target!=null)
		print(role," CLEAR_LAN_READY index=",target.index)
	if role=="host":
		if ack==step and step<6:
			step+=1;advance(step)
		elif ack==6:
			if final_at==0:final_at=now
			elif now-final_at>700:
				print("HOST_CLEAR_RESULT samples=7 failures=",failures)
				get_tree().quit(1 if failures else 0)
	else:
		if samples==0 and expected.is_empty() and now-last_ready>700:
			last_ready=now;network.send_client_weapon_action("qa_clear_sample",-1)
		if expected.is_empty() or now-received_at<1200:return
		var marks:=0
		var visuals:=0
		for node in world._net_objects.values():
			if not is_instance_valid(node) or not node is Sprite2D:continue
			if node.texture and (node.texture.resource_path.ends_with("sector_post_idle.svg") or node.texture.resource_path.ends_with("sector_post_checked.svg")):
				if is_instance_valid(node.get_node_or_null("SectorSignalVisual")):visuals+=1
				if node.texture.resource_path.ends_with("sector_post_checked.svg"):marks+=1
		var records:Array=world.mission_state.get("tasks",[])
		var exact:=false
		if records.size()>target.index:
			var record:Array=records[target.index]
			exact=absf(float(record[1])-float(expected.ratio))<.003 and Vector2(record[3]).distance_to(Vector2(expected.pin))<.1
		var rings:PackedFloat32Array=world.mission_state.get("rings",PackedFloat32Array())
		var good_rings:=0
		for wanted in expected.rings:
			for k in range(0,rings.size(),4):
				if Vector2(rings[k],rings[k+1]).distance_to(Vector2(wanted.x,wanted.y))<.1 and absf(rings[k+2]-float(wanted.z))<.01 and absf(rings[k+3]-float(wanted.w))<.004:
					good_rings+=1;break
		var ok:bool=exact and marks==int(expected.marks) and visuals==3 and good_rings==expected.rings.size() and bool(target.done)==bool(expected.done)
		var received_sample:=int(expected.sample)
		print("CLIENT_CLEAR sample=",received_sample," marks=",marks," visuals=",visuals," rings=",good_rings," done=",target.done," exact=",exact," ok=",ok)
		if not ok:failures+=1
		samples+=1;expected={}
		network.send_client_weapon_action("qa_clear_sample",received_sample)
		if received_sample==6:
			print("CLIENT_CLEAR_RESULT samples=",samples," failures=",failures)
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
	var points:Array=target.state.survey_points
	match n:
		0:
			host.global_position=target.zone
			world._tick_station(0.0)
			assert(target.state.get("started",false))
			host.global_position=points[0];client.global_position=points[1];target.tick(6.0)
			assert(target.state.survey_times[0]==6.0 and target.state.survey_times[1]==6.0)
		1:
			host.global_position=target.zone+Vector2(350,350);client.global_position=points[1];target.tick(5.0)
			assert(target.state.survey_times[0]==6.0 and target.state.survey_times[1]==11.0)
		2:
			host.global_position=points[0];client.global_position=points[2];target.tick(12.0)
			assert(target.state.survey_confirmed[0] and target.state.survey_times[2]==12.0)
		3:
			host.global_position=points[1];client.global_position=points[2];target.tick(10.0)
			assert(target.state.survey_count==3 and target.stage==1)
		4:
			host.global_position=target.zone+Vector2(350,350);client.global_position=host.global_position
			target.tick(5.0);assert(float(target.state.get("defense",0.0))==0.0)
		5:
			client.global_position=target.zone;target.tick(7.0)
			assert(absf(float(target.state.defense)-7.0)<.01 and not target.done)
		6:
			client.global_position=target.zone;target.tick(7.1)
			assert(target.done and not target.failed)
	world._update_station_markers();world._publish_mission_state(target);world._refresh_net_registry()
	var pin:Vector2=world._objective_map_data(target.index,target).pos
	var rings:Array[Vector4]=[]
	for r in world._collect_objective_rings():
		for p in points:
			if Vector2(r.x,r.y).distance_to(p)<.1:rings.append(r);break
	network.send_world_event("qa_clear_expected",{"sample":n,"ratio":target.progress_ratio(),"pin":pin,"marks":target.state.survey_count,"rings":rings,"done":target.done})
	print("HOST_CLEAR sample=",n," marks=",target.state.survey_count," times=",target.state.survey_times," done=",target.done)
