extends SceneTree

const TEST_PATH: String = "user://_test_safe_cfg.cfg"
const TEST_BAK_PATH: String = "user://_test_safe_cfg.cfg.bak"

var _failed: int = 0


func _init() -> void:
	_run()
	_cleanup()
	quit(_failed)


func _check(cond: bool, msg: String) -> void:
	if cond:
		print("PASS: ", msg)
	else:
		_failed += 1
		push_error("FAIL: " + msg)


func _run() -> void:
	_cleanup()

	# 1. First save creates main file.
	var cfg1 := ConfigFile.new()
	cfg1.set_value("progress", "rank", 5)
	cfg1.set_value("progress", "xp", 1234)
	cfg1.set_value("progress", "samples", {"dogtag": 7, "intel": 3, "blackbox": 1})
	cfg1.set_value("progress", "unlocked", ["gun_a", "gun_b"])
	cfg1.set_value("progress", "upgrades", {"pistol": 2})
	cfg1.set_value("bestiary", "kills", {"zombie": 42})
	cfg1.set_value("leaderboard", "high_scores", [{"name": "Ace", "score": 9001}])
	_check(SafeConfigStorage.save_config(cfg1, TEST_PATH) == OK, "Initial atomic save succeeds")
	_check(FileAccess.file_exists(TEST_PATH), "Main file exists after first save")

	# 2. Second save creates .bak with previous version.
	var cfg2 := ConfigFile.new()
	cfg2.set_value("progress", "rank", 6)
	cfg2.set_value("progress", "xp", 2000)
	_check(SafeConfigStorage.save_config(cfg2, TEST_PATH) == OK, "Second atomic save succeeds")
	_check(FileAccess.file_exists(TEST_BAK_PATH), "Backup .bak exists after second save")

	# 3. Corrupt main file -> load_config recovers from .bak (which has rank 5).
	var bad := FileAccess.open(TEST_PATH, FileAccess.WRITE)
	bad.store_string("CORRUPTED{{{[[[")
	bad.close()
	var recovered := SafeConfigStorage.load_config(TEST_PATH)
	_check(recovered != null, "Recovered ConfigFile from .bak after corruption")
	if recovered != null:
		_check(int(recovered.get_value("progress", "rank", 0)) == 5, "Recovered rank matches backup")
		_check(int(recovered.get_value("progress", "xp", 0)) == 1234, "Recovered xp matches backup")
		var kills: Dictionary = recovered.get_value("bestiary", "kills", {})
		_check(int(kills.get("zombie", 0)) == 42, "Recovered bestiary_kills matches backup")

	# 4. Versioned backup creation.
	var bak_file := SafeConfigStorage.create_versioned_backup(TEST_PATH, "0.9.test")
	_check(not bak_file.is_empty() and FileAccess.file_exists(bak_file), "Versioned backup created")
	if not bak_file.is_empty():
		DirAccess.remove_absolute(ProjectSettings.globalize_path(bak_file))


func _cleanup() -> void:
	for p in [TEST_PATH, TEST_BAK_PATH, TEST_PATH + ".tmp"]:
		var abs_p := ProjectSettings.globalize_path(p)
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(abs_p)
