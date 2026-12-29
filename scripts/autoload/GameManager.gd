extends Node

signal state_changed(old_state: State, new_state: State)
signal world_started(world_node: Node)
signal world_ended(complete_state: String)
signal progression_reward_applied(event_key: String, xp_gained: int, rank: int, unlocks: Array)

enum State {
	INIT,
	INTRO,
	MAIN,
	SELECT_WORLD,
	SELECT_WORLD_SINGLE,
	SELECT_WORLD_COOP,
	SELECT_WORLD_DEATHMATCH,
	LOADING_WORLD,
	INIT_WORLD,
	RUN_WORLD,
	DEBRIEF,
	DEBRIEF_WINNER
}

enum GameMode {
	SINGLE,
	COOP,
	DEATHMATCH
}

const DEFAULT_FPS: int = 25

# ENet keepalive & timeout tuning for unstable connections
const ENET_TIMEOUT_LIMIT: int = 32
const ENET_TIMEOUT_MIN_MS: int = 15000
const ENET_TIMEOUT_MAX_MS: int = 45000
const ENET_PING_INTERVAL_MS: int = 1000
const NET_POLL_INTERVAL_SEC: float = 1.5
const ENET_PACKET_LOSS_SCALE: float = 65536.0
const NET_RTT_WARN_MS: float = 120.0
const NET_RTT_POOR_MS: float = 250.0
const NET_LOSS_WARN_RATIO: float = 0.02
const NET_LOSS_POOR_RATIO: float = 0.08

# Current state
var current_state: State = State.INIT
var previous_state: State = State.INIT
var return_select_world_state: State = State.SELECT_WORLD_SINGLE

# Game configuration & selection
var game_mode: GameMode = GameMode.SINGLE
var selected_world_index: int = 0
var world_lib_link: String = ""
var player_count: int = 1

# Runtime scores & stats
var player1_score: int = 0
var player2_score: int = 0
var winner_index: int = -1
var total_kills: int = 0
var friendly_fire_kills: int = 0
var current_wave: int = 1
var last_operation_biome := -1
var last_mission_summary: Dictionary = {}

# Compatibility aliases for tests
var score_p1: int:
	get:
		return player1_score
	set(val):
		player1_score = val

var score_p2: int:
	get:
		return player2_score
	set(val):
		player2_score = val


# Reference to currently active world instance
var current_world: Node = null

# Target framerate / speed multiplier
var game_speed_multiplier: float = 1.0

# ENet keepalive & connection quality state
var _net_poll_timer: float = 0.0
var _configured_enet_peers: Dictionary = {}
var _last_enet_peer_ref: MultiplayerPeer = null
var _net_rtt_ms: float = 0.0
var _net_packet_loss_ratio: float = 0.0
var _net_quality_tier: int = 0

# Server-authoritative per-client progression ledger (idempotent keys)
var _host_client_progression: Dictionary = {} # peer_id -> {"total_xp": int, "rewards": Dictionary}
var _applied_progression_keys: Dictionary = {} # event_key -> true


func _ready() -> void:
	_connect_network_signals()
	# Initialize default state
	change_state(State.INTRO)


func _process(delta: float) -> void:
	_net_poll_timer += delta
	if _net_poll_timer >= NET_POLL_INTERVAL_SEC:
		_net_poll_timer = 0.0
		_poll_enet_peers()


func _connect_network_signals() -> void:
	if multiplayer == null:
		return
	if not multiplayer.peer_connected.is_connected(_on_net_peer_connected):
		multiplayer.peer_connected.connect(_on_net_peer_connected)
	if not multiplayer.connected_to_server.is_connected(_on_net_connected_to_server):
		multiplayer.connected_to_server.connect(_on_net_connected_to_server)
	if not multiplayer.peer_disconnected.is_connected(_on_net_peer_disconnected):
		multiplayer.peer_disconnected.connect(_on_net_peer_disconnected)
	if not multiplayer.server_disconnected.is_connected(_on_net_server_disconnected):
		multiplayer.server_disconnected.connect(_on_net_server_disconnected)


