extends Node

var _failures: int = 0


func _assert(cond: bool, msg: String) -> void:
	if not cond:
		_failures += 1
		push_error("ASSERT FAILED: " + msg)
	else:
		print("OK: " + msg)


func _ready() -> void:
	call_deferred("_run")


func _run() -> void:
	_test_rank_table()
	_test_xp_calculation()
	_test_savedata_xp_promotion()
	_test_debrief_screen()

	if _failures > 0:
		printerr("PROGRESSION TESTS FAILED: %d" % _failures)
		get_tree().quit(1)
	else:
		print("ALL PROGRESSION TESTS PASSED")
		get_tree().quit(0)


func _test_rank_table() -> void:
	_assert(ProgressionData.RANK_TABLE.size() == ProgressionData.MAX_RANK, "RANK_TABLE has 25 entries")
	var prev_xp := -1
	for i in range(ProgressionData.RANK_TABLE.size()):
		var e: Dictionary = ProgressionData.RANK_TABLE[i]
		_assert(int(e.get("rank", 0)) == i + 1, "Rank numbering contiguous at %d" % (i + 1))
		var req := int(e.get("xp_required", -1))
		_assert(req > prev_xp, "XP threshold strictly increasing at rank %d" % (i + 1))
		prev_xp = req

	_assert(String(ProgressionData.get_rank_entry(2).get("unlock_id", "")) == "m1_carbine", "Rank 2 unlocks m1_carbine")
	_assert(String(ProgressionData.get_rank_entry(3).get("unlock_id", "")) == "mg_turret", "Rank 3 unlocks mg_turret")
	_assert(String(ProgressionData.get_rank_entry(5).get("unlock_id", "")) == "napalm", "Rank 5 unlocks napalm")
	_assert(String(ProgressionData.get_rank_entry(8).get("unlock_id", "")) == "m60", "Rank 8 unlocks m60")
	_assert(String(ProgressionData.get_rank_entry(12).get("unlock_id", "")) == "ac47_spooky", "Rank 12 unlocks ac47_spooky")
	_assert(String(ProgressionData.get_rank_entry(20).get("unlock_id", "")) == "b52_carpet", "Rank 20 unlocks b52_carpet")


func _test_xp_calculation() -> void:
	var res := ProgressionData.calculate_mission_xp({
		"difficulty_index": 0,
		"completed_objectives": 3,
		"modifier_count": 2,
		"deaths": 2
	})
	_assert(int(res["base_per_objective"]) == 100, "Base XP at diff 0 is 100")
	_assert(int(res["objective_xp"]) == 300, "Objective XP = 300")
	_assert(int(res["modifier_bonus"]) == 80, "Modifier bonus = 80")
	_assert(int(res["subtotal"]) == 380, "Subtotal = 380")
	_assert(is_equal_approx(float(res["death_penalty_pct"]), 0.10), "2 deaths = 10% penalty")
	_assert(int(res["death_penalty"]) == 38, "Death penalty = 38")
	_assert(int(res["total_xp"]) == 342, "Total XP = 342")

	var capped := ProgressionData.calculate_mission_xp({
		"difficulty_index": 0,
		"completed_objectives": 1,
		"modifier_count": 0,
		"deaths": 99
	})
	_assert(is_equal_approx(float(capped["death_penalty_pct"]), 0.50), "Death penalty clamped at 50%")
	_assert(int(capped["total_xp"]) == 50, "Total XP after 50% cap = 50")


func _test_savedata_xp_promotion() -> void:
	var sd := get_node_or_null("/root/SaveData")
	_assert(sd != null, "SaveData autoload available")
	if sd == null:
		return
	var backup: Dictionary = sd.progress.duplicate(true)
	sd.progress = SaveData._default_progress()

	var r1: Dictionary = sd.add_xp(650, false)
	_assert(bool(r1["ranked_up"]), "Adding 650 XP promotes player")
	_assert(int(r1["new_rank"]) == 3, "650 XP reaches rank 3")
	_assert(sd.get_rank() == 3, "SaveData.get_rank() == 3")
	_assert(sd.is_unlocked("m1_carbine"), "m1_carbine unlocked at rank 3")
	_assert(sd.is_unlocked("mg_turret"), "mg_turret unlocked at rank 3")

	var r2: Dictionary = sd.add_xp(0, false)
	_assert(not bool(r2["ranked_up"]), "Adding 0 XP does not re-promote")
	_assert(sd.get_unlocked_ids().size() == 2, "Unlocks are not duplicated")

	sd.progress = backup


func _test_debrief_screen() -> void:
	var scene := load("res://screens/screen_debrief.tscn") as PackedScene
	_assert(scene != null, "screen_debrief.tscn loaded")
	if scene == null:
		return
	var debrief := scene.instantiate() as ScreenDebrief
	add_child(debrief)
	debrief.setup_mission_debrief({
		"success": true,
		"time_elapsed": 125.0,
		"kills": 42,
		"deaths": 1,
		"friendly_fire_kills": 3,
		"extracted_trophies": {"dogtag": 7, "intel": 2, "blackbox": 1},
		"difficulty_index": 2,
		"completed_objectives": 3,
		"total_objectives": 3,
		"modifier_count": 1,
		"xp_breakdown": {
			"objective_xp": 510,
			"modifier_bonus": 70,
			"death_penalty": 29,
			"total_xp": 551
		},
		"rank_result": {
			"old_rank": 1,
			"new_rank": 2,
			"old_xp": 0,
			"new_xp": 551,
			"xp_gained": 551,
			"ranked_up": true,
			"newly_unlocked": [{"rank": 2, "id": "m1_carbine", "name": "M1 Carbine"}]
		}
	})

	_assert(debrief.title_label.text == "ЭВАКУАЦИЯ УСПЕШНА", "Debrief title shows evacuation success")
	_assert(debrief.score_label.text == "+551 XP", "Debrief score label shows +551 XP")
	_assert(debrief.wave_reached_label.text == "Дружественный огонь: 3 — Командование недовольно", "Friendly fire message matches §11.3")
	_assert(debrief._mission_dossier.find_child("Trophy_dogtag",true,false).text=="7" and debrief._mission_dossier.find_child("Trophy_intel",true,false).text=="2" and debrief._mission_dossier.find_child("Trophy_blackbox",true,false).text=="1", "Debrief shows all 3 trophy counts")

	var found_rank_up := false
	for child in debrief._mission_dossier.find_children("*","Label",true,false):
		if child is Label and "ПОВЫШЕНИЕ ДО РАНГА 2" in child.text and "M1 Carbine" in child.text:
			found_rank_up = true
	_assert(found_rank_up, "Debrief shows rank-up and unlock notification")
	debrief.queue_free()
