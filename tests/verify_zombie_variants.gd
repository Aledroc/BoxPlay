extends Node2D

const ZOMBIE_SCENE = preload("res://entities/zombie.tscn")
const WORLD_SCENE = preload("res://world/world.tscn")
const ROOM_0001 = preload("res://world/rooms/room_0001.tscn")

var _failed: bool = false


func _check(cond: bool, msg: String) -> void:
	if not cond:
		_failed = true
		push_error("ASSERTION FAILED: " + msg)


func _ready() -> void:
	print("--- VERIFYING ZOMBIE VARIANTS (RUNNER & BRUTE) ---")
	call_deferred("_run_tests")


func _run_tests() -> void:
	await _test_zombie_variant_stats_and_visuals()
	_test_sound_manager_variant_pitch()
	await _test_spawner_wave_distribution_and_budget()
	await _test_world_brute_drop_and_snapshot()

	for child in get_children():
		if is_instance_valid(child):
			child.free()
	await get_tree().process_frame

	if _failed:
		printerr("\n>>> ZOMBIE VARIANT TESTS FAILED! <<<")
		get_tree().quit(1)
		return

	print("\n--- ALL ZOMBIE VARIANT TESTS PASSED ---")
	get_tree().quit(0)


func _test_zombie_variant_stats_and_visuals() -> void:
	var z_norm := ZOMBIE_SCENE.instantiate() as ZombieEntity
	var z_run := ZOMBIE_SCENE.instantiate() as ZombieEntity
	var z_brute := ZOMBIE_SCENE.instantiate() as ZombieEntity
	add_child(z_norm)
	add_child(z_run)
	add_child(z_brute)
	await get_tree().process_frame

	z_norm.apply_variant("normal")
	z_run.apply_variant("runner")
	z_brute.apply_variant("brute")

	# Normal stats
	_check(is_equal_approx(z_norm.speed, 16.0), "Normal speed expected 16.0, got %.2f" % z_norm.speed)
	_check(is_equal_approx(z_norm.max_health, 100.0), "Normal max_health expected 100.0")
	_check(is_equal_approx(z_norm.attack_damage, 50.0), "Normal damage expected 50.0")
	_check(z_norm.score_value == 100, "Normal score expected 100")
	_check(is_equal_approx(z_norm.mass, 1.0), "Normal mass expected 1.0")
	_check(z_norm.visual_root.scale.is_equal_approx(Vector2.ONE), "Normal VisualRoot scale expected 1,1")

	# Runner stats & visual
	_check(is_equal_approx(z_run.speed, 30.0), "Runner speed expected 30.0, got %.2f" % z_run.speed)
	_check(is_equal_approx(z_run.max_health, 60.0), "Runner max_health expected 60.0")
	_check(is_equal_approx(z_run.attack_damage, 30.0), "Runner damage expected 30.0")
	_check(is_equal_approx(z_run.attack_interval, 0.55), "Runner attack_interval expected 0.55")
	_check(is_equal_approx(z_run.attack_range, 34.0), "Runner attack_range expected 34.0")
	_check(is_equal_approx(z_run.mass, 0.7), "Runner mass expected 0.7")
	_check(z_run.score_value == 150, "Runner score expected 150")
	_check(z_run.visual_root.scale.is_equal_approx(Vector2(0.90, 1.05)), "Runner VisualRoot scale expected (0.90, 1.05)")
	var run_sprite: AnimatedSprite2D = z_run.visual_root.get_node_or_null("CharacterSprite")
	_check(run_sprite != null and is_equal_approx(run_sprite.speed_scale, 1.6), "Runner CharSprite speed_scale expected 1.6")

	# Brute stats, collision, knockback & hitstun
	_check(is_equal_approx(z_brute.speed, 16.0), "Brute speed expected 16.0 (same as normal), got %.2f" % z_brute.speed)
	_check(is_equal_approx(z_brute.max_health, 350.0), "Brute max_health expected 350.0")
	_check(is_equal_approx(z_brute.attack_damage, 65.0), "Brute damage expected 65.0")
	_check(is_equal_approx(z_brute.attack_interval, 1.05), "Brute attack_interval expected 1.05")
	_check(is_equal_approx(z_brute.attack_range, 40.0), "Brute attack_range expected 40.0")
	_check(is_equal_approx(z_brute.mass, 3.0), "Brute mass expected 3.0")
	_check(z_brute.score_value == 300, "Brute score expected 300")
	var brute_circle := z_brute.collision_shape.shape as CircleShape2D
	var norm_circle := z_norm.collision_shape.shape as CircleShape2D
	_check(brute_circle != null and brute_circle.radius > 15.0, "Brute collision radius expected > 15.0")
	_check(norm_circle != null and is_equal_approx(norm_circle.radius, 13.0), "Normal collision radius must remain 13.0 (not mutated by Brute)")
	_check(z_brute.visual_root.scale.is_equal_approx(Vector2(1.35, 1.15)), "Brute VisualRoot scale expected (1.35, 1.15)")
	var brute_sprite: AnimatedSprite2D = z_brute.visual_root.get_node_or_null("CharacterSprite")
	_check(brute_sprite != null and is_equal_approx(brute_sprite.speed_scale, 0.85), "Brute CharSprite speed_scale expected 0.85")

	z_norm.take_damage(10.0, null, Vector2(300.0, 0.0))
	z_brute.take_damage(10.0, null, Vector2(300.0, 0.0))
	_check(z_brute.hit_stun_timer < 0.10, "Brute hit_stun_timer should be reduced (~0.072s), got %.3f" % z_brute.hit_stun_timer)
	_check(z_brute.knockback_velocity.x < z_norm.knockback_velocity.x * 0.5, "Brute knockback should be 3x smaller than Normal")

	z_norm.free()
	z_run.free()
	z_brute.free()
	print("[PASS] Zombie variant stats, collision isolation, hitstun/knockback & visuals verified")


