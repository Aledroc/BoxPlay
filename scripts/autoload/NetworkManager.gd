extends Node

const MISSION_LAUNCH_TRACE:=preload("res://world/missions/mission_launch_trace.gd")

signal peer_connected(id: int)
signal peer_disconnected(id: int)
signal connected_to_server()
signal connection_failed()
signal server_disconnected()
signal join_rejected(reason: String)
signal protocol_incompatible(reason:String)

signal lobby_settings_updated(mode: int, world_index: int, difficulty: int)
signal lobby_roster_updated(roster: Dictionary)
signal match_started(mode: int, world_index: int, difficulty: int)

signal client_input_received(peer_id: int, input_data: Dictionary)
signal client_stratagem_requested(peer_id:int,id:String,target:Vector2)
signal client_ping_requested(peer_id:int,target:Vector2)
signal client_weapon_action_received(peer_id: int, action_type: String, value: int)
signal world_snapshot_received(snapshot: Variant)
signal world_event_received(event_name: String, payload: Dictionary)
signal match_ended_received(reason: String, p1_score: int, p2_score: int, winner_idx: int, total_kills: int, wave: int)

# --- Operations system (missions) ------------------------------------------
## The host rolled a list of operations, everybody sees it on the island map.
signal operation_options_received(options: Array)
## The host picked one of the rolled operations.
signal operation_selection_received(index: int)
## Everybody switches to the loadout phase (weapon pick and ready).
signal loadout_phase_received(roster: Dictionary)
## The roster changed, somebody became ready.
signal loadout_roster_updated(roster: Dictionary)
## One player reported his readiness and his weapon choice.
signal loadout_ready_received(slot: int, ready: bool, loadout: Array)
## Everybody of the squad is ready, the run may start.
signal operation_all_ready(ready: bool)
signal random_loadout_issued(weapons:Array,stratagems:Array)
## The run starts: seed, difficulty and the loadout of every slot.
signal operation_started(mission_seed: int, difficulty: int, loadouts: Dictionary)

const DEFAULT_PORT: int = 7777
const MAX_CLIENTS: int = 3
const MAX_SQUAD_SIZE: int = 4
const ENET_ACCEPT_SLOTS: int = 8
const MSG_SQUAD_FULL: String = "Отряд полон (максимум 4 игрока)."
# Pre-RPC LAN negotiation. The 1.3.4 and 1.3.5 RPC tables and snapshot
# encodings differ; an older peer must never execute a mismatched RPC id.
const LAN_AUTH_MAGIC:="BLACKLOTUS-LAN"
const LAN_PROTOCOL_VERSION:=160 # Soviet beta exclusive operations and role-pose flags; reject older mission catalogs
const LAN_AUTH_TIMEOUT:=5.0
const SNAPSHOT_RATE_HZ: float = 25.0
const MAX_NAME_LENGTH: int = 16
# Must stay in sync with SKIN_OPTIONS in world/lobby_world.gd
# (tests/verify_lan_loopback.gd checks that every lobby skin passes sanitize_skin_id).
const VALID_SKINS: Array[String] = [
	"boxhead", "gijoe", "bond", "swat", "bambo",
	"chief", "gordon", "mando", "deadpool", "rambo", "robocop", "kratos", "leon", "boykisser"
]
const DEFAULT_SLOT_SKINS: Dictionary = {
	1: "gijoe",
	2: "bond",
	3: "swat",
	4: "bambo"
}
# Legacy 4-character selection (card index 0..3) behind SaveData.player1_character_index.
# Newer skins have no card index; they persist as a string in Settings [profile] player_skin.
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
var lobby_return_notice: String = ""
const HOST_SNAPSHOT_TIMEOUT_MS:=12000
var _last_client_mission_snapshot:=0
var _host_leave_in_progress:=false
var _protocol_hosting:=false
var _closing_network:=false
var _auth_pending:Dictionary={}
var _auth_rejections:Dictionary={}
const LATE_JOIN_TIMEOUT_MS:=45000
var _late_join_pending:Dictionary={}
var _join_rejecting:Dictionary={}
var _late_join_serial:=0
var _late_join_client_nonce:=0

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

## The operations the host offered, the one he picked and the loadouts of
## every player, collected before the run starts.
const DEFAULT_STRATAGEMS: Array[String] = StratagemData.STARTER_STRATAGEMS
var synced_operation_options: Array = []
var synced_operation_index: int = -1
var operation_loadouts: Dictionary = {}
var operation_stratagems: Dictionary = {}
var operation_ready: Dictionary = {}
const SQUAD_PREPARATION:=preload("res://scripts/squad_preparation.gd")
var local_operation_support:=""
var operation_profiles:Dictionary={}
var operation_preparing:=false
var operation_first_goal:=-1
var operation_landing_site:=0
var operation_slot_layout:=false
var operation_random_choices:Dictionary={}
var operation_result:Dictionary={}


func _ready() -> void:
	# Keep network polling & RPC handling alive even if a pause overlay opens
	process_mode = Node.PROCESS_MODE_ALWAYS
	load_local_profile()
	multiplayer.peer_connected.connect(_on_multiplayer_peer_connected)
	multiplayer.peer_disconnected.connect(_on_multiplayer_peer_disconnected)
	multiplayer.connected_to_server.connect(_on_multiplayer_connected_to_server)
	multiplayer.connection_failed.connect(_on_multiplayer_connection_failed)
	multiplayer.server_disconnected.connect(_on_multiplayer_server_disconnected)
	var api:=multiplayer as SceneMultiplayer
	if api:
		api.auth_timeout=LAN_AUTH_TIMEOUT
		api.auth_callback=_on_protocol_auth_data
		api.peer_authenticating.connect(_on_protocol_peer_authenticating)
		api.peer_authentication_failed.connect(_on_protocol_authentication_failed)


# Client heartbeat only starts after a real mission snapshot arrived. A
# paused in-game menu does not stop this autoload; silent process/network
# loss returns the player instead of leaving them in an empty replica.
func _process(_delta:float)->void:
	if _protocol_hosting and is_host() and not _late_join_pending.is_empty():_tick_late_join_requests()
	if _protocol_hosting or _closing_network or not is_lan_session or _last_client_mission_snapshot<=0:return
	if not get_tree().current_scene is WorldScene:return
	if Time.get_ticks_msec()-_last_client_mission_snapshot>=HOST_SNAPSHOT_TIMEOUT_MS:
		_finish_client_host_loss("Связь с хостом потеряна.")


# SceneMultiplayer authenticates before peer_connected and before any RPC
# dispatch. This protects even versions with incompatible Godot RPC tables.
func _local_game_version()->String:
	return str(ProjectSettings.get_setting("application/config/version","unknown"))

func _protocol_notice(remote_version:String="")->String:
	var local:=_local_game_version()
	if remote_version.is_empty():return "Не согласована версия LAN. Нужна одинаковая актуальная сборка (у вас %s)."%local
	return "Несовместимый протокол LAN: у вас %s, у другого игрока %s. Установите одну актуальную сборку."%[local,remote_version]

func _on_protocol_peer_authenticating(id:int)->void:
	_auth_pending[id]=true
	var api:=multiplayer as SceneMultiplayer
	if not api:return
	var hello:="%s|%d|%s"%[LAN_AUTH_MAGIC,LAN_PROTOCOL_VERSION,_local_game_version()]
	if api.send_auth(id,hello.to_utf8_buffer())!=OK:
		_reject_protocol_peer(id,_protocol_notice())

func _on_protocol_auth_data(id:int,data:PackedByteArray)->void:
	var api:=multiplayer as SceneMultiplayer
	if not api or not _auth_pending.has(id):return
	var parts:=data.get_string_from_utf8().split("|",false,2) if data.size()<=128 else PackedStringArray()
	var received_version:=str(parts[2]) if parts.size()==3 and str(parts[2]).length()<=32 else ""
	if parts.size()!=3 or parts[0]!=LAN_AUTH_MAGIC or parts[1]!=str(LAN_PROTOCOL_VERSION) or received_version!=_local_game_version():
		_reject_protocol_peer(id,_protocol_notice(received_version))
		return
	# Both peers must pass before Godot admits them to the roster/RPC bus.
	if api.complete_auth(id)!=OK:_reject_protocol_peer(id,_protocol_notice())

