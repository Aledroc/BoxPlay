extends Node

const MISSION_WORLD_SCENE: PackedScene = preload("res://world/missions/mission_world.tscn")

var _failures: int = 0


func _ready() -> void:
	var world := MISSION_WORLD_SCENE.instantiate() as MissionWorld
	world.mission_seed = 4242
	world.difficulty_index = 2
	add_child(world)
	await get_tree().process_frame
	await get_tree().physics_frame

	_check(world.hazards != null, "MissionWorld.hazards must exist")
	if world.hazards == null:
		_finish()
		return

	var hz: MissionHazards = world.hazards
	_check(hz.quicksands.size() > 0, "Expected >0 quicksand zones, got %d" % hz.quicksands.size())
	_check(hz.punji_traps.size() > 0, "Expected >0 punji traps, got %d" % hz.punji_traps.size())
	_check(hz.tripwires.size() > 0, "Expected >0 tripwires, got %d" % hz.tripwires.size())

	for qs in hz.quicksands:
		_check((qs["pos"] as Vector2).distance_to(world.landing_pos) >= 250.0, "Quicksand too close to landing_pos")
	for pj in hz.punji_traps:
		_check((pj["pos"] as Vector2).distance_to(world.landing_pos) >= 250.0, "Punji trap too close to landing_pos")
	for tw in hz.tripwires:
		_check((tw["mid"] as Vector2).distance_to(world.landing_pos) >= 250.0, "Tripwire too close to landing_pos")

	var players := world.get_alive_players()
	_check(players.size() > 0, "Expected at least 1 alive player")
	if players.is_empty():
		_finish()
		return

	var player: PlayerEntity = players[0]
	# Production already grants a three-second spawn shield; this test
	# executes its hazards immediately, so explicitly verify the shield
	# and then model the post-spawn state before testing actual damage.
	_check(player.is_invulnerable(),"new mission preserves spawn protection")
	var protected_hp:=player.health
	player.take_damage(5.)
	_check(is_equal_approx(player.health,protected_hp),"spawn protection blocks damage")
	player.spawn_invulnerability_timer=0.
	var zombie := world.spawn_zombie(Vector2(2000.0, 2000.0), "normal") as ZombieEntity
	_check(zombie != null, "Failed to spawn test zombie")
	if zombie == null:
		_finish()
		return

	# Disable physics auto-ticking on hazards while we run deterministic assertions
	hz.set_physics_process(false)

	# Clear generated hazards so tests only interact with our explicit ones
	hz.quicksands.clear()
	hz.punji_traps.clear()
	hz.tripwires.clear()
	hz._quicksand_still_timers.clear()
	hz._slowed_creatures.clear()

	# --- 1. Quicksand test (player + zombie) ---
	var qs_pos := Vector2(1200.0, 1200.0)
	hz.add_quicksand(qs_pos, 90.0)
	player.global_position = qs_pos
	player.velocity = Vector2.ZERO
	zombie.global_position = qs_pos + Vector2(10.0, 0.0)
	zombie.velocity = Vector2.ZERO

	var p_hp0 := player.health
	var z_hp0 := zombie.health
	for i in 7:
		hz.step_hazards(0.5)

	_check(is_equal_approx(player.hazard_speed_mult, 0.4), "Player quicksand slow expected 0.4, got %f" % player.hazard_speed_mult)
	_check(is_equal_approx(zombie.hazard_speed_mult, 0.4), "Zombie quicksand slow expected 0.4, got %f" % zombie.hazard_speed_mult)
	_check(player.health < p_hp0, "Player should take quicksand damage after standing still >3s")
	_check(is_equal_approx(zombie.health, z_hp0), "Zombie should not take quicksand damage")

	# Leave quicksand -> speed restored
	player.global_position = qs_pos + Vector2(300.0, 0.0)
	zombie.global_position = qs_pos + Vector2(320.0, 0.0)
	hz.step_hazards(0.1)
	_check(is_equal_approx(player.hazard_speed_mult, 1.0), "Player speed should reset outside quicksand")
	_check(is_equal_approx(zombie.hazard_speed_mult, 1.0), "Zombie speed should reset outside quicksand")

	# --- 2. Punji trap test (reveal + player + zombie) ---
	var pj_pos := Vector2(1800.0, 1800.0)
	var pj := hz.add_punji_trap(pj_pos, 26.0)
	player.global_position = pj_pos + Vector2(200.0, 0.0)
	zombie.global_position = pj_pos + Vector2(400.0, 0.0)
	hz.step_hazards(0.05)
	_check(not bool(pj["revealed"]), "Punji trap should stay hidden beyond 120px")

	player.global_position = pj_pos + Vector2(90.0, 0.0)
	hz.step_hazards(0.05)
	_check(bool(pj["revealed"]), "Punji trap should be revealed within 120px")

	# Trigger with player
	p_hp0 = player.health
	player.stun_timer = 0.0
	player.global_position = pj_pos
	hz.step_hazards(0.05)
	_check(bool(pj["triggered"]), "Punji trap should trigger when player steps on it")
	_check(player.health < p_hp0, "Player should take punji trap damage")
	_check(player.is_stunned() and player.stun_timer >= 0.9, "Player should be stunned ~1s by punji trap")

	# Trigger second punji trap with zombie
	var pj2_pos := Vector2(2000.0, 1800.0)
	var pj2 := hz.add_punji_trap(pj2_pos, 26.0)
	player.global_position = pj2_pos + Vector2(500.0, 0.0)
	z_hp0 = zombie.health
	zombie.stun_timer = 0.0
	zombie.global_position = pj2_pos
	hz.step_hazards(0.05)
	_check(bool(pj2["triggered"]), "Punji trap should trigger when zombie steps on it")
	_check(zombie.health < z_hp0, "Zombie should take punji trap damage")
	_check(zombie.is_stunned() and zombie.stun_timer >= 0.9, "Zombie should be stunned ~1s by punji trap")

	# --- 3. Tripwire mine test (AoE on player + zombie) ---
	# Independent scenario: avoid ending the whole mission before the
	# second actor can be tested after the preceding two damage fixtures.
	player.health=player.max_health
	var tw_a := Vector2(2400.0, 2360.0)
	var tw_b := Vector2(2400.0, 2440.0)
	var tw := hz.add_tripwire(tw_a, tw_b)
	p_hp0 = player.health
	z_hp0 = zombie.health
	player.global_position = Vector2(2400.0, 2400.0)
	zombie.global_position = Vector2(2460.0, 2400.0)
	hz.step_hazards(0.05)
	_check(bool(tw["triggered"]), "Tripwire should trigger on contact")
	_check(player.health < p_hp0, "Player should take tripwire blast damage")
	_check(zombie.health < z_hp0, "Nearby zombie should take tripwire blast damage")

	_finish()


func _check(cond: bool, msg: String) -> void:
	if not cond:
		push_error("FAIL: " + msg)
		print("FAIL: " + msg)
		_failures += 1


func _finish() -> void:
	if _failures == 0:
		print("PASS: verify_hazards")
		get_tree().quit(0)
	else:
		print("FAIL: verify_hazards (%d failures)" % _failures)
		get_tree().quit(1)
