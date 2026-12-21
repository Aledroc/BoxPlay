class_name StratagemController
extends Node

## Manages stratagem combo input (Ctrl + arrows/WASD), beacon throwing,
## cooldowns, modifier blocks and execution of general stratagems.

signal state_changed
signal combo_failed
signal stratagem_armed(id: String)
signal beacon_thrown(id: String, target_pos: Vector2)
signal stratagem_executed(id: String, pos: Vector2)

const DROP_DAMAGE := 120.0
const DROP_DAMAGE_RADIUS := 36.0

var slots: Array[String] = []
var cooldowns: Dictionary = {}
var uses_left: Dictionary = {}
var cooldown_multiplier: float = 1.0

var menu_open: bool = false
var input_buffer: Array[String] = []
var armed_stratagem_id: String = ""
var active_beacons: Array[Dictionary] = []


class BeaconVisual extends Node2D:
	var smoke_color: Color = Color(0.25, 0.92, 0.45)
	var time_elapsed: float = 0.0

	func _process(delta: float) -> void:
		time_elapsed += delta
		queue_redraw()

	func _draw() -> void:
		var pulse := 0.7 + 0.3 * sin(time_elapsed * 6.0)
		draw_circle(Vector2.ZERO, 16.0 * pulse, Color(smoke_color.r, smoke_color.g, smoke_color.b, 0.25))
		draw_circle(Vector2.ZERO, 7.0, smoke_color)
		draw_arc(Vector2.ZERO, 22.0, 0.0, TAU, 24, Color(smoke_color.r, smoke_color.g, smoke_color.b, 0.75), 2.0)


func configure(extra_slots: Array[String] = []) -> void:
	slots.clear()
	for id in StratagemData.get_general_ids():
		slots.append(id)
	for id in extra_slots:
		if not slots.has(id) and StratagemData.STRATAGEMS.has(id):
			slots.append(id)

	cooldowns.clear()
	uses_left.clear()
	for id in slots:
		var def := StratagemData.get_stratagem(id)
		var mods := UpgradeManager.get_stratagem_modifiers(id)
		cooldowns[id] = 0.0
		var base_uses := int(def.get("max_uses", -1))
		if base_uses > 0:
			uses_left[id] = base_uses + int(mods.get("extra_uses", 0))
		else:
			uses_left[id] = base_uses

	menu_open = false
	input_buffer.clear()
	armed_stratagem_id = ""
	state_changed.emit()


func is_stratagem_available(id: String, world: Node = null) -> Dictionary:
	if not StratagemData.STRATAGEMS.has(id):
		return {"ok": false, "reason": "НЕИЗВЕСТНО"}
	var def := StratagemData.get_stratagem(id)
	if float(cooldowns.get(id, 0.0)) > 0.0:
		return {"ok": false, "reason": "КД %dС" % ceili(float(cooldowns.get(id, 0.0)))}
	if int(uses_left.get(id, -1)) == 0:
		return {"ok": false, "reason": "НЕТ ЗАРЯДОВ"}

	if world != null:
		if world.has_method("is_stratagems_blocked") and bool(world.is_stratagems_blocked()):
			return {"ok": false, "reason": "ГЛУШИЛКА"}
		if bool(def.get("is_air_support", false)):
			if world.has_method("is_air_support_blocked") and bool(world.is_air_support_blocked()):
				return {"ok": false, "reason": "НЕТ АВИАЦИИ"}
		if bool(def.get("requires_extraction", false)):
			var ph: String = str(world.get("phase")) if "phase" in world else ""
			var ex_state: String = str(world.get("extraction_state")) if "extraction_state" in world else ""
			if ph != "extraction" or ex_state != "idle":
				return {"ok": false, "reason": "НЕДОСТУПНО"}

	return {"ok": true, "reason": ""}


func set_menu_open(open: bool, world: Node = null) -> void:
	if menu_open == open:
		return
	menu_open = open
	if not open:
		if not input_buffer.is_empty():
			for id in slots:
				var avail := is_stratagem_available(id, world)
				if not bool(avail.get("ok", false)):
					continue
				var combo: Array = StratagemData.get_stratagem(id).get("combo", [])
				if _arrays_equal(input_buffer, combo):
					armed_stratagem_id = id
					input_buffer.clear()
					stratagem_armed.emit(id)
					state_changed.emit()
					return
		input_buffer.clear()
	state_changed.emit()


func push_direction(dir: String, world: Node = null) -> String:
	if not StratagemData.DIR_ARROWS.has(dir):
		return "invalid"
	input_buffer.append(dir)

	var exact_id := ""
	var has_longer_prefix := false
	var any_prefix := false

	for id in slots:
		var avail := is_stratagem_available(id, world)
		if not bool(avail.get("ok", false)):
			continue
		var combo: Array = StratagemData.get_stratagem(id).get("combo", [])
		if not _is_prefix(input_buffer, combo):
			continue
		any_prefix = true
		if input_buffer.size() == combo.size():
			exact_id = id
		elif input_buffer.size() < combo.size():
			has_longer_prefix = true

	if not any_prefix:
		input_buffer.clear()
		combo_failed.emit()
		state_changed.emit()
		return "mismatch"

	if exact_id != "" and not has_longer_prefix:
		armed_stratagem_id = exact_id
		input_buffer.clear()
		menu_open = false
		stratagem_armed.emit(exact_id)
		state_changed.emit()
		return "armed"

	state_changed.emit()
	return "prefix"


