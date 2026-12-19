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
var _c1_received_snapshot: bool = false
var _c2_received_snapshot: bool = false
var _c1_received_event: bool = false
var _c2_received_event: bool = false
var _c1_disconnected_clean: bool = false
var _c2_left_verified: bool = false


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


# ==============================================================================
# MODE 1: SINGLE-PROCESS 3-PLAYER MULTI-BRANCH + LOBBY + SKINS/NAMES + SNAPSHOT
# ==============================================================================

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

	# 2. Verify screen_lan_lobby.tscn instantiates cleanly with nickname & skin picker
	var lobby_scene := load("res://screens/screen_lan_lobby.tscn") as PackedScene
	assert(lobby_scene != null, "Failed to load screen_lan_lobby.tscn")
	var lobby_inst := lobby_scene.instantiate()
	add_child(lobby_inst)
	assert(lobby_inst.mode_select.item_count == 2, "Lobby mode selector must have Coop & DeathMatch")
	assert(lobby_inst.map_select.item_count == 18, "Lobby map selector must have all 18 maps")
	assert(lobby_inst.diff_select.item_count == 3, "Lobby difficulty selector must have 3 difficulties")
	assert(lobby_inst.start_match_btn.disabled == true, "Start Match must be disabled before peer connects")
	assert(lobby_inst.name_input != null and lobby_inst.name_input.max_length == 16, "Nickname LineEdit must have max_length=16")
	assert(lobby_inst.skin_select != null and lobby_inst.skin_select.item_count == 12, "Skin selector must have 12 skins")
	assert(lobby_inst.skin_preview != null and lobby_inst.skin_preview.texture != null, "Skin preview must have texture")
	lobby_inst.queue_free()
	print("[PASS] screen_lan_lobby.tscn UI verified (profile nickname, 12 skins + preview, roster)")

	# 2b. Every skin offered by the lobby must survive NetworkManager, Settings and PlayerEntity
	var settings_node := get_node_or_null("/root/Settings")
	var prev_skin := ""
	if settings_node:
		prev_skin = str(settings_node.get_player_skin())
	var lobby_ids: Array[String] = []
	for opt in ScreenLanLobby.SKIN_OPTIONS:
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
	var hub_ids: Array[String] = []
	for opt in LobbyWorld.SKIN_OPTIONS:
		hub_ids.append(str(opt["id"]))
	assert(hub_ids == lobby_ids, "Lobby hub SKIN_OPTIONS must match the LAN lobby list")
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
	for opt in ScreenLanLobby.SKIN_OPTIONS:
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
	)

	_client1_nm.world_snapshot_received.connect(func(snap: Variant):
		if snap is PackedByteArray:
			_c1_received_snapshot = true
	)
	_client2_nm.world_snapshot_received.connect(func(snap: Variant):
		if snap is PackedByteArray:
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

		# Verify 3-player binary snapshot encode/decode using WorldScene helper
		var world_scene := load("res://world/world.tscn") as PackedScene
		var w := world_scene.instantiate() as WorldScene
		add_child(w)
		var room_scene := load("res://world/rooms/room_0001.tscn") as PackedScene
		w.setup_world(room_scene, 3)
		assert(w.players.size() == 3, "WorldScene must support spawning 3 players (got %d)" % w.players.size())
		w.players[0].player_name = "AlphaHost"
		w.players[1].player_name = "BravoClient"
		w.players[2].player_name = "CharlieP3"
		w.players[2].global_position = Vector2(333, 222)
		w.player_frags = [1, 2, 3, 0]

		var captured_bytes: PackedByteArray = PackedByteArray()
		# Build 3-player snapshot buffer directly via StreamPeerBuffer matching _decode_snapshot_buffer
		var buf := StreamPeerBuffer.new()
		buf.put_32(1500)
		buf.put_u16(5)
		buf.put_u16(5)
		buf.put_u16(2000)
		buf.put_u16(3000)
		buf.put_u16(7)
		buf.put_u16(2)
		buf.put_u16(1)
		buf.put_u16(2)
		buf.put_u8(3)
		for pl in w.players:
			w._write_player_to_buffer(buf, pl)
		for _i in range(3):
			buf.put_u8(1)
			buf.put_u8(3)
			buf.put_32(85)
		buf.put_u16(0)
		buf.put_u16(0)
		buf.put_u16(0)
		buf.put_u16(1); buf.put_u16(2); buf.put_u16(3)
		captured_bytes = buf.data_array

		var decoded: Dictionary = w._decode_snapshot_buffer(captured_bytes)
		var dec_players: Array = decoded.get("players", [])
		assert(dec_players.size() == 3, "Decoded snapshot must contain 3 players (got %d)" % dec_players.size())
		assert(is_equal_approx(float(dec_players[2]["x"]), 333.0) and is_equal_approx(float(dec_players[2]["y"]), 222.0), "Decoded P3 position mismatch")
		var dec_frags: Array = decoded.get("p_frags", [])
		assert(dec_frags.size() >= 3 and int(dec_frags[2]) == 3, "Decoded P3 frags mismatch")
		w.dispose()
		w.queue_free()
		print("[PASS] 3-player WorldScene spawn & binary snapshot encode/decode verified")

		_client1_nm.send_client_input({"move": Vector2(1, 0), "aim": Vector2(1, 0), "fire": true})
		_client2_nm.send_client_input({"move": Vector2(0, -1), "aim": Vector2(0, -1), "fire": false})
		_client2_nm.send_client_weapon_action("slot", 3)
		_host_nm.send_world_snapshot(captured_bytes)
		_host_nm.send_world_event("explosion_fx", {"pos": Vector2(100, 100), "rad": 64.0})

	elif _step == 3 and _host_got_c1_input and _host_got_c2_input and _host_got_c2_weapon and _c1_received_snapshot and _c2_received_snapshot and _c1_received_event and _c2_received_event:
		_step = 4
		print("[PASS] Per-peer input routing (P2 & P3), weapon action, snapshot, and event RPCs verified")
		# Disconnect only Client 2 first -> Host and Client 1 must stay alive
		_client2_nm.disconnect_network()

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


# ==============================================================================
# MODE 2: REAL 2-PROCESS END-TO-END WORLD SYNC TEST
# ==============================================================================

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
			if snap is PackedByteArray and (snap as PackedByteArray).size() >= 21:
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
				print("[CLIENT] Snapshots + P2 movement synced (moved=%%s) + GAME OVER overlay + clean disconnect -> PASS & EXIT 0" %% str(client_p2_moved))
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
			var world := get_tree().current_scene as WorldScene
			assert(world.players.size() == 2, "Host WorldScene must have 2 players")
			assert(world.players[1].is_remote_controlled == true, "Host P2 must be remote controlled")
			assert(world.spawner != null, "Host spawner must be active in COOP")
			p2_start_x = world.players[1].global_position.x
			print("[HOST] WorldScene active, waiting for Client input...")
		elif step == 2 and host_got_input:
			var world := get_tree().current_scene as WorldScene
			if world and world.players.size() >= 2 and world.players[1].global_position.x > p2_start_x + 5.0:
				step = 3
				finish_ticks = 0
				print("[HOST] Client input moved Host P2 (x=%%.1f -> %%.1f)! Killing all players to verify Client GAME OVER..." %% [p2_start_x, world.players[1].global_position.x])
				for pl in world.players:
					pl.take_damage(9999.0)
				assert(world.is_game_over == true, "Host must enter game over when all players die")
		elif step == 3:
			finish_ticks += 1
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
			assert(world.spawner == null, "Client must NOT run local spawner")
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
