extends SceneTree

func _init() -> void:
	print("--- BEGIN BOXHEAD 2PLAY SKELETON VERIFICATION ---")
	
	# Verify Autoload singletons
	assert(GameManager != null, "GameManager singleton missing!")
	assert(SaveData != null, "SaveData singleton missing!")
	assert(InputManager != null, "InputManager singleton missing!")
	assert(SoundManager != null, "SoundManager singleton missing!")
	print("[PASS] All Autoload singletons present.")
	
	# Verify initial state
	assert(GameManager.current_state == GameManager.State.INIT, "Initial state must be INIT")
	print("[PASS] Initial state: INIT")
	
	# Test State Transitions: INIT -> INTRO -> MAIN -> SELECT_WORLD -> LOADING_WORLD -> RUN_WORLD -> DEBRIEF
	GameManager.change_state(GameManager.State.INTRO)
	assert(GameManager.current_state == GameManager.State.INTRO, "Failed transitioning to INTRO")
	print("[PASS] Transition to INTRO")
	
	GameManager.change_state(GameManager.State.MAIN)
	assert(GameManager.current_state == GameManager.State.MAIN, "Failed transitioning to MAIN")
	print("[PASS] Transition to MAIN")
	
	GameManager.change_state(GameManager.State.SELECT_WORLD)
	assert(GameManager.current_state == GameManager.State.SELECT_WORLD, "Failed transitioning to SELECT_WORLD")
	print("[PASS] Transition to SELECT_WORLD")
	
	# Test mode and world selection
	GameManager.set_game_mode(GameManager.GameMode.COOP)
	assert(GameManager.game_mode == GameManager.GameMode.COOP, "Game mode should be COOP")
	assert(GameManager.player_count == 2, "Player count in COOP should be 2")
	print("[PASS] Mode setting: COOP with 2 players")
	
	GameManager.change_state(GameManager.State.LOADING_WORLD)
	assert(GameManager.current_state == GameManager.State.LOADING_WORLD, "Failed transitioning to LOADING_WORLD")
	print("[PASS] Transition to LOADING_WORLD")
	
	GameManager.change_state(GameManager.State.RUN_WORLD)
	assert(GameManager.current_state == GameManager.State.RUN_WORLD, "Failed transitioning to RUN_WORLD")
	print("[PASS] Transition to RUN_WORLD")
	
	# Test debrief and score
	GameManager.set_scores(15400, 12200)
	GameManager.change_state(GameManager.State.DEBRIEF)
	assert(GameManager.current_state == GameManager.State.DEBRIEF, "Failed transitioning to DEBRIEF")
	assert(GameManager.score_p1 == 15400 and GameManager.score_p2 == 12200, "Scores not preserved")
	print("[PASS] Transition to DEBRIEF with preserved scores")
	
	# Test SaveData
	SaveData.game_speed = 1.2
	SaveData.difficulty = 2
	SaveData.save_data()
	SaveData.load_data()
	assert(is_equal_approx(SaveData.game_speed, 1.2), "SaveData speed mismatch")
	assert(SaveData.difficulty == 2, "SaveData difficulty mismatch")
	print("[PASS] SaveData persistent settings test passed")
	
	# Test InputManager
	var p1_right_events = InputMap.action_get_events("p1_right")
	assert(p1_right_events.size() > 0, "InputManager failed to register p1_right")
	var p2_fire_events = InputMap.action_get_events("p2_fire")
	assert(p2_fire_events.size() > 0, "InputManager failed to register p2_fire")
	print("[PASS] InputManager Action Map registrations verified")
	
	# Test SoundManager
	assert(SoundManager.SOUND_SHOTGUN_FIRE != "", "Sound definition missing")
	print("[PASS] SoundManager constants and API verified")
	
	print("--- ALL PHASE 1 CHECKS PASSED SUCCESSFULLY ---")
	quit(0)
