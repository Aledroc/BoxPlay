extends Node2D

var wave_started_num: int = -1
var wave_completed_num: int = -1
var spawned_zombies_count: int = 0
var spawned_devils_count: int = 0
var last_spawned_zombie: CharacterBody2D = null
var last_spawned_devil: CharacterBody2D = null
var world_game_over_reason: String = ""

func _on_wave_started(wave_num: int) -> void:
	wave_started_num = wave_num

func _on_wave_completed(wave_num: int) -> void:
	wave_completed_num = wave_num

func _on_zombie_spawned(zombie: CharacterBody2D) -> void:
	spawned_zombies_count += 1
	last_spawned_zombie = zombie

func _on_devil_spawned(devil: CharacterBody2D) -> void:
	spawned_devils_count += 1
	last_spawned_devil = devil

func _on_world_game_over(reason: String) -> void:
	world_game_over_reason = reason

func _ready() -> void:
	print("--- VERIFYING PHASE 5: SPAWNER, DEVIL & WAVE MANAGEMENT ---")

	# 1. Verify Spawner Scene Loading & Instantiation
	var spawner_scene = load("res://world/spawner.tscn")
	assert(spawner_scene != null, "Failed to load spawner.tscn")
	var spawner = spawner_scene.instantiate()
	assert(spawner != null, "Failed to instantiate spawner")
	assert(spawner is Spawner, "Spawner node must be Spawner class")
	print("[PASS] spawner.tscn loaded and instantiated")

	# 2. Check wave progression & formulas
	assert(spawner.get_zombies_for_wave(1) == 10, "Wave 1 should have 10 zombies")
	assert(spawner.get_zombies_for_wave(2) == 15, "Wave 2 should have 15 zombies")
	assert(spawner.get_zombies_for_wave(3) == 20, "Wave 3 should have 20 zombies")
	assert(spawner.max_alive_cap == 60, "Max alive cap should be 60")
	print("[PASS] Wave zombie count formula and cap verified (W1: 10, W2: 15, W3: 20, cap: 60)")

	# 3. Test RoomBase Spawner Hookup
	var room_scene = load("res://world/rooms/room_0001.tscn")
	assert(room_scene != null, "Failed to load room_0001.tscn")
	var room = room_scene.instantiate() as RoomBase
	add_child(room)
	add_child(spawner)

	spawner.setup(room, self)
	var spawn_pts = room.get_zombie_spawn_positions()
	assert(spawn_pts.size() == 4, "Room 0001 should have 4 zombie spawn positions")
	assert(spawner.spawn_positions.size() == 4, "Spawner should have acquired 4 spawn positions from room")
	print("[PASS] Spawner setup with RoomBase and spawn positions verified: ", spawn_pts.size())

	# 4. Test Signals & Zombie Spawning
	spawner.wave_started.connect(_on_wave_started)
	spawner.wave_completed.connect(_on_wave_completed)
	spawner.zombie_spawned.connect(_on_zombie_spawned)

	# Configure spawner for test (3 zombies in wave 1)
	spawner.base_zombies = 0
	spawner.zombies_per_wave_increase = 3
	spawner.start_spawner(1)

	assert(spawner.current_wave == 1, "Spawner current wave should be 1")
	assert(spawner.is_wave_active == true, "Spawner wave should be active")
	assert(wave_started_num == 1, "wave_started signal should have emitted with wave 1")
	assert(spawner.zombies_to_spawn == 3, "Zombies to spawn should be 3")
	print("[PASS] Wave 1 started signal verified")

	# Spawn first zombie
	var z1 = spawner._spawn_zombie()
	assert(z1 != null, "Zombie 1 should be instantiated")
	assert(spawner.zombies_alive == 1, "Zombies alive count should be 1")
	assert(spawner.zombies_to_spawn == 2, "Zombies to spawn should be 2")
	assert(spawned_zombies_count == 1, "zombie_spawned signal should have been received")
	assert(last_spawned_zombie == z1, "last_spawned_zombie should match z1")
	print("[PASS] Zombie spawned signal and tracking verified (alive: 1, to spawn: 2)")

	# Spawn second and third zombies
	var z2 = spawner._spawn_zombie()
	var z3 = spawner._spawn_zombie()
	assert(spawner.zombies_alive == 3, "Zombies alive count should be 3")
	assert(spawner.zombies_to_spawn == 0, "Zombies to spawn should be 0")
	print("[PASS] All wave zombies spawned")

	# Kill zombies one by one and test decrement & wave completion
	z1.die()
	assert(spawner.zombies_alive == 2, "Zombies alive count should decrement to 2")
	z2.die()
	assert(spawner.zombies_alive == 1, "Zombies alive count should decrement to 1")
	z3.die()
	assert(spawner.zombies_alive == 0, "Zombies alive count should be 0")
	assert(wave_completed_num == 1, "wave_completed signal should have fired for wave 1")
	assert(spawner.is_wave_active == false, "Wave should be inactive after completion")
	print("[PASS] Zombie death decrement and wave_completed signal verified")

	# 5. Test Player Weapon Inventory & Firing
	var player_scene = load("res://entities/player.tscn")
	assert(player_scene != null, "Failed to load player.tscn")
	var player = player_scene.instantiate() as PlayerEntity
	add_child(player)

	# Initial equipped weapon should be pistol
	assert(player.active_weapon != null, "Player should have an active weapon by default")
	assert(player.active_weapon.weapon_id == "pistol", "Default active weapon should be pistol")
	assert(player.weapons.size() == 1, "Player weapons count should be 1")
	print("[PASS] Player initial weapon equipped: ", player.active_weapon.weapon_name)

	# Equip Shotgun and test slot switching
	var shotgun = WeaponShotgun.new()
	player.equip_weapon(shotgun)
	assert(player.weapons.size() == 2, "Player should now have 2 weapons")
	player.next_weapon()
	assert(player.active_weapon.weapon_id == "shotgun", "Active weapon after next_weapon should be shotgun")
	player.prev_weapon()
	assert(player.active_weapon.weapon_id == "pistol", "Active weapon after prev_weapon should be pistol")
	player.select_weapon_index(1)
	assert(player.active_weapon.weapon_id == "shotgun", "Active weapon after select_weapon_index(1) should be shotgun")
	print("[PASS] Player weapon slot switching verified (Pistol <-> Shotgun)")

	# Test player firing active weapon
	var initial_shotgun_ammo = player.active_weapon.ammo
	var fired = player.fire_active_weapon()
	assert(fired == true, "Player fire_active_weapon should succeed")
	assert(player.active_weapon.ammo == initial_shotgun_ammo - 1, "Shotgun ammo should decrement")
	print("[PASS] Player firing active weapon verified (Ammo: ", initial_shotgun_ammo, " -> ", player.active_weapon.ammo, ")")

	# 6. Test World GameOver Sequence
	var world_scene = load("res://world/world.tscn")
	assert(world_scene != null, "Failed to load world.tscn")
	var world = world_scene.instantiate() as WorldScene
	add_child(world)
	world.setup_world(room_scene, 1)

	assert(world.players.size() == 1, "World should have 1 player spawned")
	assert(world.spawner != null, "World should have a spawner configured")
	assert(not world.is_game_over, "Game over should be false initially")

	world.game_over.connect(_on_world_game_over)
	world.players[0].die()

	assert(world_game_over_reason == "player dead", "World game_over signal should have emitted 'player dead'")
	assert(world.is_game_over == true, "World is_game_over should be true")
	print("[PASS] Game over sequence on player death verified")

	# 7. Test Devil Entity: Navigation, Animated Visuals, Ranged Attack, Score Value 1000
	var devil_scene = load("res://entities/devil.tscn")
	assert(devil_scene != null, "Failed to load devil.tscn")
	var devil = devil_scene.instantiate() as Devil
	assert(devil != null, "Failed to instantiate devil")
	add_child(devil)

	# Verify Navigation & Groups
	assert(devil.nav_agent != null, "Devil must have NavigationAgent2D")
	assert(devil.is_in_group("enemies"), "Devil must be in group 'enemies'")
	assert(devil.is_in_group("devils"), "Devil must be in group 'devils'")
	assert(devil.score_value == 1000, "Devil score_value must be 1000")
	assert(devil.max_health == 1000.0, "Devil max_health must be 1000.0")
	print("[PASS] Devil navigation, groups, stats, and score_value (1000) verified")

	# Verify Animated Visual System (VisualRoot + ShadowSprite + CharacterSprite)
	var d_visual_root = devil.get_node_or_null("VisualRoot")
	var d_char = devil.get_node_or_null("VisualRoot/CharacterSprite") as AnimatedSprite2D
	var d_shadow = devil.get_node_or_null("VisualRoot/ShadowSprite") as AnimatedSprite2D
	assert(d_visual_root != null, "Devil must have VisualRoot")
	assert(d_char != null, "Devil must have VisualRoot/CharacterSprite (AnimatedSprite2D)")
	assert(d_shadow != null, "Devil must have VisualRoot/ShadowSprite (AnimatedSprite2D)")
	assert(d_char.sprite_frames != null, "Devil CharacterSprite must have SpriteFrames")
	assert(d_shadow.sprite_frames != null, "Devil ShadowSprite must have SpriteFrames")
	for dir_idx in range(8):
		var anim_name := "stand_%d" % dir_idx
		assert(d_char.sprite_frames.has_animation(anim_name), "Devil frames must include %s" % anim_name)
		assert(d_shadow.sprite_frames.has_animation(anim_name), "Devil shadow frames must include %s" % anim_name)

	# Facing animations use 8-direction index = round(angle / (PI/4)):
	# DOWN = PI/2 -> 2, UP = -PI/2 -> 6, RIGHT = 0 -> 0, LEFT = PI -> 4 (devil is stationary -> "stand_N")
	devil.facing_direction = Vector2.DOWN
	d_visual_root._sync_visuals(0.0)
	assert(d_char.animation == "stand_2", "Devil facing DOWN should play stand_2, got %s" % d_char.animation)
	assert(d_shadow.animation == "stand_2", "Devil shadow facing DOWN should play stand_2, got %s" % d_shadow.animation)

	devil.facing_direction = Vector2.UP
	d_visual_root._sync_visuals(0.0)
	assert(d_char.animation == "stand_6", "Devil facing UP should play stand_6, got %s" % d_char.animation)
	assert(d_shadow.animation == "stand_6", "Devil shadow facing UP should play stand_6, got %s" % d_shadow.animation)

	devil.facing_direction = Vector2.RIGHT
	d_visual_root._sync_visuals(0.0)
	assert(d_char.animation == "stand_0", "Devil facing RIGHT should play stand_0, got %s" % d_char.animation)
	assert(d_shadow.animation == "stand_0", "Devil shadow facing RIGHT should play stand_0, got %s" % d_shadow.animation)

	devil.facing_direction = Vector2.LEFT
	d_visual_root._sync_visuals(0.0)
	assert(d_char.animation == "stand_4", "Devil facing LEFT should play stand_4, got %s" % d_char.animation)
	assert(d_shadow.animation == "stand_4", "Devil shadow facing LEFT should play stand_4, got %s" % d_shadow.animation)
	print("[PASS] Devil animated visuals (VisualRoot, CharacterSprite, ShadowSprite, 8-dir facing animations) verified")

	# Verify Ranged Fireball Attack
	var fireball_fired = [false]
	devil.fireball_shot.connect(func(_fb): fireball_fired[0] = true)
	devil.target_player = player
	devil.global_position = Vector2(100, 100)
	player.global_position = Vector2(200, 100)
	devil._shoot_fireball()
	assert(fireball_fired[0] == true, "Devil _shoot_fireball should emit fireball_shot signal")
	print("[PASS] Devil ranged fireball attack verified")

	# Verify UpgradeManager score award for Devil kill (1000 points * multiplier after +1 combo step)
	var up_mgr = UpgradeManager.new()
	add_child(up_mgr)
	var initial_score = up_mgr.score
	up_mgr.register_kill(devil)
	assert(up_mgr.current_multiplier == 2, "Multiplier should rise from 1x to 2x on devil kill")
	assert(up_mgr.score == initial_score + 1000 * 2, "UpgradeManager should award 1000 * 2x = 2000 points for devil kill")
	print("[PASS] Score award for killing Devil (1000 points x 2x = 2000) verified")

	# 8. Test Spawner Devil Wave Integration & Parallel Spawning
	var spawner_devil_test = spawner_scene.instantiate() as Spawner
	add_child(spawner_devil_test)
	spawner_devil_test.setup(room, self)
	spawner_devil_test.devil_spawned.connect(_on_devil_spawned)

	# Verify Devil Wave Counts (AS2: Wave 1 = 0, Wave 2+ = floor(1 + (wave - 2) * 0.25))
	assert(spawner_devil_test.get_devils_for_wave(1) == 0, "Wave 1 should have 0 devils")
	assert(spawner_devil_test.get_devils_for_wave(2) == 1, "Wave 2 should have 1 devil")
	assert(spawner_devil_test.get_devils_for_wave(3) == 1, "Wave 3 should have 1 devil")
	assert(spawner_devil_test.get_devils_for_wave(4) == 1, "Wave 4 should have 1 devil")
	assert(spawner_devil_test.get_devils_for_wave(5) == 1, "Wave 5 should have 1 devil")
	assert(spawner_devil_test.get_devils_for_wave(6) == 2, "Wave 6 should have 2 devils")
	assert(spawner_devil_test.get_devils_for_wave(10) == 3, "Wave 10 should have 3 devils")
	print("[PASS] Spawner devil count formulas verified (W1: 0, W2: 1, W3: 1, W4: 1, W5: 1, W6: 2, W10: 3)")

	# Start wave 3 on spawner
	spawner_devil_test.start_spawner(3)
	assert(spawner_devil_test.current_wave == 3, "Current wave should be 3")
	assert(spawner_devil_test.devils_to_spawn == 1, "Wave 3 devils_to_spawn should be 1")
	assert(spawner_devil_test.zombies_to_spawn == 20, "Wave 3 zombies_to_spawn should be 20")

	# Spawn Devil in parallel with zombies
	var dev_instance = spawner_devil_test._spawn_devil()
	assert(dev_instance != null, "Spawned devil should not be null")
	assert(spawner_devil_test.devils_alive == 1, "Devils alive should be 1")
	assert(spawner_devil_test.devils_to_spawn == 0, "Devils to spawn should be 0")
	assert(spawned_devils_count == 1, "devil_spawned signal should have fired")
	assert(last_spawned_devil == dev_instance, "last_spawned_devil should match dev_instance")
	print("[PASS] Spawner devil spawning and signal emission verified")

	# Kill devil and check decrement
	dev_instance.die()
	assert(spawner_devil_test.devils_alive == 0, "Devils alive should decrement to 0")
	print("[PASS] Spawner devil death tracking verified")

	# Cleanup
	devil.free()
	up_mgr.free()
	spawner_devil_test.free()
	spawner.free()
	room.free()
	player.free()
	world.free()

	# Free remaining scene-root children (spawned fireballs, bullets, corpses, FX) before quitting so
	# no leftover projectile ticks against a freed source_owner before the tree exits.
	for child in get_children():
		if is_instance_valid(child):
			child.free()

	print("--- ALL PHASE 5 & DEVIL INTEGRATION VERIFICATIONS PASSED ---")
	get_tree().quit(0)
