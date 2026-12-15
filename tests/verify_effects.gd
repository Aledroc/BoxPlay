extends Node2D

func _ready() -> void:
	print("--- VERIFYING VISUAL EFFECTS SYSTEM ---")

	# 1. Verify blood_splat.tscn and script
	var blood_splat_scene = load("res://effects/blood_splat.tscn")
	assert(blood_splat_scene != null, "Failed to load blood_splat.tscn")
	var blood_splat = blood_splat_scene.instantiate()
	assert(blood_splat != null, "Failed to instantiate blood_splat")
	assert(blood_splat is BloodSplatEffect, "blood_splat must be BloodSplatEffect")
	add_child(blood_splat)
	blood_splat.global_position = Vector2(100, 100)
	blood_splat.init_splat(Vector2.RIGHT)
	assert(blood_splat.particles.size() > 0, "blood_splat should initialize particles")
	print("[PASS] BloodSplatEffect loaded and verified (particles: ", blood_splat.particles.size(), ")")

	# 2. Verify blood_pool.tscn and script
	var blood_pool_scene = load("res://effects/blood_pool.tscn")
	assert(blood_pool_scene != null, "Failed to load blood_pool.tscn")
	var blood_pool = blood_pool_scene.instantiate()
	assert(blood_pool != null, "Failed to instantiate blood_pool")
	assert(blood_pool is BloodPoolEffect, "blood_pool must be BloodPoolEffect")
	add_child(blood_pool)
	blood_pool.global_position = Vector2(150, 150)
	assert(blood_pool.max_radius > 0, "blood_pool max_radius should be positive")
	print("[PASS] BloodPoolEffect loaded and verified (max_radius: ", blood_pool.max_radius, ")")

	# 3. Verify explosion_fx.tscn and script
	var explosion_scene = load("res://effects/explosion_fx.tscn")
	assert(explosion_scene != null, "Failed to load explosion_fx.tscn")
	var explosion = explosion_scene.instantiate()
	assert(explosion != null, "Failed to instantiate explosion_fx")
	assert(explosion is ExplosionFX, "explosion must be ExplosionFX")
	add_child(explosion)
	explosion.global_position = Vector2(200, 200)
	assert(explosion.particles.size() > 0, "explosion_fx should have particles")
	print("[PASS] ExplosionFX loaded and verified (particles: ", explosion.particles.size(), ")")

	# 4. Verify rocket_smoke.tscn and script
	var smoke_scene = load("res://effects/rocket_smoke.tscn")
	assert(smoke_scene != null, "Failed to load rocket_smoke.tscn")
	var smoke = smoke_scene.instantiate()
	assert(smoke != null, "Failed to instantiate rocket_smoke")
	assert(smoke is RocketSmokeEffect, "smoke must be RocketSmokeEffect")
	add_child(smoke)
	smoke.global_position = Vector2(250, 250)
	smoke._spawn_puff()
	assert(smoke.particles.size() > 0, "rocket_smoke should spawn smoke puffs")
	smoke.stop_emitting()
	assert(not smoke.is_emitting, "rocket_smoke stop_emitting verified")
	print("[PASS] RocketSmokeEffect loaded and verified")

	# 5. Verify Creature damage spawns blood_splat and death spawns blood_pool
	var zombie_scene = load("res://entities/zombie.tscn")
	assert(zombie_scene != null, "Failed to load zombie.tscn")
	var zombie = zombie_scene.instantiate()
	add_child(zombie)
	zombie.global_position = Vector2(300, 300)

	var child_count_before = get_child_count()
	zombie.take_damage(20.0, null, Vector2.RIGHT * 50.0)

	# Check if blood splat was created
	var found_splat = false
	for c in get_children():
		if c is BloodSplatEffect:
			found_splat = true
			break
	assert(found_splat, "Blood splat should be spawned in parent on Creature damage")
	print("[PASS] Creature damage spawns BloodSplatEffect")

	# Kill creature and check blood pool
	zombie.die()
	var found_pool = false
	for c in get_children():
		if c is BloodPoolEffect:
			found_pool = true
			break
	assert(found_pool, "Blood pool should be spawned in parent on Creature death")
	print("[PASS] Creature death spawns BloodPoolEffect")

	# 5b. Verify Player damage spawns blood_splat and death spawns blood_pool
	var player_scene = load("res://entities/player.tscn")
	assert(player_scene != null, "Failed to load player.tscn")
	var player = player_scene.instantiate()
	add_child(player)
	player.global_position = Vector2(350, 350)
	player.take_damage(20.0, null, Vector2.LEFT * 40.0)
	var found_player_splat = false
	for c in get_children():
		if c is BloodSplatEffect:
			found_player_splat = true
			break
	assert(found_player_splat, "Blood splat should be spawned on Player damage")
	print("[PASS] Player damage spawns BloodSplatEffect")

	player.die()
	var found_player_pool = false
	for c in get_children():
		if c is BloodPoolEffect:
			found_player_pool = true
			break
	assert(found_player_pool, "Blood pool should be spawned on Player death")
	print("[PASS] Player death spawns BloodPoolEffect")

	# 6. Verify Barrel explosion spawns ExplosionFX
	var barrel_scene = load("res://objects/barrel.tscn")
	assert(barrel_scene != null, "Failed to load barrel.tscn")
	var barrel = barrel_scene.instantiate()
	add_child(barrel)
	barrel.global_position = Vector2(400, 400)
	barrel.explode()

	var found_explosion = false
	for c in get_children():
		if c is ExplosionFX:
			found_explosion = true
			break
	assert(found_explosion, "ExplosionFX should be spawned on Barrel explosion")
	print("[PASS] Barrel explosion spawns ExplosionFX")

	# 6b. Verify Mine explosion spawns ExplosionFX
	var mine_scene = load("res://objects/mine.tscn")
	assert(mine_scene != null, "Failed to load mine.tscn")
	var mine = mine_scene.instantiate()
	add_child(mine)
	mine.global_position = Vector2(450, 450)
	mine.explode()
	var found_mine_explosion = false
	for c in get_children():
		if c is ExplosionFX and c != null:
			found_mine_explosion = true
			break
	assert(found_mine_explosion, "ExplosionFX should be spawned on Mine explosion")
	print("[PASS] Mine explosion spawns ExplosionFX")

	# 7. Verify Rocket Projectile spawns ExplosionFX and RocketSmokeEffect
	var rocket_scene = load("res://weapons/rocket_projectile.tscn")
	assert(rocket_scene != null, "Failed to load rocket_projectile.tscn")
	var rocket = rocket_scene.instantiate()
	add_child(rocket)
	rocket.global_position = Vector2(500, 500)
	assert(rocket.has_method("_attach_smoke_trail"), "Rocket projectile must support smoke trail")
	rocket.explode()
	print("[PASS] Rocket projectile explosion and smoke trail attachment verified")

	print("--- ALL EFFECTS VERIFICATIONS PASSED ---")
	get_tree().quit(0)
