extends Node2D

func _ready() -> void:
	print("--- VERIFYING ARSENAL: ALL BOXHEAD WEAPONS, PROJECTILES & DEPLOYABLES ---")

	# 1. Grenade Weapon & Projectile
	var wep_grenade = WeaponGrenade.new()
	assert(wep_grenade.weapon_id == "grenade", "Grenade weapon_id incorrect")
	assert(wep_grenade.ammo == 20, "Grenade ammo should be 20")
	add_child(wep_grenade)
	var fired = wep_grenade.fire(Vector2(50, 50), Vector2.RIGHT)
	assert(fired, "Grenade should fire")
	assert(wep_grenade.ammo == 19, "Grenade ammo should decrement to 19")
	print("[PASS] WeaponGrenade fire and ammo decrement")

	var grenade_scene = load("res://weapons/grenade_projectile.tscn")
	assert(grenade_scene != null, "grenade_projectile.tscn failed to load")
	var grenade_inst = grenade_scene.instantiate() as GrenadeProjectile
	assert(grenade_inst != null, "grenade_projectile failed to instantiate")
	grenade_inst.position = Vector2(100, 100)
	add_child(grenade_inst)
	# Test fuse and explosion
	grenade_inst.explode()
	assert(grenade_inst.is_exploded, "Grenade should mark exploded")
	print("[PASS] GrenadeProjectile instantiation, fuse & explosion")

	# 2. Barrel Deployer
	var wep_barrel = WeaponBarrelDeployer.new()
	assert(wep_barrel.weapon_id == "barrel", "Barrel deployer weapon_id incorrect")
	assert(wep_barrel.ammo == 10, "Barrel ammo should be 10")
	add_child(wep_barrel)
	fired = wep_barrel.fire(Vector2(100, 100), Vector2.UP)
	assert(fired, "BarrelDeployer should place barrel")
	assert(wep_barrel.ammo == 9, "Barrel ammo should decrement to 9")
	print("[PASS] WeaponBarrelDeployer placement & ammo decrement")

	# 3. Mine Weapon & Mine Object
	var wep_mine = WeaponMine.new()
	assert(wep_mine.weapon_id == "mine", "Mine weapon_id incorrect")
	assert(wep_mine.ammo == 10, "Mine ammo should be 10")
	add_child(wep_mine)
	fired = wep_mine.fire(Vector2(150, 150), Vector2.DOWN)
	assert(fired, "Mine weapon should place mine")
	assert(wep_mine.ammo == 9, "Mine ammo should decrement to 9")
	print("[PASS] WeaponMine placement & ammo decrement")

	var mine_scene = load("res://objects/mine.tscn")
	assert(mine_scene != null, "mine.tscn failed to load")
	var mine_inst = mine_scene.instantiate() as ProximityMine
	assert(mine_inst != null, "mine failed to instantiate")
	add_child(mine_inst)
	# Trigger mine explosion
	mine_inst.explode()
	assert(mine_inst.is_exploded, "Mine should explode")
	print("[PASS] ProximityMine instantiation & explosion")

	# 4. Rocket Weapon & Rocket Projectile
	var wep_rocket = WeaponRocket.new()
	assert(wep_rocket.weapon_id == "rocket", "Rocket weapon_id incorrect")
	assert(wep_rocket.ammo == 20, "Rocket ammo should be 20")
	add_child(wep_rocket)
	fired = wep_rocket.fire(Vector2(200, 200), Vector2.RIGHT)
	assert(fired, "Rocket should fire")
	assert(wep_rocket.ammo == 19, "Rocket ammo should decrement to 19")
	print("[PASS] WeaponRocket fire & ammo decrement")

	var rocket_scene = load("res://weapons/rocket_projectile.tscn")
	assert(rocket_scene != null, "rocket_projectile.tscn failed to load")
	var rocket_inst = rocket_scene.instantiate() as RocketProjectile
	assert(rocket_inst != null, "rocket_projectile failed to instantiate")
	add_child(rocket_inst)
	rocket_inst.explode()
	assert(rocket_inst.is_exploded, "Rocket should mark exploded")
	print("[PASS] RocketProjectile instantiation & explosion")

	# 5. Railgun Weapon
	var wep_railgun = WeaponRailgun.new()
	assert(wep_railgun.weapon_id == "railgun", "Railgun weapon_id incorrect")
	assert(wep_railgun.ammo == 15, "Railgun ammo should be 15")
	add_child(wep_railgun)
	fired = wep_railgun.fire(Vector2(250, 250), Vector2.RIGHT)
	assert(fired, "Railgun should fire")
	assert(wep_railgun.ammo == 14, "Railgun ammo should decrement to 14")
	print("[PASS] WeaponRailgun piercing fire & ammo decrement")

	# 6. Fake Wall Weapon & Object
	var wep_wall = WeaponFakeWall.new()
	assert(wep_wall.weapon_id == "fake_wall", "FakeWall weapon_id incorrect")
	assert(wep_wall.ammo == 5, "FakeWall ammo should be 5")
	add_child(wep_wall)
	fired = wep_wall.fire(Vector2(300, 300), Vector2.UP)
	assert(fired, "FakeWall weapon should deploy wall")
	assert(wep_wall.ammo == 4, "FakeWall ammo should decrement to 4")
	print("[PASS] WeaponFakeWall placement & ammo decrement")

	var wall_scene = load("res://objects/fake_wall.tscn")
	assert(wall_scene != null, "fake_wall.tscn failed to load")
	var wall_inst = wall_scene.instantiate() as FakeWall
	assert(wall_inst != null, "fake_wall failed to instantiate")
	add_child(wall_inst)
	assert(wall_inst.health == 1000.0, "Fake wall default health should be 1000.0")
	wall_inst.take_damage(50.0)
	assert(wall_inst.health == 950.0, "Fake wall health should reduce to 950.0")
	wall_inst.take_damage(1000.0)
	assert(wall_inst.is_destroyed, "Fake wall should be destroyed after fatal damage")
	print("[PASS] FakeWall instantiation, damage and destruction")

	print("\n>>> ALL BOXHEAD ARSENAL TESTS PASSED SUCCESSFULLY! <<<")
	get_tree().quit(0)