# An explicit mismatch may close both peers at once. Notify before asking
# Godot to close, since in that case its timeout signal may not follow.
func _reject_protocol_peer(id:int,reason:String)->void:
	if _auth_rejections.has(id):return
	_auth_rejections[id]=reason
	if not _protocol_hosting:disconnect_reason=reason
	protocol_incompatible.emit(reason)
	var api:=multiplayer as SceneMultiplayer
	if api:api.disconnect_peer.call_deferred(id)
	if not _protocol_hosting:call_deferred("_complete_failed_protocol_join",reason)

func _on_protocol_authentication_failed(id:int)->void:
	if _closing_network:return
	var already_reported:=_auth_rejections.has(id)
	_auth_pending.erase(id);_auth_rejections.erase(id)
	if already_reported:return
	var reason:=_protocol_notice()
	if _protocol_hosting:
		protocol_incompatible.emit(reason)
	else:
		disconnect_reason=reason
		protocol_incompatible.emit(reason)
		call_deferred("_complete_failed_protocol_join",reason)

func _complete_failed_protocol_join(reason:String)->void:
	if _protocol_hosting or _closing_network or peer==null:return
	disconnect_reason=reason
	disconnect_network()
	join_rejected.emit(reason)
	connection_failed.emit()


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
	_protocol_hosting=true
	disconnect_reason = ""
	if not _profile_loaded:
		load_local_profile()
	var valid_port := clampi(port, 1024, 65535)
	var enet := ENetMultiplayerPeer.new()
	var err := enet.create_server(valid_port, ENET_ACCEPT_SLOTS)
	if err != OK:
		_protocol_hosting = false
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
	_protocol_hosting=false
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
	_closing_network=true
	_last_client_mission_snapshot=0
	if peer != null:
		peer.close()
		peer = null
	if multiplayer and multiplayer.multiplayer_peer != null:
		multiplayer.multiplayer_peer = null
	is_lan_session = false
	remote_peer_id = 0
	players_info.clear()
	local_operation_support="";operation_loadouts.clear();operation_stratagems.clear();operation_ready.clear();operation_profiles.clear();operation_random_choices.clear();operation_preparing=false;operation_slot_layout=false;operation_first_goal=-1;operation_landing_site=0;operation_result.clear()
	_auth_pending.clear();_auth_rejections.clear()
	_late_join_pending.clear();_join_rejecting.clear();_late_join_client_nonce=0
	_closing_network=false
	lobby_roster_updated.emit({})


# Normal host exit announces the departure before closing the session.
# The separate disconnect/heartbeat path also handles an abrupt process loss.
func leave_host_operation()->void:
	if not is_host() or _host_leave_in_progress:return
	_host_leave_in_progress=true
	var leaving_peer:=peer
	if get_connected_peer_count()>0:
		rpc_host_leaving_mission.rpc()
		await get_tree().create_timer(.25,true).timeout
	if peer==leaving_peer:disconnect_network()
	_host_leave_in_progress=false

@rpc("authority","call_remote","reliable")
func rpc_host_leaving_mission()->void:
	if is_client():_finish_client_host_loss("Хост покинул операцию.")

func _finish_client_host_loss(reason:String)->void:
	if _closing_network or _protocol_hosting or not is_lan_session:return
	var scene:=get_tree().current_scene
	var in_operation:=scene is WorldScene or scene is ScreenDebrief or scene is ScreenWinner
	disconnect_reason=reason
	if in_operation:lobby_return_notice="Хост отключился. Вы вернулись в лагерь."
	disconnect_network()
	server_disconnected.emit()
	if in_operation:call_deferred("_return_client_to_lobby",weakref(scene))

func _return_client_to_lobby(old_ref:WeakRef)->void:
	var tree:=get_tree()
	if not tree or not is_instance_valid(old_ref.get_ref()) or tree.current_scene!=old_ref.get_ref():return
	tree.paused=false
	var gm:=get_node_or_null("/root/GameManager")
	if gm and gm.current_world==tree.current_scene:gm.current_world=null
	tree.change_scene_to_file("res://world/lobby_world.tscn")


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
	for waiting in _late_join_pending.values():used[int(waiting.slot)]=true
	for slot in [2, 3, 4]:
		if not used.has(slot):
			return slot
	return 0


func is_squad_full() -> bool:
	return _assign_free_slot() == 0


func _reject_peer_squad_full(peer_id:int)->void:
	_reject_join(peer_id,MSG_SQUAD_FULL)

func _reject_join(peer_id:int,reason:String)->void:
	if not is_host() or peer==null or _join_rejecting.has(peer_id):return
	_join_rejecting[peer_id]=true
	_late_join_pending.erase(peer_id)
	rpc_join_rejected.rpc_id(peer_id,reason)
	var session:=peer
	var timer:=get_tree().create_timer(.2)
	timer.timeout.connect(func()->void:
		if peer!=session or not is_host() or not multiplayer.get_peers().has(peer_id):return
		var connection:=peer.get_peer(peer_id)
		if connection and connection.get_state()==ENetPacketPeer.STATE_CONNECTED:peer.disconnect_peer(peer_id))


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
	synced_difficulty = _clamp_difficulty(difficulty)
	if is_host() and get_connected_peer_count() > 0:
		rpc_sync_lobby_settings.rpc(synced_mode, synced_world_index, synced_difficulty)


## The operations system has ten difficulty levels.
func _clamp_difficulty(value: int) -> int:
	return clampi(value, 0, maxi(MissionTypes.difficulty_count() - 1, 0))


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
	if get_connected_peer_count()>0 and _late_join_pending.is_empty():
		rpc_sync_roster.rpc(players_info)
	else:
		lobby_roster_updated.emit(players_info.duplicate(true))
		for pid in players_info:
			if int(pid)>1:rpc_sync_roster.rpc_id(int(pid),players_info)


func start_lan_match(mode: int, world_index: int, difficulty: int) -> void:
	if not is_host():
		return
	var norm_mode := _normalize_lan_mode(mode)
	var norm_world := clampi(world_index, 0, 17)
	var norm_diff := _clamp_difficulty(difficulty)
	if not players_info.has(1):
		players_info[1] = {"slot": 1, "name": local_player_name, "skin": local_player_skin}
	if get_connected_peer_count() > 0:
		rpc_sync_roster.rpc(players_info)
	rpc_start_match.rpc(norm_mode, norm_world, norm_diff)


@rpc("any_peer", "call_remote", "reliable")
func rpc_register_player_profile(p_name:String,p_skin:String,entry:Dictionary={}) -> void:
	if not is_host():
		return
	var sender := multiplayer.get_remote_sender_id()
	if sender<=1 or _join_rejecting.has(sender):return
	if _late_join_pending.has(sender):
		_register_late_join_profile(sender,p_name,p_skin,entry)
		return
	var slot:=get_peer_slot(sender)
	if slot==0 and get_tree().current_scene is MissionWorld:
		_reject_join(sender,"Подключение ещё не подтверждено.");return
	if slot==0:slot=_assign_free_slot()
	if slot == 0:
		_reject_peer_squad_full(sender)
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
	synced_difficulty = _clamp_difficulty(difficulty)
	lobby_settings_updated.emit(synced_mode, synced_world_index, synced_difficulty)


@rpc("authority", "call_local", "reliable")
func rpc_start_match(mode: int, world_index: int, difficulty: int) -> void:
	synced_mode = _normalize_lan_mode(mode)
	synced_world_index = clampi(world_index, 0, 17)
	synced_difficulty = _clamp_difficulty(difficulty)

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


