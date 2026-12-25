extends Node2D

var _failed: int = 0


func _ready() -> void:
	_test_equipment_definitions()
	_test_unique_and_non_conflicting_combos()
	_test_prc25_reduces_cooldown()
	_test_m60_drop_creates_pickup()
	_test_flak_m69_sets_meta()
	_test_dedicated_weapons()
	_test_pickup_equips_weapon()
	_test_flak_reduces_damage()
	_test_jeep_m151()

	if _failed > 0:
		print("EQUIPMENT TESTS FAILED: %d" % _failed)
		get_tree().quit(1)
	else:
		print("ALL EQUIPMENT TESTS PASSED")
		get_tree().quit(0)


func _assert(cond: bool, msg: String) -> void:
	if not cond:
		print("FAIL: %s" % msg)
		_failed += 1
	else:
		print("PASS: %s" % msg)


func _test_equipment_definitions() -> void:
	var ids := StratagemData.get_equipment_ids()
	_assert(ids.size() == 8 and ids.has("jeep_m151") and ids.has("furry_mech"), "Eight equipment stratagems including both vehicles")
	for id in ids:
		var def := StratagemData.get_stratagem(id)
		_assert(not def.is_empty(), "StratagemData contains %s" % id)
		_assert(str(def.get("category", "")) == "equipment", "%s has category equipment" % id)


func _test_unique_and_non_conflicting_combos() -> void:
	var seen: Dictionary = {}
	var dupes := 0
	var all_ids := StratagemData.STRATAGEMS.keys()
	for id in all_ids:
		var def: Dictionary = StratagemData.STRATAGEMS[id]
		var combo_str := "".join(def.get("combo", []))
		if seen.has(combo_str):
			print("FAIL: Duplicate combo %s between %s and %s" % [combo_str, str(seen[combo_str]), str(id)])
			dupes += 1
		else:
			seen[combo_str] = id
	_assert(dupes == 0, "All stratagem combos are unique")

	var equip_ids := StratagemData.get_equipment_ids()
	var prefix_conflicts := 0
	for eid in equip_ids:
		var e_combo := "".join(StratagemData.get_stratagem(eid).get("combo", []))
		for oid in all_ids:
			if str(oid) == eid:
				continue
			var o_combo := "".join(StratagemData.get_stratagem(oid).get("combo", []))
			if o_combo.begins_with(e_combo) or e_combo.begins_with(o_combo):
				print("FAIL: Prefix conflict between %s (%s) and %s (%s)" % [eid, e_combo, str(oid), o_combo])
				prefix_conflicts += 1
	_assert(prefix_conflicts == 0, "No equipment combo conflicts as prefix with any other combo")


func _test_prc25_reduces_cooldown() -> void:
	var ctrl := StratagemController.new()
	ctrl.configure(["m60", "prc25"])
	add_child(ctrl)

	ctrl.armed_stratagem_id = "m60"
	ctrl.throw_beacon(Vector2(100, 0), null, null)
	var base_cd := float(ctrl.cooldowns.get("m60", 0.0))
	_assert(is_equal_approx(base_cd, 180.0), "Base m60 cooldown is 180s")

	ctrl.cooldown_multiplier = 0.7
	ctrl.cooldowns["m60"] = 0.0
	ctrl.armed_stratagem_id = "m60"
	ctrl.throw_beacon(Vector2(100, 0), null, null)
	var reduced_cd := float(ctrl.cooldowns.get("m60", 0.0))
	_assert(is_equal_approx(reduced_cd, 126.0), "PRC-25 cooldown_multiplier 0.7 reduces m60 cooldown to 126s")

	ctrl.queue_free()


func _test_m60_drop_creates_pickup() -> void:
	var w := MissionWorld.new()
	w.entities = Node2D.new()
	w.add_child(w.entities)

	var drop := w.spawn_equipment_drop("m60", Vector2(200, 200))
	_assert(drop != null, "spawn_equipment_drop('m60') returns a pickup node")
	_assert(drop is SupplyPickup, "m60 drop is a SupplyPickup")
	if drop != null:
		_assert(str(drop.get_meta("equipment_id", "")) == "m60", "m60 pickup has equipment_id meta")
		_assert(str(drop.get_meta("weapon_id", "")) == "m60", "m60 pickup maps to m60 weapon_id")

	w.free()