func _on_net_peer_connected(peer_id: int) -> void:
	if multiplayer != null and multiplayer.is_server() and _host_client_progression.has(peer_id):
		sync_client_progression_ledger(peer_id)
	var enet_peer := _get_active_enet_peer()
	if enet_peer == null:
		return
	_configure_enet_packet_peer(enet_peer, peer_id)


func _on_net_connected_to_server() -> void:
	var enet_peer := _get_active_enet_peer()
	if enet_peer == null:
		return
	_configure_enet_packet_peer(enet_peer, 1)


func _on_net_peer_disconnected(peer_id: int) -> void:
	_configured_enet_peers.erase(peer_id)


func _on_net_server_disconnected() -> void:
	_reset_net_quality_state()


func _get_active_enet_peer() -> ENetMultiplayerPeer:
	if multiplayer == null:
		return null
	var mp := multiplayer.multiplayer_peer
	if mp == null or not (mp is ENetMultiplayerPeer):
		return null
	if mp.get_connection_status() == MultiplayerPeer.CONNECTION_DISCONNECTED:
		return null
	return mp as ENetMultiplayerPeer


func _configure_enet_packet_peer(enet_peer: ENetMultiplayerPeer, peer_id: int) -> void:
	if enet_peer == null or peer_id <= 0:
		return
	# ENet clients only have a physical connection to the server. Scene
	# multiplayer also announces logical other guests; they are not peers
	# in this client transport and must not be queried/configured.
	if multiplayer != null and not multiplayer.is_server() and peer_id!=1:
		return
	if not enet_peer.has_method("get_peer"):
		return
	var packet_peer := enet_peer.get_peer(peer_id)
	if packet_peer == null or not (packet_peer is ENetPacketPeer):
		return
	if packet_peer.has_method("set_timeout"):
		packet_peer.set_timeout(ENET_TIMEOUT_LIMIT, ENET_TIMEOUT_MIN_MS, ENET_TIMEOUT_MAX_MS)
	if packet_peer.has_method("set_ping_interval"):
		packet_peer.set_ping_interval(ENET_PING_INTERVAL_MS)
	_configured_enet_peers[peer_id] = true


func _poll_enet_peers() -> void:
	var enet_peer := _get_active_enet_peer()
	if enet_peer == null:
		if _last_enet_peer_ref != null or _net_quality_tier != 0:
			_reset_net_quality_state()
		return

	if _last_enet_peer_ref != enet_peer:
		_configured_enet_peers.clear()
		_last_enet_peer_ref = enet_peer

	var peer_ids: Array[int] = []
	if multiplayer.is_server():
		for pid in multiplayer.get_peers():
			peer_ids.append(int(pid))
	else:
		peer_ids.append(1)

	if peer_ids.is_empty():
		_net_rtt_ms = 0.0
		_net_packet_loss_ratio = 0.0
		_net_quality_tier = 0
		return

	var max_rtt: float = 0.0
	var max_loss_ratio: float = 0.0
	var valid_samples: int = 0

	for peer_id in peer_ids:
		if not _configured_enet_peers.has(peer_id):
			_configure_enet_packet_peer(enet_peer, peer_id)
		var packet_peer := enet_peer.get_peer(peer_id)
		if packet_peer == null or not (packet_peer is ENetPacketPeer):
			continue
		if not packet_peer.has_method("get_statistic"):
			continue
		var rtt_ms: float = float(packet_peer.get_statistic(ENetPacketPeer.PEER_ROUND_TRIP_TIME))
		var raw_loss: float = float(packet_peer.get_statistic(ENetPacketPeer.PEER_PACKET_LOSS))
		var loss_ratio: float = clampf(raw_loss / ENET_PACKET_LOSS_SCALE, 0.0, 1.0)
		if rtt_ms > max_rtt:
			max_rtt = rtt_ms
		if loss_ratio > max_loss_ratio:
			max_loss_ratio = loss_ratio
		valid_samples += 1

	if valid_samples == 0:
		_net_rtt_ms = 0.0
		_net_packet_loss_ratio = 0.0
		_net_quality_tier = 0
		return

	_net_rtt_ms = max_rtt
	_net_packet_loss_ratio = max_loss_ratio
	if max_rtt >= NET_RTT_POOR_MS or max_loss_ratio >= NET_LOSS_POOR_RATIO:
		_net_quality_tier = 2
	elif max_rtt >= NET_RTT_WARN_MS or max_loss_ratio >= NET_LOSS_WARN_RATIO:
		_net_quality_tier = 1
	else:
		_net_quality_tier = 0


