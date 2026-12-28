extends Node
## Confirm only fictional archive art, client courier and receipt before existing final actions.
const PORT:=17982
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
		if id=="qa_depot_archive_sample":ack=maxi(ack,int(value)))
	network.world_event_received.connect(func(id,payload):
		if id=="qa_depot_archive_expected":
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
		var seed_value:=-1
		if "--compact" in OS.get_cmdline_user_args():seed_value=3
		else:
			for seed in range(1,81):
				if not MissionGenerator.generate_summary(seed,2).stations.any(func(st):return st.objective.mode=="demolition"):continue
				var plan:=MissionGenerator.generate(seed,2)
				if plan.stations.any(func(st):return st.objective.mode=="demolition" and not plan.mission_sites.get(st.index,{}).is_empty() and int(plan.mission_sites[st.index].border_count)>=2):seed_value=seed;break
		if seed_value<0:get_tree().quit(1);return
		first=1;network.start_operation(seed_value,2,{1:["pistol"],2:["pistol"]})
	if not is_instance_valid(world):
		world=get_tree().current_scene as MissionWorld
		if not is_instance_valid(world):return
		world.set_process(false);world._end_intro();world.phase="station"
		for obj in world.objectives:
			if obj.mode=="demolition":
				target=obj;break
		assert(target!=null)
		var site:Dictionary=world.plan.mission_sites.get(target.index,{})
		if site.is_empty() or site.stage_points.size()!=3:failures+=1
		print("DEPOT_SITE_HASH ",hash([site.get("parts",[]),site.get("stage_points",[]),site.get("access_path",[])]))
		print(role," DEPOT_ARCHIVE_LAN_READY index=",target.index)
	if role=="host":
		if ack==step and step<6:
			step+=1;advance(step)
		elif ack==6:
			if final_at==0:final_at=now
			elif now-final_at>700:
				print("HOST_DEPOT_ARCHIVE_RESULT samples=7 failures=",failures)
				get_tree().quit(1 if failures else 0)
	else:
		if samples==0 and expected.is_empty() and now-last_ready>700:
			last_ready=now;network.send_client_weapon_action("qa_depot_archive_sample",-1)
		if expected.is_empty() or now-received_at<1200:return
		var chest:=""
		var desk:=""
		var folio:=0
		var visuals:=0
		for node in world._net_objects.values():
			if not is_instance_valid(node) or not node is Sprite2D or not node.texture:continue
			var path:String=node.texture.resource_path
			if path.ends_with("depot_archive_closed.svg") or path.ends_with("depot_archive_open.svg"):
				chest=path.get_file()
				if is_instance_valid(node.get_node_or_null("ArchiveSealVisual")):visuals+=1
			if path.ends_with("depot_receipt_idle.svg") or path.ends_with("depot_receipt_checked.svg"):
				desk=path.get_file()
				if is_instance_valid(node.get_node_or_null("ArchiveSealVisual")):visuals+=1
			if path.ends_with("depot_archive_folio.svg") and node.visible:folio+=1
		var records:Array=world.mission_state.get("tasks",[])
		var exact:=false
		if records.size()>target.index:
			var record:Array=records[target.index]
			exact=absf(float(record[1])-float(expected.ratio))<.003 and Vector2(record[3]).distance_to(Vector2(expected.pin))<.1
		var local:=world._get_local_player()
		var cargo:=bool(local.carrying_cargo)
		var cargo_path:=local.cargo_texture.resource_path if local.cargo_texture else ""
		var ok:bool=exact and chest==str(expected.chest) and desk==str(expected.desk) and folio==int(expected.folio) and cargo==bool(expected.cargo) and (not cargo or cargo_path.ends_with("depot_archive_folio.svg")) and visuals==int(expected.visuals) and not target.done
		var received_sample:=int(expected.sample)
		print("CLIENT_DEPOT_ARCHIVE sample=",received_sample," chest=",chest," desk=",desk," folio=",folio," cargo=",cargo," visuals=",visuals," exact=",exact," ok=",ok)
		if not ok:failures+=1
		samples+=1;expected={}
		network.send_client_weapon_action("qa_depot_archive_sample",received_sample)
		if received_sample==6:
			print("CLIENT_DEPOT_ARCHIVE_RESULT samples=",samples," failures=",failures)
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
			host.global_position=target.zone
			world._tick_station(0.0)
			assert(target.state.get("started",false) and not target._stage_props[1].visible)
		1:
			host.global_position=target.checkpoint
			assert(world._open_field_terminal(host))
			var panel:Control=world._field_terminal
			for i in panel.puzzle.values.size():
				panel.cursor=i
				while int(panel.puzzle.values[i])!=int(panel.puzzle.target[i]):panel.command("up")
			panel.command("confirm")
			host.global_position=target.state.receipt_pos
			target.tick(12.1)
			assert(target.stage==0 and target.stage_time>=12.0)
		2:
			await clear_enemies();target.tick(7.1)
			await clear_enemies();target.tick(.1)
			assert(target.stage==1 and target.state.archive_secured and target._stage_props[1].visible)
		3:
			client.global_position=target.cargo[0].box.global_position;target.tick(.1)
			assert(client.carrying_cargo)
		4:
			client.global_position=target.dropoff;target.tick(.1)
			assert(target.stage==2 and target.state.archive_received and not client.carrying_cargo)
		5:
			host.global_position=target.checkpoint
			assert(world._open_field_terminal(host))
			var panel:Control=world._field_terminal
			for v in panel.puzzle.target:
				panel.cursor=int(v);panel.command("confirm")
			host.global_position+=Vector2(120,120)
		6:
			target.tick(6.1)
			assert(target.stage==3 and target.state.archive_verified and not target.done)

	world._update_station_markers();world._publish_mission_state(target);world._refresh_net_registry()
	var pin:Vector2=world._objective_map_data(target.index,target).pos
	var folio=target._stage_props[1]
	var chest:="";var desk:="";var prep:Array=target.state.get("depot_prep_props",[])
	if prep.size()>0:chest=prep[0].texture.resource_path.get_file()
	var receipt:Sprite2D=target.state.get("receipt_desk")
	if is_instance_valid(receipt):desk=receipt.texture.resource_path.get_file()
	network.send_world_event("qa_depot_archive_expected",{"sample":n,"ratio":target.progress_ratio(),"pin":pin,"chest":chest,"desk":desk,"folio":int(is_instance_valid(folio) and folio.visible),"cargo":client.carrying_cargo,"visuals":int(prep.size()>0)+int(is_instance_valid(receipt))})
	print("HOST_DEPOT_ARCHIVE sample=",n," chest=",chest," desk=",desk," cargo=",client.carrying_cargo," stage=",target.stage)
