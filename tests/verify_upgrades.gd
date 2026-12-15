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
	# Kill 1: combo = 1, mult = 1, score = 100
	upgrade_mgr.register_kill(null, 100)
	assert(upgrade_mgr.combo_count == 1, "Combo count should be 1")
	assert(upgrade_mgr.current_multiplier == 1, "Multiplier should still be 1")
	assert(upgrade_mgr.score == 100, "Score should be 100")
	print("[PASS] 1st kill: score=100, mult=1x")

	# Kills 2, 3, 4: combo = 4, mult = 1
	upgrade_mgr.register_kill(null, 100)
	upgrade_mgr.register_kill(null, 100)
	upgrade_mgr.register_kill(null, 100)
	assert(upgrade_mgr.combo_count == 4, "Combo count should be 4")
	assert(upgrade_mgr.current_multiplier == 1, "Multiplier should still be 1")
	assert(upgrade_mgr.score == 400, "Score should be 400")

	# Kill 5: combo = 5 -> Multiplier should become x2!
	# Shotgun unlocks at combo multiplier x2 or 5 kills!
	upgrade_mgr.register_kill(null, 100)
	assert(upgrade_mgr.combo_count == 5, "Combo count should be 5")
	assert(upgrade_mgr.current_multiplier == 2, "Multiplier should reach 2 at 5 kills")
	# Score for 5th kill awarded at x2 multiplier: 400 + (100 * 2) = 600
	assert(upgrade_mgr.score == 600, "Score should be 600 after 5th kill at x2 mult")
	assert(upgrade_mgr.is_slot_unlocked(2) == true, "Slot 2 (Shotgun) must be unlocked at 5 kills / x2 mult")
	print("[PASS] 5th kill: combo=5, mult=x2, score=600, Shotgun unlocked!")

	# Kills 6 to 9
	for i in range(4):
		upgrade_mgr.register_kill(null, 100)
	assert(upgrade_mgr.combo_count == 9, "Combo count should be 9")
	assert(upgrade_mgr.current_multiplier == 2, "Multiplier should be 2")

	# Kill 10: combo = 10 -> Multiplier x3!
	# UZI unlocks at combo multiplier x3 or 10 kills (Slot 3)
	upgrade_mgr.register_kill(null, 100)
	assert(upgrade_mgr.combo_count == 10, "Combo count should be 10")
	assert(upgrade_mgr.current_multiplier == 3, "Multiplier should reach 3 at 10 kills")
	assert(upgrade_mgr.is_slot_unlocked(3) == true, "Slot 3 (UZI) must be unlocked at 10 kills / x3 mult")
	print("[PASS] 10th kill: combo=10, mult=x3, UZI unlocked!")

	# Continue kills up to 60 to verify all weapon unlocks:
	# Slot 4: Grenades (mult x4 / 15 kills)
	# Slot 5: Barrels (mult x5 / 20 kills)
	# Slot 6: Mines (mult x6 / 30 kills)
	# Slot 7: Rockets (mult x8 / 40 kills)
	# Slot 8: Railgun (mult x10 / 50 kills)
	# Slot 9: Fake Wall (mult x12 / 60 kills)
	while upgrade_mgr.combo_count < 15:
		upgrade_mgr.register_kill(null, 100)
	assert(upgrade_mgr.is_slot_unlocked(4) == true, "Slot 4 (Grenade) should be unlocked at 15 kills")

	while upgrade_mgr.combo_count < 20:
		upgrade_mgr.register_kill(null, 100)
	assert(upgrade_mgr.is_slot_unlocked(5) == true, "Slot 5 (Barrel) should be unlocked at 20 kills")

	while upgrade_mgr.combo_count < 30:
		upgrade_mgr.register_kill(null, 100)
	assert(upgrade_mgr.is_slot_unlocked(6) == true, "Slot 6 (Mine) should be unlocked at 30 kills")

	while upgrade_mgr.combo_count < 40:
		upgrade_mgr.register_kill(null, 100)
	assert(upgrade_mgr.is_slot_unlocked(7) == true, "Slot 7 (Rocket) should be unlocked at 40 kills")

	while upgrade_mgr.combo_count < 50:
		upgrade_mgr.register_kill(null, 100)
	assert(upgrade_mgr.is_slot_unlocked(8) == true, "Slot 8 (Railgun) should be unlocked at 50 kills")

	while upgrade_mgr.combo_count < 60:
		upgrade_mgr.register_kill(null, 100)
	assert(upgrade_mgr.is_slot_unlocked(9) == true, "Slot 9 (Fake Wall) should be unlocked at 60 kills")
	print("[PASS] All weapon slots 1-9 successfully unlocked across combo progression!")

	# 3. Test Combo Decay Timer
	upgrade_mgr.combo_timer = 0.05
	assert(upgrade_mgr.current_multiplier >= 12, "Current multiplier should be at least 12 before decay")
	upgrade_mgr._physics_process(0.1) # trigger decay
	assert(upgrade_mgr.combo_count == 0, "Combo count should reset to 0 after timer expiry")
	assert(upgrade_mgr.current_multiplier == 1, "Multiplier should reset to 1 after timer expiry")
	# Weapons should remain unlocked even after multiplier decay
	for s in range(1, 10):
		assert(upgrade_mgr.is_slot_unlocked(s) == true, "Slot %d should remain unlocked after decay" % s)
	print("[PASS] Combo decay reset multiplier to 1x and combo count to 0, unlocked weapons retained.")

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
