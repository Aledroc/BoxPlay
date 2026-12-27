extends Node

const TEST_PORT: int = 17777
const NM_SCRIPT = preload("res://scripts/autoload/NetworkManager.gd")

var _role: String = "dual_branch"
var _step: int = 0
var _ticks: int = 0
var _done: bool = false

# Multi-branch mode nodes (1 Host + 2 Clients = 3 players simultaneously)
var _host_branch: Node = null
var _client1_branch: Node = null
var _client2_branch: Node = null
var _host_nm: Node = null
var _client1_nm: Node = null
var _client2_nm: Node = null

var _c1_lobby_synced: bool = false
var _c2_lobby_synced: bool = false
var _host_started: bool = false
var _c1_started: bool = false
var _c2_started: bool = false

var _host_got_c1_input: bool = false
var _host_got_c2_input: bool = false
var _host_got_c2_weapon: bool = false
var _host_got_c1_brush: bool = false
var _c1_received_snapshot: bool = false
var _c2_received_snapshot: bool = false
var _c1_received_event: bool = false
var _c2_received_event: bool = false
var _c1_disconnected_clean: bool = false
var _c2_left_verified: bool = false

var _mission_snapshot: Dictionary = {}


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--lan-role="):
			_role = arg.split("=", true, 1)[1]

	print("--- BEGIN LAN MULTIPLAYER VERIFICATION (role=%s) ---" % _role)

	if _role == "host":
		_run_process_host()
	elif _role == "client":
		_run_process_client()
	else:
		_run_multi_branch_test()


func _process(_delta: float) -> void:
	if _done:
		return
	_ticks += 1

	if _role == "dual_branch":
		_tick_multi_branch()


# =============================================================================
# MODE 1: SINGLE-PROCESS 3-PLAYER MULTI-BRANCH + LOBBY + SKINS/NAMES + SNAPSHOT
# =============================================================================

