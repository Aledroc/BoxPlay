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
	var rocket_before:int=wep_rocket.ammo
	assert(rocket_before == wep_rocket.mag_size*wep_rocket.mag_count, "Rocket initial ammo should match its configured magazine capacity")
	add_child(wep_rocket)
	fired = wep_rocket.fire(Vector2(200, 200), Vector2.RIGHT)
	assert(fired, "Rocket should fire")
	assert(wep_rocket.ammo == rocket_before-1, "Rocket ammo should decrement by one")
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
	var rail_before:int=wep_railgun.ammo
	assert(rail_before == wep_railgun.mag_size*wep_railgun.mag_count, "Railgun initial ammo should match its configured magazine capacity")
	add_child(wep_railgun)
	fired = wep_railgun.fire(Vector2(250, 250), Vector2.RIGHT)
	assert(fired, "Railgun should fire")
	assert(wep_railgun.ammo == rail_before-1, "Railgun ammo should decrement by one")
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

	# 7. §24.3 WeaponData catalog (24 weapons across 4 categories)
	var all_ids: Array[String] = WeaponData.get_all_ids()
	assert(all_ids.size() == 24, "Expected 24 weapons in WeaponData, got %d" % all_ids.size())
	assert(WeaponData.get_ids_by_category(WeaponData.CAT_PRIMARY).size() == 10, "Expected 10 primary weapons")
	assert(WeaponData.get_ids_by_category(WeaponData.CAT_SECONDARY).size() == 4, "Expected 4 secondary weapons")
	assert(WeaponData.get_ids_by_category(WeaponData.CAT_GRENADE).size() == 5, "Expected 5 grenades")
	assert(WeaponData.get_ids_by_category(WeaponData.CAT_HEAVY).size() == 5, "Expected 5 heavy weapons")

	assert(WeaponData.resolve_id("pistol") == "m1911", "Alias pistol -> m1911 failed")
	assert(WeaponData.resolve_id("m16_a1") == "m16a1", "Alias m16_a1 -> m16a1 failed")
	assert(WeaponData.resolve_id("ak47_trophy") == "ak47", "Alias ak47_trophy -> ak47 failed")
	assert(WeaponData.resolve_id("flamethrower") == "flamethrower_m2a1", "Alias flamethrower -> flamethrower_m2a1 failed")
	assert(WeaponData.resolve_id("m79") == "m79_thumper", "Alias m79 -> m79_thumper failed")
	assert(WeaponData.resolve_id("m67") == "m67_recoilless", "Alias m67 -> m67_recoilless failed")

	assert(int(WeaponData.get_weapon("ithaca_37").get("pellets", 0)) == 8, "Ithaca 37 should fire 8 pellets")
	assert(int(WeaponData.get_weapon("m14").get("penetration", 0)) == 2, "M14 should have pen 2")
	assert(int(WeaponData.get_weapon("m21").get("penetration", 0)) == 3, "M21 should have pen 3")
	assert(int(WeaponData.get_weapon("m21").get("pierce_count", 0)) == 3, "M21 should pierce 3")
	assert(bool(WeaponData.get_weapon("crossbow").get("silent", false)) == true, "Crossbow should be silent")
	assert(String(WeaponData.get_weapon("crossbow").get("status", "")) == "poison", "Crossbow should poison")
	assert(WeaponData.get_total_ammo(WeaponData.get_weapon("m1911")) == WeaponBase.INFINITE_AMMO, "M1911 should have infinite mags")
	assert(is_equal_approx(float(WeaponData.get_weapon("m26").get("blast_radius", 0.0)), 110.0), "M26 radius should be 110")
	assert(int(WeaponData.get_weapon("m60").get("mag_size", 0)) == 100, "M60 belt should be 100")
	assert(is_equal_approx(float(WeaponData.get_weapon("m60").get("reload_time", 0.0)), 4.0), "M60 reload should be 4.0s")
	assert(bool(WeaponData.get_weapon("flamethrower_m2a1").get("ignores_armor", false)) == true, "Flamethrower should ignore armor")
	assert(int(WeaponData.get_weapon("m67_recoilless").get("penetration", 0)) == 4, "M67 should have pen 4")
	assert(int(WeaponData.get_weapon("m72_law").get("penetration", 0)) == 4, "M72 LAW should have pen 4")
	assert(WeaponData.get_total_ammo(WeaponData.get_weapon("m72_law")) == 5, "limited support item has increased game reserve")

	var test_player: PlayerEntity = PlayerEntity.new()
	add_child(test_player)
	for wid in all_ids:
		var equipped: WeaponBase = test_player.equip_weapon_by_id(wid)
		assert(equipped != null, "Failed to equip WeaponData id: %s" % wid)
		assert(equipped.data_applied, "WeaponData not applied for: %s" % wid)
		var idx: int = test_player.weapons.find(equipped)
		assert(idx != -1, "Equipped weapon missing from inventory: %s" % wid)
		test_player.select_weapon_index(idx)
		var ammo_before: int = equipped.ammo
		var did_fire: bool = test_player.fire_active_weapon()
		assert(did_fire, "Player failed to fire WeaponData weapon: %s" % wid)
		if equipped.max_ammo != WeaponBase.INFINITE_AMMO:
			# A single-shot magazine starts its automatic reload immediately;
			# the incoming magazine is excluded from ammo until reload ends.
			var remaining:int=equipped.ammo+(equipped.mag_size if equipped.is_reloading else 0)
			assert(remaining == ammo_before - 1, "Ammo did not decrement for: %s" % wid)
	test_player.queue_free()
	print("[PASS] WeaponData §24.3 catalog (24/24 weapons equipped & fired from data)")

	print("\n>>> ALL BOXHEAD ARSENAL TESTS PASSED SUCCESSFULLY! <<<")
	get_tree().quit(0)