func _reset_net_quality_state() -> void:
	_configured_enet_peers.clear()
	_last_enet_peer_ref = null
	_net_rtt_ms = 0.0
	_net_packet_loss_ratio = 0.0
	_net_quality_tier = 0


func get_net_quality_tier() -> int:
	if _get_active_enet_peer() == null:
		return 0
	return _net_quality_tier


func is_poor_connection() -> bool:
	return get_net_quality_tier() >= 2


func set_game_mode(mode: GameMode) -> void:
	game_mode = mode
	match mode:
		GameMode.SINGLE:
			player_count = 1
			return_select_world_state = State.SELECT_WORLD_SINGLE
		GameMode.COOP:
			player_count = 2
			return_select_world_state = State.SELECT_WORLD_COOP
		GameMode.DEATHMATCH:
			player_count = 2
			return_select_world_state = State.SELECT_WORLD_DEATHMATCH


func change_state(new_state: State) -> void:
	if current_state == new_state and new_state != State.INIT:
		return
	
	var old_state: State = current_state
	previous_state = old_state
	current_state = new_state
	
	_on_enter_state(new_state)
	state_changed.emit(old_state, new_state)


func _on_enter_state(state: State) -> void:
	match state:
		State.INIT:
			pass
		State.INTRO:
			pass
		State.MAIN:
			delete_world()
		State.SELECT_WORLD, State.SELECT_WORLD_SINGLE:
			delete_world()
			set_game_mode(GameMode.SINGLE)
		State.SELECT_WORLD_COOP:
			delete_world()
			set_game_mode(GameMode.COOP)
		State.SELECT_WORLD_DEATHMATCH:
			delete_world()
			set_game_mode(GameMode.DEATHMATCH)
		State.LOADING_WORLD:
			pass
		State.INIT_WORLD:
			if SaveData:
				game_speed_multiplier = SaveData.game_speed if SaveData.game_speed > 0.0 else 0.5
			else:
				game_speed_multiplier = 1.0
			change_state(State.RUN_WORLD)
		State.RUN_WORLD:
			pass
		State.DEBRIEF:
			var should_change_debrief := _is_world_current_scene()
			_cleanup_world_for_transition(should_change_debrief)
			if should_change_debrief:
				_transition_to_scene("res://screens/screen_debrief.tscn")
		State.DEBRIEF_WINNER:
			var should_change_winner := _is_world_current_scene()
			_cleanup_world_for_transition(should_change_winner)
			if should_change_winner:
				_transition_to_scene("res://screens/screen_winner.tscn")


func start_game(selected_level: int, mode: GameMode = GameMode.SINGLE) -> void:
	friendly_fire_kills = 0
	set_game_mode(mode)
	selected_world_index = selected_level
	change_state(State.LOADING_WORLD)


