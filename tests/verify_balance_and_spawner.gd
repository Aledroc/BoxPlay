extends Node2D

func _ready() -> void:
	print("--- VERIFYING BALANCE & SPAWNER (BOXHEAD 2PLAY ACCURACY) ---")

	# ==========================================
	# 1. VERIFY WEAPONS STATS (CThing_Weapon_*.as)
	# ==========================================

	# Pistol: Infinite ammo, fire_rate = 8 frames (0.32s), damage = 26
	var pistol = WeaponPistol.new()
	assert(pistol.weapon_id == "pistol", "Pistol ID incorrect")
	assert(pistol.damage == 26.0, "Pistol damage should be 26.0")
	assert(pistol.max_ammo == WeaponBase.INFINITE_AMMO, "Pistol should have infinite ammo")
	assert(is_equal_approx(pistol.cooldown_time, 0.32), "Pistol cooldown should be 0.32s (8 frames)")
	assert(pistol.is_auto == false, "Pistol default should be semi-auto")
	print("[PASS] Pistol: Damage=26, Ammo=Infinite, Cooldown=0.32s (8 frames)")

	# UZI: Ammo = 100, TotalAmmo = 100, fire_rate = 4 frames (0.16s), damage = 35, auto = true
	var uzi = WeaponUZI.new()
	assert(uzi.weapon_id == "uzi", "UZI ID incorrect")
	assert(uzi.damage == 35.0, "UZI damage should be 35.0")
	assert(uzi.max_ammo == 100, "UZI max_ammo should be 100")
	assert(uzi.ammo == 100, "UZI starting ammo should be 100")
	assert(is_equal_approx(uzi.cooldown_time, 0.16), "UZI cooldown should be 0.16s (4 frames)")
	assert(uzi.is_auto == true, "UZI should be automatic")
	print("[PASS] UZI: Damage=35, Ammo=100/100, Cooldown=0.16s (4 frames), Auto=true")

	# Shotgun: Ammo = 20, TotalAmmo = 20, fire_rate = 12 frames (0.48s), damage = 51 (per pellet), auto = false
	var shotgun = WeaponShotgun.new()
	assert(shotgun.weapon_id == "shotgun", "Shotgun ID incorrect")
	assert(shotgun.damage == 51.0, "Shotgun pellet damage should be 51.0")
	assert(shotgun.max_ammo == 20, "Shotgun max_ammo should be 20")
	assert(shotgun.ammo == 20, "Shotgun starting ammo should be 20")
	assert(is_equal_approx(shotgun.cooldown_time, 0.48), "Shotgun cooldown should be 0.48s (12 frames)")
	assert(shotgun.is_auto == false, "Shotgun should be semi-auto")
	print("[PASS] Shotgun: Damage=51, Ammo=20/20, Cooldown=0.48s (12 frames)")

	# Barrel Deployer: Ammo = 15 (ChargePack total ammo in AS = 10-15), fire_rate = 10 frames (0.4s), damage = 100-150
	var barrel_dep = WeaponBarrelDeployer.new()
	assert(barrel_dep.weapon_id == "barrel", "Barrel ID incorrect")
	assert(barrel_dep.damage >= 100.0, "Barrel deployer damage should be >= 100.0")
	assert(barrel_dep.max_ammo == 15, "Barrel max_ammo should be 15")
	assert(is_equal_approx(barrel_dep.cooldown_time, 0.4), "Barrel deploy cooldown should be 0.4s (10 frames)")
	print("[PASS] Barrel Deployer: Damage=100+, Ammo=15, Cooldown=0.4s")

	# Grenade: Ammo = 15 (AS: 15-20), fire_rate = 12 frames (0.48s), damage = 120.0
	var grenade = WeaponGrenade.new()
	assert(grenade.weapon_id == "grenade", "Grenade ID incorrect")
	assert(grenade.damage == 120.0, "Grenade damage should be 120.0")
	assert(grenade.max_ammo == 15, "Grenade max_ammo should be 15")
	assert(is_equal_approx(grenade.cooldown_time, 0.48), "Grenade cooldown should be 0.48s (12 frames)")
	print("[PASS] Grenade: Damage=120, Ammo=15, Cooldown=0.48s")

	# Mine: Ammo = 10, fire_rate = 10 frames (0.4s), damage = 200.0 (AS: 100-200)
	var mine = WeaponMine.new()
	assert(mine.weapon_id == "mine", "Mine ID incorrect")
	assert(mine.damage == 200.0, "Mine damage should be 200.0")
	assert(mine.max_ammo == 10, "Mine max_ammo should be 10")
	assert(is_equal_approx(mine.cooldown_time, 0.4), "Mine cooldown should be 0.4s (10 frames)")
	print("[PASS] Mine: Damage=200, Ammo=10, Cooldown=0.4s")

	# Rocket: Ammo = 10, fire_rate = 15 frames (0.6s), damage = 180.0
	var rocket = WeaponRocket.new()
	assert(rocket.weapon_id == "rocket", "Rocket ID incorrect")
	assert(rocket.damage == 180.0, "Rocket damage should be 180.0")
	assert(rocket.max_ammo == 10, "Rocket max_ammo should be 10")
	assert(is_equal_approx(rocket.cooldown_time, 0.6), "Rocket cooldown should be 0.6s (15 frames)")
	print("[PASS] Rocket: Damage=180, Ammo=10, Cooldown=0.6s")

	# Railgun: Ammo = 10, fire_rate = 20 frames (0.8s), damage = 350.0
	var railgun = WeaponRailgun.new()
	assert(railgun.weapon_id == "railgun", "Railgun ID incorrect")
	assert(railgun.damage == 350.0, "Railgun damage should be 350.0")
	assert(railgun.max_ammo == 10, "Railgun max_ammo should be 10")
	assert(is_equal_approx(railgun.cooldown_time, 0.8), "Railgun cooldown should be 0.8s (20 frames)")
	print("[PASS] Railgun: Damage=350, Ammo=10, Cooldown=0.8s")

	# Fake Wall: Ammo = 10 (AS: 5-10), fire_rate = 10 frames (0.4s), damage = 0
	var fake_wall = WeaponFakeWall.new()
	assert(fake_wall.weapon_id == "fake_wall", "FakeWall ID incorrect")
	assert(fake_wall.damage == 0.0, "FakeWall damage should be 0.0")
	assert(fake_wall.max_ammo == 10, "FakeWall max_ammo should be 10")
	assert(is_equal_approx(fake_wall.cooldown_time, 0.4), "FakeWall cooldown should be 0.4s (10 frames)")
	print("[PASS] Fake Wall: Damage=0, Ammo=10, Cooldown=0.4s")

	# ==========================================
	# 2. VERIFY PROJECTILES & EXPLOSIONS
	# ==========================================
	var bullet_scene = load("res://weapons/bullet.tscn")
	assert(bullet_scene != null, "bullet.tscn failed to load")
	var bullet_inst = bullet_scene.instantiate() as ProjectileBase
	assert(bullet_inst.speed >= 600.0, "Bullet speed should be >= 600.0")
	bullet_inst.free()

	var grenade_scene = load("res://weapons/grenade_projectile.tscn")
	assert(grenade_scene != null, "grenade_projectile.tscn failed to load")
	var grenade_inst = grenade_scene.instantiate() as GrenadeProjectile
	assert(grenade_inst.damage == 120.0, "Grenade projectile damage should be 120.0")
	assert(grenade_inst.explosion_radius == 85.0, "Grenade explosion radius should be 85.0")
	grenade_inst.free()

	var rocket_scene = load("res://weapons/rocket_projectile.tscn")
	assert(rocket_scene != null, "rocket_projectile.tscn failed to load")
	var rocket_inst = rocket_scene.instantiate() as RocketProjectile
	assert(rocket_inst.damage == 180.0, "Rocket projectile damage should be 180.0")
	assert(rocket_inst.explosion_radius == 80.0, "Rocket explosion radius should be 80.0")
	rocket_inst.free()

	print("[PASS] Projectiles & Explosion Radii verified")

	# ==========================================
	# 3. VERIFY SPAWNER FORMULAS (CUpgrades.as)
	# ==========================================
	var spawner_scene = load("res://world/spawner.tscn")
	assert(spawner_scene != null, "spawner.tscn failed to load")
	var spawner = spawner_scene.instantiate() as Spawner
	add_child(spawner)

	# TotalCount = 10 + 5 * wave
	assert(spawner.get_zombies_for_wave(1) == 15, "Wave 1 should have 10 + 5*1 = 15 zombies")
	assert(spawner.get_zombies_for_wave(2) == 20, "Wave 2 should have 10 + 5*2 = 20 zombies")
	assert(spawner.get_zombies_for_wave(5) == 35, "Wave 5 should have 10 + 5*5 = 35 zombies")
	assert(spawner.get_zombies_for_wave(10) == 60, "Wave 10 should have 10 + 5*10 = 60 zombies")
	print("[PASS] Zombie_TotalCount formula (10 + 5 * wave) verified for waves 1, 2, 5, 10")

	# SpawnRate = max(FPS - wave, 1) in frames / FPS
	spawner.current_wave = 1
	var interval_w1 = spawner.get_current_spawn_interval()
	assert(is_equal_approx(interval_w1, 24.0 / 25.0), "Wave 1 interval should be (25 - 1) / 25.0 = 0.96s")

	spawner.current_wave = 10
	var interval_w10 = spawner.get_current_spawn_interval()
	assert(is_equal_approx(interval_w10, 15.0 / 25.0), "Wave 10 interval should be (25 - 10) / 25.0 = 0.60s")

	spawner.current_wave = 30
	var interval_w30 = spawner.get_current_spawn_interval()
	assert(is_equal_approx(interval_w30, 1.0 / 25.0), "Wave 30 interval should cap at 1 frame (1.0 / 25.0 = 0.04s)")
	print("[PASS] Zombie_SpawnRate formula max(FPS - wave, 1) verified (W1: 0.96s, W10: 0.60s, W30: 0.04s)")

	# SpeedUp = min(1 + wave / 10, 5)
	assert(is_equal_approx(spawner.get_zombie_speed_multiplier(1), 1.1), "Wave 1 speed multiplier should be 1.1")
	assert(is_equal_approx(spawner.get_zombie_speed_multiplier(10), 2.0), "Wave 10 speed multiplier should be 2.0")
	assert(is_equal_approx(spawner.get_zombie_speed_multiplier(50), 5.0), "Wave 50 speed multiplier should cap at 5.0")
	print("[PASS] Zombie SpeedUp formula min(1 + wave/10, 5) verified (W1: 1.1x, W10: 2.0x, W50: 5.0x)")

	# Cleanup
	pistol.free()
	uzi.free()
	shotgun.free()
	barrel_dep.free()
	grenade.free()
	mine.free()
	rocket.free()
	railgun.free()
	fake_wall.free()
	spawner.free()

	print("\n>>> ALL BALANCE & SPAWNER FORMULAS VERIFIED SUCCESSFULLY! <<<")
	get_tree().quit(0)