# ==============================================================================
# OPERATIONS SYSTEM (MISSIONS)
# ==============================================================================
#
# The flow of one operation run:
#   1. the host rolls a few operations and shows them on the island map,
#   2. the host picks one of them,
#   3. every player picks a loadout and marks himself ready,
#   4. as soon as the whole squad is ready the run starts with the seed of
#      the picked operation.

## The host offers a list of operations. Every entry is
## {"name", "difficulty", "difficulty_title", "stations", "modifiers", "seed"}.
func sync_operation_options(options: Array) -> void:
	synced_operation_options = options.duplicate(true)
	synced_operation_index=-1;operation_preparing=false;operation_ready.clear()
	if is_host() and get_connected_peer_count() > 0:
		rpc_operation_options.rpc(synced_operation_options)
	else:
		operation_options_received.emit(synced_operation_options)


## The host picked one of the offered operations.
func sync_operation_selection(index: int) -> void:
	synced_operation_index = index
	if is_host() and get_connected_peer_count() > 0:
		rpc_operation_selection.rpc(index)
	else:
		operation_selection_received.emit(index)


## The squad moves from the island map to the weapon pick.
func open_loadout_phase(roster: Dictionary) -> void:
	operation_preparing=true;operation_first_goal=-1;operation_landing_site=0
	if roster.has(1):roster[1]["first_goal"]=-1;roster[1]["landing_site"]=0
	operation_ready.clear();operation_random_choices.clear();operation_result.clear()
	local_operation_support=""
	for slot in operation_profiles:
		operation_profiles[slot]["random"]=false
		operation_profiles[slot]["support"]=""
		operation_profiles[slot].erase("support_denied");operation_profiles[slot].erase("support_denied_id")
		operation_profiles[slot].erase("active_supports")
	for slot in roster:
		roster[slot]["support"]=""
		roster[slot]["support_denied"]=false
	if is_host() and get_connected_peer_count() > 0:
		rpc_loadout_phase.rpc(roster)
	else:
		loadout_phase_received.emit(roster)


# A host-owned navigation preference, not a restriction on mission order.
# The same roster envelope already reaches every preparation participant.
func set_operation_first_goal(index:int,seed_value:int,difficulty:int)->bool:
	if is_client() or not operation_preparing:return false
	var summary:=MissionGenerator.generate_summary(seed_value,_clamp_difficulty(difficulty))
	if index< -1 or index>=int(summary.station_count):return false
	operation_first_goal=index
	return true

func set_operation_landing_site(index:int,seed_value:int,difficulty:int)->bool:
	if is_client() or not operation_preparing or index<0 or index>1:return false
	if index==1:
		var plan:=MissionGenerator.generate(seed_value,_clamp_difficulty(difficulty))
		if plan.landing_sites.size()<2:return false
	operation_landing_site=index
	return true

## The roster changed (somebody became ready), everybody redraws the list.
func update_loadout_roster(roster: Dictionary) -> void:
	if roster.has(1):roster[1]["first_goal"]=operation_first_goal;roster[1]["landing_site"]=operation_landing_site
	if is_host() and get_connected_peer_count() > 0:
		rpc_loadout_roster.rpc(roster)
	else:
		loadout_roster_updated.emit(roster)


# Local progression stays local storage; the server receives a bounded
# gameplay-only snapshot for that peer's actual slot. No player can write
# another slot's rank, upgrades, weapon or readiness through these RPCs.
func _sanitize_operation_profile(raw:Dictionary)->Dictionary:
	var rank_value:Variant=raw.get("rank",1)
	var rank:=int(clampf(float(rank_value),1.,float(ProgressionData.MAX_RANK))) if (rank_value is int or rank_value is float) and is_finite(float(rank_value)) else 1
	var levels:Dictionary={}
	var upgrades:Variant=raw.get("upgrades",{})
	if upgrades is Dictionary:
		for id in upgrades:
			if not id is String or id.length()>64 or levels.size()>=64:continue
			var value:Variant=upgrades[id]
			if not (value is int or value is float) or not is_finite(float(value)):continue
			var cap:=UpgradeManager.get_max_level(id)
			if cap<=0:continue
			var key:=UpgradeManager.storage_key(id)
			levels[key]=maxi(int(levels.get(key,0)),int(clampf(float(value),0.,float(cap))))
	var preset_value:Variant=raw.get("preset",0)
	var unlocked:Array[String]=[]
	var raw_unlocks:Variant=raw.get("unlocks",[])
	if raw_unlocks is Array:
		for id in raw_unlocks:
			if id is String and (WeaponData.has_weapon(id) or (StratagemData.STRATAGEMS.has(id) and id not in StratagemData.RETIRED_FIELD_IDS)) and not unlocked.has(id) and unlocked.size()<96:unlocked.append(id)
	var pack_branches:Dictionary={}
	var raw_branches:Variant=raw.get("pack_branches",{})
	if raw_branches is Dictionary:
		for id in ["pack_supply","pack_medical","pack_repair","pack_survey","pack_courier","pack_screen","field_lantern","field_lure","field_lotus","field_stasis","field_stretcher","field_relay","field_crossing","support_smoke","transport_evacuator"]:
			var branch:=str(raw_branches.get(id,"a"))
			if branch in ["a","b"] and StratagemData.unlocked_at_rank(id,rank,unlocked):pack_branches[id]=branch
	var weapon_branches:Dictionary={}
	var raw_weapon_branches:Variant=raw.get("weapon_branches",{})
	if raw_weapon_branches is Dictionary:
		# Saved branch keys can be old family aliases, but the live catalogue uses canonical IDs.
		for id in WeaponData.get_all_ids():
			var key:=UpgradeManager.storage_key(id,"weapon")
			if int(levels.get(key,0))<=0:continue
			var picked:String=str(raw_weapon_branches.get(key,raw_weapon_branches.get(id,"")))
			for branch in UpgradeManager.get_branches(id,"weapon"):
				if str(branch.get("id",""))==picked:weapon_branches[key]=picked;break
	return {"weapon_branches":weapon_branches,"pack_branches":pack_branches,"rank":rank,"upgrades":levels,"preset":int(clampf(float(preset_value),0.,2.)) if (preset_value is int or preset_value is float) and is_finite(float(preset_value)) else 0,"unlocks":unlocked,"random":false,"support":SQUAD_PREPARATION.sanitize_at_rank(raw.get("support",""),rank)}

func local_operation_profile()->Dictionary:
	var sd:=get_node_or_null("/root/SaveData")
	if not sd:return {"rank":1,"upgrades":{},"preset":0,"support":local_operation_support}
	return _sanitize_operation_profile({"rank":sd.get_rank(),"upgrades":sd.progress.get("upgrades",{}),"pack_branches":sd.progress.get("upgrade_branches",{}),"weapon_branches":sd.progress.get("upgrade_branches",{}),"preset":sd.selected_loadout_preset,"unlocks":sd.get_unlocked_ids(),"support":local_operation_support if operation_preparing else ""})

func _operation_support_slots()->Array[int]:
	var out:Array[int]=[]
	for entry in get_sorted_roster():
		var slot:=int(entry.slot)
		if slot>=1 and slot<=4 and not out.has(slot):out.append(slot)
	if out.is_empty():out.append(1)
	out.sort()
	return out

# Optional key in the existing accepted gameplay profile. The host alone
# assigns a choice, and rejects a concurrent duplicate without replacing
# the first operative's preparation.
func _claim_operation_support(slot:int,profile:Dictionary)->bool:
	profile.erase("support_denied");profile.erase("support_denied_id")
	var id:=SQUAD_PREPARATION.sanitize_at_rank(profile.get("support",""),int(profile.get("rank",1))) if operation_preparing else ""
	profile["support"]=id
	if id.is_empty():return true
	for other in _operation_support_slots():
		if other==slot:continue
		if str(operation_profiles.get(other,{}).get("support",""))==id:
			profile["support"]="";profile["support_denied"]=true;profile["support_denied_id"]=id
			return false
	return true

