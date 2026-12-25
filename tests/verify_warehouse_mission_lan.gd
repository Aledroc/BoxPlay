extends Node
## A real ENet pair exercises the game's warehouse ledger and simultaneous
## tag confirmation. Final virtual-object removal is a controlled state
## fixture, not a detonation, weapon or damage test.
const PORT := 17970
const SEED := 1
var role := "host"
var network: Node
var world: MissionWorld
var target: MissionObjective
var first := 0
var step := -1
var ack := -2
var failures := 0
var samples := 0
var expected: Dictionary = {}
var received_at := 0
var started_at := 0
var last_ready := 0
var final_at := 0

func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg == "--client":
			role = "client"
	network = get_node("/root/NetworkManager")
	get_tree().current_scene = null
	network.client_weapon_action_received.connect(func(_peer, id, value):
		if id == "qa_warehouse_sample":
			ack = maxi(ack, int(value)))
	network.world_event_received.connect(func(id, payload):
		if id == "qa_warehouse_expected":
			expected = payload.duplicate(true)
			received_at = Time.get_ticks_msec())
	started_at = Time.get_ticks_msec()
	if role == "host":
		assert(network.host_game(PORT) == OK)
	else:
		assert(network.join_game("127.0.0.1", PORT) == OK)

func _process(_delta: float) -> void:
	var now := Time.get_ticks_msec()
	if now - started_at > 100000:
		push_error(role + " warehouse LAN timeout")
		get_tree().quit(1)
		return
	if role == "host" and first == 0 and network.get_connected_peer_count() == 1 and network.players_info.size() == 2:
		first = 1
		network.start_operation(SEED, 2, {1: ["pistol"], 2: ["pistol"]})
	if not is_instance_valid(world):
		world = get_tree().current_scene as MissionWorld
		if not is_instance_valid(world):
			return
		world.set_process(false)
		for obj in world.objectives:
			if obj.mode == "destroy":
				target = obj
				break
		assert(target != null)
		print(role, " WAREHOUSE_LAN_READY index=", target.index)
	world._update_warehouse_visuals()
	if role == "host":
		if ack == step and step < 6:
			step += 1
			advance(step)
		elif ack == 6:
			if final_at == 0:
				final_at = now
			elif now - final_at > 700:
				print("HOST_WAREHOUSE_RESULT samples=7 failures=", failures)
				get_tree().quit(1 if failures else 0)
	else:
		if samples == 0 and expected.is_empty() and now - last_ready > 700:
			last_ready = now
			network.send_client_weapon_action("qa_warehouse_sample", -1)
		if expected.is_empty() or now - received_at < 1400:
			return
		var art := target.station_prop.get_node_or_null("WarehouseVisual") if is_instance_valid(target.station_prop) else null
		var local := world._get_local_player()
		var cargo := bool(local.carrying_cargo)
		var art_path := local.cargo_texture.resource_path if local.cargo_texture else ""
		var exact := false
		var records: Array = world.mission_state.get("tasks", [])
		if records.size() > target.index:
			var record: Array = records[target.index]
			exact = absf(float(record[1]) - float(expected.ratio)) < 0.002
		var open := 0
		var checked := 0
		for node in world._net_objects.values():
			if is_instance_valid(node) and node is Sprite2D and node.texture:
				if node.texture.resource_path.ends_with("warehouse_tag_open.svg"):
					open += 1
				elif node.texture.resource_path.ends_with("warehouse_tag_checked.svg"):
					checked += 1
		var ok := is_instance_valid(art) and exact
		if ok:
			ok = absf(float(art.target_audit) - float(expected.audit)) < 0.003 and absf(float(art.target_result) - float(expected.result))<0.003 and bool(target.done) == bool(expected.done)
		ok = ok and cargo == bool(expected.cargo) and (not cargo or art_path.ends_with("warehouse_manifest.svg")) and open == int(expected.open) and checked == int(expected.checked)
		if not ok:
			failures += 1
		print("CLIENT_WAREHOUSE sample=", expected.sample, " cargo=", cargo, " open=",open," checked=",checked," audit=",art.target_audit if is_instance_valid(art) else -1, " result=",art.target_result if is_instance_valid(art) else -1," done=",target.done," exact=",exact," ok=",ok)
		samples += 1
		var received_sample := int(expected.sample)
		expected = {}
		network.send_client_weapon_action("qa_warehouse_sample", received_sample)
		if received_sample == 6:
			print("CLIENT_WAREHOUSE_RESULT samples=", samples, " failures=", failures)
			await get_tree().create_timer(0.7).timeout
			get_tree().quit(0 if samples == 7 and failures == 0 else 1)

func clear_enemies() -> void:
	for enemy in world.enemies():
		if is_instance_valid(enemy):
			enemy.queue_free()
	await get_tree().process_frame

func advance(n: int) -> void:
	var host := world.players[0] as PlayerEntity
	var carrier := world.players[1] as PlayerEntity
	var per := float(target.route[1][3])/3.0
	await clear_enemies()
	match n:
		0:
			world.phase = "station"
			host.global_position = target.zone
			world._tick_station(0.0)
			assert(target.state.get("started", false))
		1:
			carrier.global_position = target.cargo[0].box.global_position
			target.tick(0.1)
			assert(carrier.carrying_cargo)
		2:
			carrier.global_position = target.dropoff
			target.tick(0.1)
			assert(target.stage == 1 and not carrier.carrying_cargo)
			host.global_position = target.state.inventory_points[0]
			carrier.global_position = target.state.inventory_points[1]
			target.tick(per*0.5)
			assert(is_equal_approx(float(target.state.inventory_times[0]),per*0.5) and is_equal_approx(float(target.state.inventory_times[1]),per*0.5))
		3:
			target.tick(per*0.5)
			assert(int(target.state.inventory_confirmed)==2)
		4:
			carrier.global_position = target.state.inventory_points[2]
			host.global_position = target.zone
			target.tick(per)
			assert(target.stage == 2 and int(target.state.inventory_confirmed)==3)
		5:
			host.global_position = target.zone
			target.tick(float(target.route[2][3])+0.1)
			await get_tree().process_frame
			assert(target.stage==3)
			for node in target.state.groups[0]:
				if is_instance_valid(node):
					node.queue_free()
			await get_tree().process_frame
			target.tick(0.1)
		6:
			for group in target.state.groups:
				for node in group:
					if is_instance_valid(node):
						node.queue_free()
			await get_tree().process_frame
			target.tick(0.1)
			assert(target.done and not target.failed)
	world._update_warehouse_visuals()
	world._update_station_markers()
	world._publish_mission_state(target)
	world._refresh_net_registry()
	var art := target.station_prop.get_node("WarehouseVisual")
	var open := 0
	var checked := 0
	for tag in target.state.get("inventory_props",[]):
		if is_instance_valid(tag) and tag.texture:
			if tag.texture.resource_path.ends_with("warehouse_tag_open.svg"):
				open+=1
			elif tag.texture.resource_path.ends_with("warehouse_tag_checked.svg"):
				checked+=1
	network.send_world_event("qa_warehouse_expected", {"sample":n,"ratio":target.progress_ratio(),"audit":art.target_audit,"result":art.target_result,"open":open,"checked":checked,"done":target.done,"cargo":carrier.carrying_cargo})
	print("HOST_WAREHOUSE sample=", n," ratio=",target.progress_ratio()," audit=",art.target_audit," result=",art.target_result," open=",open," checked=",checked," cargo=",carrier.carrying_cargo," done=",target.done)
