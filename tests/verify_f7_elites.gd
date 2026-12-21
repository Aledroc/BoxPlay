extends Node2D

const ZOMBIE_SCENE: PackedScene = preload("res://entities/zombie.tscn")
const TANK_SCENE: PackedScene = preload("res://entities/tank.tscn")

var _failures: int = 0
var _dropped_count: int = 0
var _last_drop_type: String = ""
var _last_drop_pos: Vector2 = Vector2.ZERO


func _ready() -> void:
	call_deferred("_run_checks")


func _check(cond: bool, msg: String) -> void:
	if not cond:
		_failures += 1
		push_error("FAIL: " + msg)
	else:
		print("PASS: " + msg)


func _on_elite_sample_dropped(_creature: CreatureBase, drop_pos: Vector2, trophy_type: String) -> void:
	_dropped_count += 1
	_last_drop_type = trophy_type
	_last_drop_pos = drop_pos


func _run_checks() -> void:
	# 1. Spawner.should_spawn_elite thresholds
	var spawner := Spawner.new()
	add_child(spawner)
	_check(not spawner.should_spawn_elite(1, 0.0), "level 1 never elite")
	_check(not spawner.should_spawn_elite(5, 0.0), "level 5 never elite")
	_check(spawner.should_spawn_elite(6, 0.05), "level 6 roll 0.05 is elite")
	_check(not spawner.should_spawn_elite(6, 0.10), "level 6 roll 0.10 is not elite")
	_check(spawner.should_spawn_elite(10, 0.09), "level 10 roll 0.09 is elite")
	spawner.queue_free()

	# 2. ZombieEntity.apply_elite() stats, glow, idempotency
	var z := ZOMBIE_SCENE.instantiate() as ZombieEntity
	add_child(z)
	var base_hp: float = z.max_health
	var base_armor: int = z.armor_class
	var base_head: int = z.head_armor_class
	z.apply_elite()
	_check(z.is_elite, "zombie is_elite true")
	_check(z.is_in_group("elites"), "zombie in elites group")
	_check(is_equal_approx(z.max_health, base_hp * 1.5), "zombie max_health * 1.5")
	_check(is_equal_approx(z.health, z.max_health), "zombie health == max_health")
	_check(z.armor_class == mini(DamageSystem.ARMOR_FORTIFIED, base_armor + 1), "zombie armor_class +1")
	if base_head >= 0:
		_check(z.head_armor_class == mini(DamageSystem.ARMOR_FORTIFIED, base_head + 1), "zombie head_armor_class +1")
	var glow_host: Node = z.visual_root if z.visual_root != null else z
	_check(glow_host.get_node_or_null("EliteGlow") != null, "zombie EliteGlow node exists")

	var hp_after_first: float = z.max_health
	var armor_after_first: int = z.armor_class
	z.apply_elite()
	_check(is_equal_approx(z.max_health, hp_after_first), "apply_elite idempotent HP")
	_check(z.armor_class == armor_after_first, "apply_elite idempotent armor")

	# 3. TankEntity armor cap at ARMOR_FORTIFIED (4)
	var t := TANK_SCENE.instantiate() as TankEntity
	add_child(t)
	t.apply_elite()
	_check(t.armor_class <= DamageSystem.ARMOR_FORTIFIED, "tank armor_class capped at ARMOR_FORTIFIED")
	t.queue_free()

	# 4. Non-elite zombie death does NOT drop TrophyPickup
	var z_normal := ZOMBIE_SCENE.instantiate() as ZombieEntity
	z_normal.global_position = Vector2(120, 80)
	add_child(z_normal)
	var before_normal: int = get_tree().get_nodes_in_group("trophies").size()
	z_normal.die()
	var after_normal: int = get_tree().get_nodes_in_group("trophies").size()
	_check(after_normal == before_normal, "non-elite death drops no trophy")

	# 5. Elite zombie death emits signal and spawns dogtag TrophyPickup
	z.global_position = Vector2(240, 160)
	z.elite_sample_dropped.connect(_on_elite_sample_dropped)
	var before_elite: int = get_tree().get_nodes_in_group("trophies").size()
	z.die()
	var after_elite: int = get_tree().get_nodes_in_group("trophies").size()
	_check(_dropped_count == 1, "elite_sample_dropped emitted once")
	_check(_last_drop_type == "dogtag", "elite drops dogtag")
	_check(_last_drop_pos.distance_to(Vector2(240, 160)) < 1.0, "elite drop pos matches")
	_check(after_elite == before_elite + 1, "TrophyPickup spawned in scene tree")

	var found_dogtag: bool = false
	for node in get_tree().get_nodes_in_group("trophies"):
		if node is TrophyPickup and (node as TrophyPickup).trophy_type == "dogtag":
			found_dogtag = true
			break
	_check(found_dogtag, "spawned trophy is dogtag TrophyPickup")

	if _failures == 0:
		print("ALL F7 ELITES CHECKS PASSED")
		get_tree().quit(0)
	else:
		push_error("F7 ELITES CHECKS FAILED: %d" % _failures)
		get_tree().quit(1)
