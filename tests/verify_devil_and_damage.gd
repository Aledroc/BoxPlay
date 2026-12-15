extends Node2D

const ZOMBIE_SCENE = preload("res://entities/zombie.tscn")
const DEVIL_SCENE = preload("res://entities/devil.tscn")
const PLAYER_SCENE = preload("res://entities/player.tscn")
const FIREBALL_SCENE = preload("res://weapons/fireball_projectile.tscn")
const FAKE_WALL_SCENE = preload("res://objects/fake_wall.tscn")


func _ready() -> void:
	print("--- VERIFYING DEVIL MECHANICS & ENEMY DAMAGE (AS2 ACCURACY) ---")
	call_deferred("_run_all_tests")


func _run_all_tests() -> void:
	_test_zombie_stats_and_damage()
	_test_devil_stats_and_mass()
	_test_fireball_and_object_breaker()
	_test_devil_interrupted_by_damage_and_no_retaliation()
	_test_devil_normal_ai_fire_and_range()

	# Clean up any spawned FX/blood_splat/projectile children so exit has 0 ObjectDB leaks
	for child in get_children():
		if is_instance_valid(child):
			child.free()
	await get_tree().process_frame

	print("\n>>> ALL DEVIL & ENEMY DAMAGE TESTS PASSED SUCCESSFULLY! <<<")
	get_tree().quit(0)


func _test_zombie_stats_and_damage() -> void:
	var zombie := ZOMBIE_SCENE.instantiate() as ZombieEntity
	var player := PLAYER_SCENE.instantiate() as PlayerEntity
	add_child(zombie)
	add_child(player)

	assert(zombie.max_health == 100.0, "Zombie max_health must be 100.0 (AS2 mMaxLife=100)")
	assert(zombie.health == 100.0, "Zombie initial health must be 100.0")
	assert(zombie.speed == 16.0, "Zombie base speed must be 16.0 px/s (AS2 mSpeed=0.02)")
	assert(zombie.attack_damage == 50.0, "Zombie attack_damage must be 50.0 (AS2 mDamage=50)")
	assert(zombie.score_value == 100, "Zombie score_value must be 100 (AS2 mScore=100)")
	assert(zombie.mass == 1.0, "Zombie mass must be 1.0 (AS2 CThing_Creature.mMass=1)")

	zombie.take_damage(26.0, player, Vector2(240.0, 0.0))
	assert(is_equal_approx(zombie.health, 74.0), "Zombie health should drop from 100 to 74")
	assert(is_equal_approx(zombie.knockback_velocity.x, 240.0), "Zombie knockback should scale by 1/mass (1.0)")

	var hp_before := player.health
	zombie.perform_attack(player)
	assert(is_equal_approx(player.health, hp_before - 50.0), "Zombie attack must deal 50.0 damage to player")

	zombie.free()
	player.free()
	print("[PASS] Zombie stats (HP=100, Speed=16, Dmg=50, Mass=1, Score=100) verified")


func _test_devil_stats_and_mass() -> void:
	var devil := DEVIL_SCENE.instantiate() as Devil
	add_child(devil)

	assert(devil.max_health == 1000.0, "Devil max_health must be 1000.0 (AS2 mMaxLife=1000)")
	assert(devil.health == 1000.0, "Devil initial health must be 1000.0")
	assert(devil.speed == 32.0, "Devil base speed must be 32.0 px/s (AS2 mSpeed=0.04)")
	assert(devil.attack_damage == 50.0, "Devil attack_damage must be 50.0 (AS2 mAttackDamage=50)")
	assert(devil.attack_range == 160.0, "Devil attack_range must be 160.0 px (AS2 mAttackRange=5 cells)")
	assert(devil.score_value == 1000, "Devil score_value must be 1000 (AS2 mScore=1000)")
	assert(devil.mass == 5.0, "Devil mass must be 5.0 (AS2 mMass=5)")

	devil.take_damage(26.0, null, Vector2(250.0, 0.0))
	assert(is_equal_approx(devil.health, 974.0), "Devil health should drop from 1000 to 974")
	assert(is_equal_approx(devil.knockback_velocity.x, 50.0), "Devil knockback must be divided by mass=5.0 (250/5=50)")

	devil.free()
	print("[PASS] Devil stats (HP=1000, Speed=32, Dmg=50, Range=160, Mass=5, Score=1000) verified")


