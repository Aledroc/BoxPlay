extends Node

signal peer_connected(id: int)
signal peer_disconnected(id: int)
signal connected_to_server()
signal connection_failed()
signal server_disconnected()

signal lobby_settings_updated(mode: int, world_index: int, difficulty: int)
signal lobby_roster_updated(roster: Dictionary)
signal match_started(mode: int, world_index: int, difficulty: int)

signal client_input_received(peer_id: int, input_data: Dictionary)
signal client_weapon_action_received(peer_id: int, action_type: String, value: int)
signal world_snapshot_received(snapshot: Variant)
signal world_event_received(event_name: String, payload: Dictionary)
signal match_ended_received(reason: String, p1_score: int, p2_score: int, winner_idx: int, total_kills: int, wave: int)

const DEFAULT_PORT: int = 7777
const MAX_CLIENTS: int = 3
const SNAPSHOT_RATE_HZ: float = 25.0
const MAX_NAME_LENGTH: int = 16
# Must stay in sync with SKIN_OPTIONS in screens/screen_lan_lobby.gd and world/lobby_world.gd
# (tests/verify_lan_loopback.gd checks that every lobby skin passes sanitize_skin_id).
const VALID_SKINS: Array[String] = [
	"gijoe", "bond", "swat", "bambo",
	"chief", "gordon", "mando", "deadpool", "rambo", "robocop", "kratos", "leon"
]
const DEFAULT_SLOT_SKINS: Dictionary = {
	1: "gijoe",
	2: "bond",
	3: "swat",
	4: "bambo"
}
# Legacy 4-character selection (card index 0..3) behind SaveData.player1_character_index.
# The 8 newer skins have no card index; they persist as a string in Settings [profile] player_skin.
const CHAR_INDEX_TO_SKIN: Dictionary = {
	0: "bond",
	1: "swat",
	2: "gijoe",
	3: "bambo"
}
const SKIN_TO_CHAR_INDEX: Dictionary = {
	"bond": 0,
	"swat": 1,
	"gijoe": 2,
	"bambo": 3
}

var peer: ENetMultiplayerPeer = null
var is_lan_session: bool = false
var remote_peer_id: int = 0
var disconnect_reason: String = ""

# Lobby player roster keyed by peer_id (1 = Host): {"slot": int 1..4, "name": String, "skin": String}
var players_info: Dictionary = {}
var local_player_name: String = "Player"
var local_player_skin: String = "gijoe"
var _profile_loaded: bool = false

# Synced lobby configuration (Host-authoritative)
var synced_mode: int = GameManager.GameMode.COOP
var synced_world_index: int = 0
var synced_difficulty: int = 0
var auto_launch_world_on_start: bool = true


func _ready() -> void:
	# Keep network polling & RPC handling alive even if a pause overlay opens
	process_mode = Node.PROCESS_MODE_ALWAYS
	load_local_profile()
	multiplayer.peer_connected.connect(_on_multiplayer_peer_connected)
	multiplayer.peer_disconnected.connect(_on_multiplayer_peer_disconnected)
	multiplayer.connected_to_server.connect(_on_multiplayer_connected_to_server)
	multiplayer.connection_failed.connect(_on_multiplayer_connection_failed)
	multiplayer.server_disconnected.connect(_on_multiplayer_server_disconnected)


func sanitize_player_name(raw_name: String) -> String:
	var clean := raw_name.strip_edges()
	if clean.length() > MAX_NAME_LENGTH:
		clean = clean.substr(0, MAX_NAME_LENGTH)
	if clean.is_empty():
		return "Player"
	return clean


func sanitize_skin_id(raw_skin: String, fallback_slot: int = 1) -> String:
	var clean := raw_skin.strip_edges().to_lower()
	if VALID_SKINS.has(clean):
		return clean
	return str(DEFAULT_SLOT_SKINS.get(clampi(fallback_slot, 1, 4), "gijoe"))