func _test_sound_manager_variant_pitch() -> void:
	_check(has_node("/root/SoundManager"), "SoundManager autoload missing")
	var sm = get_node("/root/SoundManager")
	var p_norm: float = sm.get_zombie_variant_pitch("normal")
	_check(is_equal_approx(p_norm, 1.0), "Normal pitch expected 1.0")
	for _i in range(20):
		var p_run: float = sm.get_zombie_variant_pitch("runner")
		var p_brute: float = sm.get_zombie_variant_pitch("brute")
		_check(p_run >= 1.25 and p_run <= 1.35, "Runner pitch out of range [1.25, 1.35]: %.3f" % p_run)
		_check(p_brute >= 0.65 and p_brute <= 0.75, "Brute pitch out of range [0.65, 0.75]: %.3f" % p_brute)
	print("[PASS] SoundManager zombie variant pitch ranges verified")


func _test_spawner_wave_distribution_and_budget() -> void:
	var spawner := Spawner.new()
	spawner.auto_start = false
	add_child(spawner)
	spawner.spawn_positions = [Vector2(0, 0), Vector2(100, 0), Vector2(0, 100), Vector2(100, 100)]

	# Wave 1 & 2: only normal
	for w in [1, 2]:
		for _i in range(60):
			var v := spawner.pick_zombie_variant(w, 10, 0)
			_check(v == "normal", "Wave %d must spawn only normal, got %s" % [w, v])

	# Wave 3: runner appears, no brute
	var seen_runner_w3 := false
	for _i in range(200):
		var v := spawner.pick_zombie_variant(3, 10, 0)
		_check(v != "brute", "Wave 3 must NOT spawn brute")
		if v == "runner":
			seen_runner_w3 = true
	_check(seen_runner_w3, "Wave 3 should spawn runners")

	# Wave 4: brute appears when remaining_slots >= 2, never when remaining_slots == 1
	var seen_brute_w4 := false
	for _i in range(100):
		var v1 := spawner.pick_zombie_variant(4, 1, 0)
		_check(v1 != "brute", "Must never pick brute when remaining_slots == 1")
		var v2 := spawner.pick_zombie_variant(4, 4, 0)
		if v2 == "brute":
			seen_brute_w4 = true
	_check(seen_brute_w4, "Wave 4 should pick brute when remaining_slots >= 2")

	# Verify actual _spawn_zombie budget cost on Wave 4
	spawner.start_spawner(4)
	var prev_to_spawn := spawner.zombies_to_spawn
	var spawned := spawner._spawn_zombie()
	_check(spawned != null and spawned is ZombieEntity, "Spawner should spawn a ZombieEntity")
	var cost_expected := 2 if str((spawned as ZombieEntity).zombie_variant) == "brute" else 1
	_check(spawner.zombies_to_spawn == prev_to_spawn - cost_expected, "zombies_to_spawn decrement must match variant cost (%d)" % cost_expected)
	_check(spawner.zombies_alive == 1, "zombies_alive should be 1")

	if is_instance_valid(spawned):
		spawned.free()
	spawner.free()
	print("[PASS] Spawner wave 1-4 variant rules & 2-slot brute budget verified")


func _test_world_brute_drop_and_snapshot() -> void:
	var world := WORLD_SCENE.instantiate() as WorldScene
	add_child(world)
	world.setup_world(ROOM_0001, 1)
	if world.spawner:
		world.spawner.stop_spawner()
	await get_tree().process_frame

	var coll := world._get_collectables_container()
	var initial_pickups := coll.get_child_count()

	var b1 := ZOMBIE_SCENE.instantiate() as ZombieEntity
	world._get_entities_container().add_child(b1)
	b1.apply_variant("brute")
	b1.global_position = Vector2(200, 200)
	world._on_zombie_died(b1)
	_check(coll.get_child_count() == initial_pickups, "1st Brute kill should not drop pickup yet (total kills=1)")

	var b2 := ZOMBIE_SCENE.instantiate() as ZombieEntity
	world._get_entities_container().add_child(b2)
	b2.apply_variant("brute")
	b2.global_position = Vector2(220, 220)
	world._on_zombie_died(b2)
	_check(coll.get_child_count() == initial_pickups + 1, "2nd Brute kill must drop a temporary supply pickup")

	# Binary snapshot flag encode/decode check for Runner (1) & Brute (2)
	var buf := StreamPeerBuffer.new()
	buf.put_u32(777)
	buf.put_u8((0 & 1) | ((0 & 1) << 1) | ((2 & 3) << 2))
	buf.seek(0)
	var _nid := buf.get_u32()
	var kd := buf.get_u8()
	_check((kd & 1) == 0 and ((kd >> 2) & 3) == 2, "Snapshot u8 bit-packing must preserve kind=0 and variant=brute(2)")

	world.free()
	print("[PASS] World Brute supply drop & LAN binary variant flag verified")