func _test_fireball_and_object_breaker() -> void:
	# 1. Normal fireball deals 50.0 damage to player
	var player := PLAYER_SCENE.instantiate() as PlayerEntity
	add_child(player)
	var start_hp := player.health

	var fb_normal := FIREBALL_SCENE.instantiate() as FireballProjectile
	add_child(fb_normal)
	assert(fb_normal.damage == 50.0, "Fireball default damage must be 50.0")
	assert(fb_normal.speed == 120.0, "Fireball default speed must be 120.0 px/s")
	assert(fb_normal.object_breaker == false, "Fireball object_breaker must default to false")

	fb_normal._apply_damage_to_target(player)
	assert(is_equal_approx(player.health, start_hp - 50.0), "Normal fireball must deal 50.0 damage to player")

	# 2. Object-breaker fireball MUST NOT deal 10000 (or lethal) damage to player
	player.health = start_hp
	var fb_breaker_player := FIREBALL_SCENE.instantiate() as FireballProjectile
	fb_breaker_player.object_breaker = true
	add_child(fb_breaker_player)
	fb_breaker_player._apply_damage_to_target(player)
	assert(is_equal_approx(player.health, start_hp), "object_breaker fireball must deal 0 damage to player (not 10000)")

	# 3. Object-breaker fireball deals 10000 damage to FakeWall / objects
	var wall := FAKE_WALL_SCENE.instantiate() as FakeWall
	add_child(wall)
	assert(wall.health == 1000.0, "FakeWall must have 1000.0 HP")

	var fb_breaker_wall := FIREBALL_SCENE.instantiate() as FireballProjectile
	fb_breaker_wall.object_breaker = true
	add_child(fb_breaker_wall)
	fb_breaker_wall._apply_damage_to_target(wall)
	assert(wall.is_destroyed == true, "object_breaker fireball must deal 10000 damage and destroy FakeWall")

	player.free()
	if is_instance_valid(wall):
		wall.free()
	print("[PASS] Fireball damage (50 normal, object_breaker=0 to player / 10000 to objects) verified")


func _test_devil_interrupted_by_damage_and_no_retaliation() -> void:
	var devil := DEVIL_SCENE.instantiate() as Devil
	var player := PLAYER_SCENE.instantiate() as PlayerEntity
	devil.global_position = Vector2(0.0, 0.0)
	devil.facing_direction = Vector2.RIGHT
	player.global_position = Vector2(100.0, 0.0) # Inside 160 px attack_range
	add_child(player)
	add_child(devil)
	devil.target_player = player

	var fired_count := [0]
	var interrupted_count := [0]
	devil.fireball_shot.connect(func(_fb): fired_count[0] += 1)
	devil.attack_interrupted.connect(func(): interrupted_count[0] += 1)

	var dt := 1.0 / 60.0

	# Step until Devil enters windup (after ~0.2s initial cooldown)
	for _i in range(30):
		devil._physics_process(dt)
		if devil.is_attacking:
			break
	assert(devil.is_attacking == true, "Devil should enter attack windup when ready and target in range")
	assert(fired_count[0] == 0, "Fireball must NOT spawn at the start of windup")

	# Advance partway into windup (~0.20s < 0.38s)
	for _i in range(12):
		devil._physics_process(dt)
	assert(devil.is_attacking == true, "Devil should still be winding up before 0.38s")
	assert(fired_count[0] == 0, "Fireball must NOT spawn mid-windup")

	# Hit Devil during windup -> must interrupt attack, enter hitstun + State_Wait, and NOT fire back
	var timer_before_hit := devil.shoot_timer
	devil.take_damage(26.0, player, Vector2(-240.0, 0.0))
	assert(devil.is_attacking == false, "Taking damage must interrupt Devil windup")
	assert(interrupted_count[0] == 1, "attack_interrupted signal should emit on hit during windup")
	assert(devil.hit_stun_timer >= 0.12, "Devil must enter hitstun on damage")
	assert(devil.post_stun_wait_timer >= 0.12, "Devil must have State_Wait (0.12s) queued after stun")
	assert(fired_count[0] == 0, "Devil must NOT fire a fireball in response to damage")

	# Step during hitstun (0.16s): shoot_timer must NOT advance and no fireball may spawn
	var timer_at_hit := devil.shoot_timer
	for _i in range(8):
		devil._physics_process(dt)
	assert(is_equal_approx(devil.shoot_timer, timer_at_hit), "shoot_timer must NOT tick during hitstun/knockback")
	assert(fired_count[0] == 0, "No fireball during hitstun")
	assert(timer_at_hit <= timer_before_hit, "Interrupted windup must not advance shoot_timer")

	# Continuous shooting test (Pistol cadence: 1 shot every 0.32s for 1.6s = 5 shots) within 160 px
	for shot_idx in range(5):
		devil.take_damage(26.0, player, Vector2(-240.0, 0.0))
		for _step in range(19): # 19/60s = 0.317s
			devil._physics_process(dt)
	assert(fired_count[0] == 0, "Continuous shooting within 160 px must keep interrupting Devil with 0 fireballs fired")

	devil.free()
	player.free()
	print("[PASS] Devil windup interruption, frozen shoot_timer in hitstun/State_Wait, and no counter-fire verified")


