extends Node
## Actual two-party mission: the client supplies the journal, visits an
## archive point, and receives host-owned confirmation and presentation.
const PORT := 17969
const SEED := 3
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
		if id == "qa_commander_sample":
			ack = maxi(ack, int(value)))
	network.world_event_received.connect(func(id, payload):
		if id == "qa_commander_expected":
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
		push_error(role + " commander LAN timeout")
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
			if obj.mode == "boss":
				target = obj
				break
		assert(target != null)
		print(role, " COMMANDER_LAN_READY index=", target.index)
	world._update_commander_visuals()
	if role == "host":
		if ack == step and step < 6:
			step += 1
			advance(step)
		elif ack == 6:
			if final_at == 0:
				final_at = now
			elif now - final_at > 700:
				print("HOST_COMMANDER_RESULT samples=7 failures=", failures)
				get_tree().quit(1 if failures else 0)
	else:
		if samples == 0 and expected.is_empty() and now - last_ready > 700:
			last_ready = now
			network.send_client_weapon_action("qa_commander_sample", -1)
		if expected.is_empty() or now - received_at < 1400:
			return
		var art := target.station_prop.get_node_or_null("CommanderArchiveVisual") if is_instance_valid(target.station_prop) else null
		var local := world._get_local_player()
		var cargo := bool(local.carrying_cargo)
		var art_path := local.cargo_texture.resource_path if local.cargo_texture else ""
		var exact := false
		var records: Array = world.mission_state.get("tasks", [])
		if records.size() > target.index:
			var record: Array = records[target.index]
			exact = absf(float(record[1]) - float(expected.ratio)) < 0.002
		var ok := is_instance_valid(art) and exact
		if ok:
			ok = absf(float(art.archive_progress) - float(expected.archive)) < 0.003 and bool(art.presence.active) == bool(expected.present) and bool(target.done) == bool(expected.done)
			if bool(expected.present):
				ok = ok and absf(float(art.presence.hit_fraction) - float(expected.hp)) < 0.003
		ok = ok and cargo == bool(expected.cargo) and (not cargo or art_path.ends_with("orders.svg"))
		if not ok:
			failures += 1
		print("CLIENT_COMMANDER sample=", expected.sample, " cargo=", cargo, " archive=", art.archive_progress if is_instance_valid(art) else -1, " presence=", art.presence.active if is_instance_valid(art) else false, " hp=", art.presence.hit_fraction if is_instance_valid(art) else -1, " done=", target.done, " exact=", exact, " ok=", ok)
		samples += 1
		var received_sample := int(expected.sample)
		expected = {}
		network.send_client_weapon_action("qa_commander_sample", received_sample)
		if received_sample == 6:
			print("CLIENT_COMMANDER_RESULT samples=", samples, " failures=", failures)
			await get_tree().create_timer(0.7).timeout
			get_tree().quit(0 if samples == 7 and failures == 0 else 1)

func clear_enemies() -> void:
	for enemy in world.enemies():
		if is_instance_valid(enemy) and enemy != target.state.get("boss"):
			enemy.queue_free()
	await get_tree().process_frame

func advance(n: int) -> void:
	var host := world.players[0] as PlayerEntity
	var carrier := world.players[1] as PlayerEntity
	var entry_time := float(target.route[2][3])/3.0
	await clear_enemies()
	match n:
		0:
			world.phase = "station"
			host.global_position = target.zone
			world._tick_station(0.0)
			assert(target.state.get("started", false))
		1:
			host.global_position = target.checkpoint
			target.tick(float(target.route[0][3])+0.1)
			assert(target.stage == 1 and target.cargo.size() == 1)
			carrier.global_position = target.cargo[0].box.global_position
			target.tick(0.1)
			assert(carrier.carrying_cargo)
		2:
			carrier.global_position = target.dropoff
			target.tick(0.1)
			assert(target.stage == 2 and not carrier.carrying_cargo)
			carrier.global_position = target.checkpoint
			target.tick(entry_time)
			assert(int(target.state.archive_step) == 1)
		3:
			carrier.global_position = target.checkpoint
			target.tick(entry_time)
			assert(int(target.state.archive_step) == 2)
		4:
			carrier.global_position = target.checkpoint
			target.tick(entry_time)
			assert(target.stage == 3 and is_instance_valid(target.state.get("boss")))
			carrier.global_position = target.state.boss.global_position
		5:
			var boss: CreatureBase = target.state.boss
			boss.health = boss.max_health * 0.5
			carrier.global_position = boss.global_position
			assert(absf(target.progress_ratio() - 0.875) < 0.001)
		6:
			var boss: CreatureBase = target.state.boss
			boss.died.emit(boss)
			assert(target.done and not target.failed)
	world._update_commander_visuals()
	world._update_station_markers()
	world._publish_mission_state(target)
	world._refresh_net_registry()
	var art := target.station_prop.get_node("CommanderArchiveVisual")
	network.send_world_event("qa_commander_expected", {"sample":n,"ratio":target.progress_ratio(),"archive":art.archive_progress,"present":art.presence.active,"hp":art.presence.hit_fraction,"done":target.done,"cargo":carrier.carrying_cargo})
	print("HOST_COMMANDER sample=", n, " ratio=", target.progress_ratio(), " archive=", art.archive_progress, " presence=", art.presence.active, " hp=", art.presence.hit_fraction, " cargo=", carrier.carrying_cargo, " done=", target.done)