func _freeze_operation_support()->void:
	if not operation_profiles.has(1):operation_profiles[1]=local_operation_profile()
	operation_profiles[1]["active_supports"]=SQUAD_PREPARATION.freeze(operation_profiles,_operation_support_slots()) if operation_slot_layout else []

func get_operation_pack_branches(slot:int)->Dictionary:
	return operation_profiles.get(slot,{}).get("pack_branches",{}).duplicate(true)

func get_operation_weapon_branches(slot:int)->Dictionary:
	if operation_profiles.has(slot):return operation_profiles[slot].get("weapon_branches",{}).duplicate(true)
	if slot==get_local_player_index():return local_operation_profile().get("weapon_branches",{})
	return {}

func get_operation_upgrade_levels(slot:int)->Dictionary:
	if operation_profiles.has(slot):return operation_profiles[slot].get("upgrades",{}).duplicate(true)
	if slot==get_local_player_index():return local_operation_profile().upgrades
	return {}

func _sanitize_operation_weapons(loadout:Array)->Array[String]:
	var accepted:Array[String]=[]
	const LEGACY=["pistol","shotgun","uzi","grenade","barrel","mine","rocket","railgun","fake_wall","m79","m67"]
	for raw in loadout:
		if accepted.size()>=4:break
		if not raw is String:continue
		var id:=str(raw).strip_edges().to_lower()
		if (id in LEGACY or WeaponData.has_weapon(id)) and not accepted.has(id):accepted.append(id)
	return accepted

func _sanitize_operation_stratagems(stratagems:Array)->Array[String]:
	var accepted:Array[String]=[]
	for raw in stratagems:
		if accepted.size()>=4:break
		if not raw is String:continue
		var id:=str(raw)
		if StratagemData.STRATAGEMS.has(id) and not accepted.has(id):accepted.append(id)
	return accepted

# Preparation accepts one selectable item from each category; heavy equipment
# is never issued by a preparation card.
func _preparation_choices(category:String,profile:Dictionary)->Array[String]:
	var choices:Array[String]=[]
	match category:
		"primary":choices.assign(["shotgun","uzi"])
		"secondary":choices.assign(["pistol"])
		"grenade":choices.assign(["grenade"])
	for id in WeaponData.get_ids_by_category(category):
		var data:=WeaponData.get_weapon(id)
		if int(data.get("rank",1))<=int(profile.get("rank",1)) or id in profile.get("unlocks",[]):
			if not choices.has(id):choices.append(id)
	return choices

func _valid_preparation(weapons:Array,stratagems:Array,profile:Dictionary)->bool:
	if weapons.size()!=3 or stratagems.size()!=4:return false
	for i in 3:
		if not weapons[i] in _preparation_choices(["primary","secondary","grenade"][i],profile):return false
	if _sanitize_operation_stratagems(stratagems).size()!=4:return false
	var allowed:=StratagemData.unlocked_selectable(int(profile.get("rank",1)),profile.get("unlocks",[]))
	for id in stratagems:
		if id not in allowed:return false
	return true

func all_operation_ready()->bool:
	var roster:=get_sorted_roster()
	if roster.is_empty():return bool(operation_ready.get(1,false))
	for entry in roster:
		if not bool(operation_ready.get(int(entry.slot),false)):return false
	return true

func request_random_loadout(slot:int)->void:
	if slot!=get_local_player_index():return
	if is_client():
		rpc_request_random_loadout.rpc_id(1,slot,local_operation_profile())
	else:_issue_random_loadout(slot,local_operation_profile(),1)

@rpc("any_peer","call_remote","reliable")
func rpc_request_random_loadout(slot:int,raw_profile:Dictionary)->void:
	if not is_host() or slot!=get_peer_slot(multiplayer.get_remote_sender_id()):return
	_issue_random_loadout(slot,raw_profile,multiplayer.get_remote_sender_id())

func _issue_random_loadout(slot:int,raw_profile:Dictionary,recipient:int)->void:
	if not operation_preparing:return
	var profile:=_sanitize_operation_profile(raw_profile)
	var weapons:Array[String]=[]
	for category in ["primary","secondary","grenade"]:
		var pool:=_preparation_choices(category,profile)
		weapons.append(pool.pick_random())
	var pool:=StratagemData.unlocked_selectable(int(profile.get("rank",1)),profile.get("unlocks",[]))
	pool.shuffle()
	var strats:Array[String]=[]
	for i in 4:strats.append(pool[i])
	operation_random_choices[slot]={"weapons":weapons.duplicate(),"stratagems":strats.duplicate()}
	profile["random"]=true
	_claim_operation_support(slot,profile)
	operation_loadouts[slot]=weapons;operation_stratagems[slot]=strats;operation_profiles[slot]=profile;operation_ready[slot]=false
	# Keep the rolled contents server-only until the launch RPC. Other peers
	# receive a RANDOM marker, not a list they could inspect in the menu.
	if recipient==1:random_loadout_issued.emit([],[])
	else:rpc_random_loadout_issued.rpc_id(recipient,[],[])
	loadout_ready_received.emit(slot,false,weapons)

@rpc("authority","call_remote","reliable")
func rpc_random_loadout_issued(weapons:Array,stratagems:Array)->void:
	if is_client():random_loadout_issued.emit(weapons,stratagems)

func _accept_random_profile(slot:int,weapons:Array,stratagems:Array,profile:Dictionary,keep_random:bool)->void:
	var rolled:Dictionary=operation_random_choices.get(slot,{})
	var valid:bool=keep_random and not rolled.is_empty() and rolled.weapons==weapons and rolled.stratagems==stratagems
	profile["random"]=valid
	if not valid:operation_random_choices.erase(slot)


## Selection plus readiness is a single transaction. Previously the host
## could start the mission after the ready message but before the stratagems.
func report_loadout_ready(slot:int,ready:bool,loadout:Array,stratagems:Array=[],keep_random:bool=false,support:Variant=null)->void:
	if (is_network_active() and slot!=get_local_player_index()) or get_tree().current_scene is MissionWorld:return
	if support!=null:local_operation_support=SQUAD_PREPARATION.sanitize(support) if operation_preparing else ""
	var accepted:=_sanitize_operation_weapons(loadout)
	var selected:=_sanitize_operation_stratagems(stratagems)
	if selected.is_empty():selected.assign(operation_stratagems.get(slot,DEFAULT_STRATAGEMS))
	var profile:=local_operation_profile()
	if not is_client():
		if keep_random and operation_random_choices.has(slot):
			accepted.assign(operation_random_choices[slot].weapons);selected.assign(operation_random_choices[slot].stratagems)
		_accept_random_profile(slot,accepted,selected,profile,keep_random)
		if not _claim_operation_support(slot,profile):
			local_operation_support="";ready=false
	if operation_preparing and not _valid_preparation(accepted,selected,profile):ready=false
	operation_loadouts[slot]=accepted;operation_ready[slot]=ready
	operation_stratagems[slot]=selected;operation_profiles[slot]=profile
	if is_client() and get_connected_peer_count()>0:
		rpc_loadout_ready.rpc_id(1,slot,ready,accepted,selected,profile,keep_random)
	else:loadout_ready_received.emit(slot,ready,accepted)

## Compatibility helper for old callers; the current loadout screen uses
## the single atomic report above.
func sync_loadout_stratagems(slot:int,stratagems:Array)->void:
	if (is_network_active() and slot!=get_local_player_index()) or get_tree().current_scene is MissionWorld:return
	var selected:=_sanitize_operation_stratagems(stratagems)
	operation_stratagems[slot]=selected
	operation_random_choices.erase(slot)
	if operation_profiles.has(slot):operation_profiles[slot]["random"]=false
	operation_ready[slot]=false
	if is_client() and get_connected_peer_count()>0:rpc_loadout_stratagems.rpc_id(1,slot,selected)
	else:loadout_ready_received.emit(slot,false,operation_loadouts.get(slot,[]))


## Everybody is ready, the squad may jump.
func set_operation_all_ready(ready: bool) -> void:
	if is_host() and get_connected_peer_count() > 0:
		rpc_operation_all_ready.rpc(ready)
	else:
		operation_all_ready.emit(ready)