func _run_multi_branch_test() -> void:
	# 1. Verify NetworkManager autoload, MAX_CLIENTS == 3 & IPv4 discovery
	assert(has_node("/root/NetworkManager"), "NetworkManager autoload must be registered")
	var nm_auto = get_node("/root/NetworkManager")
	assert(nm_auto.MAX_CLIENTS == 3, "NetworkManager.MAX_CLIENTS must be 3 (4 players total)")
	var ips: Array[Dictionary] = nm_auto.get_local_ipv4_addresses()
	for entry in ips:
		var ip_str := str(entry["ip"])
		assert(not ip_str.begins_with("127."), "127.x.x.x loopback must be filtered out: %s" % ip_str)
		assert(not ip_str.contains(":"), "IPv6 must be filtered out: %s" % ip_str)
		assert(entry.has("category") and entry.has("label"), "IPv4 entry must include category and label")
	print("[PASS] NetworkManager MAX_CLIENTS=3 & IPv4 discovery verified (%d IPv4 addresses)" % ips.size())

	# 2b. Every skin offered by the lobby must survive NetworkManager, Settings and PlayerEntity
	var settings_node := get_node_or_null("/root/Settings")
	var prev_skin := ""
	if settings_node:
		prev_skin = str(settings_node.get_player_skin())
	var lobby_ids: Array[String] = []
	for opt in LobbyWorld.SKIN_OPTIONS:
		lobby_ids.append(str(opt["id"]))
	for sid in lobby_ids:
		assert(nm_auto.sanitize_skin_id(sid, 1) == sid, "NetworkManager must accept lobby skin '%s'" % sid)
		assert(nm_auto.VALID_SKINS.has(sid), "NetworkManager.VALID_SKINS must include '%s'" % sid)
		if settings_node:
			settings_node.set_player_skin(sid)
			assert(settings_node.get_player_skin() == sid, "Settings must keep lobby skin '%s'" % sid)
	assert(nm_auto.sanitize_skin_id("not_a_skin", 2) == "bond", "Unknown skin must fall back to the slot default")
	if settings_node:
		settings_node.set_player_skin("invalid_skin")
		assert(settings_node.get_player_skin() == "gijoe", "Invalid skin must fall back to gijoe")
		settings_node.set_player_skin(prev_skin)
		assert(settings_node.get_player_skin() == prev_skin, "Settings skin must be restored after the check")
	# Список скинов лобби и список валидных скинов должны совпадать.
	assert(lobby_ids.size() == nm_auto.VALID_SKINS.size(), "Lobby skin count must match VALID_SKINS (%d vs %d)" % [lobby_ids.size(), nm_auto.VALID_SKINS.size()])
	for sid in nm_auto.VALID_SKINS:
		assert(lobby_ids.has(sid), "Lobby must offer the skin '%s'" % sid)
	print("[PASS] All %d lobby skins accepted by NetworkManager and Settings; unknown ids fall back" % lobby_ids.size())

	# 3. Verify room_base.gd returns >= 4 player spawn points even on minimal room_base.tscn
	var room_base_scene := load("res://world/rooms/room_base.tscn") as PackedScene
	if room_base_scene:
		var rb := room_base_scene.instantiate() as RoomBase
		add_child(rb)
		var pts := rb.get_spawn_points_player()
		assert(pts.size() >= 4, "RoomBase.get_spawn_points_player() must return >= 4 positions (got %d)" % pts.size())
		rb.queue_free()
		print("[PASS] RoomBase.get_spawn_points_player() returned %d safe spawn positions" % pts.size())

	# 4. Verify PlayerEntity 1..4 index, skin_id override in BoxheadVisual, and NameLabel
	var player_scene := load("res://entities/player.tscn") as PackedScene
	assert(player_scene != null, "Failed to load player.tscn")
	var test_p := player_scene.instantiate() as PlayerEntity
	test_p.player_index = 4
	test_p.skin_id = "swat"
	test_p.player_name = "VeryLongPlayerNicknameOver16"
	add_child(test_p)
	assert(test_p.player_index == 4, "player_index must support 1..4 (got %d)" % test_p.player_index)
	assert(test_p.player_name.length() <= 16, "player_name must clamp to 16 chars")
	assert(test_p.name_label != null and test_p.name_label.text == test_p.player_name, "NameLabel must display player_name")
	var vis := test_p.get_node_or_null("VisualRoot")
	assert(vis != null and vis._resolve_skin() == "swat", "BoxheadVisual must resolve player.skin_id='swat'")
	for opt in LobbyWorld.SKIN_OPTIONS:
		var sid := str(opt["id"])
		test_p.skin_id = sid
		assert(test_p.get_resolved_skin_id() == sid, "PlayerEntity must accept lobby skin '%s'" % sid)
		assert(vis._resolve_skin() == sid, "BoxheadVisual must resolve lobby skin '%s'" % sid)
	test_p.skin_id = "swat"
	test_p.queue_free()
	print("[PASS] PlayerEntity (index 1..4, skin_id override, NameLabel) verified")

	# 5. Setup isolated Host + 2 Client MultiplayerAPI branches in same SceneTree
	_host_branch = Node.new()
	_host_branch.name = "HostBranch"
	add_child(_host_branch)
	var host_mp := SceneMultiplayer.new()
	host_mp.root_path = _host_branch.get_path()
	get_tree().set_multiplayer(host_mp, _host_branch.get_path())

	_client1_branch = Node.new()
	_client1_branch.name = "Client1Branch"
	add_child(_client1_branch)
	var client1_mp := SceneMultiplayer.new()
	client1_mp.root_path = _client1_branch.get_path()
	get_tree().set_multiplayer(client1_mp, _client1_branch.get_path())

	_client2_branch = Node.new()
	_client2_branch.name = "Client2Branch"
	add_child(_client2_branch)
	var client2_mp := SceneMultiplayer.new()
	client2_mp.root_path = _client2_branch.get_path()
	get_tree().set_multiplayer(client2_mp, _client2_branch.get_path())

	_host_nm = NM_SCRIPT.new()
	_host_nm.name = "NetworkManager"
	_host_nm.auto_launch_world_on_start = false
	_host_branch.add_child(_host_nm)

	_client1_nm = NM_SCRIPT.new()
	_client1_nm.name = "NetworkManager"
	_client1_nm.auto_launch_world_on_start = false
	_client1_branch.add_child(_client1_nm)

	_client2_nm = NM_SCRIPT.new()
	_client2_nm.name = "NetworkManager"
	_client2_nm.auto_launch_world_on_start = false
	_client2_branch.add_child(_client2_nm)

	_host_nm.local_player_name = "AlphaHost"
	_host_nm.local_player_skin = "gijoe"
	_client1_nm.local_player_name = "BravoClient"
	_client1_nm.local_player_skin = "chief"
	_client2_nm.local_player_name = "CharlieP3"
	_client2_nm.local_player_skin = "bambo"

	_client1_nm.lobby_settings_updated.connect(func(mode: int, world_idx: int, diff: int):
		if mode == GameManager.GameMode.DEATHMATCH and world_idx == 4 and diff == 2:
			_c1_lobby_synced = true
	)
	_client2_nm.lobby_settings_updated.connect(func(mode: int, world_idx: int, diff: int):
		if mode == GameManager.GameMode.DEATHMATCH and world_idx == 4 and diff == 2:
			_c2_lobby_synced = true
	)
	_host_nm.match_started.connect(func(_m: int, _w: int, _d: int): _host_started = true)
	_client1_nm.match_started.connect(func(_m: int, _w: int, _d: int): _c1_started = true)
	_client2_nm.match_started.connect(func(_m: int, _w: int, _d: int): _c2_started = true)

	_host_nm.client_input_received.connect(func(peer_id: int, data: Dictionary):
		var slot: int = _host_nm.get_peer_slot(peer_id)
		if slot == 2 and data.get("fire", false) == true and Vector2(data.get("move", Vector2.ZERO)).x > 0.5:
			_host_got_c1_input = true
		elif slot == 3 and data.get("fire", true) == false and Vector2(data.get("move", Vector2.ZERO)).y < -0.5:
			_host_got_c2_input = true
	)
	_host_nm.client_weapon_action_received.connect(func(peer_id: int, action: String, val: int):
		if _host_nm.get_peer_slot(peer_id) == 3 and action == "slot" and val == 3:
			_host_got_c2_weapon = true
		if _host_nm.get_peer_slot(peer_id)==2 and action=="clear_brush":
			_host_got_c1_brush=true
	)

	_client1_nm.world_snapshot_received.connect(func(snap: Variant):
		if snap is Dictionary and str((snap as Dictionary).get("k", "")) == "mission":
			_c1_received_snapshot = true
	)
	_client2_nm.world_snapshot_received.connect(func(snap: Variant):
		if snap is Dictionary and str((snap as Dictionary).get("k", "")) == "mission":
			_c2_received_snapshot = true
	)
	_client1_nm.world_event_received.connect(func(ev: String, _p: Dictionary):
		if ev == "explosion_fx":
			_c1_received_event = true
	)
	_client2_nm.world_event_received.connect(func(ev: String, _p: Dictionary):
		if ev == "explosion_fx":
			_c2_received_event = true
	)
	_client1_nm.server_disconnected.connect(func():
		_c1_disconnected_clean = true
	)

	var host_err: Error = _host_nm.host_game(TEST_PORT)
	assert(host_err == OK, "Host failed to bind port %d: %d" % [TEST_PORT, host_err])
	assert(_host_nm.is_host() == true, "is_host() must be true")
	var join1_err: Error = _client1_nm.join_game("127.0.0.1", TEST_PORT)
	assert(join1_err == OK, "Client 1 failed to connect: %d" % join1_err)
	var join2_err: Error = _client2_nm.join_game("127.0.0.1", TEST_PORT)
	assert(join2_err == OK, "Client 2 failed to connect: %d" % join2_err)
	print("[PASS] Host + 2 Clients ENet peers started on 127.0.0.1:%d" % TEST_PORT)


