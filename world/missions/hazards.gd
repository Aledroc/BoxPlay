class_name MissionHazards
extends Node2D

## Environmental hazards for Vietnam operations (Phase B6):
## - Quicksand: slows players and zombies (x0.4); standing still >3s deals DPS to players only.
## - Punji traps: disguised pits revealed within 120px; deals damage + 1s stun.
## - Tripwire mines: wire between stakes; explodes on contact for AoE damage + knockback.

const QUICKSAND_SPEED_MULT: float = 0.4
const QUICKSAND_STILL_DAMAGE_DELAY: float = 3.0
const QUICKSAND_DPS: float = 12.0
const QUICKSAND_STILL_SPEED_THRESHOLD: float = 15.0

const PUNJI_REVEAL_RADIUS: float = 120.0
const PUNJI_TRIGGER_RADIUS: float = 26.0
const PUNJI_DAMAGE: float = 28.0
const PUNJI_STUN_DURATION: float = 1.0

const TRIPWIRE_TRIGGER_DIST: float = 18.0
const TRIPWIRE_BLAST_RADIUS: float = 130.0
const TRIPWIRE_DAMAGE: float = 85.0
const TRIPWIRE_KNOCKBACK: float = 260.0

const HAZARD_MARGIN: float = 360.0
const MIN_PAD_DIST: float = 260.0
const MIN_STATION_DIST: float = 180.0

var world: MissionWorld = null
var quicksands: Array[Dictionary] = []
var punji_traps: Array[Dictionary] = []
var tripwires: Array[Dictionary] = []
var _quicksand_still_timers: Dictionary = {}
var _slowed_creatures: Dictionary = {}


func setup(mission_world: MissionWorld, plan: Dictionary, seed_value: int) -> void:
	world = mission_world
	quicksands.clear()
	punji_traps.clear()
	tripwires.clear()
	_quicksand_still_timers.clear()
	_slowed_creatures.clear()

	for c in get_children():
		c.queue_free()

	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value ^ 0x5A3C19

	var stations: Array = plan.get("stations", [])
	var max_x := MissionGenerator.MAP_WIDTH - HAZARD_MARGIN
	var max_y := MissionGenerator.MAP_HEIGHT - HAZARD_MARGIN

	# Quicksand belongs to the marsh, not arbitrarily in dry clearings.
	# The generator already kept each bog well inside shallow water and
	# clear of required objectives, solid roots and its dry boardwalk.
	var qs_target:=rng.randi_range(4,7)
	for district in plan.get("marsh_districts",[]):
		var bog:Dictionary=district.get("bog",{})
		if bog.is_empty() or quicksands.size()>=qs_target:continue
		if _is_valid_hazard_pos(bog.pos,100.,quicksands,stations):add_quicksand(bog.pos,float(bog.radius),false)
	# Legacy maps without the feature still receive their old hazards.
	var attempts:=0
	if not plan.has("marsh_districts"):
		while quicksands.size()<qs_target and attempts<220:
			attempts+=1
			var pos:=Vector2(rng.randf_range(HAZARD_MARGIN,max_x),rng.randf_range(HAZARD_MARGIN,max_y))
			if _is_valid_hazard_pos(pos,260.,quicksands,stations):add_quicksand(pos,rng.randf_range(65.,105.))

	# 8-14 punji traps
	var pj_target := rng.randi_range(8, 14)
	attempts = 0
	while punji_traps.size() < pj_target and attempts < 280:
		attempts += 1
		var pos := Vector2(rng.randf_range(HAZARD_MARGIN, max_x), rng.randf_range(HAZARD_MARGIN, max_y))
		if _is_valid_hazard_pos(pos, 140.0, punji_traps, stations):
			add_punji_trap(pos, PUNJI_TRIGGER_RADIUS)

	# 6-10 tripwire mines
	var tw_target := rng.randi_range(6, 10)
	attempts = 0
	while tripwires.size() < tw_target and attempts < 260:
		attempts += 1
		var center := Vector2(rng.randf_range(HAZARD_MARGIN, max_x), rng.randf_range(HAZARD_MARGIN, max_y))
		if not _is_valid_hazard_pos(center, 180.0, tripwires, stations, "mid"):
			continue
		var angle := rng.randf_range(0.0, TAU)
		var half_len := rng.randf_range(35.0, 57.5)
		var dir := Vector2.from_angle(angle)
		var a := center - dir * half_len
		var b := center + dir * half_len
		if world.is_spawn_pos_walkable(a) and world.is_spawn_pos_walkable(b):
			add_tripwire(a, b)


