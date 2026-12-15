extends Node2D

var p1: PlayerEntity = null
var p2: PlayerEntity = null
var world: WorldScene = null
var game_over_triggered: bool = false
var game_over_reason: String = ""

func _ready() -> void:
	print("--- BEGIN VERIFYING COOPERATIVE (COOP) MODE ---")
	_run_tests()

func _run_tests() -> void:
	# 1. Setup GameManager into COOP mode
	assert(has_node("/root/GameManager"), "GameManager autoload missing")
	var gm = get_node("/root/GameManager")
	gm.set_game_mode(GameManager.GameMode.COOP)
	assert(gm.game_mode == GameManager.GameMode.COOP, "GameManager mode should be COOP")
	print("[PASS] GameManager set to COOP mode")

	# 2. Instantiate and setup WorldScene with Room0001
	var room_scene = load("res://world/rooms/room_0001.tscn")
	assert(room_scene != null, "Failed to load room_0001.tscn")

	var world_scene = load("res://world/world.tscn")
	assert(world_scene != null, "Failed to load world.tscn")

	world = world_scene.instantiate() as WorldScene
	add_child(world)
	world.game_over.connect(func(reason: String):
		game_over_triggered = true
		game_over_reason = reason
		print("Signal game_over emitted: ", reason)
	)

	world.setup_world(room_scene, 2)
	assert(world.is_deathmatch == false, "World must NOT be in DeathMatch mode")
	print("[PASS] WorldScene initialized in Cooperative mode")

	# 3. Check spawn of P1 and P2
	assert(world.players.size() == 2, "Coop must spawn exactly 2 players")
	p1 = world.players[0]
	p2 = world.players[1]
	assert(is_instance_valid(p1) and is_instance_valid(p2), "Players must be valid instances")
	assert(p1.player_index == 1, "Player 1 index mismatch")
	assert(p2.player_index == 2, "Player 2 index mismatch")

	var dist_spawn = p1.global_position.distance_to(p2.global_position)
	assert(dist_spawn > 50.0, "P1 and P2 must spawn on distinct positions! Distance: %f" % dist_spawn)
	print("[PASS] P1 and P2 spawned cleanly at separate positions (dist: %0.1f px)" % dist_spawn)

	# 4. Check HUD 2-player health display
	assert(world.hud != null, "HUD must exist in WorldScene")
	assert(world.hud.is_2player_mode == true, "HUD must have 2-player mode enabled in Coop")
	assert(world.hud.p2_health_container != null and world.hud.p2_health_container.visible == true, "HUD P2 health bar container must be visible in Coop")
	assert(world.hud.current_player1_hp == 100.0, "P1 HP should be 100")
	assert(world.hud.current_player2_hp == 100.0, "P2 HP should be 100")
	print("[PASS] HUD correctly displays health bars for both P1 and P2")

	# 5. Check Input mappings for P1 and P2
	assert(has_node("/root/InputManager"), "InputManager autoload missing")
	var im = get_node("/root/InputManager")
	assert(im.has_method("get_p1_move_vector"), "InputManager should have get_p1_move_vector")
	assert(im.has_method("get_p2_move_vector"), "InputManager should have get_p2_move_vector")
	assert(im.has_method("is_p1_firing"), "InputManager should have is_p1_firing")
	assert(im.has_method("is_p2_firing"), "InputManager should have is_p2_firing")
	print("[PASS] InputManager provides separate movement and fire bindings for P1 and P2")

	# 6. Check Shared Score and Combo Multiplier for kills
	assert(world.upgrade_manager != null, "World must have an active UpgradeManager in Coop")
	var initial_score = world.upgrade_manager.score
	var initial_mult = world.upgrade_manager.current_multiplier

	# Simulate zombie kill by P1
	var zombie1 = ZombieEntity.new()
	add_child(zombie1)
	world._on_zombie_spawned(zombie1)
	zombie1.die()

	assert(world.upgrade_manager.combo_count == 1, "Zombie kill should increment shared combo")
	assert(world.upgrade_manager.score > initial_score, "Shared score should increase after P1 kill")
	var score_after_z1 = world.upgrade_manager.score

	# Simulate zombie kill by P2
	var zombie2 = ZombieEntity.new()
	add_child(zombie2)
	world._on_zombie_spawned(zombie2)
	zombie2.die()

	assert(world.upgrade_manager.combo_count == 2, "Zombie kill should increment shared combo count to 2")
	assert(world.upgrade_manager.score > score_after_z1, "Shared score should increase after P2 kill")
	assert(world.hud.current_score == world.upgrade_manager.score, "HUD score must match UpgradeManager shared score")
	print("[PASS] Shared score and combo multiplier correctly updated for kills by any player (score: %d, combo: %d)" % [world.upgrade_manager.score, world.upgrade_manager.combo_count])

	# 7. Check Player 1 death mechanic (downed / dead while P2 lives)
	print("Testing P1 death while P2 is alive...")
	p1.take_damage(100.0) # Lethal damage to P1
	assert(p1.is_dead == true, "P1 should be dead/downed")
	assert(is_instance_valid(p1), "P1 entity should NOT be freed / removed from scene tree")
	assert(p2.is_dead == false, "P2 must remain alive")
	assert(world.is_game_over == false, "Game must NOT end while P2 is still alive in Coop!")
	assert(game_over_triggered == false, "game_over signal must not be fired while P2 is alive")
	assert(world.hud.current_player1_hp == 0.0, "HUD P1 HP should show 0")
	assert(world.hud.current_player2_hp == 100.0, "HUD P2 HP should remain 100")
	print("[PASS] P1 death verified: P1 is downed, game continues normally because P2 is alive")

	# 8. Check Resurrect on wave change
	print("Testing resurrection on wave started...")
	assert(world.spawner != null, "Spawner must be active in Coop")
	# Trigger wave_started on spawner (or next wave)
	world.spawner.wave_started.emit(2)

	assert(p1.is_dead == false, "P1 should be resurrected upon wave start!")
	assert(p1.health > 0.0, "P1 should be revived with partial health (current: %f)" % p1.health)
	assert(world.hud.current_player1_hp == p1.health, "HUD P1 HP must reflect revived health")
	print("[PASS] P1 revived successfully with %0.1f HP upon next wave started" % p1.health)

	# 9. Check Joint Death (Both players dead -> Game Over)
	print("Testing joint death (P1 and P2 dead)...")
	p1.take_damage(200.0)
	assert(p1.is_dead == true, "P1 is dead again")
	assert(world.is_game_over == false, "Game still running since P2 is alive")

	p2.take_damage(200.0) # Lethal damage to P2
	assert(p2.is_dead == true, "P2 is dead now")
	assert(world.is_game_over == true, "Game must be GAME OVER when both players are dead!")
	assert(game_over_triggered == true, "game_over signal must be fired")
	assert(game_over_reason == "player dead", "game_over reason should be 'player dead' (got '%s')" % game_over_reason)
	print("[PASS] Both players dead -> Game Over correctly triggered with reason 'player dead'")

	print("--- ALL COOP MODE VERIFICATIONS PASSED SUCCESSFULLY! ---")
	get_tree().quit(0)
