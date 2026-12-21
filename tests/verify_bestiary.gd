extends Node

const ZOMBIE_SCENE: PackedScene = preload("res://entities/zombie.tscn")
const EXPECTED_IDS: Array[String] = [
	"zombie", "runner", "screamer", "spitter",
	"swamper", "bomber", "devil", "tank", "queen"
]

var _failed: bool = false


func _ready() -> void:
	var sd := get_node_or_null("/root/SaveData")
	if not sd:
		_fail("SaveData autoload missing")
		get_tree().quit(1)
		return

	var backup_kills: Dictionary = sd.bestiary_kills.duplicate(true)

	# 1. Verify all 9 entries in Bestiary
	var entries := Bestiary.all_entries()
	_check(entries.size() == 9, "Bestiary should have 9 entries, got %d" % entries.size())
	for eid in EXPECTED_IDS:
		_check(Bestiary.has_entry(eid), "Missing bestiary entry: %s" % eid)
		var entry := Bestiary.get_entry(eid)
		_check(String(entry.get("name", "")) != "", "Entry %s missing name" % eid)
		_check(String(entry.get("weakness", "")) != "", "Entry %s missing weakness" % eid)
		_check(String(entry.get("lore", "")) != "", "Entry %s missing lore" % eid)
		_check(int(entry.get("hp", 0)) > 0, "Entry %s hp should be > 0" % eid)

	# 2. Reset and verify locked state
	sd.reset_bestiary(false)
	_check(sd.get_unlocked_bestiary_count() == 0, "Expected 0 unlocked after reset")
	_check(not sd.is_monster_unlocked("zombie"), "Zombie should be locked after reset")

	# 3. Instantiating ZombieEntity and calling die() unlocks zombie in SaveData
	var z := ZOMBIE_SCENE.instantiate() as ZombieEntity
	add_child(z)
	z.die()
	_check(sd.is_monster_unlocked("zombie"), "Zombie should be unlocked after die()")
	_check(sd.get_monster_kills("zombie") == 1, "Zombie kills should be 1, got %d" % sd.get_monster_kills("zombie"))
	z.queue_free()

	# 4. Second kill increments count and is not a new unlock
	var second_unlock: bool = sd.record_monster_kill("zombie", false)
	_check(not second_unlock, "Second kill should return false for is_new_unlock")
	_check(sd.get_monster_kills("zombie") == 2, "Zombie kills should be 2, got %d" % sd.get_monster_kills("zombie"))

	# 5. Verify ScreenBestiary UI
	var screen := ScreenBestiary.new()
	add_child(screen)
	var closed_flag := [false]
	screen.closed.connect(func(): closed_flag[0] = true)

	screen.open_screen("zombie")
	_check(screen.visible, "ScreenBestiary should be visible after open_screen()")
	_check(screen.header_label.text.contains("1 / 9"), "Header should show 1 / 9, got: %s" % screen.header_label.text)
	_check(screen.kills_label.text.contains("2"), "Kills label should show 2, got: %s" % screen.kills_label.text)
	_check(screen.lore_label.text.contains("Агента Пурпурного"), "Zombie lore should be shown")

	screen.select_monster("queen")
	_check(screen.lore_label.text.contains("ЗАСЕКРЕЧЕНО"), "Locked queen should show ЗАСЕКРЕЧЕНО")
	_check(screen.name_label.text == "ЗАСЕКРЕЧЕНО", "Locked queen name should be ЗАСЕКРЕЧЕНО")

	screen.close_screen()
	_check(not screen.visible, "ScreenBestiary should be hidden after close_screen()")
	_check(closed_flag[0], "closed signal should emit on close_screen()")
	screen.queue_free()

	# Restore user's original bestiary state in memory and on disk
	sd.bestiary_kills = backup_kills
	sd.save_data()

	if _failed:
		get_tree().quit(1)
	else:
		print("PASS: verify_bestiary")
		get_tree().quit(0)


func _check(cond: bool, msg: String) -> void:
	if not cond:
		_fail(msg)


func _fail(msg: String) -> void:
	_failed = true
	printerr("FAIL: verify_bestiary: " + msg)