func load_local_profile() -> Dictionary:
	var p_name := "Player"
	var p_skin := "gijoe"

	if has_node("/root/Settings"):
		var settings := get_node("/root/Settings")
		if settings.has_method("get_player_name"):
			p_name = str(settings.call("get_player_name"))
		elif "player_name" in settings:
			p_name = str(settings.get("player_name"))
		if settings.has_method("get_player_skin"):
			var raw_s = settings.call("get_player_skin")
			if raw_s is int:
				p_skin = str(CHAR_INDEX_TO_SKIN.get(int(raw_s), "gijoe"))
			else:
				p_skin = str(raw_s)
		elif "player_skin" in settings:
			var raw_s2 = settings.get("player_skin")
			if raw_s2 is int:
				p_skin = str(CHAR_INDEX_TO_SKIN.get(int(raw_s2), "gijoe"))
			else:
				p_skin = str(raw_s2)
		elif "player_skin_index" in settings:
			p_skin = str(CHAR_INDEX_TO_SKIN.get(int(settings.get("player_skin_index")), "gijoe"))
	elif has_node("/root/SaveData"):
		var sd := get_node("/root/SaveData")
		if "username" in sd and not str(sd.username).strip_edges().is_empty():
			p_name = str(sd.username)
		if "player1_character_index" in sd:
			p_skin = str(CHAR_INDEX_TO_SKIN.get(int(sd.player1_character_index), "gijoe"))

	local_player_name = sanitize_player_name(p_name)
	local_player_skin = sanitize_skin_id(p_skin, 1)
	_profile_loaded = true
	return {"name": local_player_name, "skin": local_player_skin}


func save_local_profile(p_name: String, p_skin: String) -> void:
	local_player_name = sanitize_player_name(p_name)
	local_player_skin = sanitize_skin_id(p_skin, get_local_player_index())
	_profile_loaded = true

	if has_node("/root/Settings"):
		var settings := get_node("/root/Settings")
		if settings.has_method("set_player_profile"):
			settings.call("set_player_profile", local_player_name, local_player_skin)
		else:
			if "player_name" in settings:
				settings.set("player_name", local_player_name)
			if "player_skin" in settings:
				settings.set("player_skin", local_player_skin)
			if "player_skin_index" in settings and SKIN_TO_CHAR_INDEX.has(local_player_skin):
				settings.set("player_skin_index", SKIN_TO_CHAR_INDEX[local_player_skin])
			if settings.has_method("save_settings"):
				settings.call("save_settings")

	if has_node("/root/SaveData"):
		var sd := get_node("/root/SaveData")
		sd.username = local_player_name
		if SKIN_TO_CHAR_INDEX.has(local_player_skin):
			sd.player1_character_index = int(SKIN_TO_CHAR_INDEX[local_player_skin])
		sd.save_data()

	if is_network_active():
		register_player_profile(local_player_name, local_player_skin)


func host_game(port: int = DEFAULT_PORT) -> Error:
	disconnect_network()
	disconnect_reason = ""
	if not _profile_loaded:
		load_local_profile()
	var valid_port := clampi(port, 1024, 65535)
	var enet := ENetMultiplayerPeer.new()
	var err := enet.create_server(valid_port, MAX_CLIENTS)
	if err != OK:
		return err
	peer = enet
	multiplayer.multiplayer_peer = peer
	is_lan_session = true
	remote_peer_id = 0
	players_info.clear()
	players_info[1] = {
		"slot": 1,
		"name": local_player_name,
		"skin": local_player_skin
	}
	lobby_roster_updated.emit(players_info.duplicate(true))
	return OK


func join_game(ip: String, port: int = DEFAULT_PORT) -> Error:
	disconnect_network()
	disconnect_reason = ""
	if not _profile_loaded:
		load_local_profile()
	var clean_ip := ip.strip_edges()
	if clean_ip.is_empty():
		return ERR_INVALID_PARAMETER
	var valid_port := clampi(port, 1024, 65535)
	var enet := ENetMultiplayerPeer.new()
	var err := enet.create_client(clean_ip, valid_port)
	if err != OK:
		return err
	peer = enet
	multiplayer.multiplayer_peer = peer
	is_lan_session = true
	remote_peer_id = 1
	players_info.clear()
	return OK


func disconnect_network() -> void:
	if peer != null:
		peer.close()
		peer = null
	if multiplayer and multiplayer.multiplayer_peer != null:
		multiplayer.multiplayer_peer = null
	is_lan_session = false
	remote_peer_id = 0
	players_info.clear()
	lobby_roster_updated.emit({})


func get_local_player_index() -> int:
	if not is_network_active() or is_host():
		return 1
	var my_id := multiplayer.get_unique_id()
	if players_info.has(my_id):
		return clampi(int(players_info[my_id].get("slot", 2)), 2, 4)
	return 2


func get_peer_slot(peer_id: int) -> int:
	if players_info.has(peer_id):
		return clampi(int(players_info[peer_id].get("slot", 0)), 0, 4)
	return 0


