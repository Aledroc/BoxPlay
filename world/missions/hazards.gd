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
var _base_pits:=0
var _base_lines:=0
var _base_layout_hash:=0
var _layout_confirmed:=true
var _layout_request_at:=-10000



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
	_base_pits=punji_traps.size()
	_base_lines=tripwires.size()
	_base_layout_hash=hash(base_layout())
	_layout_confirmed=not world._is_lan_client()


# Generated layout is usually identical. Only live state and any appended
# mission-specific game objects travel in the frequent snapshot; a reliable
# one-time full layout is available if a procedural layout differs.
func base_layout()->Array:
	var bogs:=PackedVector4Array()
	for q in quicksands:
		var spr:=q.node.get_child(0) as Sprite2D
		bogs.append(Vector4(q.pos.x,q.pos.y,q.radius,float(spr.visible)))
	var pits:=PackedVector3Array()
	for i in _base_pits:
		var p:=punji_traps[i]
		pits.append(Vector3(p.pos.x,p.pos.y,p.radius))
	var lines:=PackedVector4Array()
	for i in _base_lines:
		var t:=tripwires[i]
		lines.append(Vector4(t.a.x,t.a.y,t.b.x,t.b.y))
	return [bogs,pits,lines]


func network_state()->Array:
	var flags:=PackedByteArray()
	flags.resize(ceili(float(punji_traps.size()*2+tripwires.size())/8.))
	for i in punji_traps.size():
		var p:=punji_traps[i]
		var bit:=2*i
		flags[bit/8]|=(int(p.revealed)|int(p.triggered)*2)<<(bit%8)
	for i in tripwires.size():
		var bit:=2*punji_traps.size()+i
		flags[bit/8]|=int(tripwires[i].triggered)<<(bit%8)
	var result:Array=[_base_layout_hash,flags]
	if punji_traps.size()>_base_pits or tripwires.size()>_base_lines:
		var pits:=PackedVector3Array()
		for i in range(_base_pits,punji_traps.size()):
			var p:=punji_traps[i]
			pits.append(Vector3(p.pos.x,p.pos.y,p.radius))
		var lines:=PackedVector4Array()
		for i in range(_base_lines,tripwires.size()):
			var t:=tripwires[i]
			lines.append(Vector4(t.a.x,t.a.y,t.b.x,t.b.y))
		result.append(pits);result.append(lines)
	return result


func apply_network_state(raw:Variant)->void:
	if not raw is Array or raw.size()<2 or not raw[1] is PackedByteArray:return
	if int(raw[0])!=_base_layout_hash:
		_layout_confirmed=false
		var now:=Time.get_ticks_msec()
		if now-_layout_request_at>1500:
			_layout_request_at=now
			get_node("/root/NetworkManager").send_client_weapon_action("hazard_layout",0)
		return
	_layout_confirmed=true
	if raw.size()==4 and raw[2] is PackedVector3Array and raw[3] is PackedVector4Array:
		var pits:PackedVector3Array=raw[2]
		var lines:PackedVector4Array=raw[3]
		for i in range(punji_traps.size()-_base_pits,pits.size()):
			var p:=pits[i];add_punji_trap(Vector2(p.x,p.y),p.z)
		for i in range(tripwires.size()-_base_lines,lines.size()):
			var t:=lines[i];add_tripwire(Vector2(t.x,t.y),Vector2(t.z,t.w))
	var flags:PackedByteArray=raw[1]
	if flags.size()!=ceili(float(punji_traps.size()*2+tripwires.size())/8.):return
	for i in punji_traps.size():
		var bit:=2*i
		var state:=(flags[bit/8]>>(bit%8))&3
		var p:=punji_traps[i]
		p.revealed=bool(state&1);p.triggered=bool(state&2)
		if is_instance_valid(p.node):p.node.modulate.a=1. if p.revealed else .12
	for i in tripwires.size():
		var bit:=2*punji_traps.size()+i
		var t:=tripwires[i]
		t.triggered=bool((flags[bit/8]>>(bit%8))&1)
		if is_instance_valid(t.node):t.node.visible=not t.triggered


func apply_base_layout(layout:Variant)->void:
	if not layout is Array or layout.size()!=3 or not layout[0] is PackedVector4Array or not layout[1] is PackedVector3Array or not layout[2] is PackedVector4Array:return
	if _base_layout_hash==hash(layout):return
	for child in get_children():child.queue_free()
	quicksands.clear();punji_traps.clear();tripwires.clear()
	_slowed_creatures.clear();_quicksand_still_timers.clear()
	for q in layout[0]:add_quicksand(Vector2(q.x,q.y),q.z,bool(q.w))
	for p in layout[1]:add_punji_trap(Vector2(p.x,p.y),p.z)
	for t in layout[2]:add_tripwire(Vector2(t.x,t.y),Vector2(t.z,t.w))
	_base_pits=punji_traps.size();_base_lines=tripwires.size()
	_base_layout_hash=hash(base_layout())
	_layout_confirmed=true


func _predict_local_bog_speed()->void:
	var p:=world._get_local_player()
	if not is_instance_valid(p):return
	p.hazard_speed_mult=1.0
	if not _layout_confirmed or p.is_dead:return
	for q in quicksands:
		if p.global_position.distance_to(q.pos)<=float(q.radius):
			p.hazard_speed_mult=QUICKSAND_SPEED_MULT
			return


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

	# A purely decorative stylized ground-hollow decal. Detection and reveal state
	# remain on the existing root and entry, independent of this artwork.
	var art := Sprite2D.new()
	art.texture = load("res://assets/missions/hazards/ground_hollow.svg") as Texture2D
	if art.texture != null:
		art.scale = Vector2.ONE * (radius * 2.0 / maxf(1.0, art.texture.get_width()))
	root.add_child(art)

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

	# Nonphysical game-warning graphic only; no depiction of a trap mechanism.
	var line_underlay := Line2D.new()
	line_underlay.points = PackedVector2Array([a, b])
	line_underlay.width = 3.8
	line_underlay.default_color = Color("#29251c")
	root.add_child(line_underlay)

	var wire := Line2D.new()
	wire.points = PackedVector2Array([a, b])
	wire.width = 2.0
	wire.default_color = Color("#b9654b")
	var trace := load("res://assets/missions/hazards/warning_trace.png") as Texture2D
	if trace != null:
		wire.texture = trace
		wire.texture_mode = Line2D.LINE_TEXTURE_TILE
		wire.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
		wire.default_color = Color.WHITE
	root.add_child(wire)

	var mid := (a + b) * 0.5
	var marker := Sprite2D.new()
	marker.texture = load("res://assets/missions/hazards/warning_decal.svg") as Texture2D
	marker.position = mid
	if marker.texture != null:
		marker.scale = Vector2.ONE * (16.0 / maxf(1.0, marker.texture.get_width()))
	root.add_child(marker)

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
	# Local movement may preview a terrain modifier; damage, reveal/consume
	# flags and all confirmed effects are exclusively the host's decision.
	if world._is_lan_client():
		_predict_local_bog_speed()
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
		world.broadcast_mech_visual("object_impact_visual",{"pos":center,"radius":TRIPWIRE_BLAST_RADIUS,"sound":false})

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
