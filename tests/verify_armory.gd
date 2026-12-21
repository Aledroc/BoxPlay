extends Node

var _failures: Array[String] = []


func _check(cond: bool, msg: String) -> void:
	if not cond:
		_failures.append(msg)
		push_error("FAIL: " + msg)
	else:
		print("PASS: " + msg)


func _ready() -> void:
	var sd := get_node_or_null("/root/SaveData")
	_check(sd != null, "SaveData autoload exists")
	if not sd:
		get_tree().quit(1)
		return

	var backup: Dictionary = sd.progress.duplicate(true)

	# Start clean with zero trophies and zero upgrades
	sd.progress = {
		"version": 1,
		"rank": 1,
		"xp": 0,
		"samples": {"dogtag": 0, "intel": 0, "blackbox": 0},
		"unlocked": [],
		"upgrades": {}
	}

	# 1. Cannot buy without trophies
	var c0 := UpgradeManager.can_purchase("pistol")
	_check(not bool(c0.get("ok", true)), "Cannot purchase pistol L1 with 0 trophies")

	# 2. Grant trophies and purchase pistol L1 + L2 and reinforce L1
	sd.add_trophies({"dogtag": 20, "intel": 5, "blackbox": 2}, false)
	var r1 := UpgradeManager.purchase_upgrade("pistol", false)
	_check(bool(r1.get("ok", false)) and int(r1.get("level", 0)) == 1, "Purchased pistol L1")
	_check(sd.get_trophy_count("dogtag") == 17, "Spent 3 dogtags for pistol L1")

	var r2 := UpgradeManager.purchase_upgrade("pistol", false)
	_check(bool(r2.get("ok", false)) and int(r2.get("level", 0)) == 2, "Purchased pistol L2")
	_check(sd.get_trophy_count("dogtag") == 11, "Spent 6 dogtags for pistol L2")
	_check(sd.get_trophy_count("intel") == 4, "Spent 1 intel for pistol L2")

	var s1 := UpgradeManager.purchase_upgrade("reinforce", false)
	_check(bool(s1.get("ok", false)) and int(s1.get("level", 0)) == 1, "Purchased reinforce L1")
	_check(sd.get_upgrade_level("reinforce") == 1, "SaveData stores reinforce upgrade level")

	# 3. Apply weapon upgrades to WeaponBase
	var w := WeaponBase.new()
	w.weapon_id = "pistol"
	w.damage = 20.0
	w.fire_rate = 10.0
	add_child(w)
	var base_dmg := w.damage
	var base_fr := w.fire_rate
	UpgradeManager.apply_to_weapon(w)
	_check(w.damage > base_dmg, "Weapon damage increased after L2 upgrade (%.1f > %.1f)" % [w.damage, base_dmg])
	_check(w.fire_rate < base_fr, "Weapon fire_rate improved after L1 upgrade (%.2f < %.2f)" % [w.fire_rate, base_fr])
	w.queue_free()

	# 4. Apply stratagem upgrades to StratagemController
	var base_def := StratagemData.get_stratagem("reinforce")
	var base_delay := float(base_def.get("delay", 4.0))
	var sc := StratagemController.new()
	add_child(sc)
	sc.configure(["reinforce"])
	sc.armed_stratagem_id = "reinforce"
	var threw := sc.throw_beacon(Vector2(100, 100), null, null)
	_check(threw, "StratagemController threw reinforce beacon")
	if sc.active_beacons.size() > 0:
		var actual_delay := float(sc.active_beacons[0].get("max_timer", base_delay))
		_check(actual_delay < base_delay, "Reinforce delay reduced by L1 upgrade (%.2f < %.2f)" % [actual_delay, base_delay])
	sc.queue_free()

	# 5. ArmoryScreen UI smoke test
	var armory_scene := load("res://ui/armory_screen.tscn") as PackedScene
	_check(armory_scene != null, "armory_screen.tscn loads")
	if armory_scene:
		var ui := armory_scene.instantiate() as ArmoryScreen
		add_child(ui)
		ui.open_screen()
		_check(ui.visible, "ArmoryScreen opens")
		ui.select_tab("stratagem")
		ui.select_item("reinforce")
		ui.select_tab("weapon")
		ui.select_item("pistol")
		ui.close_screen()
		_check(not ui.visible, "ArmoryScreen closes")
		ui.queue_free()

	# Restore SaveData
	sd.progress = backup

	if _failures.is_empty():
		print("ALL ARMORY CHECKS PASSED")
		get_tree().quit(0)
	else:
		print("FAILED CHECKS: %d" % _failures.size())
		get_tree().quit(1)
