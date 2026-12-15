extends Node2D

const WORLD_SCENE = preload("res://world/world.tscn")
const ROOM_0001 = preload("res://world/rooms/room_0001.tscn")
const PLAYER_SCENE = preload("res://entities/player.tscn")
const PICKUP_SCENE = preload("res://objects/supply_pickup.tscn")

var _failed: bool = false


func _check(cond: bool, msg: String) -> void:
	if not cond:
		_failed = true
		push_error("ASSERTION FAILED: " + msg)


func _ready() -> void:
	print("--- VERIFYING SUPPLY PICKUPS & HP REGENERATION ---")
	call_deferred("_run_tests")


func _run_tests() -> void:
	_test_hp_regeneration_fps_independent()
	_test_apply_pickup_ammo_and_health()
	await _test_world_pickup_spawn_collect_respawn_and_temp()
	_test_pickup_snapshot_serialization()

	for child in get_children():
		if is_instance_valid(child):
			child.free()
	await get_tree().process_frame

	if _failed:
		printerr("\n>>> SUPPLY PICKUP & REGEN TESTS FAILED! <<<")
		get_tree().quit(1)
		return

	print("\n>>> ALL SUPPLY PICKUP & REGEN TESTS PASSED! <<<")
	get_tree().quit(0)


func _test_hp_regeneration_fps_independent() -> void:
	# 1. Simulate 1.0s at 60 TPS vs 1.0s at 30 TPS
	var p60 := PLAYER_SCENE.instantiate() as PlayerEntity
	var p30 := PLAYER_SCENE.instantiate() as PlayerEntity
	add_child(p60)
	add_child(p30)

	p60.health = 40.0
	p30.health = 40.0
	var hp_signals := [0]
	p60.health_changed.connect(func(_cur: float, _mx: float): hp_signals[0] += 1)

	for _i in range(60):
		p60._update_regen(1.0 / 60.0)
	for _i in range(30):
		p30._update_regen(1.0 / 30.0)

	var expected := 40.0 + (100.0 / 30.0)
	_check(absf(p60.health - expected) < 0.05, "60 TPS regen should be ~%.3f, got %.3f" % [expected, p60.health])
	_check(absf(p30.health - expected) < 0.05, "30 TPS regen should match 60 TPS (~%.3f), got %.3f" % [expected, p30.health])
	_check(hp_signals[0] >= 3, "health_changed should emit as integer HP increases")

	# 2. Dead player and network puppet must NOT regenerate locally
	p60.is_dead = true
	p60.health = 0.0
	p60._update_regen(1.0)
	_check(p60.health == 0.0, "Dead player must not regenerate HP")

	p30.is_network_puppet = true
	var hp_before_puppet := p30.health
	p30._update_regen(1.0)
	_check(p30.health == hp_before_puppet, "Network puppet must not regenerate HP locally")

	# 3. Full health clamps cleanly
	p30.is_network_puppet = false
	p30.health = 99.5
	p30._update_regen(1.0)
	_check(is_equal_approx(p30.health, 100.0), "Regen must clamp at max_health (100.0)")

	p60.free()
	p30.free()
	print("[PASS] HP regeneration (AS2 30s full heal, FPS-independent, dead/puppet guards) verified")


func _test_apply_pickup_ammo_and_health() -> void:
	var p := PLAYER_SCENE.instantiate() as PlayerEntity
	add_child(p)

	# Case A: Wounded player with only Pistol still heals to full
	p.health = 50.0
	var res_heal := p.apply_pickup()
	_check(res_heal.get("applied", false) == true, "Wounded player pickup should apply")
	_check(res_heal.get("type") == "health", "Only Pistol + wounded must heal health")
	_check(is_equal_approx(p.health, p.max_health), "Health must be restored to max_health")

	# Case B: Full HP + unlocked Shotgun with low ammo -> refills Shotgun
	var sg := WeaponShotgun.new()
	p.equip_weapon(sg)
	sg.ammo = 4
	var res_ammo := p.apply_pickup()
	_check(res_ammo.get("applied", false) == true, "Ammo pickup should apply")
	_check(res_ammo.get("type") == "ammo", "Full HP + low Shotgun must refill ammo")
	_check(res_ammo.get("weapon_id") == "shotgun", "Must refill shotgun")
	_check(sg.ammo == sg.max_ammo, "Shotgun ammo must be refilled to max_ammo (%d)" % sg.max_ammo)
	_check(str(res_ammo.get("message", "")).contains("Shotgun"), "Message must mention Shotgun")

	p.free()
	print("[PASS] PlayerEntity.apply_pickup() (health heal & ammo refill) verified")


