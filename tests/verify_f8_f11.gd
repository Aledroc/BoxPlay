extends Node

var _failures: int = 0


func _check(cond: bool, msg: String) -> void:
	if cond:
		print("[PASS] " + msg)
	else:
		_failures += 1
		push_error("[FAIL] " + msg)


func _ready() -> void:
	_test_f8_reinforcements_and_pings()
	_test_f9_trophy_sites()
	_test_f10_medkits_and_stamina()
	_test_f11_teammate_indicators()

	if _failures == 0:
		print("ALL F8-F11 CHECKS PASSED")
		get_tree().quit(0)
	else:
		push_error("F8-F11 CHECKS FAILED: %d" % _failures)
		get_tree().quit(1)


func _test_f8_reinforcements_and_pings() -> void:
	_check(MissionTypes.reinforcements_for_difficulty(0) == 20, "F8: level 1 reinforcements == 20")
	_check(MissionTypes.reinforcements_for_difficulty(9) == 10, "F8: level 10 reinforcements == 10")
	var mid: int = MissionTypes.reinforcements_for_difficulty(4)
	_check(mid >= 14 and mid <= 16, "F8: level 5 reinforcements around 15 (got %d)" % mid)

	var hud_scene := load("res://world/missions/mission_hud.tscn") as PackedScene
	var hud := hud_scene.instantiate() as MissionHud
	add_child(hud)
	hud.set_reinforcements(12, 20)
	_check(hud.reinforcements_label != null and hud.reinforcements_label.text.contains("12/20"), "F8: HUD displays reinforcements 12/20")
	hud.set_pings([{"pos": Vector2(400.0, 400.0), "kind": "enemy", "ttl": 5.0}])
	_check(hud.minimap != null and hud.minimap.pings.size() == 1, "F8: minimap stores ping")
	hud.queue_free()


func _test_f9_trophy_sites() -> void:
	var plan_a := MissionGenerator.generate(12345, 0)
	var plan_b := MissionGenerator.generate(12345, 0)
	var sites_a: Array = plan_a.get("trophy_sites", [])
	var sites_b: Array = plan_b.get("trophy_sites", [])
	_check(sites_a.size() >= TrophySites.MIN_SITES and sites_a.size() <= TrophySites.MAX_SITES, "F9: trophy_sites count in 5..8 (got %d)" % sites_a.size())
	_check(sites_a.size() == sites_b.size(), "F9: deterministic site count for same seed")

	var found_kinds: Dictionary = {}
	var all_match := true
	for i in range(sites_a.size()):
		var sa: Dictionary = sites_a[i]
		var sb: Dictionary = sites_b[i]
		found_kinds[str(sa.get("kind", ""))] = true
		if sa.get("pos", Vector2.ZERO) != sb.get("pos", Vector2.ZERO):
			all_match = false
		var vis := TrophySites.build_site_visual(sa)
		_check(vis != null and vis.get_child_count() > 0, "F9: visual built for %s" % str(sa.get("kind", "")))
		vis.queue_free()
	_check(all_match, "F9: deterministic site positions for same seed")
	for k in TrophySites.SITE_KINDS:
		_check(found_kinds.has(k), "F9: site kind '%s' present" % k)


func _test_f10_medkits_and_stamina() -> void:
	var p := PlayerEntity.new()
	add_child(p)
	_check(p.medkits == PlayerEntity.MAX_MEDKITS, "F10: player starts with 4 medkits")
	p.health = 40.0
	var started := p.try_use_medkit()
	_check(started and p.is_healing, "F10: medkit starts healing")
	p._update_medkit(PlayerEntity.MEDKIT_USE_DURATION + 0.1)
	_check(not p.is_healing and p.medkits == 3 and p.health == p.max_health, "F10: medkit heals to full and decrements count")
	p.refill_medkits()
	_check(p.medkits == PlayerEntity.MAX_MEDKITS, "F10: refill restores medkits to 4")
	p.queue_free()

	var hud_scene := load("res://ui/hud.tscn") as PackedScene
	var hud := hud_scene.instantiate() as InGameHUD
	add_child(hud)
	hud.set_medkits(3, 4, false)
	_check(hud.medkit_label != null and hud.medkit_label.text == "MED: 3/4", "F10: HUD displays MED: 3/4")
	hud.set_medkits(3, 4, true)
	_check(hud.medkit_label != null and hud.medkit_label.text == "HEALING...", "F10: HUD displays HEALING...")
	hud.queue_free()


func _test_f11_teammate_indicators() -> void:
	var hud_scene := load("res://world/missions/mission_hud.tscn") as PackedScene
	var hud := hud_scene.instantiate() as MissionHud
	add_child(hud)
	var cam_rect := Rect2(Vector2(0.0, 0.0), Vector2(1280.0, 720.0))
	var mates: Array[Dictionary] = [
		{"pos": Vector2(200.0, 200.0), "color": Color.RED, "name": "ON_SCREEN"},
		{"pos": Vector2(2500.0, 360.0), "color": Color.BLUE, "name": "BRAVO"},
		{"pos": Vector2(-800.0, 360.0), "color": Color.GREEN, "name": "CHARLIE"},
		{"pos": Vector2(640.0, 1800.0), "color": Color.YELLOW, "name": "DELTA"},
	]
	hud.update_teammate_indicators(mates, cam_rect, Vector2(1280.0, 720.0))
	_check(hud.active_teammate_indicators.size() == 3, "F11: 3 offscreen teammate indicators generated")
	if hud.active_teammate_indicators.size() == 3:
		_check(str(hud.active_teammate_indicators[0].get("name", "")) == "BRAVO", "F11: first indicator name BRAVO")
		_check(str(hud.active_teammate_indicators[1].get("name", "")) == "CHARLIE", "F11: second indicator name CHARLIE")
		_check(str(hud.active_teammate_indicators[2].get("name", "")) == "DELTA", "F11: third indicator name DELTA")
	hud.queue_free()
