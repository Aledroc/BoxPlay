extends SceneTree
func _initialize()->void:_run.call_deferred()
func frames(n:int=1)->void:
	for i in n:await process_frame
func _run()->void:
	var mode:="default"
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--preset="):mode=arg.trim_prefix("--preset=")
	var lobby=load("res://world/lobby_world.tscn").instantiate();root.add_child(lobby);current_scene=lobby;await frames(8)
	lobby._open_operation_list();await frames(4)
	var screen=lobby._operation_screen
	if not screen.visible or screen.operation_rows.is_empty():print("FULL_FLOW_FAIL no operation screen");quit(2);return
	screen.operation_rows[0].pressed.emit();await frames(3);screen._start_button.pressed.emit();await frames(4)
	var gear=lobby._loadout_screen
	if not gear.visible:print("FULL_FLOW_FAIL no loadout");quit(2);return
	if mode=="random":gear._on_random_pressed();await frames(5)
	elif mode=="alternate":gear.select_preset(2);await frames(5)
	print("FULL_FLOW selected seed=",lobby._operation_options[lobby._selected_operation].seed," difficulty=",lobby.selected_difficulty," preset=",mode," weapons=",gear.get_weapon_loadout()," strata=",gear.current_stratagems)
	gear._ready_button.pressed.emit();await frames(4)
	print("FULL_FLOW readiness=",gear.is_ready," all_ready=",gear.all_ready," start_disabled=",gear._start_button.disabled)
	if gear._start_button.disabled:quit(3);return
	gear._start_button.pressed.emit();await frames(3)
	var mission=current_scene
	if not is_instance_valid(mission) or mission==lobby:print("FULL_FLOW_FAIL launch");quit(4);return
	print("FULL_FLOW launch phase=",mission.phase," strict=",mission.strict_operation_slots," actor count=",mission.players.size())
	var start:=Time.get_ticks_msec()
	while mission.phase=="landing" and Time.get_ticks_msec()-start<60000:await process_frame
	await create_timer(1.0).timeout
	var p=mission._get_local_player();var ok:bool=mission.phase=="station" and is_instance_valid(p) and not p.input_locked
	print("FULL_FLOW_RESULT phase=",mission.phase," unlocked=",ok);quit(0 if ok else 1)
