extends Node
## Only fictional camp readiness panels and concurrent visual states; stop before final-device actions.
const PORT:=17984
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
		if id=="qa_support_sample":ack=maxi(ack,int(value)))
	network.world_event_received.connect(func(id,payload):
		if id=="qa_support_expected":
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
		var seed_value:=-1
		for seed in range(1,81):
			if not MissionGenerator.generate_summary(seed,4).stations.any(func(st):return st.objective.mode=="artillery_battery"):continue
			var plan:=MissionGenerator.generate(seed,4)
			if plan.stations.any(func(st):return st.objective.mode=="artillery_battery" and not plan.mission_sites.get(st.index,{}).is_empty() and int(plan.mission_sites[st.index].border_count)>=2):seed_value=seed;break
		if seed_value<0:get_tree().quit(1);return
		first=1;network.start_operation(seed_value,4,{1:["pistol"],2:["pistol"]})
	if not is_instance_valid(world):
		world=get_tree().current_scene as MissionWorld
		if not is_instance_valid(world):return
		world.set_process(false);world._end_intro();world.phase="station"
		for obj in world.objectives:
			if obj.mode=="artillery_battery":
				target=obj;break
		assert(target!=null)
		var site:Dictionary=world.plan.mission_sites.get(target.index,{})
		if site.is_empty() or site.support_points.size()!=2:failures+=1
		print("SUPPORT_SITE_HASH ",hash([site.get("parts",[]),site.get("stage_points",[]),site.get("support_points",[])]))
		print(role," SUPPORT_LAN_READY index=",target.index)
	if role=="host":
		if ack==step and step<6:
			step+=1;advance(step)
		elif ack==6:
			if final_at==0:final_at=now
			elif now-final_at>700:
				print("HOST_SUPPORT_RESULT samples=7 failures=",failures)
				get_tree().quit(1 if failures else 0)
	else:
		if samples==0 and expected.is_empty() and now-last_ready>700:
			last_ready=now;network.send_client_weapon_action("qa_support_sample",-1)
		if expected.is_empty() or now-received_at<1200:return
		var marks:=0
		var visuals:=0
		var board:=-1
		for node in world._net_objects.values():
			if not is_instance_valid(node) or not node is Sprite2D or not node.texture:continue
			var path:String=node.texture.resource_path
			if path.begins_with("res://assets/missions/support_lantern_") or path.begins_with("res://assets/missions/support_board_"):
				if is_instance_valid(node.get_node_or_null("SupportReadinessVisual")):visuals+=1
				if path.ends_with("support_lantern_checked.svg"):marks+=1
				if path.begins_with("res://assets/missions/support_board_"):board=int(path.get_file().get_basename().get_slice("_",2))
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
		var ok:bool=exact and marks==int(expected.marks) and board==marks and visuals==3 and good_rings==expected.rings.size() and not target.done
		var received_sample:=int(expected.sample)
		print("CLIENT_SUPPORT sample=",received_sample," marks=",marks," board=",board," visuals=",visuals," rings=",good_rings," exact=",exact," ok=",ok)
		if not ok:failures+=1
		samples+=1;expected={}
		network.send_client_weapon_action("qa_support_sample",received_sample)
		if received_sample==6:
			print("CLIENT_SUPPORT_RESULT samples=",samples," failures=",failures)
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
	var points:Array=target.state.support_points
	match n:
		0:
			host.global_position=target.zone
			world._tick_station(0.0)
			assert(target.state.get("started",false))
			host.global_position=target.state.support_base
			assert(world._open_field_terminal(host))
			var panel:Control=world._field_terminal
			for i in panel.puzzle.target.size():
				panel.cursor=int(panel.puzzle.target[i]);panel.command("confirm")
			assert(target.state.support_terminal_started)
		1:
			host.global_position=points[0];client.global_position=points[1];target.tick(3.0)
			assert(target.state.support_times[0]==3.0 and target.state.support_times[1]==3.0)
		2:
			host.global_position=target.zone+Vector2(350,350);client.global_position=points[1];target.tick(5.0)
			assert(target.state.support_times[0]==3.0 and target.state.support_acked[1])
		3:
			host.global_position=points[0];client.global_position=target.zone+Vector2(350,350);target.tick(5.0)
			assert(target.state.support_count==2)
		4:
			host.global_position=target.zone+Vector2(350,350);client.global_position=host.global_position;target.tick(4.0)
			assert(target.state.support_hold==0.0)
		5:
			host.global_position=target.state.support_base
			assert(world._open_field_terminal(host))
			var panel:Control=world._field_terminal
			for v in panel.puzzle.target:
				panel.cursor=int(v);panel.command("confirm")
			host.global_position+=Vector2(120,120);target.tick(3.0)
			assert(is_equal_approx(float(target.state.support_hold),3.0))
		6:
			target.tick(3.1)
			assert(target.stage==1 and target.state.support_verified and not target.done)
	world._update_station_markers();world._publish_mission_state(target);world._refresh_net_registry()
	var pin:Vector2=world._objective_map_data(target.index,target).pos
	var rings:Array[Vector4]=[]
	if target.stage==0:
		for r in world._collect_objective_rings():
			if Vector2(r.x,r.y).distance_to(Vector2(target.state.support_base))<.1:rings.append(r);continue
			for p in points:
				if Vector2(r.x,r.y).distance_to(p)<.1:rings.append(r);break
	network.send_world_event("qa_support_expected",{"sample":n,"ratio":target.progress_ratio(),"pin":pin,"marks":target.state.support_count,"rings":rings})
	print("HOST_SUPPORT sample=",n," marks=",target.state.support_count," times=",target.state.support_times," stage=",target.stage)
