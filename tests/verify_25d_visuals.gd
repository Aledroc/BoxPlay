extends Node2D

func _ready() -> void:
	print("--- VERIFYING 2.5D BOXHEAD VISUALS (PROJECTIONS & SMOOTH ROTATION) ---")

	var player_scene = load("res://entities/player.tscn")
	assert(player_scene != null, "player.tscn should load")

	# =========================================================================
	# 1. Player 1 (Bob)
	# =========================================================================
	var p1 = player_scene.instantiate()
	p1.player_index = 1
	add_child(p1)

	var p1_main = p1.get_node_or_null("VisualRoot/Sprite2D") as Sprite2D
	var p1_top = p1.get_node_or_null("VisualRoot/TopContainer/TopSprite") as Sprite2D
	assert(p1_main != null, "P1 must have VisualRoot/Sprite2D")
	assert(p1_top != null, "P1 must have VisualRoot/TopContainer/TopSprite")

	# Test Facing Down (Vector2.DOWN) -> Front
	p1.facing_direction = Vector2.DOWN
	assert(p1_main.texture == p1.BOB_FRONT, "P1 facing DOWN should use BOB_FRONT")
	assert(p1_main.flip_h == false, "P1 facing DOWN should not flip_h")
	print("[PASS] P1 Facing DOWN (Front) verified")

	# Test Facing Up (Vector2.UP) -> Back
	p1.facing_direction = Vector2.UP
	assert(p1_main.texture == p1.BOB_BACK, "P1 facing UP should use BOB_BACK")
	assert(p1_main.flip_h == false, "P1 facing UP should not flip_h")
	print("[PASS] P1 Facing UP (Back) verified")

	# Test Facing Right (Vector2.RIGHT) -> Side
	p1.facing_direction = Vector2.RIGHT
	assert(p1_main.texture == p1.BOB_SIDE, "P1 facing RIGHT should use BOB_SIDE")
	assert(p1_main.flip_h == false, "P1 facing RIGHT should not flip_h")
	print("[PASS] P1 Facing RIGHT (Side) verified")

	# Test Facing Left (Vector2.LEFT) -> Side flipped
	p1.facing_direction = Vector2.LEFT
	assert(p1_main.texture == p1.BOB_SIDE, "P1 facing LEFT should use BOB_SIDE")
	assert(p1_main.flip_h == true, "P1 facing LEFT should have flip_h = true")
	print("[PASS] P1 Facing LEFT (Side flipped) verified")

	# Test Top Face Rotation
	p1.facing_direction = Vector2.DOWN
	assert(is_zero_approx(p1_top.rotation), "P1 top face rotation when facing DOWN should be approx 0")
	p1.facing_direction = Vector2.RIGHT
	assert(is_equal_approx(p1_top.rotation, -PI * 0.5), "P1 top face rotation when facing RIGHT should be approx -PI/2")
	print("[PASS] P1 2.5D Top face rotation verified")

	p1.queue_free()

	# =========================================================================
	# 2. Player 2 (Bon)
	# =========================================================================
	var p2 = player_scene.instantiate()
	p2.player_index = 2
	add_child(p2)

	var p2_main = p2.get_node_or_null("VisualRoot/Sprite2D") as Sprite2D
	var p2_top = p2.get_node_or_null("VisualRoot/TopContainer/TopSprite") as Sprite2D

	p2.facing_direction = Vector2.DOWN
	assert(p2_main.texture == p2.BON_FRONT, "P2 facing DOWN should use BON_FRONT")
	assert(p2_top.texture == p2.BON_TOP, "P2 top sprite should use BON_TOP")
	print("[PASS] P2 Facing DOWN (Front) verified")

	p2.facing_direction = Vector2.UP
	assert(p2_main.texture == p2.BON_BACK, "P2 facing UP should use BON_BACK")
	print("[PASS] P2 Facing UP (Back) verified")

	p2.facing_direction = Vector2.RIGHT
	assert(p2_main.texture == p2.BON_SIDE, "P2 facing RIGHT should use BON_SIDE")
	assert(p2_main.flip_h == false, "P2 facing RIGHT should not flip_h")
	print("[PASS] P2 Facing RIGHT (Side) verified")

	p2.facing_direction = Vector2.LEFT
	assert(p2_main.texture == p2.BON_SIDE, "P2 facing LEFT should use BON_SIDE")
	assert(p2_main.flip_h == true, "P2 facing LEFT should have flip_h = true")
	print("[PASS] P2 Facing LEFT (Side flipped) verified")

	p2.queue_free()

	# =========================================================================
	# 3. ZombieEntity
	# =========================================================================
	var zombie_scene = load("res://entities/zombie.tscn")
	assert(zombie_scene != null, "zombie.tscn should load")

	var z = zombie_scene.instantiate()
	add_child(z)

	var z_main = z.get_node_or_null("VisualRoot/Sprite2D") as Sprite2D
	var z_top = z.get_node_or_null("VisualRoot/TopContainer/TopSprite") as Sprite2D
	assert(z_main != null, "Zombie must have VisualRoot/Sprite2D")
	assert(z_top != null, "Zombie must have VisualRoot/TopContainer/TopSprite")

	z.facing_direction = Vector2.DOWN
	assert(z_main.texture == z.ZOMBIE_FRONT, "Zombie facing DOWN should use ZOMBIE_FRONT")
	assert(z_top.texture == z.ZOMBIE_TOP, "Zombie top sprite should use ZOMBIE_TOP")
	print("[PASS] Zombie Facing DOWN (Front) verified")

	z.facing_direction = Vector2.UP
	assert(z_main.texture == z.ZOMBIE_BACK, "Zombie facing UP should use ZOMBIE_BACK")
	print("[PASS] Zombie Facing UP (Back) verified")

	z.facing_direction = Vector2.RIGHT
	assert(z_main.texture == z.ZOMBIE_SIDE, "Zombie facing RIGHT should use ZOMBIE_SIDE")
	assert(z_main.flip_h == false, "Zombie facing RIGHT should not flip_h")
	print("[PASS] Zombie Facing RIGHT (Side) verified")

	z.facing_direction = Vector2.LEFT
	assert(z_main.texture == z.ZOMBIE_SIDE, "Zombie facing LEFT should use ZOMBIE_SIDE")
	assert(z_main.flip_h == true, "Zombie facing LEFT should have flip_h = true")
	print("[PASS] Zombie Facing LEFT (Side flipped) verified")

	z.queue_free()

	print("--- ALL 2.5D VISUAL VERIFICATIONS PASSED SUCCESSFULLY ---")
	get_tree().quit(0)
