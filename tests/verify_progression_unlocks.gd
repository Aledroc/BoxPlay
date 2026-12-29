extends Node

var _failures: Array[String] = []


func _ready() -> void:
	_check_rank_table()
	_check_weapon_rank_alignment()
	_check_unlock_progression_with_xp()
	_check_trophy_sample_counts()

	if _failures.is_empty():
		print("PASS: verify_progression_unlocks (all checks passed)")
		get_tree().quit(0)
	else:
		for f in _failures:
			push_error("FAIL: " + f)
		print("FAIL: verify_progression_unlocks (%d failures)" % _failures.size())
		get_tree().quit(1)


func _assert(cond: bool, msg: String) -> void:
	if not cond:
		_failures.append(msg)


func _check_rank_table() -> void:
	var table: Array[Dictionary] = ProgressionData.RANK_TABLE
	_assert(table.size() == 25, "Expected 25 ranks in RANK_TABLE, got %d" % table.size())
	_assert(ProgressionData.MAX_RANK == 25, "Expected MAX_RANK == 25, got %d" % ProgressionData.MAX_RANK)

	var seen_titles: Dictionary = {}
	var prev_xp: int = -1
	for i in range(table.size()):
		var entry: Dictionary = table[i]
		var rank: int = int(entry.get("rank", -1))
		var xp: int = int(entry.get("xp_required", -1))
		var title: String = String(entry.get("title", "")).strip_edges()

		_assert(rank == i + 1, "Rank index mismatch at %d: got rank %d" % [i, rank])
		_assert(not title.is_empty(), "Empty title for rank %d" % rank)
		_assert(not seen_titles.has(title), "Duplicate title '%s' at rank %d" % [title, rank])
		seen_titles[title] = true

		if i == 0:
			_assert(xp == 0, "Rank 1 should require 0 XP, got %d" % xp)
		else:
			_assert(xp > prev_xp, "XP curve not strictly monotonic at rank %d: %d <= %d" % [rank, xp, prev_xp])
		prev_xp = xp

	print("Checked 25 ranks: unique titles=%d, max_xp=%d" % [seen_titles.size(), prev_xp])


func _check_weapon_rank_alignment() -> void:
	var ids: Array[String] = WeaponData.get_all_ids()
	_assert(ids.size() == 25, "Expected 25 weapons in WeaponData.WEAPONS, got %d" % ids.size())

	var mismatches: int = 0
	for wid in ids:
		var entry: Dictionary = WeaponData.WEAPONS[wid] as Dictionary
		var weapon_rank: int = int(entry.get("rank", -1))
		var prog_rank: int = ProgressionData.get_required_rank_for_item(wid)
		if weapon_rank != prog_rank:
			mismatches += 1
			_assert(false, "Weapon '%s' rank mismatch: WeaponData=%d vs ProgressionData=%d" % [wid, weapon_rank, prog_rank])

	print("Checked %d weapons: mismatches=%d" % [ids.size(), mismatches])


func _check_unlock_progression_with_xp() -> void:
	var backup_progress: Dictionary = SaveData.progress.duplicate(true)

	# Reset to rank 1 in memory (no save to disk)
	SaveData.progress = {
		"version": SaveData.PROGRESS_VERSION,
		"rank": 1,
		"xp": 0,
		"unlocked_ids": ProgressionData.get_unlocks_up_to_rank(1),
		"trophies": {"dogtag": 0, "intel": 0, "blackbox": 0},
		"upgrades": {},
		"stats": {}
	}

	_assert(SaveData.get_rank() == 1, "Expected rank 1 after reset, got %d" % SaveData.get_rank())
	_assert(SaveData.is_unlocked("m16a1"), "m16a1 should be unlocked at rank 1")
	_assert(SaveData.is_unlocked("m1911"), "m1911 should be unlocked at rank 1")
	_assert(SaveData.is_unlocked("m26"), "m26 should be unlocked at rank 1")

	var locked_weapons: Array[String] = ["m1_carbine", "m14", "ak47", "m72_law", "m67_recoilless"]
	for wid in locked_weapons:
		_assert(not SaveData.is_unlocked(wid), "Weapon '%s' should be locked at rank 1" % wid)

	var xp_r2: int = int(ProgressionData.get_rank_entry(2)["xp_required"])
	var xp_r14: int = int(ProgressionData.get_rank_entry(14)["xp_required"])
	var xp_r23: int = int(ProgressionData.get_rank_entry(23)["xp_required"])
	var xp_r25: int = int(ProgressionData.get_rank_entry(25)["xp_required"])

	# Gain XP to reach rank 2 -> m1_carbine unlocks
	SaveData.add_xp(xp_r2, false)
	_assert(SaveData.get_rank() == 2, "Expected rank 2 at %d XP, got %d" % [xp_r2, SaveData.get_rank()])
	_assert(SaveData.is_unlocked("m1_carbine"), "m1_carbine should be unlocked at rank 2")
	_assert(not SaveData.is_unlocked("m14"), "m14 should still be locked at rank 2")

	# Gain XP to reach rank 14 -> ak47 unlocks, m67_recoilless still locked
	SaveData.add_xp(xp_r14 - xp_r2, false)
	_assert(SaveData.get_rank() == 14, "Expected rank 14 at %d XP, got %d" % [xp_r14, SaveData.get_rank()])
	_assert(SaveData.is_unlocked("ak47"), "ak47 should be unlocked at rank 14")
	_assert(not SaveData.is_unlocked("m67_recoilless"), "m67_recoilless should still be locked at rank 14")

	# Gain XP to reach rank 23 -> m67_recoilless unlocks
	SaveData.add_xp(xp_r23 - xp_r14, false)
	_assert(SaveData.get_rank() == 23, "Expected rank 23 at %d XP, got %d" % [xp_r23, SaveData.get_rank()])
	_assert(not SaveData.is_unlocked("m67_recoilless"), "m67_recoilless should be locked at rank 23")
	_assert(not SaveData.is_unlocked("m72_law"), "m72_law should be locked at rank 23")
	SaveData.add_xp(xp_r25-xp_r23,false)
	_assert(SaveData.is_unlocked("m67_recoilless") and SaveData.is_unlocked("m72_law"), "late gear is available by rank 25")

	# Restore original SaveData.progress
	SaveData.progress = backup_progress
	print("Checked XP unlock progression and restored SaveData.progress")


func _check_trophy_sample_counts() -> void:
	var expected: Dictionary = {
		0: 6,
		3: 8,
		6: 10,
		9: 12,
	}
	var plan: Dictionary = {
		"map_width": 2400.0,
		"map_height": 2400.0,
		"landing_pos": Vector2(560.0, 560.0),
		"water_bodies": [],
		"rivers": [],
		"obstacles": [],
		"trails": [],
		"stations": [],
	}

	for diff in expected.keys():
		var want: int = int(expected[diff])
		var sites: Array[Dictionary] = TrophySites.generate(12345 + diff, plan, diff)
		var total_samples: int = 0
		for site in sites:
			total_samples += int(site.get("count", 1))
		_assert(total_samples == want, "TrophySites.generate diff=%d expected %d samples, got %d (sites=%d)" % [diff, want, total_samples, sites.size()])
		print("TrophySites diff=%d -> %d samples across %d sites" % [diff, total_samples, sites.size()])