func get_sorted_roster() -> Array[Dictionary]:
	var list: Array[Dictionary] = []
	for pid in players_info.keys():
		var entry: Dictionary = players_info[pid]
		list.append({
			"peer_id": int(pid),
			"slot": int(entry.get("slot", 1)),
			"name": str(entry.get("name", "Player")),
			"skin": str(entry.get("skin", "gijoe"))
		})
	list.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return int(a["slot"]) < int(b["slot"])
	)
	return list


func _assign_free_slot() -> int:
	var used := {}
	for pid in players_info.keys():
		used[int(players_info[pid].get("slot", 0))] = true
	for slot in [2, 3, 4]:
		if not used.has(slot):
			return slot
	return 0


func is_network_active() -> bool:
	if not is_lan_session or peer == null or multiplayer == null:
		return false
	if not multiplayer.has_multiplayer_peer():
		return false
	return peer.get_connection_status() != MultiplayerPeer.CONNECTION_DISCONNECTED


func is_host() -> bool:
	return is_network_active() and multiplayer.is_server()


func is_client() -> bool:
	return is_network_active() and not multiplayer.is_server()


func get_connected_peer_count() -> int:
	if not is_network_active():
		return 0
	return multiplayer.get_peers().size()


func get_local_ipv4_addresses() -> Array[Dictionary]:
	var results: Array[Dictionary] = []
	var seen: Dictionary = {}
	for raw_addr in IP.get_local_addresses():
		var addr := str(raw_addr).strip_edges()
		if addr.is_empty() or addr.contains(":"):
			continue
		var parts := addr.split(".")
		if parts.size() != 4:
			continue
		var octets: Array[int] = []
		var valid := true
		for p in parts:
			if not p.is_valid_int():
				valid = false
				break
			var num := p.to_int()
			if num < 0 or num > 255:
				valid = false
				break
			octets.append(num)
		if not valid:
			continue
		# Filter loopback (127.x.x.x) and unspecified (0.0.0.0)
		if octets[0] == 127 or addr == "0.0.0.0":
			continue
		if seen.has(addr):
			continue
		seen[addr] = true

		var category := "IPv4"
		var priority := 5
		if octets[0] == 26:
			category = "Radmin VPN"
			priority = 0
		elif octets[0] == 25:
			category = "Hamachi"
			priority = 1
		elif octets[0] == 192 and octets[1] == 168:
			category = "LAN"
			priority = 2
		elif octets[0] == 10:
			category = "LAN"
			priority = 3
		elif octets[0] == 172 and octets[1] >= 16 and octets[1] <= 31:
			category = "LAN"
			priority = 4

		results.append({
			"ip": addr,
			"category": category,
			"priority": priority,
			"label": "[%s] %s" % [category, addr]
		})

	results.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if int(a["priority"]) != int(b["priority"]):
			return int(a["priority"]) < int(b["priority"])
		return str(a["ip"]) < str(b["ip"])
	)
	return results


# ==============================================================================
# LOBBY SYNC & MATCH LAUNCH RPCs
# ==============================================================================

func sync_lobby_settings(mode: int, world_index: int, difficulty: int) -> void:
	synced_mode = _normalize_lan_mode(mode)
	synced_world_index = clampi(world_index, 0, 17)
	synced_difficulty = clampi(difficulty, 0, 2)
	if is_host() and get_connected_peer_count() > 0:
		rpc_sync_lobby_settings.rpc(synced_mode, synced_world_index, synced_difficulty)


func register_player_profile(p_name: String, p_skin: String) -> void:
	local_player_name = sanitize_player_name(p_name)
	local_player_skin = sanitize_skin_id(p_skin, get_local_player_index())
	_profile_loaded = true
	if is_host():
		players_info[1] = {
			"slot": 1,
			"name": local_player_name,
			"skin": local_player_skin
		}
		_broadcast_roster()
	elif is_client() and get_connected_peer_count() > 0:
		rpc_register_player_profile.rpc_id(1, local_player_name, local_player_skin)


func _broadcast_roster() -> void:
	if not is_host():
		return
	if get_connected_peer_count() > 0:
		rpc_sync_roster.rpc(players_info)
	else:
		lobby_roster_updated.emit(players_info.duplicate(true))


