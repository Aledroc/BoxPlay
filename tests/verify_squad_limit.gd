extends Node

var _failures: Array[String] = []
var _rejected_reason: String = ""
var _server_disconnected_fired: bool = false


func _ready() -> void:
	call_deferred("_run_tests")


func _assert(cond: bool, msg: String) -> void:
	if not cond:
		_failures.append(msg)
		push_error("FAIL: " + msg)
	else:
		print("PASS: " + msg)


func _on_join_rejected(reason: String) -> void:
	_rejected_reason = reason


func _on_server_disconnected() -> void:
	_server_disconnected_fired = true


func _run_tests() -> void:
	var nm: Node = get_node_or_null("/root/NetworkManager")
	_assert(nm != null, "NetworkManager autoload exists")
	if nm == null:
		get_tree().quit(1)
		return

	_assert(nm.MAX_CLIENTS == 3, "MAX_CLIENTS == 3")
	_assert(nm.MAX_SQUAD_SIZE == 4, "MAX_SQUAD_SIZE == 4")
	_assert(nm.MSG_SQUAD_FULL.find("Отряд полон") >= 0, "MSG_SQUAD_FULL contains 'Отряд полон'")

	var host_err: int = nm.host_game(7899)
	_assert(host_err == OK, "host_game succeeded on port 7899")

	nm.players_info[2] = {"slot": 2, "name": "P2", "skin": "bond"}
	nm.players_info[3] = {"slot": 3, "name": "P3", "skin": "swat"}
	nm.players_info[4] = {"slot": 4, "name": "P4", "skin": "bambo"}

	_assert(nm.players_info.size() == 4, "players_info has 4 players")
	_assert(nm.is_squad_full(), "is_squad_full() is true with 4 players")
	_assert(nm._assign_free_slot() == 0, "_assign_free_slot() returns 0 when full")

	nm._on_multiplayer_peer_connected(999)
	_assert(nm.players_info.size() == 4, "5th peer 999 did not increase players_info size")
	_assert(not nm.players_info.has(999), "5th peer 999 is not added to players_info")

	nm.join_rejected.connect(_on_join_rejected)
	nm.server_disconnected.connect(_on_server_disconnected)
	_rejected_reason = ""
	_server_disconnected_fired = false

	nm.rpc_join_rejected(nm.MSG_SQUAD_FULL)
	_assert(nm.disconnect_reason == nm.MSG_SQUAD_FULL, "disconnect_reason set to MSG_SQUAD_FULL")
	_assert(_rejected_reason == nm.MSG_SQUAD_FULL, "join_rejected signal emitted with MSG_SQUAD_FULL")
	_assert(_server_disconnected_fired, "server_disconnected signal emitted on rejection")

	var lobby_scene := load("res://world/lobby_world.tscn") as PackedScene
	_assert(lobby_scene != null, "lobby_world.tscn loads")
	if lobby_scene != null:
		var lobby := lobby_scene.instantiate() as LobbyWorld
		add_child(lobby)
		await get_tree().process_frame
		nm.disconnect_reason = nm.MSG_SQUAD_FULL
		lobby._on_join_rejected(nm.MSG_SQUAD_FULL)
		_assert(
			lobby._join_status_label != null and lobby._join_status_label.text.find("Отряд полон") >= 0,
			"LobbyWorld _join_status_label shows 'Отряд полон'"
		)
		_assert(
			lobby._status_label != null and lobby._status_label.visible and lobby._status_label.text.find("Отряд полон") >= 0,
			"LobbyWorld _status_label visible and shows 'Отряд полон'"
		)
		lobby.queue_free()

	nm.disconnect_network()

	if _failures.is_empty():
		print("ALL SQUAD LIMIT TESTS PASSED")
		get_tree().quit(0)
	else:
		print("SQUAD LIMIT TESTS FAILED: %d" % _failures.size())
		get_tree().quit(1)