func on_world_complete(complete_state: String) -> void:
	world_ended.emit(complete_state)

	var lan_active: bool = has_node("/root/NetworkManager") and get_node("/root/NetworkManager").is_network_active()

	match complete_state:
		"quit":
			if lan_active:
				var should_change_lobby := _is_world_current_scene()
				delete_world()
				if should_change_lobby:
					_transition_to_scene("res://world/lobby_world.tscn")
			elif game_mode == GameMode.DEATHMATCH:
				change_state(return_select_world_state)
			else:
				change_state(State.DEBRIEF)
		"player dead":
			change_state(State.DEBRIEF)
		"player1 wins":
			winner_index = 0
			change_state(State.DEBRIEF_WINNER)
		"player2 wins":
			winner_index = 1
			change_state(State.DEBRIEF_WINNER)
		"draw":
			winner_index = -1
			change_state(State.DEBRIEF_WINNER)
		"error", _:
			change_state(return_select_world_state)


func set_scores(p1: int, p2: int = 0) -> void:
	player1_score = p1
	player2_score = p2


func set_debrief_pending(reason: String = "player dead") -> void:
	world_ended.emit(reason)
	var old_state := current_state
	previous_state = old_state
	current_state = State.DEBRIEF
	if old_state != State.DEBRIEF:
		state_changed.emit(old_state, State.DEBRIEF)


func go_to_debrief() -> void:
	var tree := get_tree()
	if tree:
		tree.paused = false
	_cleanup_world_for_transition(true)
	var old_state := current_state
	previous_state = old_state
	current_state = State.DEBRIEF
	if old_state != State.DEBRIEF:
		state_changed.emit(old_state, State.DEBRIEF)
	_transition_to_scene("res://screens/screen_debrief.tscn")


func _flush_world_progress()->void:
	var sd:=get_node_or_null("/root/SaveData")
	if sd:sd.flush_bestiary_updates()

func delete_world() -> void:
	_flush_world_progress()
	if current_world != null and is_instance_valid(current_world):
		if current_world.has_method("dispose"):
			current_world.dispose()
		current_world.queue_free()
		current_world = null


func _cleanup_world_for_transition(will_change_scene: bool) -> void:
	_flush_world_progress()
	var tree := get_tree()
	if tree:
		tree.paused = false
	if current_world != null and is_instance_valid(current_world):
		if current_world.has_method("dispose"):
			current_world.dispose()
		var cs := tree.current_scene if tree else null
		if not will_change_scene or current_world != cs:
			current_world.queue_free()
		current_world = null


func _is_world_current_scene() -> bool:
	var tree := get_tree()
	if not tree:
		return false
	var cs := tree.current_scene
	return cs == null or cs == current_world or cs is WorldScene


func _transition_to_scene(scene_path: String) -> void:
	var tree := get_tree()
	if tree and ResourceLoader.exists(scene_path):
		tree.paused = false
		tree.call_deferred("change_scene_to_file", scene_path)


# =============================================================================
# SERVER-AUTHORITATIVE CLIENT PROGRESSION
# =============================================================================

func award_client_progression(
	peer_id: int,
	event_key: String,
	xp_amount: int,
	trophies: Dictionary = {},
	unlock_ids: Array = [],
	persist: bool = true
) -> bool:
	var key := event_key.strip_edges()
	if key.is_empty():
		return false
	var is_lan_server: bool = multiplayer != null and multiplayer.multiplayer_peer != null and multiplayer.is_server()
	var is_offline: bool = multiplayer == null or multiplayer.multiplayer_peer == null
	if not is_lan_server and not is_offline:
		return false

	if not _host_client_progression.has(peer_id):
		_host_client_progression[peer_id] = {
			"total_xp": 0,
			"rewards": {}
		}
	var entry: Dictionary = _host_client_progression[peer_id]
	var rewards: Dictionary = entry["rewards"]
	if rewards.has(key):
		return false

	var xp_gain := maxi(0, xp_amount)
	entry["total_xp"] = int(entry.get("total_xp", 0)) + xp_gain
	var payload: Dictionary = {
		"key": key,
		"xp": xp_gain,
		"trophies": trophies.duplicate(true),
		"unlocks": unlock_ids.duplicate(),
		"total_xp": int(entry["total_xp"]),
		"persist": persist
	}
	rewards[key] = payload

	if is_offline or peer_id == 1:
		_apply_progression_reward(payload)
	else:
		_rpc_apply_progression_reward.rpc_id(peer_id, payload)
	return true