func _test_flak_m69_sets_meta() -> void:
	var w := MissionWorld.new()
	w.entities = Node2D.new()
	w.add_child(w.entities)
	var p := PlayerEntity.new()
	p.global_position = Vector2(50, 50)
	p.is_dead = false
	w.players.append(p)
	w.add_child(p)

	var res := w.spawn_equipment_drop("flak_m69", Vector2(55, 50))
	_assert(res == p, "spawn_equipment_drop('flak_m69') returns nearest alive player")
	_assert(is_equal_approx(float(p.get_meta("damage_taken_mult", 1.0)), 0.75), "flak_m69 sets damage_taken_mult to 0.75")
	_assert(is_equal_approx(float(p.get_meta("speed_mult", 1.0)), 0.9), "flak_m69 sets speed_mult to 0.9")

	w.free()


func _test_dedicated_weapons() -> void:
	var w_m60 := MissionWorld._make_weapon("m60")
	_assert(w_m60 is WeaponM60, "_make_weapon('m60') returns WeaponM60")
	_assert(w_m60.max_ammo == 150 and w_m60.is_auto, "legacy support item has increased game reserve and auto fire")
	w_m60.free()

	var w_ft := MissionWorld._make_weapon("flamethrower_m2a1")
	_assert(w_ft is WeaponFlamethrower, "_make_weapon('flamethrower_m2a1') returns WeaponFlamethrower")
	_assert(is_equal_approx(w_ft.range_px, 180.0), "WeaponFlamethrower range is 180px")
	w_ft.free()

	var w_m79 := MissionWorld._make_weapon("m79")
	_assert(w_m79 is WeaponM79, "_make_weapon('m79') returns WeaponM79")
	_assert(w_m79.damage >= 150.0, "WeaponM79 has high explosive damage")
	w_m79.free()

	var w_m67 := MissionWorld._make_weapon("m67")
	_assert(w_m67 is WeaponM67, "_make_weapon('m67') returns WeaponM67")
	_assert(w_m67.damage >= 350.0 and w_m67.cooldown_time >= 1.5, "WeaponM67 has high damage and long reload")
	w_m67.free()


func _test_pickup_equips_weapon() -> void:
	var p := PlayerEntity.new()
	add_child(p)
	var pk := SupplyPickup.new()
	pk.delete_on_pickup = true
	pk.set_meta("weapon_id", "m60")
	add_child(pk)

	pk._collect_by(p)
	var has_m60 := false
	for wep in p.weapons:
		if wep.weapon_id == "m60":
			has_m60 = true
			break
	_assert(has_m60, "Collecting pickup with weapon_id='m60' equips WeaponM60")
	p.queue_free()


func _test_flak_reduces_damage() -> void:
	var p := PlayerEntity.new()
	add_child(p)
	p.max_health = 100.0
	p.health = 100.0
	p.set_meta("damage_taken_mult", 0.75)
	p.take_damage(40.0)
	_assert(is_equal_approx(p.health, 70.0), "damage_taken_mult 0.75 reduces 40 damage to 30 (hp=70)")
	p.queue_free()


func _test_jeep_m151() -> void:
	var w := MissionWorld.new()
	w.entities = Node2D.new()
	w.add_child(w.entities)

	var jeep_node := w.spawn_equipment_drop("jeep_m151", Vector2(100, 100))
	_assert(jeep_node is JeepM151, "spawn_equipment_drop('jeep_m151') returns JeepM151")
	var jeep := jeep_node as JeepM151
	if jeep != null:
		var p := PlayerEntity.new()
		p.is_dead = false
		add_child(p)
		_assert(jeep.enter(p), "Player can enter JeepM151")
		_assert(jeep.driver == p and not p.visible and p.input_locked, "Driver is hidden and input_locked in JeepM151")

		var z := CreatureBase.new()
		z.max_health = 200.0
		z.health = 200.0
		add_child(z)
		_assert(jeep.apply_ram_to(z, Vector2.RIGHT), "JeepM151 can ram a creature")
		_assert(z.health < 200.0, "JeepM151 ram deals damage to creature")
		_assert(jeep.health < jeep.max_health, "Jeep takes damage on impact")
		_assert(not jeep.apply_ram_to(z, Vector2.RIGHT), "No double hit")
		z.remove_from_group("creatures")
		z.queue_free()

		var exited := jeep.exit()
		_assert(exited == p and p.visible and not p.input_locked, "Player exits JeepM151 and becomes visible/unlocked")
		p.queue_free()

	w.free()
