extends Node2D

var damaged_amount: float = 0.0
var died_triggered: bool = false

func _on_creature_damaged(amount: float, _attacker: Node) -> void:
	damaged_amount = amount

func _on_creature_died(_c: Node) -> void:
	died_triggered = true

func _ready() -> void:
	print("--- VERIFYING PHASE 3: ENTITIES (CREATURE, PLAYER, ZOMBIE) ---")

	# 1. Test CreatureBase
	var creature_scene = load("res://entities/creature_base.tscn")
	assert(creature_scene != null, "Failed to load creature_base.tscn")
	print("[PASS] creature_base.tscn loaded")

	var creature = creature_scene.instantiate()
	assert(creature != null, "Failed to instantiate CreatureBase")
	assert(creature.health == 100.0, "Creature default health should be 100.0")
	assert(creature.max_health == 100.0, "Creature default max_health should be 100.0")
	assert(creature.speed > 0.0, "Creature speed should be > 0")

	# Test damage and signals
	creature.damaged.connect(_on_creature_damaged)
	creature.take_damage(30.0)
	assert(creature.health == 70.0, "Creature health after 30 damage should be 70.0")
	assert(damaged_amount == 30.0, "Damaged signal should deliver correct amount")

	# Test knockback application
	creature.apply_knockback(Vector2(200.0, 0.0))
	assert(creature.knockback_velocity == Vector2(200.0, 0.0), "Knockback should be applied")

	# Test death
	creature.died.connect(_on_creature_died)
	creature.take_damage(100.0)
	assert(creature.is_dead == true, "Creature should be dead after fatal damage")
	assert(creature.health == 0.0, "Dead creature health should be 0")
	assert(died_triggered == true, "Died signal should be emitted")
	creature.free()
	print("[PASS] CreatureBase logic, health, knockback, and death verified")

	# 2. Test PlayerEntity
	var player_scene = load("res://entities/player.tscn")
	assert(player_scene != null, "Failed to load player.tscn")
	print("[PASS] player.tscn loaded")

	var player1 = player_scene.instantiate()
	player1.player_index = 1
	add_child(player1)
	assert(player1.is_in_group("players"), "PlayerEntity should be in 'players' group")
	assert(player1.player_index == 1, "Player 1 index mismatch")

	# Check P2 instance
	var player2 = player_scene.instantiate()
	player2.player_index = 2
	add_child(player2)
	assert(player2.player_index == 2, "Player 2 index mismatch")

	# Test player facing rotation
	player1.facing_direction = Vector2(0.0, -1.0)
	assert(player1.facing_direction.is_equal_approx(Vector2.UP), "Player facing direction should update")
	print("[PASS] PlayerEntity P1/P2 instances, group, and facing verified")

	# 3. Test ZombieEntity
	var zombie_scene = load("res://entities/zombie.tscn")
	assert(zombie_scene != null, "Failed to load zombie.tscn")
	print("[PASS] zombie.tscn loaded")

	var zombie = zombie_scene.instantiate()
	add_child(zombie)
	assert(zombie.is_in_group("enemies"), "Zombie should be in 'enemies' group")
	assert(zombie.is_in_group("zombies"), "Zombie should be in 'zombies' group")
	assert(zombie.get_node_or_null("NavigationAgent2D") != null, "Zombie must have NavigationAgent2D")

	# Set positions: place zombie next to player1 to test target detection and attack
	player1.global_position = Vector2(100, 100)
	player2.global_position = Vector2(500, 500)
	zombie.global_position = Vector2(115, 100) # within attack_range (30)

	# Trigger target search
	zombie._find_nearest_target()
	assert(zombie.current_target == player1, "Zombie should acquire nearest player (player1)")

	# Test attack
	var initial_p1_health = player1.health
	zombie.perform_attack(player1)
	assert(player1.health < initial_p1_health, "Player1 should take damage from zombie attack")
	assert(player1.health == initial_p1_health - zombie.attack_damage, "Player1 health reduction should match zombie attack damage")
	print("[PASS] Zombie targeting, navigation agent, and melee attack verified")

	# Cleanup
	player1.free()
	player2.free()
	zombie.free()

	print("--- ALL PHASE 3 VERIFICATIONS PASSED ---")
	get_tree().quit(0)