func award_all_clients_progression(
	event_key: String,
	xp_amount: int,
	trophies: Dictionary = {},
	unlock_ids: Array = [],
	persist: bool = true
) -> int:
	var count := 0
	var is_offline: bool = multiplayer == null or multiplayer.multiplayer_peer == null
	if not is_offline and not multiplayer.is_server():
		return 0
	if award_client_progression(1, event_key, xp_amount, trophies, unlock_ids, persist):
		count += 1
	if not is_offline:
		for pid in multiplayer.get_peers():
			if award_client_progression(int(pid), event_key, xp_amount, trophies, unlock_ids, persist):
				count += 1
	return count


func sync_client_progression_ledger(peer_id: int) -> void:
	if multiplayer == null or multiplayer.multiplayer_peer == null or not multiplayer.is_server():
		return
	if peer_id <= 1 or not _host_client_progression.has(peer_id):
		return
	var entry: Dictionary = _host_client_progression[peer_id]
	var rewards: Dictionary = entry.get("rewards", {})
	for key in rewards.keys():
		var payload: Dictionary = rewards[key]
		_rpc_apply_progression_reward.rpc_id(peer_id, payload)


func get_host_client_progression(peer_id: int) -> Dictionary:
	if not _host_client_progression.has(peer_id):
		return {}
	return (_host_client_progression[peer_id] as Dictionary).duplicate(true)


func has_applied_progression_key(event_key: String) -> bool:
	return _applied_progression_keys.has(event_key.strip_edges())


func reset_progression_ledger() -> void:
	_host_client_progression.clear()
	_applied_progression_keys.clear()


@rpc("authority", "reliable")
func _rpc_apply_progression_reward(payload: Dictionary) -> void:
	_apply_progression_reward(payload)


func _apply_progression_reward(payload: Dictionary) -> bool:
	var key := str(payload.get("key", "")).strip_edges()
	if key.is_empty() or _applied_progression_keys.has(key):
		return false
	_applied_progression_keys[key] = true

	var xp_gain := maxi(0, int(payload.get("xp", 0)))
	var trophies_raw = payload.get("trophies", {})
	var trophies: Dictionary = trophies_raw if trophies_raw is Dictionary else {}
	var unlocks_raw = payload.get("unlocks", [])
	var unlocks: Array = unlocks_raw if unlocks_raw is Array else []
	var persist := bool(payload.get("persist", true))
	var current_rank := 1

	if has_node("/root/SaveData"):
		var sd = get_node("/root/SaveData")
		if xp_gain > 0 and sd.has_method("add_xp"):
			sd.add_xp(xp_gain, persist)
		for trophy_key in trophies.keys():
			var amount := int(trophies[trophy_key])
			if amount > 0 and sd.has_method("add_trophy"):
				sd.add_trophy(str(trophy_key), amount, persist)
		if not unlocks.is_empty() and "progress" in sd and sd.progress is Dictionary:
			var unlocked_arr = sd.progress.get("unlocked_ids", [])
			if unlocked_arr is Array:
				var changed := false
				for item_id in unlocks:
					var s := str(item_id).strip_edges()
					if not s.is_empty() and not unlocked_arr.has(s):
						unlocked_arr.append(s)
						changed = true
				if changed:
					sd.progress["unlocked_ids"] = unlocked_arr
					if persist and sd.has_method("save_game"):
						sd.save_game()
		if sd.has_method("get_rank"):
			current_rank = int(sd.get_rank())

	progression_reward_applied.emit(key, xp_gain, current_rank, unlocks)
	return true