func _is_valid_hazard_pos(
	pos: Vector2,
	min_dist_from_existing: float,
	existing: Array[Dictionary],
	stations: Array,
	pos_key: String = "pos"
) -> bool:
	if pos.x < HAZARD_MARGIN or pos.x > MissionGenerator.MAP_WIDTH - HAZARD_MARGIN:
		return false
	if pos.y < HAZARD_MARGIN or pos.y > MissionGenerator.MAP_HEIGHT - HAZARD_MARGIN:
		return false
	if world != null and not world.is_spawn_pos_walkable(pos):
		return false
	if world != null:
		if pos.distance_to(world.landing_pos) < MIN_PAD_DIST:
			return false
		if pos.distance_to(world.extract_pos) < MIN_PAD_DIST:
			return false
	for st in stations:
		var st_pos := Vector2(float(st.get("x", 0.0)), float(st.get("y", 0.0)))
		if pos.distance_to(st_pos) < MIN_STATION_DIST:
			return false
	for item in existing:
		var other: Vector2 = item.get(pos_key, Vector2.ZERO)
		if pos.distance_to(other) < min_dist_from_existing:
			return false
	return true


func add_quicksand(pos: Vector2, radius: float = 80.0, show_visual:bool=true) -> Dictionary:
	var root := Node2D.new()
	root.position = pos
	root.z_index = 1
	add_child(root)

	var sprite := Sprite2D.new()
	var tex_path := "res://assets/missions/hazards/mud_puddle.png"
	if not ResourceLoader.exists(tex_path):
		tex_path = "res://assets/missions/terrain/mud.png"
	var tex := load(tex_path) as Texture2D
	if tex != null:
		sprite.texture = tex
		var tex_size := tex.get_size()
		var max_dim := maxf(tex_size.x, tex_size.y)
		if max_dim > 0.0:
			var target_size := radius * 2.25
			sprite.scale = Vector2.ONE * (target_size / max_dim)
	var seed_val := fmod(absf(pos.x * 0.037 + pos.y * 0.071), TAU)
	sprite.rotation = seed_val

	var shader := load("res://world/missions/mud_puddle.gdshader") as Shader
	if shader != null:
		var mat := ShaderMaterial.new()
		mat.shader = shader
		mat.set_shader_parameter("seed_offset", seed_val)
		sprite.material = mat
	root.add_child(sprite)
	sprite.visible=show_visual

	var entry := {
		"pos": pos,
		"radius": radius,
		"node": root,
	}
	quicksands.append(entry)
	return entry


func add_punji_trap(pos: Vector2, radius: float = PUNJI_TRIGGER_RADIUS) -> Dictionary:
	var root := Node2D.new()
	root.position = pos
	root.z_index = 1
	root.modulate.a = 0.12
	add_child(root)

	var pit := Polygon2D.new()
	pit.polygon = _circle_poly(radius * 0.95, 8)
	pit.color = Color(0.18, 0.12, 0.07, 0.95)
	root.add_child(pit)

	var border := Line2D.new()
	border.points = _circle_poly(radius * 0.98, 8)
	border.closed = true
	border.width = 2.0
	border.default_color = Color(0.08, 0.06, 0.03, 0.9)
	root.add_child(border)

	for s in 5:
		var spike := Polygon2D.new()
		var offset := Vector2.from_angle(float(s) * TAU / 5.0) * (radius * 0.4)
		spike.polygon = PackedVector2Array([
			offset + Vector2(-3.0, 4.0),
			offset + Vector2(3.0, 4.0),
			offset + Vector2(0.0, -7.0),
		])
		spike.color = Color(0.62, 0.56, 0.38, 1.0)
		root.add_child(spike)

	var entry := {
		"pos": pos,
		"radius": radius,
		"revealed": false,
		"triggered": false,
		"node": root,
	}
	punji_traps.append(entry)
	return entry


func add_tripwire(a: Vector2, b: Vector2) -> Dictionary:
	var root := Node2D.new()
	root.z_index = 2
	add_child(root)

	var wire := Line2D.new()
	wire.points = PackedVector2Array([a, b])
	wire.width = 2.0
	wire.default_color = Color(0.85, 0.22, 0.16, 0.85)
	root.add_child(wire)

	for pt in [a, b]:
		var stake := Polygon2D.new()
		stake.position = pt
		stake.polygon = _circle_poly(4.5, 6)
		stake.color = Color(0.28, 0.20, 0.11, 1.0)
		root.add_child(stake)

	var mid := (a + b) * 0.5
	var canister := Polygon2D.new()
	canister.position = mid
	canister.polygon = _circle_poly(5.5, 6)
	canister.color = Color(0.22, 0.28, 0.16, 1.0)
	root.add_child(canister)

	var entry := {
		"a": a,
		"b": b,
		"mid": mid,
		"triggered": false,
		"node": root,
	}
	tripwires.append(entry)
	return entry


func _physics_process(delta: float) -> void:
	step_hazards(delta)