func _tick_multi_branch() -> void:
	if _ticks > 400:
		push_error("Timeout waiting for 3-player LAN loopback checks (step=%d) peers=%d c1=%d c2=%d host_roster=%s c1_roster=%s c2_roster=%s" % [
			_step,
			_host_nm.get_connected_peer_count() if _host_nm else -1,
			_client1_nm.get_connected_peer_count() if _client1_nm else -1,
			_client2_nm.get_connected_peer_count() if _client2_nm else -1,
			str(_host_nm.players_info) if _host_nm else "null",
			str(_client1_nm.players_info) if _client1_nm else "null",
			str(_client2_nm.players_info) if _client2_nm else "null"
		])
		print("LAN FLAGS input1=",_host_got_c1_input," input2=",_host_got_c2_input," weapon=",_host_got_c2_weapon," snapshot1=",_c1_received_snapshot," snapshot2=",_c2_received_snapshot," event1=",_c1_received_event," event2=",_c2_received_event)
		get_tree().quit(1)
		return

	if _step == 0:
		if _host_nm.get_connected_peer_count() == 2 and _client1_nm.get_connected_peer_count() >= 1 and _client2_nm.get_connected_peer_count() >= 1:
			var roster: Array[Dictionary] = _host_nm.get_sorted_roster()
			var c1_roster: Array[Dictionary] = _client1_nm.get_sorted_roster()
			var c2_roster: Array[Dictionary] = _client2_nm.get_sorted_roster()
			var profiles_ready: bool = (
				roster.size() == 3 and c1_roster.size() == 3 and c2_roster.size() == 3
				and str(roster[0]["name"]) == "AlphaHost" and str(roster[0]["skin"]) == "gijoe"
				and str(roster[1]["name"]) == "BravoClient" and str(roster[1]["skin"]) == "chief"
				and str(roster[2]["name"]) == "CharlieP3" and str(roster[2]["skin"]) == "bambo"
				and int(_host_nm.get_local_player_index()) == 1
				and int(_client1_nm.get_local_player_index()) == 2
				and int(_client2_nm.get_local_player_index()) == 3
			)
			if profiles_ready:
				_step = 1
				print("[PASS] 3-player handshake & roster profile sync verified (AlphaHost/gijoe, BravoClient/chief, CharlieP3/bambo)")
				_host_nm.sync_lobby_settings(GameManager.GameMode.DEATHMATCH, 4, 2)

	elif _step == 1 and _c1_lobby_synced and _c2_lobby_synced:
		_step = 2
		print("[PASS] Lobby settings RPC synced to all clients (DeathMatch, Map 5, Hard)")
		_host_nm.start_lan_match(GameManager.GameMode.COOP, 2, 1)

	elif _step == 2 and _host_started and _c1_started and _c2_started:
		_step = 3
		print("[PASS] rpc_start_match synced on Host, Client 1, and Client 2")

		_verify_world_mission_snapshot()

		_client1_nm.send_client_input({"move": Vector2(1, 0), "aim": Vector2(1, 0), "fire": true})
		_client2_nm.send_client_input({"move": Vector2(0, -1), "aim": Vector2(0, -1), "fire": false})
		_client2_nm.send_client_weapon_action("slot", 3)
		_client1_nm.send_client_weapon_action("clear_brush")
		_host_nm.send_world_snapshot(_mission_snapshot)
		_host_nm.send_world_event("explosion_fx", {"pos": Vector2(100, 100), "rad": 64.0})

	elif _step == 3 and _host_got_c1_input and _host_got_c2_input and _host_got_c2_weapon and _host_got_c1_brush and _c1_received_snapshot and _c2_received_snapshot and _c1_received_event and _c2_received_event:
		_step = 4
		print("[PASS] Per-peer input routing (P2 & P3), weapon/tool action, mission snapshot, and event RPCs verified")
		# Disconnect only Client 2 first -> Host and Client 1 must stay alive
		_client2_nm.disconnect_network()

	elif _step == 3 and _ticks%12==0:
		if not _host_got_c1_input:_client1_nm.send_client_input({"move": Vector2(1,0),"aim": Vector2.RIGHT,"fire":true})
		if not _host_got_c2_input:_client2_nm.send_client_input({"move": Vector2(0,-1),"aim": Vector2.UP,"fire":false})
		if not _c1_received_snapshot or not _c2_received_snapshot:_host_nm.send_world_snapshot(_mission_snapshot)

	elif _step == 4 and _host_nm.get_connected_peer_count() == 1:
		if not _c2_left_verified:
			_c2_left_verified = true
			assert(_host_nm.is_network_active() and _client1_nm.is_network_active(), "Host and Client 1 must stay active when Client 2 leaves")
			assert(_host_nm.players_info.size() == 2, "Roster must shrink to 2 players after Client 2 leaves")
			print("[PASS] Partial client disconnect verified (Host + Client 1 remain active)")
			_host_nm.disconnect_network()

	elif _step == 4 and _c2_left_verified and _c1_disconnected_clean:
		_done = true
		assert(not _host_nm.is_network_active(), "Host network must be inactive after disconnect")
		assert(not _client1_nm.is_network_active(), "Client 1 network must be inactive after server disconnect")
		print("[PASS] Clean full disconnect verified")
		print("--- 3-PLAYER LAN LOOPBACK TEST PASSED ---")
		get_tree().quit(0)


