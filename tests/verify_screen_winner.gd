extends Node

var play_again_emitted: bool = false
var main_menu_emitted: bool = false

func _on_play_again_received() -> void:
	play_again_emitted = true

func _on_main_menu_received() -> void:
	main_menu_emitted = true

func _ready() -> void:
	print("--- BEGIN SCREEN_WINNER VERIFICATION ---")
	
	# 1. Verify screen_winner.tscn resource loading
	var winner_scene_path := "res://screens/screen_winner.tscn"
	assert(ResourceLoader.exists(winner_scene_path), "screen_winner.tscn not found in screens directory!")
	var winner_packed := load(winner_scene_path) as PackedScene
	assert(winner_packed != null, "Failed to load screen_winner.tscn as PackedScene")
	print("[PASS] screen_winner.tscn loaded successfully")

	# 2. Instantiate ScreenWinner node
	var screen = winner_packed.instantiate()
	assert(screen != null, "screen_winner failed to instantiate")
	add_child(screen)
	print("[PASS] ScreenWinner instantiated and added to tree")

	# 3. Verify node structure and child controls
	assert(screen.has_node("Background"), "Background node missing")
	assert(screen.has_node("TitleLabel"), "TitleLabel node missing")
	assert(screen.has_node("StatusLabel"), "StatusLabel node missing")
	assert(screen.has_node("StatsContainer"), "StatsContainer node missing")
	assert(screen.has_node("StatsContainer/WinnerNameLabel"), "WinnerNameLabel missing")
	assert(screen.has_node("StatsContainer/ScoreP1Label"), "ScoreP1Label missing")
	assert(screen.has_node("StatsContainer/ScoreP2Label"), "ScoreP2Label missing")
	assert(screen.has_node("ButtonsContainer/PlayAgainButton"), "PlayAgainButton missing")
	assert(screen.has_node("ButtonsContainer/MainMenuButton"), "MainMenuButton missing")
	print("[PASS] UI hierarchy & required nodes verified")

	# 4. Test Player 1 Winner Configuration
	screen.setup_winner(0, 1500, 800)
	assert(screen.winner_index == 0, "winner_index should be 0")
	assert("PLAYER 1" in screen.title_label.text, "TitleLabel should indicate Player 1 win")
	assert("Player 1 Score: 1500" in screen.score_p1_label.text, "P1 Score label text mismatch")
	assert("Player 2 Score: 800" in screen.score_p2_label.text, "P2 Score label text mismatch")
	print("[PASS] Player 1 Winner setup verified (Title: ", screen.title_label.text, ")")

	# 5. Test Player 2 Winner Configuration
	screen.setup_winner(1, 450, 2300)
	assert(screen.winner_index == 1, "winner_index should be 1")
	assert("PLAYER 2" in screen.title_label.text, "TitleLabel should indicate Player 2 win")
	assert("Player 1 Score: 450" in screen.score_p1_label.text, "P1 Score mismatch on P2 win")
	assert("Player 2 Score: 2300" in screen.score_p2_label.text, "P2 Score mismatch on P2 win")
	print("[PASS] Player 2 Winner setup verified (Title: ", screen.title_label.text, ")")

	# 6. Test Draw Configuration
	screen.setup_winner(-1, 1000, 1000)
	assert(screen.winner_index == -1, "winner_index should be -1 for draw")
	assert("DRAW" in screen.title_label.text, "TitleLabel should indicate Draw")
	print("[PASS] Draw setup verified (Title: ", screen.title_label.text, ")")

	# 7. Test Signals and Button interactions
	play_again_emitted = false
	main_menu_emitted = false
	screen.play_again_pressed.connect(_on_play_again_received)
	screen.main_menu_pressed.connect(_on_main_menu_received)

	screen.play_again_button.pressed.emit()
	assert(play_again_emitted, "play_again_pressed signal was not emitted")
	print("[PASS] Play Again button signal emitted")

	screen.main_menu_button.pressed.emit()
	assert(main_menu_emitted, "main_menu_pressed signal was not emitted")
	print("[PASS] Main Menu button signal emitted")

	# 8. Test GameManager DeathMatch win transitions
	if has_node("/root/GameManager"):
		var gm = get_node("/root/GameManager")
		gm.set_game_mode(GameManager.GameMode.DEATHMATCH)
		gm.set_scores(3500, 1200)

		# Simulate Player 1 winning
		gm.on_world_complete("player1 wins")
		assert(gm.winner_index == 0, "GameManager winner_index should be 0")
		assert(gm.current_state == GameManager.State.DEBRIEF_WINNER, "GameManager state should be DEBRIEF_WINNER")
		print("[PASS] GameManager transition to DEBRIEF_WINNER on 'player1 wins'")

		# Simulate Player 2 winning
		gm.on_world_complete("player2 wins")
		assert(gm.winner_index == 1, "GameManager winner_index should be 1")
		assert(gm.current_state == GameManager.State.DEBRIEF_WINNER, "GameManager state should be DEBRIEF_WINNER")
		print("[PASS] GameManager transition to DEBRIEF_WINNER on 'player2 wins'")

		# Simulate Draw
		gm.on_world_complete("draw")
		assert(gm.winner_index == -1, "GameManager winner_index should be -1 on draw")
		assert(gm.current_state == GameManager.State.DEBRIEF_WINNER, "GameManager state should be DEBRIEF_WINNER on draw")
		print("[PASS] GameManager transition to DEBRIEF_WINNER on 'draw'")

	# Clean up
	screen.queue_free()

	print("--- ALL SCREEN_WINNER VERIFICATIONS PASSED SUCCESSFULLY ---")
	get_tree().quit(0)
