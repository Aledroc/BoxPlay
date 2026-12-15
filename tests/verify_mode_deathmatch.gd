extends Node2D

var p1: PlayerEntity = null
var p2: PlayerEntity = null
var world: WorldScene = null
var game_over_triggered: bool = false
var game_over_winner: String = ""

func _ready() -> void:
	print("--- BEGIN VERIFYING DEATHMATCH (PvP) MODE ---")
	_run_tests()

func _run_tests() -> void:
	# 1. Setup GameManager & SaveData into DeathMatch mode with Kill Limit = 2 for quick testing
	assert(has_node("/root/GameManager"), "GameManager autoload missing")
	var gm = get_node("/root/GameManager")
	gm.set_game_mode(GameManager.GameMode.DEATHMATCH)
	assert(gm.game_mode == GameManager.GameMode.DEATHMATCH, "GameManager mode should be DEATHMATCH")

	if has_node("/root/SaveData"):
		var sd = get_node("/root/SaveData")
		# 0: 5, 1: 10, 2: 20, 3: 50
		sd.game_amount = 0

	# 2. Instantiate and setup WorldScene with Room0001
	var room_scene = load("res://world/rooms/room_0001.tscn")
	assert(room_scene != null, "Failed to load room_0001.tscn")

	var world_scene = load("res://world/world.tscn")
	assert(world_scene != null, "Failed to load world.tscn")

	world = world_scene.instantiate() as WorldScene
	add_child(world)
	world.kill_limit = 2 # Test with 2 kills limit
	world.setup_world(room_scene, 2)

	assert(world.is_deathmatch == true, "World must have is_deathmatch active")
	print("[PASS] World initialized in DeathMatch mode")

	# 3. Verify Spawner is NOT running (no zombies spawn in DeathMatch)
	assert(world.spawner == null, "Spawner should be null/disabled in DeathMatch mode")
	print("[PASS] Spawner is completely disabled in DeathMatch (no zombies)")

	# 4. Verify P1 and P2 spawn positions are distinct
	assert(world.players.size() == 2, "DeathMatch must have exactly 2 players")
	p1 = world.players[0]
	p2 = world.players[1]
	assert(is_instance_valid(p1) and is_instance_valid(p2), "Players must be valid instances")
	assert(p1.player_index == 1, "Player 1 index mismatch")
	assert(p2.player_index == 2, "Player 2 index mismatch")

	var dist_spawn = p1.global_position.distance_to(p2.global_position)
	assert(dist_spawn > 100.0, "P1 and P2 must spawn in different positions! Distance: " + str(dist_spawn))
	print("[PASS] P1 and P2 spawned in separate locations (dist: %0.1f)" % dist_spawn)

	# 5. Verify all 9 weapons are immediately available to both players
	var expected_weapons = ["pistol", "shotgun", "uzi", "grenade", "barrel", "mine", "rocket", "railgun", "fake_wall"]
	for p in [p1, p2]:
		assert(p.weapons.size() == 9, "Player %d must have all 9 weapons equipped (found %d)" % [p.player_index, p.weapons.size()])
		var wep_ids = []
		for w in p.weapons:
			wep_ids.append(w.weapon_id)
		for expected in expected_weapons:
			assert(wep_ids.has(expected), "Player %d missing weapon %s" % [p.player_index, expected])
	print("[PASS] All 9 weapons immediately unlocked & equipped for both P1 and P2")

	# 6. Verify HUD DeathMatch configuration
	assert(world.hud != null, "HUD must exist in World")
	assert(world.hud.is_deathmatch == true, "HUD must have is_deathmatch enabled")
	print("[PASS] HUD correctly configured for DeathMatch (frag counter & kill limit)")

	# 7. Test Weapon damage P1 -> P2
	var p2_initial_hp = p2.health
	# Direct bullet collision / damage test
	var bullet_scene = load("res://weapons/bullet.tscn")
	var b = bullet_scene.instantiate() as BulletProjectile
	b.source_owner = p1
	b.damage = 30.0
	world.projectiles.add_child(b)
	b.global_position = p2.global_position
	# Trigger body entered directly
	b._on_body_entered(p2)

	assert(p2.health == p2_initial_hp - 30.0, "P2 should have taken 30 damage from P1's bullet. HP: " + str(p2.health))
	assert(p2.last_attacker == p1, "P2's last_attacker should be P1")
	print("[PASS] Player 1 projectile damages Player 2 (HP: %0.1f -> %0.1f)" % [p2_initial_hp, p2.health])

	# 8. Test Frag 1: P1 kills P2
	world.game_over.connect(func(reason: String):
		game_over_triggered = true
		game_over_winner = reason
	)

	# Kill P2 (Frag 1)
	p2.take_damage(p2.health + 10.0, p1)
	assert(p2.is_dead == true, "P2 must be dead")
	assert(world.p1_frags == 1, "P1 should have 1 frag. Actual: " + str(world.p1_frags))
	assert(world.p2_frags == 0, "P2 should have 0 frags")
	assert(game_over_triggered == false, "Match should not end at 1 frag (limit is 2)")
	print("[PASS] Frag 1 counted for Player 1 (Score: P1: 1 | P2: 0)")

	# 9. Test Respawn mechanism
	print("Testing player respawn...")
	world._respawn_player(p2)
	assert(p2.is_dead == false, "P2 should be revived on respawn")
	assert(p2.health == p2.max_health, "P2 should have full health after respawn")
	print("[PASS] Player 2 successfully respawned with full health")

	# 10. Test Frag 2: P1 kills P2 again -> Reaches Kill Limit (2)
	p2.take_damage(p2.health + 10.0, p1)
	assert(world.p1_frags == 2, "P1 should have 2 frags. Actual: " + str(world.p1_frags))
	assert(game_over_triggered == true, "Game over should trigger when kill limit reached")
	assert(game_over_winner == "player1 wins", "Winner reason should be 'player1 wins'")
	assert(world.is_game_over == true, "world.is_game_over should be true")
	print("[PASS] Kill limit reached! Winner determined: ", game_over_winner)

	# 11. Verify transition to screen_winner.tscn
	assert(gm.winner_index == 0, "GameManager winner_index should be 0 (Player 1)")
	assert(gm.current_state == GameManager.State.DEBRIEF_WINNER, "GameManager state should be DEBRIEF_WINNER")

	var winner_scene = load("res://screens/screen_winner.tscn")
	assert(winner_scene != null, "screen_winner.tscn must exist and load")
	var win_screen = winner_scene.instantiate() as ScreenWinner
	add_child(win_screen)
	assert(win_screen.winner_index == 0, "ScreenWinner winner_index should match GM winner_index (0)")
	assert("PLAYER 1" in win_screen.title_label.text, "ScreenWinner title should proclaim Player 1 victory")
	print("[PASS] screen_winner.tscn correctly instantiated and displays Player 1 victory!")

	print("\n>>> ALL DEATHMATCH (PvP) VERIFICATIONS PASSED SUCCESSFULLY! <<<\n")
	get_tree().quit(0)