# =============================================================================
# WORLD SCENE: players + mission snapshot of the new base
# =============================================================================

## The base WorldScene must spawn the players of a run and must build and
## apply the mission snapshot that travels over the network:
##   {"k": "mission", "en": [...], "ob": [...], "pj": [...], "pl": [...], "ms": {...}}
func _verify_world_mission_snapshot() -> void:
	var world_scene := load("res://world/world.tscn") as PackedScene
	assert(world_scene != null, "res://world/world.tscn must exist")
	var w := world_scene.instantiate() as WorldScene
	add_child(w)

	var room_scene := load("res://world/rooms/room_base.tscn") as PackedScene
	assert(room_scene != null, "res://world/rooms/room_base.tscn must exist")
	w.setup_world(room_scene, 3)
	assert(w.players.size() == 3, "WorldScene must support spawning 3 players (got %d)" % w.players.size())
	assert(w.current_room != null, "WorldScene must keep the room it was given")
	assert(w.hud != null, "WorldScene must create the HUD")
	w.players[0].player_name = "AlphaHost"
	w.players[1].player_name = "BravoClient"
	w.players[2].player_name = "CharlieP3"
	w.players[2].global_position = Vector2(333, 222)
	var changed_weapon:=w.players[2].equip_weapon_by_id("m16a1")
	w.players[2].select_weapon_index(w.players[2].weapons.find(changed_weapon))
	changed_weapon.mag_ammo=0
	changed_weapon.magazines_left=changed_weapon.mag_count-2
	changed_weapon.ammo=changed_weapon.mag_size*changed_weapon.magazines_left
	changed_weapon.is_reloading=true
	changed_weapon.reload_timer=.7
	w.players[2].velocity=Vector2(12,4)
	w.players[2].is_crouching=true

	# An enemy of the run must show up in the snapshot.
	var zombie := (load("res://entities/zombie.tscn") as PackedScene).instantiate() as ZombieEntity
	zombie.zombie_variant = "brute"
	w.entities.add_child(zombie)
	zombie.global_position = Vector2(120, 140)
	zombie.apply_limb_mask(8)
	zombie.velocity=Vector2(12,4)
	zombie.last_limb_hit_direction=Vector2.RIGHT
	zombie.last_limb_hit_position=Vector2(118,143)

	w.players[1].begin_brush_action(Vector2.UP,-1)
	w.players[1].health=80.
	w.players[1].apply_status(DamageSystem.STATUS_POISON,3.)
	var snapshot: Dictionary = w._build_world_snapshot()
	assert(str(snapshot.get("k", "")) == "mission", "Snapshot must carry the 'mission' marker")
	for key in ["en", "ob", "pj", "pl", "ms"]:
		assert(snapshot.has(key), "Snapshot must carry the '%s' block" % key)

	var plist: Array = snapshot.get("pl", [])
	assert(plist.size() == 3, "Snapshot must carry the 3 players (got %d)" % plist.size())
	var p3 = plist[2]
	assert(p3 is Array and (p3 as Array).size() == 6, "A player entry preserves the original 5 slots and appends authoritative weapon state")
	assert(int(p3[0]) == 3, "The third player must sit in slot 3 (got %d)" % int(p3[0]))
	assert(is_equal_approx(float(p3[1]), 333.0) and is_equal_approx(float(p3[2]), 222.0), "Decoded P3 position mismatch")

	var elist: Array = snapshot.get("en", [])
	assert(elist.size() == 1, "Snapshot must carry the spawned enemy (got %d)" % elist.size())
	var e0 = elist[0]
	assert(e0 is Array and (e0 as Array).size() == 14, "Enemy snapshot preserves first 5 fields and appends limb mask, facing, velocity and last limb impact")
	assert(int(e0[5])==8 and Vector2(float(e0[8]),float(e0[9]))==Vector2(12,4), "Host crawl mask and velocity must be serialized")
	assert(Vector2(float(e0[10]),float(e0[11]))==Vector2.RIGHT and Vector2(float(e0[12]),float(e0[13]))==Vector2(118,143), "Host impact position and direction must be serialized")
	var kind_val = e0[1]
	assert(str(kind_val) == "brute" or (kind_val is int and int(kind_val) == 2), "The enemy kind must reach the client (got %s)" % str(kind_val))
	assert(is_equal_approx(float(e0[2]), 120.0) and is_equal_approx(float(e0[3]), 140.0), "Enemy position mismatch")

	var ms: Dictionary = snapshot.get("ms", {})
	for key in ["phase", "station", "status", "progress", "modifiers", "done"]:
		assert(ms.has(key), "The mission state must carry '%s'" % key)
	assert(int(ms.get("station", 0)) >= 1, "The mission state must know the station")

	# The client rebuilds the world out of that snapshot.
	var client_world := world_scene.instantiate() as WorldScene
	add_child(client_world)
	client_world.setup_world(room_scene, 3)
	client_world._apply_world_snapshot(snapshot)
	assert(client_world.players.size() == 3, "The client world must have the players of the snapshot")
	assert(client_world.players[2].global_position.is_equal_approx(Vector2(333, 222)), "The client must move the puppet to the host position")
	var remote_weapon:=client_world.players[2].active_weapon
	assert(remote_weapon.weapon_id==changed_weapon.weapon_id and remote_weapon.mag_ammo==changed_weapon.mag_ammo and remote_weapon.magazines_left==changed_weapon.magazines_left and remote_weapon.ammo==changed_weapon.ammo and remote_weapon.max_ammo==changed_weapon.max_ammo and remote_weapon.is_reloading, "Client must receive authoritative game reserve, magazine and reload")
	assert(client_world.players[1].brush_clear_timer>0. and client_world.players[1].brush_clear_direction==Vector2.UP,"Client receives the timed clearing tool pose")
	assert(client_world.players[1].is_poisoned() and is_equal_approx(client_world.players[1].health,80.),"Host poison status and actual HP reach the client")
	assert(client_world.players[2].velocity==Vector2(12,4) and client_world.players[2].is_crouching, "Client receives locomotion state for synced visual/audio steps")
	var old_snapshot:=snapshot.duplicate(true)
	old_snapshot["pl"][2]=(p3 as Array).slice(0,5)
	client_world._apply_world_snapshot(old_snapshot)
	assert(remote_weapon.magazines_left==changed_weapon.magazines_left and remote_weapon.is_reloading, "Old five-field player snapshot still preserves known reserve")
	var client_enemies := 0
	for c in client_world.entities.get_children():
		if c is ZombieEntity:
			client_enemies += 1
			assert(c.is_crawling() and c.velocity==Vector2(12,4), "Client must reconstruct crawling pose state and velocity")
	assert(client_enemies == 1, "The client must create the enemy of the snapshot (got %d)" % client_enemies)
	assert(client_world.mission_state.has("phase"), "The client must store the mission state")

	# An enemy that is gone from the snapshot is gone on the client as well.
	var empty_snapshot: Dictionary = snapshot.duplicate(true)
	empty_snapshot["tk"] = int(snapshot.get("tk", 0)) + 1
	empty_snapshot["en_full"] = true
	empty_snapshot["en"] = []
	client_world._apply_world_snapshot(empty_snapshot)
	var left_enemies := 0
	for c in client_world.entities.get_children():
		if c is ZombieEntity:
			left_enemies += 1
	assert(left_enemies == 0, "The client must remove the enemy that left the snapshot")

	# The input of a client drives the player of that client on the host.
	var nm_auto := get_node("/root/NetworkManager")
	var saved_roster: Dictionary = nm_auto.players_info.duplicate(true)
	nm_auto.players_info[77] = {"slot": 2, "name": "BravoClient", "skin": "chief"}
	w._on_client_input_received(77, {"move": Vector2(1, 0), "aim": Vector2(0.5, 0.5), "fire": true})
	assert(w.players[1].is_remote_controlled == true, "The remote player must be marked as remote controlled")
	assert(w.players[1].remote_move_vec.is_equal_approx(Vector2(1, 0)), "The remote input must reach the player")
	assert(w.players[1].remote_fire == true, "The fire flag must reach the player")
	w.players[1].brush_clear_timer=0.
	w._on_client_utility_action_received(77,"clear_brush",0)
	assert(w.players[1].brush_clear_timer>0.,"Host routes clearing utility request to the authoritative remote actor")
	nm_auto.players_info = saved_roster

	_mission_snapshot = snapshot
	client_world.dispose()
	client_world.queue_free()
	w.dispose()
	w.queue_free()
	print("[PASS] WorldScene spawns the players of a run, builds the mission snapshot and applies it on the client")