func cancel_armed() -> void:
	if armed_stratagem_id == "":
		return
	armed_stratagem_id = ""
	state_changed.emit()


func throw_beacon(world_pos: Vector2, owner_node: Node = null, world: Node = null) -> bool:
	if armed_stratagem_id == "":
		return false
	var id := armed_stratagem_id
	var avail := is_stratagem_available(id, world)
	if not bool(avail.get("ok", false)):
		armed_stratagem_id = ""
		state_changed.emit()
		return false

	var def := StratagemData.get_stratagem(id)
	var mods := UpgradeManager.get_stratagem_modifiers(id)
	var cur_uses := int(uses_left.get(id, -1))
	if cur_uses > 0:
		uses_left[id] = cur_uses - 1
	cooldowns[id] = float(def.get("cooldown", 0.0)) * cooldown_multiplier * float(mods.get("cooldown_mult", 1.0))

	var delay := float(def.get("delay", 3.0)) * float(mods.get("delay_mult", 1.0))
	var smoke_col: Color = def.get("smoke_color", Color(0.25, 0.92, 0.45))

	var vis: BeaconVisual = null
	if world != null and world is Node2D:
		vis = BeaconVisual.new()
		vis.smoke_color = smoke_col
		vis.global_position = world_pos
		world.add_child(vis)

	var owner_id := owner_node.get_instance_id() if is_instance_valid(owner_node) else 0
	var caller_pos: Vector2 = owner_node.global_position if is_instance_valid(owner_node) and owner_node is Node2D else world_pos
	active_beacons.append({
		"id": id,
		"pos": world_pos,
		"caller_pos": caller_pos,
		"timer": delay,
		"max_timer": delay,
		"smoke_color": smoke_col,
		"owner_id": owner_id,
		"visual": vis
	})

	armed_stratagem_id = ""
	beacon_thrown.emit(id, world_pos)
	state_changed.emit()
	return true


func tick(delta: float, world: Node = null) -> void:
	for id in cooldowns.keys():
		var cd := float(cooldowns[id])
		if cd > 0.0:
			cooldowns[id] = maxf(0.0, cd - delta)

	var i := active_beacons.size() - 1
	while i >= 0:
		var beacon: Dictionary = active_beacons[i]
		var t := float(beacon.get("timer", 0.0)) - delta
		beacon["timer"] = t
		if t <= 0.0:
			var vis = beacon.get("visual", null)
			if is_instance_valid(vis):
				vis.queue_free()
			active_beacons.remove_at(i)
			_execute_stratagem(beacon, world)
		i -= 1


func _execute_stratagem(beacon: Dictionary, world: Node) -> void:
	var id := str(beacon.get("id", ""))
	var pos: Vector2 = beacon.get("pos", Vector2.ZERO)
	var caller_pos: Vector2 = beacon.get("caller_pos", pos)
	var def := StratagemData.get_stratagem(id)
	var category := str(def.get("category", ""))
	var is_turret := category == "turret"
	var is_strike := category == "strike"
	var is_equipment := category == "equipment"

	if world != null and (id == "resupply" or id == "reinforce" or is_turret or is_equipment):
		_apply_drop_damage(pos, world)

	if world != null:
		if is_turret:
			if world.has_method("spawn_turret_stratagem"):
				world.spawn_turret_stratagem(id, pos)
		elif is_strike:
			if world.has_method("spawn_strike"):
				world.spawn_strike(id, caller_pos, pos)
		elif is_equipment:
			if world.has_method("spawn_equipment_drop"):
				world.spawn_equipment_drop(id, pos)
		else:
			match id:
				"reinforce":
					if world.has_method("revive_dead_players_at"):
						world.revive_dead_players_at(pos)
				"resupply":
					if world.has_method("spawn_resupply_crate"):
						world.spawn_resupply_crate(pos)
				"extraction":
					if world.has_method("call_extraction_from_stratagem"):
						world.call_extraction_from_stratagem(pos)

	stratagem_executed.emit(id, pos)
	state_changed.emit()


func _apply_drop_damage(pos: Vector2, world: Node) -> void:
	var tree := world.get_tree() if world.is_inside_tree() else null
	var candidates: Array = []
	if tree != null:
		candidates.append_array(tree.get_nodes_in_group("players"))
		candidates.append_array(tree.get_nodes_in_group("enemies"))
	elif "players" in world and world.players is Array:
		candidates.append_array(world.players)

	var seen: Dictionary = {}
	for node in candidates:
		if not is_instance_valid(node):
			continue
		var nid: int = node.get_instance_id()
		if seen.has(nid):
			continue
		seen[nid] = true
		if not (node is CreatureBase):
			continue
		var c := node as CreatureBase
		if c.is_dead:
			continue
		if c.global_position.distance_to(pos) <= DROP_DAMAGE_RADIUS:
			c.take_damage(DROP_DAMAGE, null, Vector2.ZERO)


static func _is_prefix(prefix: Array, full: Array) -> bool:
	if prefix.size() > full.size():
		return false
	for i in prefix.size():
		if str(prefix[i]) != str(full[i]):
			return false
	return true


static func _arrays_equal(a: Array, b: Array) -> bool:
	if a.size() != b.size():
		return false
	for i in a.size():
		if str(a[i]) != str(b[i]):
			return false
	return true