## The host starts the run: seed of the operation, difficulty and the loadout
## of every slot.
func start_operation(mission_seed: int, difficulty: int, loadouts: Dictionary) -> void:
	if is_client():return
	if operation_preparing:
		if not all_operation_ready():return
		operation_slot_layout=true
		# Use the host's accepted frozen cards, never caller-supplied substitutions.
		operation_preparing=false
	else:
		operation_slot_layout=false;operation_first_goal=-1;operation_landing_site=0
		operation_loadouts = loadouts.duplicate(true)
	operation_result.clear()
	_freeze_operation_support()
	# Validate against the actual selected seed/difficulty at launch.
	if operation_first_goal>=0:
		var summary:=MissionGenerator.generate_summary(mission_seed,_clamp_difficulty(difficulty))
		if operation_first_goal>=int(summary.station_count):operation_first_goal=-1
	operation_profiles[1]["first_goal"]=operation_first_goal
	operation_profiles[1]["landing_site"]=operation_landing_site
	if get_connected_peer_count() > 0:
		rpc_start_operation.rpc(mission_seed,_clamp_difficulty(difficulty),operation_loadouts,operation_stratagems,operation_profiles,operation_slot_layout)
	else:
		_launch_mission_scene(mission_seed, _clamp_difficulty(difficulty), operation_loadouts)


@rpc("authority", "call_local", "reliable")
func rpc_operation_options(options: Array) -> void:
	synced_operation_options = options.duplicate(true)
	synced_operation_index=-1;operation_preparing=false;operation_ready.clear()
	operation_options_received.emit(synced_operation_options)


@rpc("authority", "call_local", "reliable")
func rpc_operation_selection(index: int) -> void:
	synced_operation_index = index
	operation_selection_received.emit(index)


@rpc("authority", "call_local", "reliable")
func rpc_loadout_phase(roster: Dictionary) -> void:
	operation_preparing=true;operation_first_goal=int(roster.get(1,{}).get("first_goal",-1));operation_landing_site=int(roster.get(1,{}).get("landing_site",0))
	local_operation_support=""
	loadout_phase_received.emit(roster)


@rpc("authority", "call_local", "reliable")
func rpc_loadout_roster(roster: Dictionary) -> void:
	operation_first_goal=int(roster.get(1,{}).get("first_goal",-1))
	operation_landing_site=int(roster.get(1,{}).get("landing_site",0))
	loadout_roster_updated.emit(roster)


@rpc("any_peer", "call_remote", "reliable")
func rpc_loadout_ready(slot:int,ready:bool,loadout:Array,stratagems:Array=[],profile:Dictionary={},keep_random:bool=false)->void:
	if not is_host() or slot<2 or slot!=get_peer_slot(multiplayer.get_remote_sender_id()) or get_tree().current_scene is MissionWorld:return
	var accepted:=_sanitize_operation_weapons(loadout)
	var selected:=_sanitize_operation_stratagems(stratagems)
	if selected.is_empty():selected.assign(operation_stratagems.get(slot,DEFAULT_STRATAGEMS))
	operation_loadouts[slot]=accepted
	operation_stratagems[slot]=selected
	if keep_random and operation_random_choices.has(slot):
		accepted.assign(operation_random_choices[slot].weapons);selected.assign(operation_random_choices[slot].stratagems)
		operation_loadouts[slot]=accepted;operation_stratagems[slot]=selected
	var accepted_profile:=_sanitize_operation_profile(profile if not profile.is_empty() else operation_profiles.get(slot,{}))
	_accept_random_profile(slot,accepted,selected,accepted_profile,keep_random)
	if not _claim_operation_support(slot,accepted_profile):ready=false
	operation_profiles[slot]=accepted_profile
	if operation_preparing and not _valid_preparation(accepted,selected,accepted_profile):ready=false
	operation_ready[slot]=ready
	loadout_ready_received.emit(slot,ready,accepted)


@rpc("any_peer", "call_remote", "reliable")
func rpc_loadout_stratagems(slot:int,stratagems:Array)->void:
	if not is_host() or slot<2 or slot!=get_peer_slot(multiplayer.get_remote_sender_id()) or get_tree().current_scene is MissionWorld:return
	operation_stratagems[slot]=_sanitize_operation_stratagems(stratagems)
	operation_random_choices.erase(slot)
	if operation_profiles.has(slot):operation_profiles[slot]["random"]=false
	operation_ready[slot]=false
	loadout_ready_received.emit(slot,false,operation_loadouts.get(slot,[]))


@rpc("authority", "call_local", "reliable")
func rpc_operation_all_ready(ready: bool) -> void:
	operation_all_ready.emit(ready)


@rpc("authority", "call_local", "reliable")
func rpc_start_operation(mission_seed:int,difficulty:int,loadouts:Dictionary,stratagems:Dictionary={},profiles:Dictionary={},slot_layout:bool=false)->void:
	operation_preparing=false
	operation_slot_layout=slot_layout
	operation_result.clear()
	_last_client_mission_snapshot=0
	operation_loadouts=loadouts.duplicate(true)
	operation_stratagems=stratagems.duplicate(true)
	operation_profiles=profiles.duplicate(true)
	operation_first_goal=int(operation_profiles.get(1,{}).get("first_goal",-1));operation_landing_site=int(operation_profiles.get(1,{}).get("landing_site",0))
	if has_node("/root/SaveData"):
		var sd = get_node("/root/SaveData")
		sd.mission_difficulty = _clamp_difficulty(difficulty)
		sd.save_data()
	if has_node("/root/GameManager"):
		var gm = get_node("/root/GameManager")
		gm.set_game_mode(GameManager.GameMode.COOP)
		gm.selected_world_index = 0
		gm.set_scores(0, 0)
		gm.total_kills = 0
		gm.current_wave = 1
		gm.change_state(GameManager.State.INIT_WORLD)
	operation_started.emit(mission_seed, difficulty, operation_loadouts)
	_launch_mission_scene(mission_seed, difficulty, operation_loadouts)


## The loadout of the local player, taken from the dictionary the host sent.
func get_local_loadout(loadouts: Dictionary) -> Array:
	var slot := get_local_player_index()
	if loadouts.has(slot):
		var own: Array = loadouts[slot]
		if not own.is_empty():
			return own.duplicate(true)
	if loadouts.has(1):
		var first: Array = loadouts[1]
		if not first.is_empty():
			return first.duplicate(true)
	return ["pistol", "shotgun", "barrel", "grenade"]


## The stratagems of the local player.
func get_local_stratagems() -> Array[String]:
	var slot := get_local_player_index()
	var out: Array[String] = []
	if operation_stratagems.has(slot):
		var own: Array = operation_stratagems[slot]
		for sid in own:
			out.append(str(sid))
		if not out.is_empty():
			return out
	if operation_stratagems.has(1):
		var first: Array = operation_stratagems[1]
		for sid in first:
			out.append(str(sid))
		if not out.is_empty():
			return out
	return DEFAULT_STRATAGEMS.duplicate()