func step_hazards(delta: float) -> void:
	if world == null or not is_instance_valid(world):
		return

	var players := world.get_alive_players()
	var creatures: Array[CreatureBase] = []
	for p in players:
		if is_instance_valid(p) and not p.is_dead:
			creatures.append(p)
	for e in world.enemies():
		if e is CreatureBase:
			var cb := e as CreatureBase
			if is_instance_valid(cb) and not cb.is_dead:
				creatures.append(cb)

	_step_quicksands(creatures, delta)
	_step_punji_traps(players, creatures)
	_step_tripwires(creatures)


func _step_quicksands(creatures: Array[CreatureBase], delta: float) -> void:
	var inside_ids: Dictionary = {}

	for c in creatures:
		if c.is_in_group("swampers"):
			continue
		var cid := c.get_instance_id()
		var in_qs := false
		for qs in quicksands:
			var pos: Vector2 = qs["pos"]
			var radius: float = qs["radius"]
			if c.global_position.distance_to(pos) <= radius:
				in_qs = true
				break
		if in_qs:
			inside_ids[cid] = c
			_slowed_creatures[cid] = c
			c.hazard_speed_mult = QUICKSAND_SPEED_MULT
			if c is PlayerEntity:
				if c.velocity.length() <= QUICKSAND_STILL_SPEED_THRESHOLD:
					var t: float = float(_quicksand_still_timers.get(cid, 0.0)) + delta
					_quicksand_still_timers[cid] = t
					if t > QUICKSAND_STILL_DAMAGE_DELAY:
						c.take_damage(QUICKSAND_DPS * delta, self)
				else:
					_quicksand_still_timers[cid] = 0.0

	var to_clear: Array = []
	for cid in _slowed_creatures.keys():
		if not inside_ids.has(cid):
			var c_obj = _slowed_creatures[cid]
			if is_instance_valid(c_obj):
				(c_obj as CreatureBase).hazard_speed_mult = 1.0
			_quicksand_still_timers.erase(cid)
			to_clear.append(cid)
	for cid in to_clear:
		_slowed_creatures.erase(cid)


func _step_punji_traps(players: Array[PlayerEntity], creatures: Array[CreatureBase]) -> void:
	for trap in punji_traps:
		if bool(trap["triggered"]):
			continue
		var pos: Vector2 = trap["pos"]
		var radius: float = float(trap["radius"])
		var node: Node2D = trap["node"] as Node2D

		var revealed := false
		for p in players:
			if is_instance_valid(p) and not p.is_dead:
				if p.global_position.distance_to(pos) <= PUNJI_REVEAL_RADIUS:
					revealed = true
					break
		trap["revealed"] = revealed
		if is_instance_valid(node):
			node.modulate.a = 1.0 if revealed else 0.12

		for c in creatures:
			if not is_instance_valid(c) or c.is_dead:
				continue
			if c.global_position.distance_to(pos) <= radius:
				trap["triggered"] = true
				trap["revealed"] = true
				if is_instance_valid(node):
					node.modulate.a = 1.0
				c.take_damage(PUNJI_DAMAGE, self)
				c.apply_stun(PUNJI_STUN_DURATION)
				break


func _step_tripwires(creatures: Array[CreatureBase]) -> void:
	for tw in tripwires:
		if bool(tw["triggered"]):
			continue
		var a: Vector2 = tw["a"]
		var b: Vector2 = tw["b"]
		var mid: Vector2 = tw["mid"]

		var hit := false
		for c in creatures:
			if not is_instance_valid(c) or c.is_dead:
				continue
			var closest := Geometry2D.get_closest_point_to_segment(c.global_position, a, b)
			if c.global_position.distance_to(closest) <= TRIPWIRE_TRIGGER_DIST:
				hit = true
				break

		if hit:
			tw["triggered"] = true
			var node: Node2D = tw["node"] as Node2D
			if is_instance_valid(node):
				node.visible = false
			_detonate_tripwire(mid, creatures)


func _detonate_tripwire(center: Vector2, creatures: Array[CreatureBase]) -> void:
	if world != null and is_instance_valid(world) and MissionWorld.EXPLOSION_SCENE != null:
		var fx := MissionWorld.EXPLOSION_SCENE.instantiate()
		if fx is Node2D:
			(fx as Node2D).global_position = center
		world.add_child(fx)

	for c in creatures:
		if not is_instance_valid(c) or c.is_dead:
			continue
		var dist := c.global_position.distance_to(center)
		if dist <= TRIPWIRE_BLAST_RADIUS:
			var falloff := lerpf(1.0, 0.4, dist / TRIPWIRE_BLAST_RADIUS)
			var dir := (c.global_position - center)
			if dir.length_squared() < 0.01:
				dir = Vector2.RIGHT
			else:
				dir = dir.normalized()
			c.take_damage(TRIPWIRE_DAMAGE * falloff, self, dir * TRIPWIRE_KNOCKBACK * falloff)


static func _circle_poly(radius: float, segs: int) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in segs:
		pts.append(Vector2.from_angle(float(i) * TAU / float(segs)) * radius)
	return pts
