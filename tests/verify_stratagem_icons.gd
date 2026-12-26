extends Node

## Headless verification for E13: stratagem, turret & trophy icons + LoadoutScreen binding.

const LOADOUT_SCENE := preload("res://ui/loadout_screen.tscn")


func _ready() -> void:
	var all_ids: Array[String] = []
	for key in StratagemData.STRATAGEMS.keys():
		all_ids.append(str(key))
	for tid in StratagemData.TROPHY_IDS:
		all_ids.append(tid)

	var failed := 0
	for id in all_ids:
		var path := StratagemData.get_icon_path(id)
		if not ResourceLoader.exists(path):
			push_error("Missing icon resource: %s" % path)
			failed += 1
			continue
		var tex := StratagemData.load_icon(id)
		if tex == null:
			push_error("Failed to load icon texture: %s" % path)
			failed += 1
			continue
		if tex.get_size() != Vector2(128, 128):
			push_error("Unexpected icon size for %s: %s" % [id, str(tex.get_size())])
			failed += 1
			continue
		var img := tex.get_image()
		if img == null or img.get_pixel(64, 64).a <= 0.0:
			push_error("Icon appears empty at center: %s" % id)
			failed += 1

	if failed == 0:
		var screen: LoadoutScreen = LOADOUT_SCENE.instantiate()
		add_child(screen)
		await get_tree().process_frame
		screen.open_loadout({
			1: {"name": "Alpha", "rank": 1, "ready": false, "stratagems": ["turret_m60", "napalm_f4", "m60", "artillery_105"]}
		}, 1)
		await get_tree().process_frame
		if screen._cards[0].stratagems.size() != 4:
			push_error("Expected 4 stratagem slots, got %d" % screen._cards[0].stratagems.size())
			failed += 1
		else:
			for i in range(4):
				if screen._cards[0].stratagems[i].icon.texture == null:
					push_error("LoadoutScreen icon slot %d has null texture" % i)
					failed += 1
		screen._open_stratagem(0)
		if screen._drawer_list.get_child_count()!=StratagemData.STRATAGEMS.size():
			push_error("Missing field catalogue entries")
			failed+=1
		for id in StratagemData.STRATAGEMS:
			screen._inspect(id)
			if screen._strategy_preview.get("item_id")!=id or screen._drawer_pick.disabled!=(id in StratagemData.get_general_ids()):
				push_error("Invalid preview or slot eligibility: "+str(id))
				failed+=1
		screen.queue_free()

	# The same icons must be readable in the actual mission radio panel.
	var hud := MissionHud.new()
	add_child(hud)
	var ctrl := StratagemController.new()
	add_child(ctrl)
	ctrl.configure(["turret_m60", "napalm_f4", "m60", "artillery_105"])
	hud.update_stratagem_ui(ctrl)
	for i in 4: await get_tree().process_frame
	var closed_size := hud._stratagem_panel.size
	if closed_size.x > 150.0 or closed_size.y > 28.0:
		push_error("Idle radio hint is not compact: %s" % closed_size)
		failed += 1
	ctrl.set_menu_open(true)
	hud.update_stratagem_ui(ctrl)
	for i in 4: await get_tree().process_frame
	var panel := hud._stratagem_panel
	var bound := get_viewport().get_visible_rect().size
	var radio_icons := 0
	for row in hud._stratagem_list.get_children():
		for child in row.get_children():
			if child is TextureRect and child.texture != null: radio_icons += 1
	if radio_icons != ctrl.slots.size() or panel.position.y + panel.size.y > bound.y - 62.0 or panel.size.x > 296.0 or panel.size.y > 210.0:
		push_error("Radio panel clipped or icons missing: %d / %d, panel %s, viewport %s" % [radio_icons, ctrl.slots.size(), panel.get_rect(), bound])
		failed += 1
	var full_h := panel.size.y
	ctrl.set_menu_open(false)
	hud.update_stratagem_ui(ctrl)
	for i in 4: await get_tree().process_frame
	if not panel.size.is_equal_approx(closed_size):
		push_error("Release Ctrl did not collapse radio panel")
		failed += 1
	ctrl.armed_stratagem_id = "napalm_f4"
	ctrl.menu_open = false
	hud.update_stratagem_ui(ctrl)
	for i in 4: await get_tree().process_frame
	if panel.size.y >= full_h * .40:
		push_error("Armed banner did not shrink: %s vs %s" % [panel.size.y, full_h])
		failed += 1
	if StratagemData.category_color("m60") == StratagemData.category_color("turret_m60") or StratagemData.category_color("napalm_f4") == StratagemData.category_color("turret_m60"):
		push_error("Category palette must distinguish equipment, strikes and turrets")
		failed += 1

	if failed > 0:
		push_error("STRATAGEM ICON CHECKS FAILED: %d errors" % failed)
		get_tree().quit(1)
		return

	print("ALL STRATAGEM ICON CHECKS PASSED (%d icons)" % all_ids.size())
	get_tree().quit(0)
