extends Node2D

func _ready() -> void:
	print("--- VERIFYING BOXHEAD UPGRADE & COMBO SYSTEM ---")

	# 1. Instantiate UpgradeManager directly to test combo and multiplier mechanics
	var upgrade_mgr = UpgradeManager.new()
	assert(upgrade_mgr != null, "Failed to instantiate UpgradeManager")
	add_child(upgrade_mgr)
	print("[PASS] UpgradeManager instantiated")

	# Test initial state
	assert(upgrade_mgr.combo_count == 0, "Initial combo count should be 0")
	assert(upgrade_mgr.current_multiplier == 1, "Initial multiplier should be 1")
	assert(upgrade_mgr.score == 0, "Initial score should be 0")
	assert(upgrade_mgr.is_slot_unlocked(1) == true, "Slot 1 (Pistol) should be unlocked by default")
	assert(upgrade_mgr.is_slot_unlocked(2) == false, "Slot 2 (Shotgun) should be locked initially")
	print("[PASS] Initial state verified (Slot 1 unlocked, Slot 2 locked, Combo: 0, Mult: 1x)")

	# 2. Test Combo progression & Score calculation
	# AS2 CUpgrades.LogKills: combo_count += 1, current_multiplier += 1, then score += points * multiplier.
	# Kill 1: combo = 1, mult = 2, score = 100 * 2 = 200
	upgrade_mgr.register_kill(null, 100)
	assert(upgrade_mgr.combo_count == 1, "Combo count should be 1")
	assert(upgrade_mgr.current_multiplier == 2, "Multiplier should be 2 after 1st kill (starts at 1)")
	assert(upgrade_mgr.score == 200, "Score should be 200 after 1st kill at 2x multiplier")
	print("[PASS] 1st kill: score=200, mult=2x")

	# Kills 2, 3, 4: combo = 4, mult = 5 (score: 200 + 300 + 400 + 500 = 1400)
	upgrade_mgr.register_kill(null, 100)
	upgrade_mgr.register_kill(null, 100)
	upgrade_mgr.register_kill(null, 100)
	assert(upgrade_mgr.combo_count == 4, "Combo count should be 4")
	assert(upgrade_mgr.current_multiplier == 5, "Multiplier should reach 5 after 4 kills")
	assert(upgrade_mgr.score == 1400, "Score should be 1400 after 4 kills")
	# UZI (Slot 3) unlocks at multiplier x5 (4th kill); Shotgun (Slot 2) stays locked until x10
	assert(upgrade_mgr.is_slot_unlocked(3) == true, "Slot 3 (UZI) must be unlocked at 4 kills / x5 mult")
	assert(upgrade_mgr.is_slot_unlocked(2) == false, "Slot 2 (Shotgun) should still be locked at x5 mult")
	print("[PASS] 4th kill: combo=4, mult=5x, score=1400, UZI unlocked!")

	# Kill 5: combo = 5, mult = 6, score = 1400 + 600 = 2000
	upgrade_mgr.register_kill(null, 100)
	assert(upgrade_mgr.combo_count == 5, "Combo count should be 5")
	assert(upgrade_mgr.current_multiplier == 6, "Multiplier should reach 6 at 5 kills")
	assert(upgrade_mgr.score == 2000, "Score should be 2000 after 5th kill at 6x mult")
	assert(upgrade_mgr.is_slot_unlocked(2) == false, "Slot 2 (Shotgun) must still be locked at 5 kills")
	print("[PASS] 5th kill: combo=5, mult=6x, score=2000")

	# Kills 6 to 9: combo = 9, mult = 10 (score: 2000 + 700 + 800 + 900 + 1000 = 5400)
	for i in range(4):
		upgrade_mgr.register_kill(null, 100)
	assert(upgrade_mgr.combo_count == 9, "Combo count should be 9")
	assert(upgrade_mgr.current_multiplier == 10, "Multiplier should reach 10 after 9 kills")
	assert(upgrade_mgr.score == 5400, "Score should be 5400 after 9 kills")
	# Shotgun (Slot 2) unlocks at multiplier x10 (9th kill)
	assert(upgrade_mgr.is_slot_unlocked(2) == true, "Slot 2 (Shotgun) must be unlocked at 9 kills / x10 mult")
	print("[PASS] 9th kill: combo=9, mult=10x, score=5400, Shotgun unlocked!")

	# Kill 10: combo = 10, mult = 11, score = 5400 + 1100 = 6500
	upgrade_mgr.register_kill(null, 100)
	assert(upgrade_mgr.combo_count == 10, "Combo count should be 10")
	assert(upgrade_mgr.current_multiplier == 11, "Multiplier should reach 11 at 10 kills")
	assert(upgrade_mgr.score == 6500, "Score should be 6500 after 10 kills")
	print("[PASS] 10th kill: combo=10, mult=11x, score=6500")

	# Continue kills to verify remaining AS2 weapon unlock milestones (multiplier = kills + 1):
	# Slot 5: Barrel (mult x15 / 14 kills)
	# Slot 4: Grenade (mult x20 / 19 kills)
	# Slot 9: Fake Wall (mult x30 / 29 kills)
	# Slot 6: Mine (mult x40 / 39 kills)
	# Slot 7: Rocket (mult x50 / 49 kills)
	# Slot 8: Railgun (mult x70 / 69 kills)
	while upgrade_mgr.combo_count < 14:
		upgrade_mgr.register_kill(null, 100)
	assert(upgrade_mgr.current_multiplier == 15, "Multiplier should be 15 at 14 kills")
	assert(upgrade_mgr.is_slot_unlocked(5) == true, "Slot 5 (Barrel) should be unlocked at 14 kills / x15 mult")
	assert(upgrade_mgr.is_slot_unlocked(4) == false, "Slot 4 (Grenade) should still be locked at x15 mult")

	while upgrade_mgr.combo_count < 19:
		upgrade_mgr.register_kill(null, 100)
	assert(upgrade_mgr.current_multiplier == 20, "Multiplier should be 20 at 19 kills")
	assert(upgrade_mgr.is_slot_unlocked(4) == true, "Slot 4 (Grenade) should be unlocked at 19 kills / x20 mult")

	while upgrade_mgr.combo_count < 29:
		upgrade_mgr.register_kill(null, 100)
	assert(upgrade_mgr.current_multiplier == 30, "Multiplier should be 30 at 29 kills")
	assert(upgrade_mgr.is_slot_unlocked(9) == true, "Slot 9 (Fake Wall) should be unlocked at 29 kills / x30 mult")

	while upgrade_mgr.combo_count < 39:
		upgrade_mgr.register_kill(null, 100)
	assert(upgrade_mgr.current_multiplier == 40, "Multiplier should be 40 at 39 kills")
	assert(upgrade_mgr.is_slot_unlocked(6) == true, "Slot 6 (Mine) should be unlocked at 39 kills / x40 mult")

	while upgrade_mgr.combo_count < 49:
		upgrade_mgr.register_kill(null, 100)
	assert(upgrade_mgr.current_multiplier == 50, "Multiplier should be 50 at 49 kills")
	assert(upgrade_mgr.is_slot_unlocked(7) == true, "Slot 7 (Rocket) should be unlocked at 49 kills / x50 mult")

	while upgrade_mgr.combo_count < 69:
		upgrade_mgr.register_kill(null, 100)
	assert(upgrade_mgr.current_multiplier == 70, "Multiplier should be 70 at 69 kills")
	assert(upgrade_mgr.is_slot_unlocked(8) == true, "Slot 8 (Railgun) should be unlocked at 69 kills / x70 mult")
	for s in range(1, 10):
		assert(upgrade_mgr.is_slot_unlocked(s) == true, "Slot %d should be unlocked at 69 kills" % s)
	print("[PASS] All weapon slots 1-9 successfully unlocked across combo progression!")

	# 3. Test Combo Decay Timer
	# One decay tick after combo_timer expires reduces the multiplier by exactly 1 (AS2 CUpgrades.Process)
	# and combo_count resets to 0 through multiple_kill_timer expiry.
	upgrade_mgr.combo_timer = 0.05
	assert(upgrade_mgr.current_multiplier == 70, "Current multiplier should be 70 before decay")
	upgrade_mgr._physics_process(0.1) # trigger decay
	assert(upgrade_mgr.combo_count == 0, "Combo count should reset to 0 after timer expiry")
	assert(upgrade_mgr.current_multiplier == 69, "Multiplier should decay by exactly 1 (70 -> 69) per tick")
	# A second decay tick reduces the multiplier by another 1
	upgrade_mgr.combo_timer = 0.05
	upgrade_mgr._physics_process(0.1)
	assert(upgrade_mgr.current_multiplier == 68, "Multiplier should decay by another 1 (69 -> 68) per tick")
	# Weapons should remain unlocked even after multiplier decay
	for s in range(1, 10):
		assert(upgrade_mgr.is_slot_unlocked(s) == true, "Slot %d should remain unlocked after decay" % s)
	print("[PASS] Combo decay reduced multiplier stepwise (70 -> 69 -> 68) and reset combo count to 0, unlocked weapons retained.")

	# 4. Test Player Weapon Selection & Slot Switching
	var player_scene = load("res://entities/player.tscn")
	var player = player_scene.instantiate() as PlayerEntity
	add_child(player)

	# Equip all weapons to test slot selection
	player.equip_weapon(WeaponShotgun.new())
	player.equip_weapon(WeaponUZI.new())
	player.equip_weapon(WeaponGrenade.new())
	player.equip_weapon(WeaponBarrelDeployer.new())
	player.equip_weapon(WeaponMine.new())
	player.equip_weapon(WeaponRocket.new())
	player.equip_weapon(WeaponRailgun.new())
	player.equip_weapon(WeaponFakeWall.new())

	assert(player.weapons.size() == 9, "Player should have 9 weapons equipped")

	# Test selection by slot
	player.select_weapon_by_slot(1)
	assert(player.active_weapon.weapon_id == "pistol", "Slot 1 must select Pistol")
	player.select_weapon_by_slot(2)
	assert(player.active_weapon.weapon_id == "shotgun", "Slot 2 must select Shotgun")
	player.select_weapon_by_slot(3)
	assert(player.active_weapon.weapon_id == "uzi", "Slot 3 must select UZI")
	player.select_weapon_by_slot(8)
	assert(player.active_weapon.weapon_id == "railgun", "Slot 8 must select Railgun")
	print("[PASS] Player weapon slot selection (keys 1-9) verified.")

	# 5. Test WorldScene integration with UpgradeManager & HUD
	var world_scene = load("res://world/world.tscn")
	assert(world_scene != null, "World scene missing")
	var world = world_scene.instantiate() as WorldScene
	add_child(world)
	world.setup_world(null, 1)

	assert(world.upgrade_manager != null, "WorldScene should have an UpgradeManager initialized")
	assert(world.hud != null, "WorldScene should have an InGameHUD initialized")
	assert(world.players.size() == 1, "WorldScene should have 1 player spawned")

	# Simulate zombie kill via world
	var test_zombie = ZombieEntity.new()
	add_child(test_zombie)
	world._on_zombie_spawned(test_zombie)
	test_zombie.die()

	assert(world.upgrade_manager.combo_count >= 1, "World zombie kill should register in UpgradeManager")
	assert(world.upgrade_manager.score >= 100, "World zombie kill should increase score")
	print("[PASS] Full WorldScene, Spawner, Zombie death, UpgradeManager and HUD integration verified!")

	print("--- ALL COMBO & UPGRADE VERIFICATIONS PASSED ---")
	get_tree().quit(0)
