extends Node

var _picked_index: int = -1
var _closed_count: int = 0


func _fail(msg: String) -> void:
	push_error("verify_difficulty_screen FAILED: " + msg)
	get_tree().quit(1)


func _ready() -> void:
	var screen := ScreenDifficulty.new()
	add_child(screen)
	screen.difficulty_picked.connect(func(idx: int) -> void: _picked_index = idx)
	screen.closed.connect(func() -> void: _closed_count += 1)

	if screen.level_buttons.size() != 10:
		_fail("Expected 10 level buttons, got %d" % screen.level_buttons.size())
		return

	# Host opens at level 1 (index 0)
	screen.open_screen(0, true)
	if not screen.visible:
		_fail("Screen should be visible after open_screen")
		return
	if screen.confirm_button.disabled:
		_fail("Confirm button should be enabled for host")
		return
	if not screen.title_label.text.contains("РЯДОВОЙ"):
		_fail("Expected РЯДОВОЙ in title, got: " + screen.title_label.text)
		return
	if not screen.monsters_label.text.contains("Зомби"):
		_fail("Expected Зомби in monsters list, got: " + screen.monsters_label.text)
		return

	# Check key unlock tiers
	screen.set_difficulty(2)
	if not screen.title_label.text.contains("СЕРЖАНТ") or not screen.new_monsters_label.text.contains("Бегун"):
		_fail("Tier 3 check failed: %s / %s" % [screen.title_label.text, screen.new_monsters_label.text])
		return

	screen.set_difficulty(4)
	if not screen.title_label.text.contains("КАПИТАН") or not screen.new_monsters_label.text.contains("Крикун") or not screen.new_monsters_label.text.contains("Плевун"):
		_fail("Tier 5 check failed: %s / %s" % [screen.title_label.text, screen.new_monsters_label.text])
		return

	screen.set_difficulty(6)
	if not screen.title_label.text.contains("ПОДПОЛКОВНИК") or not screen.new_monsters_label.text.contains("Болотник") or not screen.new_monsters_label.text.contains("Подрывник"):
		_fail("Tier 7 check failed: %s / %s" % [screen.title_label.text, screen.new_monsters_label.text])
		return

	screen.set_difficulty(8)
	if not screen.title_label.text.contains("ГЕНЕРАЛ") or not screen.new_monsters_label.text.contains("Танк-мутант") or not screen.new_monsters_label.text.contains("Королева гнезда"):
		_fail("Tier 9 check failed: %s / %s" % [screen.title_label.text, screen.new_monsters_label.text])
		return

	screen.set_difficulty(9)
	if not screen.title_label.text.contains("МАРШАЛ") or not screen.new_monsters_label.text.contains("Новых видов"):
		_fail("Tier 10 check failed: %s / %s" % [screen.title_label.text, screen.new_monsters_label.text])
		return

	# Host confirms level 10 (index 9)
	screen.confirm_button.pressed.emit()
	if _picked_index != 9:
		_fail("Expected difficulty_picked(9), got %d" % _picked_index)
		return
	if screen.visible:
		_fail("Screen should close after confirm")
		return

	# Client view is read-only
	screen.open_screen(4, false)
	if not screen.confirm_button.disabled:
		_fail("Confirm button should be disabled for client")
		return

	print("verify_difficulty_screen PASSED")
	get_tree().quit(0)
