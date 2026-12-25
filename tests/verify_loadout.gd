extends Node2D

## Verifies LoadoutScreen (§13, E12, §17.8):
##  1. 4 player cards (name, rank, ready/waiting/empty status)
##  2. 4 stratagem cards showing combo arrows, cooldown and uses
##  3. Duplicate stratagem warning ("уже у <Name>")
##  4. Ready status reset when changing weapon or stratagem
##  5. Sync through NetworkManager -> StratagemController.configure()

const LOADOUT_SCENE := preload("res://ui/loadout_screen.tscn")

var _failed: bool = false
var _last_ready_signal: Variant = null
var _ready_signal_count: int = 0
var _last_loadout_strats: Array = []


func _check(cond: bool, msg: String) -> void:
	if not cond:
		_failed = true
		push_error("ASSERTION FAILED: " + msg)


func _collect_text(node: Node) -> String:
	var parts: Array[String] = []
	if node is Label:
		parts.append((node as Label).text)
	for child in node.get_children():
		parts.append(_collect_text(child))
	return " ".join(parts)


func _ready() -> void:
	print("--- VERIFYING LOADOUT SCREEN (E12) ---")
	call_deferred("_run_tests")


func _run_tests() -> void:
	var screen := LOADOUT_SCENE.instantiate() as LoadoutScreen
	_check(screen != null, "loadout_screen.tscn must instantiate LoadoutScreen")
	if screen == null:
		get_tree().quit(1)
		return
	var layer := CanvasLayer.new()
	add_child(layer)
	layer.add_child(screen)
	await get_tree().process_frame

	screen.ready_changed.connect(func(flag: bool) -> void:
		_last_ready_signal = flag
		_ready_signal_count += 1
	)
	screen.loadout_changed.connect(func(_weapons: Array, strats: Array) -> void:
		_last_loadout_strats = strats.duplicate()
	)

	# 1. Roster with 2 players (player 2 also has turret_m60).
	var roster := {
		1: {"name": "Aledroc", "rank": 5, "ready": false, "stratagems": ["turret_m60", "napalm_f4", "m60", "artillery_105"]},
		2: {"name": "Ranger", "rank": 3, "ready": true, "stratagems": ["turret_m60", "b52", "m79", "jeep_m151"]}
	}
	screen.open_loadout(roster, 1)
	await get_tree().process_frame

	_check(screen.visible, "LoadoutScreen must be visible after open_loadout()")
	_check(screen.player_cards.size() == 4, "Must render 4 player cards, got %d" % screen.player_cards.size())
	var card1_txt := _collect_text(screen.player_cards[0])
	var card2_txt := _collect_text(screen.player_cards[1])
	var card3_txt := _collect_text(screen.player_cards[2])
	_check(card1_txt.contains("Aledroc") and card1_txt.contains("РАНГ 5") and card1_txt.contains("НЕ ГОТОВ"),
		"Card 1 must show name, rank and waiting status, got: " + card1_txt)
	_check(card2_txt.contains("Ranger") and card2_txt.contains("РАНГ 3") and card2_txt.contains("ГОТОВ"),
		"Card 2 must show name, rank and ready status, got: " + card2_txt)
	_check(card3_txt.contains("ПУСТО"),
		"Card 3 must show empty status, got: " + card3_txt)

	# 2. 4 stratagem cards with combo arrows, cooldown, uses.
	_check(screen.stratagem_cards.size() == 4, "Must render 4 stratagem cards")
	var expected_combo := StratagemData.format_combo(StratagemData.get_stratagem("turret_m60")["combo"])
	var sc0_txt := _collect_text(screen.stratagem_cards[0])
	_check(sc0_txt.contains(expected_combo),
		"Stratagem card 0 must show combo arrows %s, got: %s" % [expected_combo, sc0_txt])
	# Compact squad cards show combo/cooldown; the full selected card shows
	# uses and actual cooldown without pushing the confirmed squad off-screen.
	screen._open_stratagem(0)
	_check(screen._drawer_detail.text.contains("КД:") and screen._drawer_detail.text.contains("Заряды:"),
		"Stratagem detail must show cooldown and uses, got: " + screen._drawer_detail.text)
	screen._drawer.hide()

	# 3. Duplicate warning for turret_m60 (already owned by Ranger).
	_check(screen.duplicate_labels[0].visible and screen.duplicate_labels[0].text == "уже у Ranger",
		"Duplicate label must show 'уже у Ranger', got visible=%s text='%s'"
			% [str(screen.duplicate_labels[0].visible), screen.duplicate_labels[0].text])
	_check(not screen.duplicate_labels[1].visible,
		"Non-duplicate stratagem must not show duplicate warning")

	# 4. Changing stratagem clears duplicate warning and resets ready.
	screen.is_ready = true
	_ready_signal_count = 0
	_last_ready_signal = null
	screen.set_stratagem(0, "turret_m2")
	_check(not screen.is_ready, "Changing stratagem must reset is_ready to false")
	_check(_ready_signal_count == 1 and _last_ready_signal == false,
		"Changing stratagem while ready must emit ready_changed(false)")
	_check(not screen.duplicate_labels[0].visible,
		"Duplicate warning must disappear after switching off turret_m60")
	_check(_last_loadout_strats.size() == 4 and str(_last_loadout_strats[0]) == "turret_m2",
		"loadout_changed must emit updated stratagems")

	# 5. NetworkManager -> StratagemController integration.
	var nm := get_node_or_null("/root/NetworkManager")
	_check(nm != null, "NetworkManager autoload must exist")
	if nm:
		var chosen := ["turret_m2", "b52", "m79", "jeep_m151"]
		nm.report_loadout_ready(1, true, ["shotgun", "railgun", "barrel", "grenade"], chosen)
		var synced: Array[String] = nm.get_local_stratagems()
		_check(synced.size() == 4 and synced[0] == "turret_m2" and synced[3] == "jeep_m151",
			"NetworkManager.get_local_stratagems() must return chosen stratagems, got %s" % str(synced))
		var sc := StratagemController.new()
		sc.configure(synced)
		for sid in chosen:
			_check(sc.slots.has(sid), "StratagemController.slots must contain " + sid)
		sc.free()

	if _failed:
		printerr("\n>>> LOADOUT TESTS FAILED! <<<")
		get_tree().quit(1)
		return

	print("ALL LOADOUT CHECKS PASSED")
	get_tree().quit(0)