## Loads the mission scene and puts the whole squad into it.
func _launch_mission_scene(mission_seed:int,difficulty:int,loadouts:Dictionary,late_join:bool=false)->void:
	if not is_inside_tree():
		return
	var tree := get_tree()
	if not tree:
		return

	MISSION_LAUNCH_TRACE.begin(mission_seed,_clamp_difficulty(difficulty),late_join)
	var world_packed := load("res://world/missions/mission_world.tscn") as PackedScene
	if not world_packed:
		push_error("NetworkManager: Failed to load res://world/missions/mission_world.tscn")
		return

	MISSION_LAUNCH_TRACE.mark("scene_resource_loaded")
	var prev_scene := tree.current_scene
	if has_node("/root/GameManager"):
		get_node("/root/GameManager").delete_world()
	MISSION_LAUNCH_TRACE.mark("old_world_disposal_queued")

	var world_inst := world_packed.instantiate() as MissionWorld
	if not world_inst:
		push_error("NetworkManager: mission_world.tscn is not a MissionWorld")
		return
	MISSION_LAUNCH_TRACE.mark("scene_instantiated")
	world_inst.late_join_loading=late_join
	world_inst.mission_seed = mission_seed
	world_inst.difficulty_index = _clamp_difficulty(difficulty)
	world_inst.local_loadout = get_local_loadout(loadouts)
	world_inst.strict_operation_slots=operation_slot_layout
	world_inst.preferred_first_station=int(operation_profiles.get(1,{}).get("first_goal",-1))
	world_inst.preferred_landing_site=int(operation_profiles.get(1,{}).get("landing_site",0))
	world_inst.local_stratagems = get_local_stratagems()

	MISSION_LAUNCH_TRACE.mark("scene_add_to_tree")
	tree.root.add_child(world_inst)
	tree.current_scene = world_inst

	if prev_scene and is_instance_valid(prev_scene) and prev_scene != world_inst:
		prev_scene.queue_free()
	MISSION_LAUNCH_TRACE.mark("scene_ready_returned")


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


# The existing reliable context envelope also carries ordinary E
# interactions. Only explicit neutral context actions are accepted.
func send_client_context_action(action_type:String,value:int=0)->void:
	if action_type not in ["rescue_claim","medical_search","archive_record","rescue_prepare","capture_prepare","dispatch_record","medical_stock","delta_close_marker"] or not is_client() or get_connected_peer_count()==0:return
	rpc_client_weapon_action.rpc_id(1,action_type,value if action_type in ["medical_search","archive_record","rescue_prepare","capture_prepare","dispatch_record","medical_stock","delta_close_marker"] else 0)


func send_client_stratagem(id:String,target:Vector2)->void:
	if is_client() and get_connected_peer_count()>0:rpc_client_stratagem.rpc_id(1,id,target)

@rpc("any_peer","call_remote","reliable")
func rpc_client_stratagem(id:String,target:Vector2)->void:
	if not is_host() or not target.is_finite():return
	var sender:=multiplayer.get_remote_sender_id()
	if sender>1:client_stratagem_requested.emit(sender,id,target)


func send_client_ping(target:Vector2)->void:
	if is_client() and get_connected_peer_count()>0 and target.is_finite():rpc_client_ping.rpc_id(1,target)

@rpc("any_peer","call_remote","reliable")
func rpc_client_ping(target:Vector2)->void:
	if not is_host() or not target.is_finite():return
	var sender:=multiplayer.get_remote_sender_id()
	if sender>1:client_ping_requested.emit(sender,target)


# High-frequency mission state stays byte-for-byte compatible at the
# signal boundary, while a compact packed representation reduces ENet
# fragmentation. Unknown/legacy dictionaries remain supported.
const SNAPSHOT_MAGIC:=0x424c5331
const SNAP_MAX_BYTES:=2*1024*1024
const ENEMY_KINDS:Array[String]=["zombie","runner","brute","runner_special","devil","screamer","spitter","swamper","bomber","tank","queen"]
var snapshot_raw_bytes:int=0
var snapshot_wire_bytes:int=0
var snapshot_encode_usec:int=0
var snapshot_max_wire_bytes:int=0
const REPLICA_FIELDS:Array[int]=[2,3,4,6,7,8,9,10,11,12,13]
const REPLICA_SCALE:Array[float]=[4.,4.,10.,32767.,32767.,4.,4.,32767.,32767.,4.,4.]
const REPLICA_RECORD:=28
# Object order is a wire contract. Unknown future art retains the ordinary
# dictionary encoding; positions are replica-only at quarter-pixel precision.
const OBJECT_RECORD:=9
const OBJECT_KINDS:Array[String]=["barrel","mine","pickup","trophy","vehicle:mech","zone_smoke","zone_fire","prop",
	"mission_prop:flag","mission_prop:jeep","mission_prop:barricade","mission_prop:samples","mission_prop:radio","mission_prop:artillery","mission_prop:demolition_target","mission_prop:cage","mission_prop:prisoner","mission_prop:nest","mission_prop:plane_wreck",
	"strat_turret:turret_m60","strat_turret:turret_m2","strat_turret:turret_flamer","strat_turret:turret_mortar","strat_turret:turret_rocket","strat_turret:barricade_sandbags",
	"strat_strike:napalm_f4","strat_strike:b52","strat_strike:ac47_spooky","strat_strike:artillery_105","strat_strike:flare","strat_strike:bird_dog","strat_strike:agent_orange","zone_modifier"]

const FIELD_TERMINAL_WIRE:=preload("res://world/missions/field_terminal_wire.gd")

static func encode_snapshot_wire(snapshot:Variant,original_size:int=-1,compact_terminal_offers:bool=true)->Variant:
	if not snapshot is Dictionary or str(snapshot.get("k",""))!="mission":return snapshot
	var compact:Dictionary=snapshot.duplicate(false)
	var terminal_compacted:=false
	if compact_terminal_offers and snapshot.get("ms") is Dictionary:
		var compact_ms:=FIELD_TERMINAL_WIRE.pack_state(snapshot.ms)
		terminal_compacted=compact_ms.has("ftc")
		compact["ms"]=compact_ms
	var enemies:Array=snapshot.get("en",[])
	# Quantize replica-only values to subpixel precision (positions and
	# velocity ±0.125 game pixels). Actual host health/hit calculations
	# never consume the wire representation. Rare out-of-range values
	# fall back to the original full state rather than clamp.
	var records:=PackedByteArray();records.resize(enemies.size()*REPLICA_RECORD)
	var valid:=true
	for i in enemies.size():
		var e=enemies[i]
		if not e is Array or e.size()!=14:valid=false;break
		var kind:=ENEMY_KINDS.find(str(e[1]));var mask:=int(e[5]) # 0..4 limb mask; bit 5 confirmed death
		if kind<0 or mask<0 or mask>255 or int(e[0])<0 or int(e[0])>4294967295:valid=false;break
		var off:=i*REPLICA_RECORD
		records.encode_u32(off,int(e[0]));records[off+4]=kind;records[off+5]=mask
		for j in REPLICA_FIELDS.size():
			var value:=float(e[REPLICA_FIELDS[j]])*REPLICA_SCALE[j]
			if not is_finite(value) or value>32767. or value< -32768.:valid=false;break
			records.encode_s16(off+6+j*2,roundi(value))
		if not valid:break
	if valid:
		compact.erase("en");compact["eb"]=records

	# Previously each object repeated a Variant envelope, a string and two
	# floating-point coordinates. Keep exact typed extras separately; never
	# alter the host's game state or silently clamp an unknown object.
	var objects:Array=snapshot.get("ob",[])
	if not objects.is_empty():
		var object_records:=PackedByteArray();object_records.resize(objects.size()*OBJECT_RECORD)
		var extras:Array=[];var objects_valid:=true
		for i in objects.size():
			var o=objects[i]
			if not o is Array or o.size()<4 or o.size()>5:objects_valid=false;break
			var kind:=OBJECT_KINDS.find(str(o[1]));var id:=int(o[0])
			var x:=float(o[2])*4.;var y:=float(o[3])*4.
			if kind<0 or id<0 or id>4294967295 or not is_finite(x) or not is_finite(y) or x>32767. or x< -32768. or y>32767. or y< -32768.:objects_valid=false;break
			var off:=i*OBJECT_RECORD
			object_records.encode_u32(off,id);object_records[off+4]=kind|(128 if o.size()==5 else 0)
			object_records.encode_s16(off+5,roundi(x));object_records.encode_s16(off+7,roundi(y))
			if o.size()==5:extras.append(o[4])
		if objects_valid:
			compact.erase("ob");compact["obp"]=object_records
			if not extras.is_empty():compact["obx"]=extras

	var raw:=var_to_bytes(compact)
	if raw.size()<850:
		# A compact terminal snapshot can be small *because* its original
		# metadata was removed. Don't fall back to a larger raw packet.
		if not terminal_compacted:return snapshot
		if original_size<0:original_size=var_to_bytes(snapshot).size()
		if original_size<850:return snapshot
	var packed:=raw.compress(FileAccess.COMPRESSION_ZSTD)
	if original_size<0:original_size=var_to_bytes(snapshot).size()
	if packed.is_empty() or packed.size()+48>=original_size:return snapshot
	return [SNAPSHOT_MAGIC,raw.size(),packed]

