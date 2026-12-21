extends Node

var _failures: int = 0


func _ready() -> void:
	_run_checks()
	if _failures > 0:
		push_error("F4 WEAPON ASSETS CHECKS FAILED: %d failures" % _failures)
		get_tree().quit(1)
	else:
		print("ALL F4 WEAPON ASSETS CHECKS PASSED")
		get_tree().quit(0)


func _expect(cond: bool, msg: String) -> void:
	if not cond:
		push_error("FAIL: " + msg)
		_failures += 1


func _has_opaque_pixel(img: Image) -> bool:
	var w: int = img.get_width()
	var h: int = img.get_height()
	for y: int in range(0, h, maxi(1, h / 16)):
		for x: int in range(0, w, maxi(1, w / 32)):
			if img.get_pixel(x, y).a > 0.5:
				return true
	return false


func _run_checks() -> void:
	var ids: Array[String] = WeaponData.get_all_ids()
	_expect(ids.size() == 24, "Expected 24 weapons in WeaponData, got %d" % ids.size())

	for id: String in ids:
		var icon_path: String = WeaponData.get_icon_path(id)
		var sprite_path: String = WeaponData.get_sprite_path(id)
		var data: Dictionary = WeaponData.get_weapon(id)

		_expect(icon_path != "", "icon_path empty for %s" % id)
		_expect(sprite_path != "", "sprite_path empty for %s" % id)
		_expect(String(data.get("icon_path", "")) == icon_path, "get_weapon icon_path mismatch for %s" % id)
		_expect(String(data.get("sprite_path", "")) == sprite_path, "get_weapon sprite_path mismatch for %s" % id)

		var icon_tex: Texture2D = ResourceLoader.load(icon_path) as Texture2D
		_expect(icon_tex != null, "Failed to load icon texture for %s (%s)" % [id, icon_path])
		if icon_tex != null:
			var icon_img: Image = icon_tex.get_image()
			_expect(icon_img != null and icon_img.get_width() == 512 and icon_img.get_height() == 256,
				"Icon size mismatch for %s" % id)
			if icon_img != null:
				_expect(_has_opaque_pixel(icon_img), "Icon is empty for %s" % id)

		var sprite_tex: Texture2D = ResourceLoader.load(sprite_path) as Texture2D
		_expect(sprite_tex != null, "Failed to load sprite texture for %s (%s)" % [id, sprite_path])
		if sprite_tex != null:
			var sprite_img: Image = sprite_tex.get_image()
			_expect(sprite_img != null and sprite_img.get_width() == 64 and sprite_img.get_height() == 32,
				"Sprite size mismatch for %s" % id)
			if sprite_img != null:
				_expect(_has_opaque_pixel(sprite_img), "Sprite is empty for %s" % id)

	# Alias checks
	_expect(WeaponData.get_icon_path("pistol") == WeaponData.get_icon_path("m1911"), "Alias pistol -> m1911")
	_expect(WeaponData.get_sprite_path("m79") == WeaponData.get_sprite_path("m79_thumper"), "Alias m79 -> m79_thumper")
	_expect(WeaponData.get_icon_path("flamethrower") == WeaponData.get_icon_path("flamethrower_m2a1"), "Alias flamethrower -> flamethrower_m2a1")
	_expect(WeaponData.get_icon_path("nonexistent_weapon") == "", "Unknown weapon returns empty icon path")
