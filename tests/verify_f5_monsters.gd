extends Node2D

const MONSTER_SCENES: Dictionary = {
	"zombie": "res://entities/zombie.tscn",
	"devil": "res://entities/devil.tscn",
	"runner": "res://entities/runner.tscn",
	"screamer": "res://entities/screamer.tscn",
	"spitter": "res://entities/spitter.tscn",
	"swamper": "res://entities/swamper.tscn",
	"bomber": "res://entities/bomber.tscn",
	"tank": "res://entities/tank.tscn",
	"queen": "res://entities/queen.tscn",
}


func _assert_true(cond: bool, msg: String) -> bool:
	if not cond:
		push_error("F5 FAIL: " + msg)
		return false
	return true


func _ready() -> void:
	var ok: bool = true

	var instances: Dictionary = {}
	for id in MONSTER_SCENES.keys():
		var scene: PackedScene = load(MONSTER_SCENES[id]) as PackedScene
		ok = _assert_true(scene != null, "scene loads: " + id) and ok
		if scene == null:
			continue
		var node: Node = scene.instantiate()
		add_child(node)
		ok = _assert_true(node is CreatureBase, id + " inherits CreatureBase") and ok
		instances[id] = node

	# Armor & weakspot checks (§25)
	var zombie: CreatureBase = instances.get("zombie") as CreatureBase
	if zombie:
		ok = _assert_true(zombie.get_effective_armor(DamageSystem.ZONE_BODY) == 0, "zombie body armor == 0") and ok
		ok = _assert_true(zombie.get_effective_armor(DamageSystem.ZONE_HEAD) == 1, "zombie helmet head armor == 1") and ok

	var devil: CreatureBase = instances.get("devil") as CreatureBase
	if devil:
		ok = _assert_true(devil.get_effective_armor(DamageSystem.ZONE_BODY) == 0, "devil body armor == 0") and ok

	var runner: CreatureBase = instances.get("runner") as CreatureBase
	if runner:
		ok = _assert_true(runner.get_effective_armor(DamageSystem.ZONE_BODY) == 0, "runner body armor == 0") and ok

	var screamer: CreatureBase = instances.get("screamer") as CreatureBase
	if screamer:
		ok = _assert_true(screamer.get_effective_armor(DamageSystem.ZONE_BODY) == 0, "screamer body armor == 0") and ok

	var spitter: CreatureBase = instances.get("spitter") as CreatureBase
	if spitter:
		ok = _assert_true(spitter.get_effective_armor(DamageSystem.ZONE_BODY) == 1, "spitter body armor == 1") and ok

	var swamper: CreatureBase = instances.get("swamper") as CreatureBase
	if swamper:
		swamper.facing_direction = Vector2.RIGHT
		ok = _assert_true(swamper.get_effective_armor(DamageSystem.ZONE_BODY, Vector2.LEFT) == 0, "swamper front armor == 0") and ok
		ok = _assert_true(swamper.get_effective_armor(DamageSystem.ZONE_BACK) == 3, "swamper back armor == 3") and ok
		var back_res: Dictionary = swamper.take_damage_info({
			"amount": 50.0,
			"penetration": 1,
			"hit_direction": Vector2.RIGHT,
		})
		ok = _assert_true(bool(back_res.get("ricochet", false)), "swamper rear hit pen 1 ricochets off armor 3") and ok

	var tank: CreatureBase = instances.get("tank") as CreatureBase
	if tank:
		tank.facing_direction = Vector2.RIGHT
		ok = _assert_true(tank.get_effective_armor(DamageSystem.ZONE_BODY) == 3, "tank front armor == 3") and ok
		ok = _assert_true(tank.get_effective_armor(DamageSystem.ZONE_HEAD) == 1, "tank head armor == 1") and ok
		ok = _assert_true(tank.get_effective_armor(DamageSystem.ZONE_BACK) == 1, "tank back armor == 1") and ok
		var tank_front_res: Dictionary = tank.take_damage_info({
			"amount": 100.0,
			"penetration": 1,
			"hit_direction": Vector2.LEFT,
		})
		ok = _assert_true(bool(tank_front_res.get("ricochet", false)), "tank front ricochets pen 1") and ok

	var bomber: BomberEntity = instances.get("bomber") as BomberEntity
	if bomber:
		ok = _assert_true(bomber.get_effective_armor(DamageSystem.ZONE_BODY) == 2, "bomber body armor == 2") and ok
		ok = _assert_true(bomber.get_effective_armor(DamageSystem.ZONE_BLISTER) == 0, "bomber barrel blister armor == 0") and ok
		bomber.take_damage_info({
			"amount": 10.0,
			"penetration": 0,
			"hit_zone": DamageSystem.ZONE_BLISTER,
		})
		ok = _assert_true(bomber.has_detonated, "bomber blister hit detonates barrel") and ok

	var queen: QueenEntity = instances.get("queen") as QueenEntity
	if queen:
		ok = _assert_true(queen.get_effective_armor(DamageSystem.ZONE_BODY) == 4, "queen shell armor == 4") and ok
		ok = _assert_true(queen.get_effective_armor(DamageSystem.ZONE_BLISTER) == 0, "queen blister armor == 0") and ok
		var start_hp: float = queen.health
		for i in range(6):
			queen.take_damage_info({
				"amount": 1.0,
				"penetration": 0,
				"hit_zone": DamageSystem.ZONE_BLISTER,
			})
		ok = _assert_true(queen.shell_opened, "queen shell opens after 6 blister hits") and ok
		ok = _assert_true(queen.get_effective_armor(DamageSystem.ZONE_BODY) == 0, "queen body armor == 0 after shell cracked") and ok
		ok = _assert_true(queen.health < start_hp * 0.4, "queen lost ~72% HP from 6 blisters") and ok

	# Emerge lifecycle check (non-air spawning)
	if zombie:
		var emerged_count: Array[int] = [0]
		zombie.emerged_from_cover.connect(func(_c: CreatureBase, _s: String) -> void:
			emerged_count[0] += 1
		)
		zombie.start_emerge("ground", 0.2)
		ok = _assert_true(zombie.is_emerging, "zombie starts emerging") and ok
		zombie._physics_process(0.1)
		ok = _assert_true(zombie.is_emerging, "zombie still emerging at 0.1s") and ok
		zombie._physics_process(0.15)
		ok = _assert_true(not zombie.is_emerging, "zombie finished emerging at 0.25s") and ok
		ok = _assert_true(emerged_count[0] == 1, "emerged_from_cover emitted once") and ok

	if ok:
		print("ALL F5 MONSTERS CHECKS PASSED")
		get_tree().quit(0)
	else:
		push_error("F5 MONSTERS CHECKS FAILED")
		get_tree().quit(1)
