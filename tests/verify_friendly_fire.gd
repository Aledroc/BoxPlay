extends Node2D

const PLAYER_SCENE := preload("res://entities/player.tscn")
const BULLET_SCENE := preload("res://weapons/bullet.tscn")
const ExplosionHelper := preload("res://weapons/explosion_helper.gd")

var _failed: bool = false


func _assert(cond: bool, msg: String) -> void:
	if not cond:
		push_error("ASSERT FAILED: %s" % msg)
		_failed = true


func _ready() -> void:
	await get_tree().process_frame

	var p1 := PLAYER_SCENE.instantiate() as PlayerEntity
	p1.player_index = 1
	p1.global_position = Vector2(100, 100)
	add_child(p1)

	var p2 := PLAYER_SCENE.instantiate() as PlayerEntity
	p2.player_index = 2
	p2.global_position = Vector2(140, 100)
	add_child(p2)

	await get_tree().physics_frame

	# 1. Bullet from P1 damages P2 with full damage and metadata, ignores P1.
	var hp_p1_before := p1.health
	var hp_p2_before := p2.health
	var bullet := BULLET_SCENE.instantiate() as BulletProjectile
	bullet.source_owner = p1
	bullet.damage = 20.0
	bullet.global_position = Vector2(100, 100)
	bullet.direction = Vector2.RIGHT
	add_child(bullet)
	bullet._on_body_entered(p1)
	_assert(is_equal_approx(p1.health, hp_p1_before), "Bullet should ignore its own source_owner")
	bullet._on_body_entered(p2)
	_assert(is_equal_approx(p2.health, hp_p2_before - 20.0), "Bullet should deal full friendly fire damage to P2")
	_assert(p2.last_attacker == p1, "P2 last_attacker should be P1 after bullet hit")
	_assert(p2.last_damage_type == "bullet", "P2 last_damage_type should be 'bullet'")

	# 2. Explosion from P1 damages P2 with source_type == 'explosion'.
	var hp_before_exp := p2.health
	ExplosionHelper.detonate(self, Vector2(140, 100), 30.0, 80.0, p1, 0, 0, false)
	_assert(p2.health < hp_before_exp, "Explosion should damage friendly P2")
	_assert(p2.last_attacker == p1, "P2 last_attacker should be P1 after explosion")
	_assert(p2.last_damage_type == "explosion", "P2 last_damage_type should be 'explosion'")

	# 3. Lobby invulnerability blocks damage.
	var hp_lobby := p2.health
	p2.lobby_invulnerable = true
	p2.take_damage(50.0, p1, Vector2.ZERO, "bullet")
	_assert(is_equal_approx(p2.health, hp_lobby), "lobby_invulnerable must block damage")
	p2.lobby_invulnerable = false

	# 4. Spawn invulnerability (3s) blocks damage until expired.
	p2.grant_spawn_invulnerability(0.1)
	p2.take_damage(50.0, p1, Vector2.ZERO, "bullet")
	_assert(is_equal_approx(p2.health, hp_lobby), "spawn_invulnerability must block damage")
	p2.spawn_invulnerability_timer = 0.0
	p2.take_damage(10.0, p1, Vector2.ZERO, "bullet")
	_assert(is_equal_approx(p2.health, hp_lobby - 10.0), "Damage must apply once spawn invulnerability expires")

	if _failed:
		print("FRIENDLY FIRE TESTS FAILED")
		get_tree().quit(1)
	else:
		print("ALL FRIENDLY FIRE TESTS PASSED")
		get_tree().quit(0)
