extends Node

## Regression: picking up a trophy in the live mission used a removed LAN API.
const MISSION_SCENE := preload("res://world/missions/mission_world.tscn")
var failures: Array[String] = []

func _check(condition: bool, message: String) -> void:
	if not condition:
		failures.append(message)

func _ready() -> void:
	call_deferred("_run")

func _run() -> void:
	Updater.github_owner = ""
	NetworkManager.disconnect_network()
	var mission := MISSION_SCENE.instantiate() as MissionWorld
	add_child(mission)
	await get_tree().process_frame
	var player := mission.players[0] as PlayerEntity
	_check(is_instance_valid(player), "Mission has no player")
	_check(not NetworkManager.is_network_active(), "Expected an offline mission")
	_try_pickup(mission, player, "offline")
	await get_tree().process_frame
	var err := NetworkManager.host_game(17831)
	_check(err == OK and NetworkManager.is_host(), "Could not start test LAN host")
	if err == OK:
		_try_pickup(mission, player, "LAN host")
	NetworkManager.disconnect_network()
	for failure in failures:
		push_error(failure)
	if failures.is_empty():
		print("PASS: E pickup handler in offline mission and LAN host, with live trophy callback")
	get_tree().quit(0 if failures.is_empty() else 1)

func _try_pickup(mission: MissionWorld, player: PlayerEntity, mode: String) -> void:
	var before: int = int(player.get_carried_trophies().get("dogtag", 0))
	var trophy := mission.spawn_trophy("dogtag", player.global_position, "test_trophy_" + mode)
	_check(trophy.try_collect_local(player), "Local pickup failed: " + mode)
	_check(trophy.is_collected, "Trophy not collected: " + mode)
	_check(int(player.get_carried_trophies().get("dogtag", 0)) == before + 1, "Trophy count wrong: " + mode)
	_check(not mission._trophies.has(trophy), "Live mission callback did not remove trophy: " + mode)
