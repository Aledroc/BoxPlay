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
		if screen._stratagem_icons.size() != 4:
			push_error("Expected 4 _stratagem_icons, got %d" % screen._stratagem_icons.size())
			failed += 1
		else:
			for i in range(4):
				if screen._stratagem_icons[i].texture == null:
					push_error("LoadoutScreen icon slot %d has null texture" % i)
					failed += 1
		screen.queue_free()

	if failed > 0:
		push_error("STRATAGEM ICON CHECKS FAILED: %d errors" % failed)
		get_tree().quit(1)
		return

	print("ALL STRATAGEM ICON CHECKS PASSED (%d icons)" % all_ids.size())
	get_tree().quit(0)