func start_lan_match(mode: int, world_index: int, difficulty: int) -> void:
	if not is_host():
		return
	var norm_mode := _normalize_lan_mode(mode)
	var norm_world := clampi(world_index, 0, 17)
	var norm_diff := clampi(difficulty, 0, 2)
	if not players_info.has(1):
		players_info[1] = {"slot": 1, "name": local_player_name, "skin": local_player_skin}
	if get_connected_peer_count() > 0:
		rpc_sync_roster.rpc(players_info)
	rpc_start_match.rpc(norm_mode, norm_world, norm_diff)


@rpc("any_peer", "call_remote", "reliable")
func rpc_register_player_profile(p_name: String, p_skin: String) -> void:
	if not is_host():
		return
	var sender := multiplayer.get_remote_sender_id()
	if sender <= 1:
		return
	var slot := get_peer_slot(sender)
	if slot == 0:
		slot = _assign_free_slot()
	if slot == 0:
		return
	players_info[sender] = {
		"slot": slot,
		"name": sanitize_player_name(p_name),
		"skin": sanitize_skin_id(p_skin, slot)
	}
	_broadcast_roster()


@rpc("authority", "call_local", "reliable")
func rpc_sync_roster(roster: Dictionary) -> void:
	var normalized: Dictionary = {}
	for k in roster.keys():
		var pid := int(k)
		var entry: Dictionary = roster[k]
		var slot := clampi(int(entry.get("slot", 1)), 1, 4)
		normalized[pid] = {
			"slot": slot,
			"name": sanitize_player_name(str(entry.get("name", "Player %d" % slot))),
			"skin": sanitize_skin_id(str(entry.get("skin", "")), slot)
		}
	players_info = normalized
	lobby_roster_updated.emit(players_info.duplicate(true))


@rpc("authority", "call_remote", "reliable")
func rpc_sync_lobby_settings(mode: int, world_index: int, difficulty: int) -> void:
	synced_mode = _normalize_lan_mode(mode)
	synced_world_index = clampi(world_index, 0, 17)
	synced_difficulty = clampi(difficulty, 0, 2)
	lobby_settings_updated.emit(synced_mode, synced_world_index, synced_difficulty)


@rpc("authority", "call_local", "reliable")
func rpc_start_match(mode: int, world_index: int, difficulty: int) -> void:
	synced_mode = _normalize_lan_mode(mode)
	synced_world_index = clampi(world_index, 0, 17)
	synced_difficulty = clampi(difficulty, 0, 2)

	if has_node("/root/SaveData"):
		var sd = get_node("/root/SaveData")
		sd.difficulty = synced_difficulty

	if has_node("/root/GameManager"):
		var gm = get_node("/root/GameManager")
		gm.set_game_mode(synced_mode as GameManager.GameMode)
		gm.selected_world_index = synced_world_index
		gm.set_scores(0, 0)
		gm.total_kills = 0
		gm.current_wave = 1
		gm.change_state(GameManager.State.INIT_WORLD)

	match_started.emit(synced_mode, synced_world_index, synced_difficulty)
	if auto_launch_world_on_start:
		call_deferred("_launch_world_scene", synced_mode, synced_world_index)


func _launch_world_scene(mode: int, world_index: int) -> void:
	if not is_inside_tree():
		return
	var tree := get_tree()
	if not tree:
		return

	var num_str := "%04d" % (clampi(world_index, 0, 17) + 1)
	var room_res_path := "res://world/rooms/room_%s.tscn" % num_str
	var room_packed: PackedScene = null
	if ResourceLoader.exists(room_res_path):
		room_packed = load(room_res_path) as PackedScene
	if not room_packed:
		room_packed = load("res://world/rooms/room_0001.tscn") as PackedScene

	var world_packed := load("res://world/world.tscn") as PackedScene
	if not world_packed:
		push_error("NetworkManager: Failed to load res://world/world.tscn")
		return

	var prev_scene := tree.current_scene
	if has_node("/root/GameManager"):
		get_node("/root/GameManager").delete_world()

	var world_inst := world_packed.instantiate() as WorldScene
	if room_packed:
		world_inst.current_room = room_packed.instantiate() as RoomBase
		world_inst.add_child(world_inst.current_room)
		world_inst.move_child(world_inst.current_room, 0)

	tree.root.add_child(world_inst)
	tree.current_scene = world_inst

	if prev_scene and is_instance_valid(prev_scene) and prev_scene != world_inst:
		prev_scene.queue_free()

	var p_count := clampi(players_info.size(), 2, 4) if players_info.size() >= 2 else clampi(get_connected_peer_count() + 1, 2, 4)
	if mode == GameManager.GameMode.SINGLE:
		p_count = 1
	world_inst.setup_world(null, p_count)