# =============================================================================
# MODE 2: REAL 2-PROCESS END-TO-END WORLD SYNC TEST
# =============================================================================

func _spawn_root_watcher(role_name: String) -> void:
	var src := """extends Node
const TEST_PORT: int = 17778
var role: String = "%s"
var step: int = 0
var ticks: int = 0
var done: bool = false
var world_loaded: bool = false
var host_got_input: bool = false
var client_got_snap: bool = false
var client_got_game_over: bool = false
var p2_start_x: float = 0.0
var client_p2_moved: bool = false
var finish_ticks: int = 0
var world_ref: Node = null

func _ready() -> void:
	var nm = get_node("/root/NetworkManager")
	if role == "host":
		nm.client_input_received.connect(func(_peer_id: int, d: Dictionary):
			if Vector2(d.get("move", Vector2.ZERO)).x > 0.5:
				host_got_input = true
		)
		var err: Error = nm.host_game(TEST_PORT)
		assert(err == OK, "Process Host failed to bind port")
		print("[HOST] Listening on %%d" %% TEST_PORT)
	else:
		nm.world_snapshot_received.connect(func(snap: Variant):
			if snap is Dictionary and str((snap as Dictionary).get("k", "")) == "mission":
				client_got_snap = true
		)
		nm.match_ended_received.connect(func(reason: String, _p1: int, _p2: int, _w: int, _k: int, _wv: int):
			var world := get_tree().current_scene as WorldScene
			if reason == "player dead" and world and world.hud and world.hud.game_over_overlay and world.hud.game_over_overlay.visible:
				client_got_game_over = true
				print("[CLIENT] Verified GAME OVER overlay visible on LAN Client!")
		, CONNECT_DEFERRED)
		nm.server_disconnected.connect(func():
			if client_got_snap and world_loaded and client_got_game_over:
				done = true
				print("[CLIENT] Mission snapshots + P2 movement synced (moved=%%s) + GAME OVER overlay + clean disconnect -> PASS & EXIT 0" %% str(client_p2_moved))
				get_tree().quit(0)
			else:
				push_error("[CLIENT] Missing verification: snap=%%s world=%%s game_over=%%s" %% [str(client_got_snap), str(world_loaded), str(client_got_game_over)])
				get_tree().quit(1)
		)
		var err: Error = nm.join_game("127.0.0.1", TEST_PORT)
		assert(err == OK, "Process Client failed to start connect")
		print("[CLIENT] Connecting to 127.0.0.1:%%d" %% TEST_PORT)

func _process(_delta: float) -> void:
	if done:
		return
	ticks += 1
	var nm = get_node("/root/NetworkManager")
	if ticks > 450:
		push_error("[%%s] Timeout in 2-process test (step=%%d)" %% [role.to_upper(), step])
		nm.disconnect_network()
		get_tree().quit(1)
		return
	if role == "host":
		if step == 0 and nm.get_connected_peer_count() == 1:
			step = 1
			print("[HOST] Client connected, launching WorldScene (COOP, Map 1)...")
			nm.start_lan_match(GameManager.GameMode.COOP, 0, 0)
		elif step == 1 and get_tree().current_scene is WorldScene:
			step = 2
			world_ref = get_tree().current_scene
			var world := get_tree().current_scene as WorldScene
			assert(world.players.size() == 2, "Host WorldScene must have 2 players")
			assert(world.players[1].is_remote_controlled == true, "Host P2 must be remote controlled")
			assert(world.hud != null, "Host WorldScene must have a HUD")
			p2_start_x = world.players[1].global_position.x
			print("[HOST] WorldScene active, waiting for Client input...")
		elif step == 2 and host_got_input:
			var world := world_ref as WorldScene
			if world and world.players.size() >= 2 and world.players[1].global_position.x > p2_start_x + 5.0:
				step = 3
				finish_ticks = 0
				print("[HOST] Client input moved Host P2 (x=%%.1f -> %%.1f)! Killing all players to verify Client GAME OVER..." %% [p2_start_x, world.players[1].global_position.x])
				for pl in world.players:
					pl.take_damage(9999.0)
		elif step == 3:
			finish_ticks += 1
			var world := world_ref as WorldScene
			if world and not world.is_game_over:
				return
			if finish_ticks >= 25:
				nm.disconnect_network()
				done = true
				print("[HOST] PASS & EXIT 0")
				get_tree().quit(0)
	else:
		if not world_loaded and get_tree().current_scene is WorldScene:
			world_loaded = true
			var world := get_tree().current_scene as WorldScene
			assert(world.players.size() == 2, "Client WorldScene must have 2 puppet players")
			assert(world.players[0].is_network_puppet == true, "Client P1 must be network puppet")
			assert(world.players[1].is_network_puppet == true, "Client P2 must be network puppet")
			p2_start_x = world.players[1].global_position.x
			print("[CLIENT] WorldScene loaded! Sending P2 input to Host...")
		if world_loaded and nm.is_client():
			var world := get_tree().current_scene as WorldScene
			if world and world.players.size() >= 2 and world.players[1].global_position.x > p2_start_x + 3.0:
				client_p2_moved = true
			nm.send_client_input({"move": Vector2(1, 0), "aim": Vector2(1, 0), "fire": false})
""" % role_name
	var script := GDScript.new()
	script.source_code = src
	script.reload()
	var watcher := Node.new()
	watcher.name = "LanTestWatcher"
	watcher.set_script(script)
	get_tree().root.call_deferred("add_child", watcher)


func _run_process_host() -> void:
	_done = true
	_spawn_root_watcher("host")


func _run_process_client() -> void:
	_done = true
	_spawn_root_watcher("client")
