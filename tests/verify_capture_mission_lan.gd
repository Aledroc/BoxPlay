extends Node
## Real host + client, a generated capture task, server-owned pickup,
## progress snapshots and completion. No weapon/AI balance testing.
const PORT := 17968
const SEED := 777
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
		if id == "qa_capture_sample":
			ack = maxi(ack, int(value)))
	network.world_event_received.connect(func(id, payload):
		if id == "qa_capture_expected":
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
		push_error(role + " capture LAN timeout")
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
			if obj.mode == "flag":
				target = obj
				break
		assert(target != null)
		print(role, " CAPTURE_LAN_READY index=", target.index)
	world._update_capture_flag_visuals()
	if role == "host":
		if ack == step and step < 5:
			step += 1
			advance(step)
		elif ack == 5:
			if final_at == 0:
				final_at = now
			elif now - final_at > 700:
				print("HOST_CAPTURE_RESULT samples=6 failures=", failures)
				get_tree().quit(1 if failures else 0)
	else:
		if samples == 0 and expected.is_empty() and now - last_ready > 700:
			last_ready = now
			network.send_client_weapon_action("qa_capture_sample", -1)
		if expected.is_empty() or now - received_at < 2800:
			return
		var art := target.station_prop.get_node_or_null("CaptureFlagVisual") if is_instance_valid(target.station_prop) else null
		var local := world._get_local_player()
		var have_cargo := bool(local.carrying_cargo)
		var art_path := local.cargo_texture.resource_path if local.cargo_texture else ""
		var exact := false
		var records: Array = world.mission_state.get("tasks", [])
		if records.size() > target.index:
			var record: Array = records[target.index]
			exact = absf(float(record[1]) - float(expected.ratio)) < 0.002
		var ok := is_instance_valid(art) and exact
		if ok:
			ok = bool(art.cloth.visible) == bool(expected.delivered) and absf(float(art.lift) - float(expected.lift)) < 0.025 and bool(target.done) == bool(expected.done)
		ok = ok and have_cargo == bool(expected.cargo) and (not have_cargo or art_path.ends_with("capture_folded.svg"))
		if not ok:
			failures += 1
		print("CLIENT_CAPTURE sample=", expected.sample, " cargo=", have_cargo, " lift=", art.lift if is_instance_valid(art) else -1, " done=", target.done, " exact=", exact, " ok=", ok)
		samples += 1
		var received_sample := int(expected.sample)
		expected = {}
		network.send_client_weapon_action("qa_capture_sample", received_sample)
		if received_sample == 5:
			print("CLIENT_CAPTURE_RESULT samples=", samples, " failures=", failures)
			await get_tree().create_timer(0.7).timeout
			get_tree().quit(0 if samples == 6 and failures == 0 else 1)

func clear_enemies() -> void:
	for enemy in world.enemies():
		if is_instance_valid(enemy):
			enemy.queue_free()
	await get_tree().process_frame

func advance(n: int) -> void:
	var host := world.players[0] as PlayerEntity
	var carrier := world.players[1] as PlayerEntity
	var hold := clampf(target.time_limit * 0.45, 10.0, 22.0)
	await clear_enemies()
	match n:
		0:
			world.phase = "station"
			host.global_position = target.zone
			world._tick_station(0.0)
			assert(target.state.get("started", false))
		1:
			host.global_position = target.checkpoint
			target.tick(float(target.route[0][3]) + 0.1)
			assert(target.stage == 1 and target.cargo.size() == 1)
			carrier.global_position = target.cargo[0].box.global_position
			target.tick(0.1)
			assert(carrier.carrying_cargo)
		2:
			carrier.global_position = target.dropoff
			target.tick(0.1)
			assert(target.stage == 2 and not carrier.carrying_cargo)
		3:
			carrier.global_position = target.zone
			target.tick(hold * 0.45)
			assert(is_equal_approx(float(target.state.progress), 0.45))
		4:
			carrier.global_position = target.zone + Vector2(0, 125)
			host.global_position = target.zone + Vector2(0, 125)
			var before: float = target.state.progress
			target.tick(1.0)
			assert(is_equal_approx(float(target.state.progress), before))
		5:
			carrier.global_position = target.zone
			target.tick(hold)
			assert(int(target.state.phase) == 2)
			await clear_enemies()
			target.tick(14.1)
			assert(target.done and not target.failed)
	world._update_capture_flag_visuals()
	world._update_station_markers()
	world._publish_mission_state(target)
	world._refresh_net_registry()
	var art := target.station_prop.get_node("CaptureFlagVisual")
	network.send_world_event("qa_capture_expected", {"sample": n, "ratio": target.progress_ratio(), "lift": art.target_lift, "delivered": art.delivered, "done": target.done, "cargo": carrier.carrying_cargo})
	print("HOST_CAPTURE sample=", n, " ratio=", target.progress_ratio(), " lift=", art.target_lift, " cargo=", carrier.carrying_cargo, " done=", target.done)
