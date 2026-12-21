extends Node2D

const ZOMBIE_SCENE := preload("res://entities/zombie.tscn")
const MISSION_WORLD_SCENE := preload("res://world/missions/mission_world.tscn")

var _failed: bool = false


func _ready() -> void:
	call_deferred("_run")


func _assert(cond: bool, msg: String) -> void:
	if not cond:
		push_error("VERIFY_ZOMBIE_SCALING FAIL: " + msg)
		print("VERIFY_ZOMBIE_SCALING FAIL: " + msg)
		_failed = true


func _assert_approx(actual: float, expected: float, msg: String, eps: float = 0.05) -> void:
	_assert(absf(actual - expected) <= eps, "%s (got %.3f, expected %.3f)" % [msg, actual, expected])


func _run() -> void:
	# 1. Difficulty table has 10 levels with §4.2 hp_mult/speed_mult and damage_mult.
	_assert(MissionTypes.DIFFICULTIES.size() == 10, "DIFFICULTIES should have 10 entries")
	var expected_mults: Array[float] = [1.0, 1.0, 1.15, 1.15, 1.3, 1.3, 1.5, 1.5, 1.75, 1.75]
	for i in range(MissionTypes.DIFFICULTIES.size()):
		var d: Dictionary = MissionTypes.DIFFICULTIES[i]
		_assert(d.has("hp_mult"), "diff[%d] missing hp_mult" % i)
		_assert(d.has("speed_mult"), "diff[%d] missing speed_mult" % i)
		_assert(d.has("damage_mult"), "diff[%d] missing damage_mult" % i)
		_assert_approx(float(d.get("hp_mult", -1.0)), expected_mults[i], "diff[%d].hp_mult" % i, 0.001)
		_assert_approx(float(d.get("speed_mult", -1.0)), expected_mults[i], "diff[%d].speed_mult" % i, 0.001)

	# 2. Standalone ZombieEntity base speeds (+35% over 16.0 => 21.6, runner x1.8 => 38.88).
	var z_norm := ZOMBIE_SCENE.instantiate() as ZombieEntity
	add_child(z_norm)
	z_norm.apply_variant("normal")
	_assert_approx(z_norm.speed, 21.6, "standalone normal speed")
	z_norm.queue_free()

	var z_run := ZOMBIE_SCENE.instantiate() as ZombieEntity
	add_child(z_run)
	z_run.apply_variant("runner")
	_assert_approx(z_run.speed, 38.88, "standalone runner speed")
	z_run.queue_free()

	var z_brute := ZOMBIE_SCENE.instantiate() as ZombieEntity
	add_child(z_brute)
	z_brute.apply_variant("brute")
	_assert_approx(z_brute.speed, 21.6, "standalone brute speed")
	z_brute.queue_free()

	# 3. MissionWorld.spawn_zombie() applies difficulty scaling at index 0, 4, and 9.
	var mw := MISSION_WORLD_SCENE.instantiate() as MissionWorld
	add_child(mw)
	await get_tree().process_frame

	for idx in [0, 4, 9]:
		mw.difficulty_index = idx
		var diff := MissionTypes.difficulty_by_index(idx)
		var hp_m := float(diff.get("hp_mult", 1.0))
		var spd_m := float(diff.get("speed_mult", 1.0))
		var dmg_m := float(diff.get("damage_mult", 1.0))

		var zn := mw.spawn_zombie(Vector2(500.0, 500.0), "normal")
		_assert(zn != null, "spawn normal at diff %d" % idx)
		if zn != null:
			_assert_approx(zn.speed, 21.6 * spd_m, "diff %d normal speed" % idx)
			_assert_approx(zn.max_health, 100.0 * hp_m, "diff %d normal max_health" % idx)
			_assert_approx(zn.health, 100.0 * hp_m, "diff %d normal health" % idx)
			_assert_approx(zn.attack_damage, 50.0 * dmg_m, "diff %d normal attack_damage" % idx)
			zn.queue_free()

		var zr := mw.spawn_zombie(Vector2(550.0, 500.0), "runner")
		_assert(zr != null, "spawn runner at diff %d" % idx)
		if zr != null:
			_assert_approx(zr.speed, 38.88 * spd_m, "diff %d runner speed" % idx)
			_assert_approx(zr.max_health, 60.0 * hp_m, "diff %d runner max_health" % idx)
			_assert_approx(zr.health, 60.0 * hp_m, "diff %d runner health" % idx)
			_assert_approx(zr.attack_damage, 30.0 * dmg_m, "diff %d runner attack_damage" % idx)
			zr.queue_free()

	mw.queue_free()

	if _failed:
		get_tree().quit(1)
	else:
		print("VERIFY_ZOMBIE_SCALING: OK")
		get_tree().quit(0)
