extends Node
## Opt-in export smoke. Only launched from the normal lobby with both
## the headless CI environment and the explicit user argument.
func _frames(count: int) -> void:
	for i in count:
		await get_tree().process_frame

func _fail(reason: String) -> void:
	push_error("RELEASE_SMOKE_FAIL " + reason)
	get_tree().quit(1)

func run(lobby: Node) -> void:
	await _frames(8)
	if not is_instance_valid(lobby) or get_tree().current_scene != lobby or lobby.players.is_empty() or not is_instance_valid(lobby._loadout_screen):
		_fail("lobby did not initialize")
		return
	print("RELEASE_SMOKE_LOBBY_PASS")
	if "--mission" not in OS.get_cmdline_user_args():
		get_tree().quit()
		return
	lobby._open_operation_list()
	await _frames(5)
	if lobby._operation_options.size() != 4:
		_fail("operation offers")
		return
	var option: Dictionary = lobby._operation_options[0]
	print("RELEASE_SMOKE_OPERATION seed=", option.get("seed"), " level=", lobby.selected_difficulty + 1)
	lobby._on_operation_picked(0)
	lobby._on_operation_start_requested(0)
	await _frames(5)
	if not lobby._loadout_phase_started or not lobby._loadout_screen.visible:
		_fail("loadout not opened")
		return
	lobby._loadout_screen._on_ready_pressed()
	await _frames(5)
	var nm: Node = get_node("/root/NetworkManager")
	if not nm.all_operation_ready():
		_fail("loadout not accepted")
		return
	lobby._on_operation_start_requested(0)
	await _frames(5)
	var mission: Node = get_tree().current_scene
	if not is_instance_valid(mission) or not mission is MissionWorld:
		_fail("mission not entered")
		return
	var suspended := false
	for i in 3600:
		if mission.phase != "landing":
			break
		var actor: Node = mission._get_local_player()
		if is_instance_valid(actor) and actor.airlift_active and actor.visible:
			suspended = true
		await get_tree().process_frame
	await get_tree().create_timer(1.1).timeout
	var player: Node = mission._get_local_player()
	if not suspended or mission.phase != "station" or not is_instance_valid(player) or player.airlift_active or player.input_locked or mission._intro_hud_alpha < 0.99:
		_fail("landing incomplete: phase=%s suspended=%s HUD=%s" % [mission.phase, suspended, mission._intro_hud_alpha])
		return
	print("RELEASE_SMOKE_MISSION_PASS phase=", mission.phase, " HUD=", mission._intro_hud_alpha)
	get_tree().quit()