func _test_world_pickup_spawn_collect_respawn_and_temp() -> void:
	if has_node("/root/GameManager"):
		get_node("/root/GameManager").game_mode = GameManager.GameMode.SINGLE

	var world := WORLD_SCENE.instantiate() as WorldScene
	add_child(world)
	world.setup_world(ROOM_0001, 1)

	if world.spawner:
		world.spawner.stop_spawner()

	var coll := world._get_collectables_container()
	_check(coll != null, "World must have Collectables container")
	var spawned_pickups: Array[SupplyPickup] = []
	for child in coll.get_children():
		if child is SupplyPickup:
			spawned_pickups.append(child as SupplyPickup)

	_check(spawned_pickups.size() == 2, "Room 0001 must spawn 2 supply pickups (got %d)" % spawned_pickups.size())
	if spawned_pickups.size() >= 1:
		var pk := spawned_pickups[0]
		_check(pk.is_in_group("pickups"), "SupplyPickup must be in 'pickups' group")
		_check(pk.sprite != null and pk.sprite.texture != null, "SupplyPickup sprite texture must be loaded")
		_check(pk.visible and pk.is_available, "SupplyPickup must start visible and available")

		# Move player onto pickup and damage player to verify overlap collection
		var p := world.players[0]
		var sg := WeaponShotgun.new()
		p.equip_weapon(sg)
		sg.ammo = 2
		p.health = 100.0
		p.global_position = pk.global_position

		await get_tree().physics_frame
		await get_tree().physics_frame

		_check(not pk.is_available and not pk.visible, "Pickup must become unavailable and hidden after collection")
		_check(absf(pk.respawn_timer - 30.0) < 0.5, "Single/Coop respawn timer must be ~30.0s (got %.2f)" % pk.respawn_timer)
		_check(sg.ammo == sg.max_ammo, "Collecting pickup in world must refill Shotgun ammo")

		# Move player away and wait a physics frame so Area2D overlaps clear, then advance respawn timer
		p.global_position = Vector2(272, 272)
		await get_tree().physics_frame
		await get_tree().physics_frame
		pk._physics_process(30.1)
		_check(pk.is_available and pk.visible, "Pickup must reappear after 30.0s respawn timer")

		# Test DeathMatch respawn time (10.0s)
		world.is_deathmatch = true
		pk._collect_by(p)
		_check(absf(pk.respawn_timer - 10.0) < 0.2, "DeathMatch respawn timer must be 10.0s (got %.2f)" % pk.respawn_timer)
		world.is_deathmatch = false

	# Test temporary dropped pickup fade & auto-delete
	var temp_pk := world._spawn_dropped_pickup(Vector2(352, 272))
	_check(temp_pk != null, "Dropped pickup inside room bounds must spawn")
	if temp_pk != null:
		temp_pk.set_delete_counter(1.5)
		temp_pk._physics_process(1.0)
		_check(temp_pk.modulate.a < 0.6, "Temporary pickup must fade out in final 1.0s (alpha=%.2f)" % temp_pk.modulate.a)
		temp_pk._physics_process(0.6)
		_check(temp_pk.is_queued_for_deletion(), "Temporary pickup must queue_free after lifetime expires")

	# Verify every 5th zombie kill spawns a dropped pickup
	var before_count := coll.get_child_count()
	for i in range(5):
		var dummy_z := ZombieEntity.new()
		dummy_z.global_position = Vector2(352, 272)
		world._on_zombie_died(dummy_z)
		dummy_z.free()
	_check(coll.get_child_count() == before_count + 1, "Every 5th zombie kill must drop a temporary SupplyPickup")

	world.dispose()
	world.free()
	print("[PASS] World pickup spawning, overlap collect, 30s/10s respawn, 10s temp drop & 5th-kill drop verified")


func _test_pickup_snapshot_serialization() -> void:
	var world := WORLD_SCENE.instantiate() as WorldScene
	add_child(world)
	world.setup_world(ROOM_0001, 1)
	if world.spawner:
		world.spawner.stop_spawner()

	var buf := StreamPeerBuffer.new()
	# Minimal header matching _decode_snapshot_buffer layout + 1 pickup object (kind=3)
	buf.put_32(100) # score
	buf.put_u16(1) # mult
	buf.put_u16(1) # max_mult
	buf.put_u16(0) # c_timer
	buf.put_u16(3000) # c_decay
	buf.put_u16(1) # unlocked
	buf.put_u16(1) # wave
	buf.put_u16(0) # p1_f
	buf.put_u16(0) # p2_f
	buf.put_u8(0) # 0 players
	buf.put_u16(0) # 0 enemies
	buf.put_u16(1) # 1 object
	buf.put_u32(777) # nid
	buf.put_u8(3) # kind=3 (SupplyPickup)
	buf.put_16(337)
	buf.put_16(79)
	buf.put_u16(1 | (500 << 1)) # available=true, alpha=0.5
	buf.put_u16(0) # 0 projectiles

	var decoded := world._decode_snapshot_buffer(buf.data_array)
	var objs: Array = decoded.get("obj", [])
	_check(objs.size() == 1, "Decoded objects count must be 1")
	_check(int(objs[0][0]) == 777 and int(objs[0][1]) == 3, "Object must decode nid=777, kind=3")
	world._apply_client_objects(objs)
	_check(world._net_objects.has(777), "Client must instantiate SupplyPickup net_id=777")
	var net_pk = world._net_objects[777] as SupplyPickup
	_check(net_pk != null and net_pk.is_network_puppet, "Client SupplyPickup must be a network puppet")
	if net_pk:
		_check(net_pk.visible and absf(net_pk.modulate.a - 0.5) < 0.01, "Client SupplyPickup must mirror visibility and alpha")

	world.dispose()
	world.free()
	print("[PASS] LAN snapshot SupplyPickup (kind=3) decode & client puppet sync verified")