func _test_devil_normal_ai_fire_and_range() -> void:
	# 1. Beyond attack_range (> 160 px): Devil walks closer and does not shoot immediately
	var devil_far := DEVIL_SCENE.instantiate() as Devil
	var player_far := PLAYER_SCENE.instantiate() as PlayerEntity
	devil_far.global_position = Vector2(0.0, 0.0)
	devil_far.facing_direction = Vector2.RIGHT
	player_far.global_position = Vector2(220.0, 0.0)
	add_child(player_far)
	add_child(devil_far)
	devil_far.target_player = player_far

	var far_fired := [0]
	devil_far.fireball_shot.connect(func(_fb): far_fired[0] += 1)
	var dt := 1.0 / 60.0
	for _i in range(60): # 1.0s at 32 px/s -> distance >= 188 px > 160 px
		devil_far._physics_process(dt)
	assert(far_fired[0] == 0, "Devil outside 160 px range must not shoot")
	devil_far.free()
	player_far.free()

	# 2. Within attack_range (<= 160 px) and unmolested: Devil winds up and fires via AI timer
	var devil := DEVIL_SCENE.instantiate() as Devil
	var player := PLAYER_SCENE.instantiate() as PlayerEntity
	devil.global_position = Vector2(0.0, 0.0)
	devil.facing_direction = Vector2.RIGHT
	player.global_position = Vector2(120.0, 0.0)
	add_child(player)
	add_child(devil)
	devil.target_player = player

	var spawned_fireballs: Array[Node2D] = []
	var windups := [0]
	devil.attack_windup_started.connect(func(_dir): windups[0] += 1)
	devil.fireball_shot.connect(func(fb): spawned_fireballs.append(fb))

	for _i in range(55): # ~0.92s (> 0.20s initial delay + 0.38s windup)
		devil._physics_process(dt)
		if spawned_fireballs.size() > 0:
			break

	assert(windups[0] == 1, "Uninterrupted Devil in range must start attack windup")
	assert(spawned_fireballs.size() == 1, "Uninterrupted Devil must fire fireball after windup completes")
	var fb := spawned_fireballs[0] as FireballProjectile
	assert(fb != null, "Spawned node must be FireballProjectile")
	assert(fb.damage == 50.0, "AI fireball damage must be 50.0")
	assert(fb.object_breaker == false, "Player-targeted AI fireball must have object_breaker=false")

	for spawned in spawned_fireballs:
		if is_instance_valid(spawned):
			spawned.free()
	devil.free()
	player.free()
	print("[PASS] Devil normal AI windup, range check (>160px), and fireball spawn verified")