static func decode_snapshot_wire(wire:Variant)->Variant:
	if not wire is Array or wire.size()!=3 or not wire[0] is int or int(wire[0])!=SNAPSHOT_MAGIC:return wire
	if not wire[2] is PackedByteArray:return null
	var count:=int(wire[1])
	if count<=0 or count>SNAP_MAX_BYTES:return null
	var raw:PackedByteArray=(wire[2] as PackedByteArray).decompress(count,FileAccess.COMPRESSION_ZSTD)
	if raw.size()!=count:return null
	var result:Variant=bytes_to_var(raw)
	if not result is Dictionary:return null
	if result.get("ms") is Dictionary and result.ms.has("ftc"):
		var restored:Variant=FIELD_TERMINAL_WIRE.unpack_state(result.ms)
		if not restored is Dictionary:return null
		result["ms"]=restored
	if result.has("eb"):
		if not result.eb is PackedByteArray:return null
		var records:PackedByteArray=result.eb
		if records.size()%REPLICA_RECORD!=0:return null
		var enemies:Array=[]
		for off in range(0,records.size(),REPLICA_RECORD):
			var kind:=int(records[off+4])
			if kind<0 or kind>=ENEMY_KINDS.size():return null
			var entry:Array=[];entry.resize(14)
			entry[0]=records.decode_u32(off);entry[1]=ENEMY_KINDS[kind];entry[5]=int(records[off+5])
			for j in REPLICA_FIELDS.size():
				entry[REPLICA_FIELDS[j]]=float(records.decode_s16(off+6+j*2))/REPLICA_SCALE[j]
			enemies.append(entry)
		result.erase("eb");result["en"]=enemies
	if result.has("obp"):
		if not result.obp is PackedByteArray or not result.get("obx",[]) is Array:return null
		var object_records:PackedByteArray=result.obp
		if object_records.size()%OBJECT_RECORD!=0:return null
		var extras:Array=result.get("obx",[]);var extra_index:=0
		var objects:Array=[]
		for offset in range(0,object_records.size(),OBJECT_RECORD):
			var flags:=int(object_records[offset+4]);var kind:=flags&127
			if kind>=OBJECT_KINDS.size():return null
			var entry:Array=[object_records.decode_u32(offset),OBJECT_KINDS[kind],float(object_records.decode_s16(offset+5))*.25,float(object_records.decode_s16(offset+7))*.25]
			if flags&128:
				if extra_index>=extras.size():return null
				entry.append(extras[extra_index]);extra_index+=1
			objects.append(entry)
		if extra_index!=extras.size():return null
		result.erase("obp");result.erase("obx");result["ob"]=objects

	return result

func send_world_snapshot(snapshot:Variant)->void:
	if not is_host() or get_connected_peer_count()==0:return
	var started:=Time.get_ticks_usec()
	snapshot_raw_bytes=var_to_bytes(snapshot).size()
	var wire:Variant=encode_snapshot_wire(snapshot,snapshot_raw_bytes)
	snapshot_encode_usec=Time.get_ticks_usec()-started
	snapshot_wire_bytes=var_to_bytes(wire).size()
	snapshot_max_wire_bytes=maxi(snapshot_max_wire_bytes,snapshot_wire_bytes)
	if get_tree().current_scene is MissionWorld:
		for pid in players_info:
			if int(pid)>1:rpc_world_snapshot.rpc_id(int(pid),wire)
	else:rpc_world_snapshot.rpc(wire)


func send_world_event(event_name: String, payload: Dictionary = {}) -> void:
	if not is_host() or get_connected_peer_count() == 0:
		return
	if get_tree().current_scene is MissionWorld:
		for pid in players_info:
			if int(pid)>1:rpc_world_event.rpc_id(int(pid),event_name,payload)
	else:rpc_world_event.rpc(event_name,payload)


func send_match_ended(reason:String,p1_score:int,p2_score:int,winner_idx:int,total_kills:int,wave:int,result:Dictionary={}) -> void:
	if not is_host() or get_connected_peer_count() == 0:
		return
	if _late_join_pending.is_empty():rpc_match_ended.rpc(reason,p1_score,p2_score,winner_idx,total_kills,wave,result)
	else:
		for pid in players_info:
			if int(pid)>1:rpc_match_ended.rpc_id(int(pid),reason,p1_score,p2_score,winner_idx,total_kills,wave,result)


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
	if not is_client() or _late_join_client_nonce!=0:
		return
	var decoded:Variant=decode_snapshot_wire(snapshot)
	if decoded!=null:
		if decoded is Dictionary and str(decoded.get("k",""))=="mission":_last_client_mission_snapshot=Time.get_ticks_msec()
		world_snapshot_received.emit(decoded)


@rpc("authority", "call_remote", "reliable")
func rpc_world_event(event_name: String, payload: Dictionary) -> void:
	if not is_client():
		return
	world_event_received.emit(event_name, payload)


@rpc("authority", "call_remote", "reliable")
func rpc_match_ended(reason:String,p1_score:int,p2_score:int,winner_idx:int,total_kills:int,wave:int,result:Dictionary={}) -> void:
	if not is_client():
		return
	operation_result=result.duplicate(true)
	match_ended_received.emit(reason, p1_score, p2_score, winner_idx, total_kills, wave)


# ==============================================================================
# MULTIPLAYER SIGNAL HANDLERS
# ==============================================================================

# Reserve only the roster slot during authentication/loading. No operative,
# no mission mutation and no token are created until the acknowledged scene.
func _reserve_late_join(pid:int)->void:
	var world:=get_tree().current_scene as MissionWorld
	var slot:=_assign_free_slot()
	if slot==0:_reject_peer_squad_full(pid);return
	var reason:=world.late_join_closed_reason()
	if not reason.is_empty():_reject_join(pid,reason);return
	if world.reinforcements_left<=_late_join_pending.size():
		_reject_join(pid,"Свободных подкреплений нет.");return
	_late_join_serial+=1
	_late_join_pending[pid]={"slot":slot,"nonce":_late_join_serial,"world":world.get_instance_id(),"deadline":Time.get_ticks_msec()+LATE_JOIN_TIMEOUT_MS,"profile":{},"offered":false,"ready":false}

func _local_late_join_entry()->Dictionary:
	var out:Dictionary={"profile":local_operation_profile()}
	var sd:=get_node_or_null("/root/SaveData")
	if sd and sd.selected_loadout_preset<sd.loadout_presets.size():
		var preset:Variant=sd.loadout_presets[sd.selected_loadout_preset]
		if preset is Dictionary:
			out["weapons"]=preset.get("weapons",[])
			out["stratagems"]=preset.get("stratagems",[])
	return out

func _register_late_join_profile(pid:int,p_name:String,p_skin:String,entry:Dictionary)->void:
	var request:Dictionary=_late_join_pending[pid]
	if request.offered:return
	var raw:Variant=entry.get("profile",{})
	var profile:=_sanitize_operation_profile(raw if raw is Dictionary else {})
	# A newcomer receives the frozen launch manifest, not a new bonus.
	profile["support"]=""
	var chosen:Variant=entry.get("weapons",[])
	var extras:Variant=entry.get("stratagems",[])
	var loadout:=_sanitize_operation_weapons(chosen if chosen is Array else [])
	var strats:=_sanitize_operation_stratagems(extras if extras is Array else [])
	if not _valid_preparation(loadout,strats,profile):
		loadout.assign(["shotgun","pistol","grenade"]);strats.assign(StratagemData.normalize_selection(strats,int(profile.get("rank",1)),profile.get("unlocks",[])))
	request["member"]={"slot":request.slot,"name":sanitize_player_name(p_name),"skin":sanitize_skin_id(p_skin,int(request.slot))}
	request["profile"]=profile;request["loadout"]=loadout;request["stratagems"]=strats

