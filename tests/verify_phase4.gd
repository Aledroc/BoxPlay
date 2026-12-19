extends Node2D

var barrel_exploded: bool = false

func _on_barrel_exploded(_b: Node, _p: Vector2) -> void:
	barrel_exploded = true

func _ready() -> void:
	print("--- VERIFYING PHASE 4: WEAPONS, PROJECTILES & OBJECTS ---")
	
	# 1. Verify ProjectileBase and Bullet Scene Loading
	var bullet_scene = load("res://weapons/bullet.tscn")
	assert(bullet_scene != null, "Failed to load bullet.tscn")
	var bullet = bullet_scene.instantiate()
	assert(bullet != null, "Failed to instantiate bullet")
	assert(bullet is ProjectileBase, "Bullet must extend ProjectileBase")
	assert(bullet.speed > 0, "Bullet speed must be positive")
	print("[PASS] bullet.tscn instantiated and verified (speed: ", bullet.speed, ", damage: ", bullet.damage, ")")
	
	# 2. Verify Base & Core Weapons
	var pistol = WeaponPistol.new()
	assert(pistol.weapon_id == "pistol", "Pistol ID incorrect")
	assert(pistol.damage == 26.0, "Pistol damage incorrect")
	assert(pistol.ammo == WeaponBase.INFINITE_AMMO, "Pistol should have infinite ammo")
	assert(pistol.can_fire(), "Pistol should be ready to fire")
	print("[PASS] WeaponPistol created (id: ", pistol.weapon_id, ", dmg: ", pistol.damage, ", ammo: infinite)")
	
	var shotgun = WeaponShotgun.new()
	assert(shotgun.weapon_id == "shotgun", "Shotgun ID incorrect")
	assert(shotgun.damage == 51.0, "Shotgun damage incorrect")
	assert(shotgun.ammo == 20, "Shotgun initial ammo should be 20")
	assert(shotgun.wide_shot == 0, "Shotgun default wide_shot should be 0")
	assert(is_equal_approx(shotgun.spread_step_deg, 1.25), "Shotgun base spread step should be 1.25 deg")
	print("[PASS] WeaponShotgun created (id: ", shotgun.weapon_id, ", dmg: ", shotgun.damage, ", ammo: ", shotgun.ammo, ", wide_shot: ", shotgun.wide_shot, ", spread_step: ", shotgun.spread_step_deg, ")")

	var uzi = WeaponUZI.new()
	assert(uzi.weapon_id == "uzi", "UZI ID incorrect")
	assert(uzi.damage == 35.0, "UZI damage incorrect")
	assert(uzi.ammo == 100, "UZI initial ammo should be 100")
	assert(uzi.is_auto == true, "UZI should be automatic")
	print("[PASS] WeaponUZI created (id: ", uzi.weapon_id, ", dmg: ", uzi.damage, ", ammo: ", uzi.ammo, ", auto: true)")

	# 3. Test Weapon Firing & Ammo Consumption
	add_child(pistol)
	var fired = pistol.fire(Vector2(100, 100), Vector2.RIGHT)
	assert(fired, "Pistol should fire successfully")
	assert(pistol.ammo == WeaponBase.INFINITE_AMMO, "Pistol ammo must remain infinite after fire")
	assert(not pistol.can_fire(), "Pistol should be on cooldown immediately after firing")
	print("[PASS] Pistol firing & cooldown verified")

	# Default blast (wide_shot == 0) spawns 3 pellets: center + one pair at +/- spread_step_deg
	var projectile_root: Node = get_tree().current_scene
	var projectiles_before: Array = []
	for child in projectile_root.get_children():
		if child is ProjectileBase:
			projectiles_before.append(child)
	add_child(shotgun)
	fired = shotgun.fire(Vector2(100, 100), Vector2.RIGHT)
	assert(fired, "Shotgun should fire successfully")
	assert(shotgun.ammo == 19, "Shotgun ammo should decrement from 20 to 19")
	var new_pellets: Array = []
	for child in projectile_root.get_children():
		if child is ProjectileBase and not projectiles_before.has(child):
			new_pellets.append(child)
	assert(new_pellets.size() == 3, "Default shotgun blast should spawn 3 pellets")
	var pellet_angles: Array[float] = []
	for pellet in new_pellets:
		pellet_angles.append((pellet as ProjectileBase).direction.angle())
	pellet_angles.sort()
	assert(is_equal_approx(pellet_angles[0], deg_to_rad(-1.25)), "Left shotgun pellet should be angled -1.25 deg")
	assert(is_equal_approx(pellet_angles[1], 0.0), "Center shotgun pellet should fire straight ahead")
	assert(is_equal_approx(pellet_angles[2], deg_to_rad(1.25)), "Right shotgun pellet should be angled +1.25 deg")
	print("[PASS] Shotgun firing, 3-pellet spread (+/-1.25 deg) & ammo decrement verified (remaining: ", shotgun.ammo, ")")

	add_child(uzi)
	fired = uzi.fire(Vector2(100, 100), Vector2.RIGHT)
	assert(fired, "UZI should fire successfully")
	assert(uzi.ammo == 99, "UZI ammo should decrement from 100 to 99")
	print("[PASS] UZI firing & ammo decrement verified (remaining: ", uzi.ammo, ")")

	# 4. Verify Barrel Loading & Instantiation
	var barrel_scene = load("res://objects/barrel.tscn")
	assert(barrel_scene != null, "Failed to load barrel.tscn")
	var barrel = barrel_scene.instantiate()
	assert(barrel != null, "Failed to instantiate barrel")
	assert(barrel is Barrel, "Barrel node must be Barrel class")
	add_child(barrel)
	barrel.global_position = Vector2(200, 200)
	print("[PASS] Barrel scene instantiated at ", barrel.global_position)

	# 5. Verify Creature damage from Projectile
	var zombie_scene = load("res://entities/zombie.tscn")
	assert(zombie_scene != null, "Failed to load zombie.tscn")
	var zombie = zombie_scene.instantiate()
	add_child(zombie)
	zombie.global_position = Vector2(250, 200)
	var initial_hp = zombie.health

	# Directly test bullet hitting zombie
	bullet.global_position = Vector2(245, 200)
	bullet.damage = 30.0
	bullet.direction = Vector2.RIGHT
	add_child(bullet)
	bullet._apply_damage_to_target(zombie)
	assert(zombie.health == initial_hp - 30.0, "Zombie health should decrease by bullet damage")
	print("[PASS] Projectile damage to Creature verified (HP: ", initial_hp, " -> ", zombie.health, ")")

	# 6. Verify Barrel Damage & Explosion AoE
	# Place another zombie close to barrel
	var nearby_zombie = zombie_scene.instantiate()
	add_child(nearby_zombie)
	nearby_zombie.global_position = Vector2(230, 200) # 30px away, well within barrel radius 64px
	var nearby_hp = nearby_zombie.health

	# Place zombie far away from barrel
	var far_zombie = zombie_scene.instantiate()
	add_child(far_zombie)
	far_zombie.global_position = Vector2(500, 500) # outside radius
	var far_hp = far_zombie.health

	# Barrel takes bullet damage and explodes
	barrel.exploded.connect(_on_barrel_exploded)
	barrel.take_damage(10.0)

	assert(barrel_exploded, "Barrel should have triggered explode signal")
	assert(nearby_zombie.health < nearby_hp, "Nearby zombie should take AoE damage from barrel explosion")
	assert(far_zombie.health == far_hp, "Far zombie outside explosion radius should take no damage")
	print("[PASS] Barrel damage, explosion signal, and AoE damage falloff verified")

	print("--- ALL PHASE 4 VERIFICATIONS PASSED ---")
	get_tree().quit(0)
