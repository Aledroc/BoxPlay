extends Node2D

var play_again_emitted: bool = false
var main_menu_emitted: bool = false

func _on_play_again():
	play_again_emitted = true

func _on_main_menu():
	main_menu_emitted = true

func _ready() -> void:
	print("--- BEGIN SINGLE PLAYER VERIFICATION ---")
	
	# 1. Autoloads check
	assert(has_node("/root/GameManager"), "GameManager Autoload must exist")
	assert(has_node("/root/SaveData"), "SaveData Autoload must exist")
	var gm = get_node("/root/GameManager")
	var sd = get_node("/root/SaveData")
	print("[PASS] Autoloads present (GameManager, SaveData)")

	# 2. Test GameMode SINGLE configuration
	gm.set_game_mode(GameManager.GameMode.SINGLE)
	assert(gm.game_mode == GameManager.GameMode.SINGLE, "GameMode should be SINGLE")
	assert(gm.player_count == 1, "Single mode must have player_count == 1")
	print("[PASS] GameMode.SINGLE configured: player_count = 1")

	# 3. Instantiate WorldScene and verify Single Player setup
	var world_scene: PackedScene = preload("res://world/world.tscn")
	assert(world_scene != null, "World scene resource must exist")
	var world = world_scene.instantiate() as WorldScene
	add_child(world)
	world.setup_world(null, 1)

	# Verify Player 1 spawned and Player 2 NOT spawned
	assert(world.players.size() == 1, "World must have exactly 1 player in Single mode")
	var p1 = world.players[0]
	assert(p1 != null and is_instance_valid(p1), "Player 1 must be valid instance")
	assert(p1.player_index == 1, "Player index must be 1")
	assert(world.is_deathmatch == false, "Single player must not be deathmatch")
	print("[PASS] Only Player 1 spawned (count = 1)")

	# Verify HUD created. The operation world spawns its own waves and has no
	# kill economy, so the Spawner and the UpgradeManager are checked below as
	# standalone classes.
	assert(world.hud != null, "HUD must be initialized")
	print("[PASS] HUD initialized")

	# 4. Verify Spawner wave configuration
	var spawner_scene: PackedScene = load("res://world/spawner.tscn")
	assert(spawner_scene != null, "res://world/spawner.tscn must exist")
	var spawner := spawner_scene.instantiate() as Spawner
	assert(spawner != null, "Spawner must be instantiable")
	add_child(spawner)
	var w1_zombies = spawner.get_zombies_for_wave(1)
	assert(w1_zombies == 10, "Wave 1 should have 10 zombies (base 5 + 5*1), got %d" % w1_zombies)
	var w2_zombies = spawner.get_zombies_for_wave(2)
	assert(w2_zombies == 15, "Wave 2 should have 15 zombies, got %d" % w2_zombies)
	print("[PASS] Spawner wave formula verified (Wave 1: %d, Wave 2: %d)" % [w1_zombies, w2_zombies])

	# 5. Simulate zombie kills, combo multiplier and weapon unlock
	var up_mgr := UpgradeManager.new()
	add_child(up_mgr)
	assert(up_mgr.current_multiplier == 1, "Initial multiplier should be 1x")
	assert(up_mgr.unlocked_slots[1] == true, "Slot 1 (Pistol) unlocked by default")
	assert(up_mgr.unlocked_slots[2] == false, "Slot 2 (Shotgun) should be locked initially")

	# Register 5 kills -> combo = 5, multiplier = x6 (starts at 1, +1 per kill).
	# UZI (Slot 3) unlocks at x5 (4th kill); Shotgun (Slot 2) stays locked until x10 (9th kill).
	for k in range(5):
		up_mgr.register_kill(null)
	
	assert(up_mgr.combo_count == 5, "Combo count should be 5")
	assert(up_mgr.current_multiplier == 6, "Multiplier should reach 6x at 5 kills")
	assert(up_mgr.score > 0, "Score should increase from kills")
	assert(up_mgr.unlocked_slots[3] == true, "Slot 3 (UZI) must unlock at 4 kills / 5x multiplier")
	assert(up_mgr.unlocked_slots[2] == false, "Slot 2 (Shotgun) must remain locked at 5 kills / 6x multiplier")
	print("[PASS] Combo multiplier updated to %dx, Score: %d, UZI unlocked, Shotgun still locked" % [up_mgr.current_multiplier, up_mgr.score])

	# 6. Test Player 1 death transitioning to DEBRIEF
	# The run is ended deferred, and the debrief transition frees the world
	# scene, so the state is checked on the next frame.
	gm.player1_score = up_mgr.score
	p1.take_damage(9999.0, null, Vector2.ZERO)
	assert(p1.is_dead, "Player 1 must be dead")
	await get_tree().process_frame
	assert(gm.current_state == GameManager.State.DEBRIEF, "GameManager must transition to DEBRIEF on player dead")
	print("[PASS] Player 1 death triggered game_over and state transition to DEBRIEF")

	# 7. Test ScreenDebrief UI, signals and SaveData high scores recording
	var debrief_scene: PackedScene = preload("res://screens/screen_debrief.tscn")
	assert(debrief_scene != null, "screen_debrief.tscn must exist")
	var debrief = debrief_scene.instantiate() as ScreenDebrief
	add_child(debrief)

	debrief.setup_debrief(up_mgr.score, 5, 1)
	assert(debrief.score_label != null, "ScoreLabel must exist")
	assert(str(up_mgr.score) in debrief.score_label.text, "ScoreLabel must display final score")
	assert("5" in debrief.zombies_killed_label.text, "ZombiesKilledLabel must display kills")
	print("[PASS] ScreenDebrief displays Score (%s) and Kills (%s)" % [debrief.score_label.text, debrief.zombies_killed_label.text])

	# Check SaveData leaderboard
	var high_scores: Array = sd.get_high_scores()
	print("Local leaderboard entries count: ", high_scores.size())
	assert(high_scores.size() > 0, "High scores must contain recorded entry")
	assert(high_scores[0]["score"] == up_mgr.score, "Recorded high score must match final score")
	print("[PASS] High score saved to SaveData leaderboard: ", high_scores[0])

	# 8. Test Debrief buttons (Play Again and Main Menu)
	play_again_emitted = false
	main_menu_emitted = false
	debrief.play_again_pressed.connect(_on_play_again)
	debrief.main_menu_pressed.connect(_on_main_menu)

	debrief.retry_button.pressed.emit()
	assert(play_again_emitted, "play_again_pressed should be emitted")
	assert(gm.current_state == GameManager.State.LOADING_WORLD, "Retry should transition to LOADING_WORLD")
	print("[PASS] Retry button transitions to LOADING_WORLD")

	debrief.menu_button.pressed.emit()
	assert(main_menu_emitted, "main_menu_pressed should be emitted")
	assert(gm.current_state == GameManager.State.MAIN, "Main Menu should transition to MAIN")
	print("[PASS] Main Menu button transitions to MAIN")

	print("--- ALL SINGLE PLAYER VERIFICATIONS PASSED SUCCESSFULLY ---")
	get_tree().quit(0)