func _tick_late_join_requests()->void:
	var world:=get_tree().current_scene as MissionWorld
	for pid in _late_join_pending.keys():
		var request:Dictionary=_late_join_pending[pid]
		if not is_instance_valid(world) or world.get_instance_id()!=int(request.world):
			_reject_join(int(pid),"Операция закончилась до подключения.");continue
		if Time.get_ticks_msec()>=int(request.deadline):
			_reject_join(int(pid),"Истекло время подключения к операции.");continue
		var reason:=world.late_join_closed_reason()
		if not reason.is_empty():_reject_join(int(pid),reason);continue
		if world.phase=="landing" or not request.has("member"):continue
		var slot:=int(request.slot)
		if not bool(request.offered):
			request.offered=true
			var roster:=players_info.duplicate(true);roster[pid]=request.member
			var items:=operation_loadouts.duplicate(true);items[slot]=request.loadout
			var extras:=operation_stratagems.duplicate(true);extras[slot]=request.stratagems
			var profiles:=operation_profiles.duplicate(true);profiles[slot]=request.profile
			rpc_late_join_offer.rpc_id(int(pid),int(request.nonce),world.mission_seed,world.difficulty_index,roster,items,extras,profiles,operation_slot_layout)
			continue
		if not bool(request.ready) or world.reinforcement_in_flight():continue
		var spot:=world.late_join_spawn_position()
		if not spot.is_finite():continue
		# Commit once, before the next snapshot; the existing flight returns
		# a token if an admitted player leaves before actual touchdown.
		players_info[pid]=request.member
		operation_loadouts[slot]=request.loadout
		operation_stratagems[slot]=request.stratagems
		operation_profiles[slot]=request.profile
		if not world.admit_late_join(slot,spot):
			players_info.erase(pid);operation_loadouts.erase(slot);operation_stratagems.erase(slot);operation_profiles.erase(slot)
			_reject_join(int(pid),"Не удалось подтвердить место в отряде.");continue
		_late_join_pending.erase(pid)
		if remote_peer_id==0:remote_peer_id=int(pid)
		for recipient in players_info:
			if int(recipient)>1:
				rpc_late_join_admitted.rpc_id(int(recipient),int(request.nonce),slot,int(pid),players_info,request.loadout,request.stratagems,request.profile)
		lobby_roster_updated.emit(players_info.duplicate(true))
		peer_connected.emit(int(pid))

@rpc("authority","call_remote","reliable")
func rpc_late_join_offer(nonce:int,seed_value:int,difficulty:int,roster:Dictionary,items:Dictionary,extras:Dictionary,profiles:Dictionary,slot_layout:bool)->void:
	if not is_client() or _late_join_client_nonce!=0 or get_tree().current_scene is MissionWorld:return
	_late_join_client_nonce=nonce
	rpc_sync_roster(roster)
	operation_preparing=false;operation_slot_layout=slot_layout;operation_result.clear()
	operation_loadouts=items.duplicate(true);operation_stratagems=extras.duplicate(true);operation_profiles=profiles.duplicate(true)
	operation_first_goal=int(operation_profiles.get(1,{}).get("first_goal",-1));operation_landing_site=int(operation_profiles.get(1,{}).get("landing_site",0))
	_last_client_mission_snapshot=0
	var gm:=get_node_or_null("/root/GameManager")
	if gm:
		gm.set_game_mode(GameManager.GameMode.COOP);gm.selected_world_index=0
		gm.set_scores(0,0);gm.total_kills=0;gm.current_wave=1
		gm.change_state(GameManager.State.INIT_WORLD)
	operation_started.emit(seed_value,difficulty,operation_loadouts)
	_launch_mission_scene(seed_value,difficulty,operation_loadouts,true)
	var world:=get_tree().current_scene as MissionWorld
	if is_instance_valid(world) and world.is_node_ready():
		rpc_late_join_ready.rpc_id(1,nonce)

@rpc("any_peer","call_remote","reliable")
func rpc_late_join_ready(nonce:int)->void:
	if not is_host():return
	var pid:=multiplayer.get_remote_sender_id()
	if not _late_join_pending.has(pid):return
	var request:Dictionary=_late_join_pending[pid]
	if request.offered and int(request.nonce)==nonce:request.ready=true

@rpc("authority","call_remote","reliable")
func rpc_late_join_admitted(nonce:int,slot:int,pid:int,roster:Dictionary,items:Array,extras:Array,profile:Dictionary)->void:
	if not is_client():return
	var own:=pid==multiplayer.get_unique_id()
	if own and _late_join_client_nonce!=nonce:return
	var world:=get_tree().current_scene as MissionWorld
	if not is_instance_valid(world):return
	operation_loadouts[slot]=items;operation_stratagems[slot]=extras;operation_profiles[slot]=profile
	rpc_sync_roster(roster)
	world.accept_late_join_replica(slot,own)
	if own:_late_join_client_nonce=0


func _on_multiplayer_peer_connected(id: int) -> void:
	_auth_pending.erase(id);_auth_rejections.erase(id)
	if is_host():
		if get_tree().current_scene is MissionWorld and not players_info.has(id):
			_reserve_late_join(id);return
		if not players_info.has(id):
			var slot := _assign_free_slot()
			if slot == 0:
				_reject_peer_squad_full(id)
				return
			players_info[id] = {
				"slot": slot,
				"name": "Player %d" % slot,
				"skin": sanitize_skin_id("", slot)
			}
		if remote_peer_id == 0:
			remote_peer_id = id
		rpc_sync_lobby_settings.rpc_id(id, synced_mode, synced_world_index, synced_difficulty)
		_broadcast_roster()
	elif id == 1:
		remote_peer_id = 1
	peer_connected.emit(id)


func _on_multiplayer_peer_disconnected(id:int)->void:
	if is_host():
		_join_rejecting.erase(id);_late_join_pending.erase(id)
		if not players_info.has(id):
			return
		var slot:=get_peer_slot(id)
		players_info.erase(id)
		operation_ready.erase(slot);operation_loadouts.erase(slot);operation_stratagems.erase(slot);operation_profiles.erase(slot);operation_random_choices.erase(slot)
		if id == remote_peer_id:
			remote_peer_id = 0
			for pid in players_info.keys():
				if int(pid) > 1:
					remote_peer_id = int(pid)
					break
		_broadcast_roster()
	peer_disconnected.emit(id)


@rpc("authority", "call_remote", "reliable")
func rpc_join_rejected(reason:String)->void:
	disconnect_reason=reason
	var world:=get_tree().current_scene
	if world is MissionWorld:
		lobby_return_notice=reason
		disconnect_network()
		call_deferred("_return_client_to_lobby",weakref(world))
	else:disconnect_network()
	join_rejected.emit(reason)
	server_disconnected.emit()


func _on_multiplayer_connected_to_server() -> void:
	remote_peer_id = 1
	if not _profile_loaded:
		load_local_profile()
	rpc_register_player_profile.rpc_id(1,local_player_name,local_player_skin,_local_late_join_entry())
	connected_to_server.emit()


func _on_multiplayer_connection_failed() -> void:
	if _closing_network or _protocol_hosting:return
	if disconnect_reason.is_empty() and not _auth_pending.is_empty():disconnect_reason=_protocol_notice()
	if disconnect_reason.is_empty():
		disconnect_reason = "Connection failed. Check IP, port, and firewall/VPN."
	disconnect_network()
	connection_failed.emit()


func _on_multiplayer_server_disconnected() -> void:
	if _closing_network or _protocol_hosting or not is_lan_session:return
	if disconnect_reason.is_empty() and not _auth_pending.is_empty():disconnect_reason=_protocol_notice()
	if disconnect_reason.is_empty():disconnect_reason = "Host disconnected."
	_finish_client_host_loss(disconnect_reason)