func _normalize_lan_mode(mode: int) -> int:
	if mode == GameManager.GameMode.DEATHMATCH:
		return GameManager.GameMode.DEATHMATCH
	return GameManager.GameMode.COOP


# ==============================================================================
# IN-GAME INPUT / SNAPSHOT / EVENT RPCs
# ==============================================================================

func send_client_input(input_data: Dictionary) -> void:
	if not is_client() or get_connected_peer_count() == 0:
		return
	rpc_send_client_input.rpc_id(1, input_data)


func send_client_weapon_action(action_type: String, value: int = 0) -> void:
	if not is_client() or get_connected_peer_count() == 0:
		return
	rpc_client_weapon_action.rpc_id(1, action_type, value)


func send_world_snapshot(snapshot: Variant) -> void:
	if not is_host() or get_connected_peer_count() == 0:
		return
	rpc_world_snapshot.rpc(snapshot)


func send_world_event(event_name: String, payload: Dictionary = {}) -> void:
	if not is_host() or get_connected_peer_count() == 0:
		return
	rpc_world_event.rpc(event_name, payload)


func send_match_ended(reason: String, p1_score: int, p2_score: int, winner_idx: int, total_kills: int, wave: int) -> void:
	if not is_host() or get_connected_peer_count() == 0:
		return
	rpc_match_ended.rpc(reason, p1_score, p2_score, winner_idx, total_kills, wave)


@rpc("any_peer", "call_remote", "unreliable_ordered")
func rpc_send_client_input(input_data: Dictionary) -> void:
	if not is_host():
		return
	var sender := multiplayer.get_remote_sender_id()
	if sender <= 1:
		return
	client_input_received.emit(sender, input_data)


@rpc("any_peer", "call_remote", "reliable")
func rpc_client_weapon_action(action_type: String, value: int) -> void:
	if not is_host():
		return
	var sender := multiplayer.get_remote_sender_id()
	if sender <= 1:
		return
	client_weapon_action_received.emit(sender, action_type, value)


@rpc("authority", "call_remote", "unreliable_ordered")
func rpc_world_snapshot(snapshot: Variant) -> void:
	if not is_client():
		return
	world_snapshot_received.emit(snapshot)


@rpc("authority", "call_remote", "reliable")
func rpc_world_event(event_name: String, payload: Dictionary) -> void:
	if not is_client():
		return
	world_event_received.emit(event_name, payload)


@rpc("authority", "call_remote", "reliable")
func rpc_match_ended(reason: String, p1_score: int, p2_score: int, winner_idx: int, total_kills: int, wave: int) -> void:
	if not is_client():
		return
	match_ended_received.emit(reason, p1_score, p2_score, winner_idx, total_kills, wave)


# ==============================================================================
# MULTIPLAYER SIGNAL HANDLERS
# ==============================================================================

func _on_multiplayer_peer_connected(id: int) -> void:
	if is_host():
		if remote_peer_id == 0:
			remote_peer_id = id
		if not players_info.has(id):
			var slot := _assign_free_slot()
			if slot > 0:
				players_info[id] = {
					"slot": slot,
					"name": "Player %d" % slot,
					"skin": sanitize_skin_id("", slot)
				}
		rpc_sync_lobby_settings.rpc_id(id, synced_mode, synced_world_index, synced_difficulty)
		_broadcast_roster()
	elif id == 1:
		remote_peer_id = 1
	peer_connected.emit(id)


func _on_multiplayer_peer_disconnected(id: int) -> void:
	if is_host():
		players_info.erase(id)
		if id == remote_peer_id:
			remote_peer_id = 0
			for pid in players_info.keys():
				if int(pid) > 1:
					remote_peer_id = int(pid)
					break
		_broadcast_roster()
	peer_disconnected.emit(id)


func _on_multiplayer_connected_to_server() -> void:
	remote_peer_id = 1
	if not _profile_loaded:
		load_local_profile()
	rpc_register_player_profile.rpc_id(1, local_player_name, local_player_skin)
	connected_to_server.emit()


func _on_multiplayer_connection_failed() -> void:
	disconnect_reason = "Connection failed. Check IP, port, and firewall/VPN."
	disconnect_network()
	connection_failed.emit()


func _on_multiplayer_server_disconnected() -> void:
	disconnect_reason = "Host disconnected."
	disconnect_network()
	server_disconnected.emit()
