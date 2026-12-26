extends Node

func _ready() -> void:
	var failures := 0
	if OysterLoreData.NPCS.size() != 4:
		print("FAIL: expected 4 NPCs, got %d" % OysterLoreData.NPCS.size())
		failures += 1
	if OysterLoreData.DRINKS.size() != 10:
		print("FAIL: expected 10 drinks, got %d" % OysterLoreData.DRINKS.size())
		failures += 1
	if OysterLoreData.BUFFS.size() != 12:
		print("FAIL: expected 12 buffs, got %d" % OysterLoreData.BUFFS.size())
		failures += 1
	if OysterLoreData.MAX_MUGS_PER_LOBBY != 3:
		print("FAIL: expected MAX_MUGS_PER_LOBBY=3")
		failures += 1

	var hub := OysterBarHub.new()
	add_child(hub)
	hub.set_offer("АРМРЕСТЛИНГ", "Боец #2", 12.0)
	hub.open_npc_talk("counter")
	hub.open_npc_drinks("mai_lan")
	hub.clear_offer()

	var duel: Control = preload("res://ui/oyster_duel.gd").new()
	add_child(duel)
	duel.start_round()
	duel.sync({"time": 1.2, "balance": 0.35})
	duel.finish("ПОБЕДА!")

	var uno: Control = preload("res://ui/delta9_table.gd").new()
	add_child(uno)

	# Проверка визуальных эффектов для всех 10 напитков
	for d in OysterLoreData.DRINKS:
		var vis := OysterLoreData.get_drink_visual(String(d.get("id", "")))
		if not vis.has("tint") or not vis.has("sway") or not vis.has("chroma") or not vis.has("double_vision") or not vis.has("vignette"):
			print("FAIL: invalid visual for drink %s" % String(d.get("id", "")))
			failures += 1

	# Проверка пивной игры: рандомные неслужебные клавиши, опьянение и бармен с кувшином
	var foam: Control = preload("res://ui/oyster_party.gd").new()
	foam.mode = "foam"
	foam.skin = "boxhead"
	foam.names = ["Игрок 1", "Игрок 2"]
	foam.seat = 0
	add_child(foam)
	if foam.active_keys.size() != 4:
		print("FAIL: foam active_keys size=%d" % foam.active_keys.size())
		failures += 1
	var first_keys: Array = foam.active_keys.duplicate()
	foam._randomize_keys(true)
	if foam.active_keys == first_keys:
		print("FAIL: foam keys did not change after randomize")
		failures += 1
	for k in foam.active_keys:
		if not foam.SAFE_KEY_POOL.has(k):
			print("FAIL: unsafe key in foam active_keys: %d" % k)
			failures += 1
	foam.sync({"time": 12.0, "alive": [true, true], "finished": false, "winner": -1})
	if foam._drunk_level <= 0.0:
		print("FAIL: foam drunk_level did not rise")
		failures += 1
	if not is_instance_valid(foam._bartender_node) or not is_instance_valid(foam._pitcher):
		print("FAIL: foam bartender or pitcher missing")
		failures += 1

	print("OYSTER_BAR_HUB_RESULT failures=%d" % failures)
	await get_tree().process_frame
	get_tree().quit(failures)
