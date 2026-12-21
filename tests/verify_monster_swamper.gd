extends Node

var _failures: int = 0


func _assert(cond: bool, msg: String) -> void:
	if not cond:
		_failures += 1
		printerr("FAIL: " + msg)


func _ready() -> void:
	_test_swamper_stats()
	_test_wave_pool_gating()
	_test_spawn_monster()
	_test_ambush_fire_and_grab()
	if _failures == 0:
		print("PASS: verify_monster_swamper")
	else:
		printerr("FAILED verify_monster_swamper with %d errors" % _failures)
	get_tree().quit(0 if _failures == 0 else 1)


func _test_swamper_stats() -> void:
	var scene := preload("res://entities/swamper.tscn")
	var s := scene.instantiate() as SwamperEntity
	_assert(s != null, "swamper scene should instantiate SwamperEntity")
	if s == null:
		return
	add_child(s)
	_assert(s.monster_id == "swamper", "monster_id should be 'swamper'")
	_assert(s.is_in_group("swampers"), "swamper should be in group 'swampers'")
	var diff7 := MissionTypes.difficulty_by_index(6)
	s.apply_difficulty(diff7)
	_assert(s.max_health > 150.0, "swamper max_health should scale with difficulty 7 (got %f)" % s.max_health)
	_assert(s.speed > 24.0, "swamper speed should scale with difficulty 7 (got %f)" % s.speed)
	s.queue_free()


func _test_wave_pool_gating() -> void:
	var world := MissionWorld.new()
	for idx in range(6):
		var saw_swamper := false
		for _i in range(200):
			if world.pick_wave_monster_id(idx) == "swamper":
				saw_swamper = true
				break
		_assert(not saw_swamper, "swamper must NOT spawn on difficulty index %d" % idx)

	var saw_on_7 := false
	for _i in range(200):
		if world.pick_wave_monster_id(6) == "swamper":
			saw_on_7 = true
			break
	_assert(saw_on_7, "swamper MUST be able to spawn on difficulty index 6 (level 7)")
	world.free()


func _test_spawn_monster() -> void:
	var world := MissionWorld.new()
	world.entities = Node2D.new()
	world.add_child(world.entities)
	world.difficulty_index = 6
	var spawned := world.spawn_monster(Vector2(200.0, 200.0), "swamper")
	_assert(spawned is SwamperEntity, "spawn_monster('swamper') should return SwamperEntity")
	world.free()


func _test_ambush_fire_and_grab() -> void:
	var container := Node2D.new()
	add_child(container)

	var player := Node2D.new()
	player.position = Vector2(120.0, 0.0)
	player.add_to_group("players")
	container.add_child(player)

	var scene := preload("res://entities/swamper.tscn")
	var s := scene.instantiate() as SwamperEntity
	container.add_child(s)
	s.position = Vector2.ZERO
	s.current_target = player
	s.set_submerged(true)

	var emerged_count: Array[int] = [0]
	s.emerged.connect(func(_sw): emerged_count[0] += 1)

	s.tick_ambush(0.05)
	_assert(not s.submerged, "swamper should emerge when player enters ambush_radius")
	_assert(emerged_count[0] == 1, "emerged signal should fire once")

	# Fire damage vulnerability
	var fire_node := Node.new()
	fire_node.name = "NapalmFire"
	fire_node.add_to_group("fire")
	container.add_child(fire_node)
	var hp_before := s.health
	var base_dmg := 20.0
	s.take_damage(base_dmg, fire_node)
	var expected_hp := hp_before - base_dmg * SwamperEntity.FIRE_DAMAGE_MULT
	_assert(is_equal_approx(s.health, expected_hp), "swamper should take 1.75x fire damage (got %f, expected %f)" % [s.health, expected_hp])

	# Grab mechanic
	var grabbed: Array = []
	s.grabbed_target.connect(func(_sw, tgt): grabbed.append(tgt))
	s.apply_grab(player)
	_assert(s.grabs_landed == 1, "grabs_landed should be 1 (got %d)" % s.grabs_landed)
	_assert(grabbed.size() == 1 and grabbed[0] == player, "grabbed_target should emit player")

	container.queue_free()
