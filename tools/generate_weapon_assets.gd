extends SceneTree

## Процедурный генератор иконок выкладки (512×256) и top-down спрайтов в руках (64×32)
## для всех 24 оружий §24.3 / §24.4 из docs/DESIGN_HD1_VIETNAM.md.
## Запуск: godot --headless --path . --script res://tools/generate_weapon_assets.gd

const ICON_W: int = 512
const ICON_H: int = 256
const SPRITE_W: int = 64
const SPRITE_H: int = 32

const ICON_DIR: String = "res://assets/weapons/icons"
const SPRITE_DIR: String = "res://assets/weapons/sprites"

const OUTLINE: Color = Color("141911")
const STEEL: Color = Color("3D4246")
const STEEL_LIGHT: Color = Color("6B7378")
const GUN_BLACK: Color = Color("232724")
const GUN_DARK: Color = Color("1A1E1B")
const WOOD: Color = Color("8C522B")
const WOOD_LIGHT: Color = Color("B56E38")
const BAMBOO: Color = Color("A68A45")
const TAPE_BLUE: Color = Color("2C6FB8")
const OD_GREEN: Color = Color("4A5D36")
const OD_LIGHT: Color = Color("698249")
const ORANGE: Color = Color("E86A1C")
const RED: Color = Color("C8372D")
const YELLOW: Color = Color("E6C233")
const POISON: Color = Color("5CE65C")
const BRASS: Color = Color("C9A44C")
const SMOKE_CAP: Color = Color("4AB8D8")
const WHITE_LIGHT: Color = Color("EBF0DC")


func _init() -> void:
	var abs_icon_dir: String = ProjectSettings.globalize_path(ICON_DIR)
	var abs_sprite_dir: String = ProjectSettings.globalize_path(SPRITE_DIR)
	DirAccess.make_dir_recursive_absolute(abs_icon_dir)
	DirAccess.make_dir_recursive_absolute(abs_sprite_dir)

	var ids: Array[String] = [
		# Primary (10)
		"m16a1", "m1_carbine", "ithaca_37", "m14", "ak47",
		"m3_grease_gun", "tunnel_rat", "xm177", "m21", "crossbow",
		# Secondary (4)
		"m1911", "sw_model_10", "blooper_m79", "flare_gun",
		# Grenades (5)
		"m26", "m18_smoke", "m34_wp", "claymore", "dynamite",
		# Heavy (5)
		"m60", "flamethrower_m2a1", "m79_thumper", "m67_recoilless", "m72_law",
	]

	var icons_ok: int = 0
	var sprites_ok: int = 0
	for id: String in ids:
		var icon_img: Image = _render_icon(id)
		var icon_err: Error = icon_img.save_png(abs_icon_dir.path_join(id + ".png"))
		if icon_err == OK:
			icons_ok += 1
		else:
			push_error("Failed to save weapon icon %s (err=%d)" % [id, icon_err])

		var sprite_img: Image = _render_sprite(id)
		var sprite_err: Error = sprite_img.save_png(abs_sprite_dir.path_join(id + ".png"))
		if sprite_err == OK:
			sprites_ok += 1
		else:
			push_error("Failed to save weapon sprite %s (err=%d)" % [id, sprite_err])

	print("Generated %d/%d weapon icons and %d/%d weapon sprites" % [icons_ok, ids.size(), sprites_ok, ids.size()])
	quit(0 if (icons_ok == ids.size() and sprites_ok == ids.size()) else 1)


func _render_icon(id: String) -> Image:
	var img: Image = Image.create(ICON_W, ICON_H, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.0, 0.0, 0.0, 0.0))

	match id:
		"m16a1":
			_box(img, 54, 108, 96, 36, GUN_BLACK) # stock
			_box(img, 148, 102, 118, 34, GUN_BLACK) # receiver
			_box(img, 174, 82, 74, 22, GUN_BLACK) # carry handle
			_box(img, 190, 90, 42, 12, Color(0, 0, 0, 0), false) # handle hole
			_box(img, 170, 134, 26, 48, GUN_DARK) # grip
			_box(img, 208, 134, 24, 58, STEEL) # mag
			_tri_handguard(img, 264, 102, 366, 112, 136, GUN_BLACK) # triangular handguard
			_box(img, 364, 109, 96, 12, STEEL) # barrel
			_box(img, 452, 106, 18, 18, GUN_DARK) # flash hider
			_box(img, 392, 92, 10, 20, GUN_DARK) # front sight
		"m1_carbine":
			_box(img, 58, 114, 118, 34, WOOD)
			_box(img, 172, 108, 142, 28, WOOD_LIGHT)
			_box(img, 212, 102, 58, 18, STEEL)
			_box(img, 232, 136, 20, 42, GUN_DARK)
			_box(img, 312, 110, 128, 11, STEEL)
			_box(img, 428, 100, 8, 14, GUN_DARK)
		"ithaca_37":
			_box(img, 56, 116, 116, 36, WOOD)
			_box(img, 168, 106, 94, 30, STEEL)
			_box(img, 260, 108, 192, 14, STEEL_LIGHT)
			_box(img, 260, 124, 140, 12, GUN_DARK)
			_box(img, 276, 120, 74, 22, WOOD_LIGHT) # pump
		"m14":
			_box(img, 42, 114, 126, 38, WOOD)
			_box(img, 166, 106, 152, 30, WOOD_LIGHT)
			_box(img, 210, 98, 72, 20, STEEL)
			_box(img, 234, 136, 28, 52, GUN_DARK) # big mag
			_box(img, 316, 108, 156, 12, STEEL)
			_box(img, 456, 96, 10, 18, GUN_DARK)
		"ak47":
			_box(img, 58, 116, 96, 34, WOOD)
			_box(img, 152, 104, 118, 34, STEEL)
			_box(img, 164, 136, 24, 46, WOOD_LIGHT) # grip
			# curved mag + blue tape
			_box(img, 220, 136, 24, 34, GUN_DARK)
			_box(img, 228, 166, 24, 28, GUN_DARK)
			_box(img, 222, 148, 26, 14, TAPE_BLUE)
			_box(img, 268, 106, 78, 28, WOOD_LIGHT) # handguard
			_box(img, 344, 110, 112, 12, STEEL)
			_box(img, 434, 96, 10, 16, GUN_DARK)
		"m3_grease_gun":
			_line(img, 84, 114, 174, 114, 6, STEEL_LIGHT) # wire stock
			_line(img, 84, 132, 174, 132, 6, STEEL_LIGHT)
			_line(img, 84, 114, 84, 132, 6, STEEL_LIGHT)
			_box(img, 170, 98, 138, 42, STEEL) # cylinder receiver
			_box(img, 198, 138, 26, 48, GUN_DARK) # grip
			_box(img, 258, 138, 22, 62, GUN_DARK) # straight mag
			_box(img, 306, 112, 96, 14, GUN_DARK) # barrel
		"tunnel_rat":
			_box(img, 118, 116, 68, 34, WOOD) # sawed stock
			_box(img, 182, 106, 86, 32, STEEL)
			_box(img, 266, 106, 132, 13, STEEL_LIGHT) # double barrel
			_box(img, 266, 120, 132, 13, STEEL)
			_box(img, 266, 132, 62, 16, WOOD_LIGHT)
		"xm177":
			_box(img, 98, 112, 74, 30, GUN_BLACK) # short stock
			_box(img, 170, 102, 106, 34, GUN_BLACK)
			_box(img, 192, 84, 66, 20, GUN_BLACK) # carry handle
			_box(img, 208, 91, 34, 10, Color(0, 0, 0, 0), false)
			_box(img, 186, 134, 24, 46, GUN_DARK)
			_box(img, 226, 134, 22, 54, STEEL)
			_box(img, 274, 104, 72, 26, GUN_BLACK)
			_box(img, 344, 109, 52, 12, STEEL)
			_box(img, 392, 102, 34, 26, GUN_DARK) # cone moderator
		"m21":
			_box(img, 38, 114, 122, 38, WOOD)
			_box(img, 158, 108, 150, 28, WOOD_LIGHT)
			_box(img, 194, 74, 122, 22, GUN_BLACK) # long scope
			_box(img, 182, 70, 18, 30, STEEL)
			_box(img, 308, 70, 20, 30, STEEL)
			_box(img, 222, 136, 26, 42, GUN_DARK)
			_box(img, 306, 110, 174, 11, STEEL)
			_line(img, 398, 122, 370, 192, 6, GUN_DARK) # bipod
			_line(img, 398, 122, 426, 192, 6, GUN_DARK)
		"crossbow":
			_box(img, 86, 116, 290, 24, BAMBOO) # bamboo stock
			_line(img, 340, 50, 372, 128, 10, BAMBOO) # bow arm
			_line(img, 340, 206, 372, 128, 10, BAMBOO)
			_line(img, 340, 52, 210, 128, 3, WHITE_LIGHT) # string
			_line(img, 340, 204, 210, 128, 3, WHITE_LIGHT)
			_box(img, 210, 114, 216, 6, STEEL_LIGHT) # bolt
			_box(img, 412, 108, 28, 18, POISON) # poisoned tip
		"m1911":
			_box(img, 166, 92, 178, 38, STEEL_LIGHT) # slide
			_box(img, 166, 128, 138, 20, STEEL) # frame
			_box(img, 172, 146, 52, 70, WOOD) # walnut grip
			_box(img, 194, 148, 28, 44, WOOD_LIGHT)
		"sw_model_10":
			_box(img, 154, 132, 44, 68, WOOD) # grip
			_box(img, 192, 104, 72, 42, STEEL) # frame
			_box(img, 214, 108, 40, 34, STEEL_LIGHT) # cylinder
			_box(img, 262, 106, 94, 18, STEEL_LIGHT) # barrel
			_box(img, 272, 124, 62, 22, GUN_BLACK) # flashlight
			_box(img, 330, 126, 12, 18, YELLOW) # lens
		"blooper_m79":
			_box(img, 122, 122, 68, 44, WOOD)
			_box(img, 184, 102, 184, 40, STEEL)
			_box(img, 204, 140, 44, 22, GUN_DARK)
			_box(img, 358, 100, 18, 44, GUN_DARK)
		"flare_gun":
			_box(img, 164, 136, 48, 66, ORANGE)
			_box(img, 196, 96, 138, 42, ORANGE)
			_box(img, 326, 92, 16, 50, RED)
			_box(img, 212, 136, 36, 18, GUN_DARK)
		"m26":
			_circle(img, 256, 140, 68, OD_GREEN)
			_circle(img, 240, 124, 26, OD_LIGHT)
			_box(img, 232, 54, 48, 32, STEEL)
			_box(img, 276, 56, 54, 16, STEEL_LIGHT) # lever
			_circle(img, 218, 68, 18, STEEL_LIGHT) # pin ring
		"m18_smoke":
			_box(img, 208, 64, 96, 148, STEEL_LIGHT)
			_box(img, 208, 56, 96, 26, SMOKE_CAP) # colored cap
			_box(img, 208, 118, 96, 18, OD_GREEN)
			_box(img, 208, 194, 96, 20, STEEL)
		"m34_wp":
			_box(img, 212, 64, 88, 148, OD_GREEN)
			_box(img, 212, 116, 88, 28, YELLOW) # yellow band
			_box(img, 212, 56, 88, 22, STEEL)
			_box(img, 212, 194, 88, 20, STEEL)
		"claymore":
			_box(img, 128, 86, 256, 108, OD_GREEN)
			_box(img, 148, 102, 216, 16, OD_LIGHT)
			_box(img, 160, 132, 192, 12, WHITE_LIGHT) # label line
			_line(img, 178, 194, 152, 230, 8, STEEL)
			_line(img, 334, 194, 360, 230, 8, STEEL)
		"dynamite":
			_box(img, 182, 74, 42, 136, RED)
			_box(img, 230, 74, 42, 136, RED)
			_box(img, 278, 74, 42, 136, RED)
			_box(img, 178, 128, 146, 22, GUN_DARK) # strap
			_line(img, 251, 74, 286, 42, 6, BRASS) # fuse
			_circle(img, 288, 40, 10, YELLOW)
		"m60":
			_box(img, 38, 112, 92, 34, GUN_BLACK)
			_box(img, 128, 100, 182, 36, GUN_BLACK)
			_box(img, 162, 136, 26, 46, GUN_DARK)
			_box(img, 214, 118, 26, 62, BRASS) # ammo belt
			_box(img, 308, 104, 164, 14, STEEL)
			_box(img, 308, 120, 120, 10, GUN_DARK)
			_line(img, 402, 124, 374, 194, 6, STEEL_LIGHT)
			_line(img, 402, 124, 430, 194, 6, STEEL_LIGHT)
		"flamethrower_m2a1":
			_box(img, 86, 64, 46, 136, OD_GREEN) # tank 1
			_box(img, 142, 64, 46, 136, OD_GREEN) # tank 2
			_box(img, 84, 96, 106, 16, YELLOW)
			_line(img, 188, 168, 268, 152, 10, GUN_DARK) # hose
			_box(img, 262, 116, 156, 22, STEEL)
			_box(img, 408, 106, 44, 42, ORANGE) # nozzle
		"m79_thumper":
			_box(img, 62, 118, 116, 40, WOOD)
			_box(img, 174, 100, 228, 42, STEEL)
			_box(img, 206, 140, 48, 24, WOOD_LIGHT)
			_box(img, 392, 98, 20, 46, GUN_DARK)
		"m67_recoilless":
			_box(img, 48, 94, 48, 62, OD_GREEN) # rear venturi
			_box(img, 92, 104, 336, 42, OD_GREEN) # long tube
			_box(img, 224, 72, 74, 34, STEEL) # sight
			_box(img, 212, 146, 26, 44, GUN_DARK) # grip
			_box(img, 420, 100, 44, 50, OD_LIGHT)
		"m72_law":
			_box(img, 72, 102, 368, 46, OD_GREEN)
			_box(img, 64, 96, 26, 58, GUN_DARK)
			_box(img, 430, 96, 26, 58, GUN_DARK)
			_box(img, 184, 102, 144, 46, OD_LIGHT)
			_box(img, 242, 112, 28, 26, YELLOW)
		_:
			_box(img, 128, 96, 256, 64, STEEL)

	return img


func _render_sprite(id: String) -> Image:
	var img: Image = Image.create(SPRITE_W, SPRITE_H, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.0, 0.0, 0.0, 0.0))

	match id:
		"m16a1":
			_box(img, 8, 12, 36, 8, GUN_BLACK, true, 1)
			_box(img, 42, 14, 16, 4, STEEL, true, 1)
		"m1_carbine":
			_box(img, 8, 13, 30, 7, WOOD_LIGHT, true, 1)
			_box(img, 36, 14, 20, 4, STEEL, true, 1)
		"ithaca_37":
			_box(img, 8, 12, 22, 8, WOOD, true, 1)
			_box(img, 28, 13, 28, 6, STEEL_LIGHT, true, 1)
		"m14":
			_box(img, 6, 12, 34, 8, WOOD_LIGHT, true, 1)
			_box(img, 38, 14, 20, 4, STEEL, true, 1)
		"ak47":
			_box(img, 8, 12, 14, 8, WOOD_LIGHT, true, 1)
			_box(img, 20, 12, 16, 8, STEEL, true, 1)
			_box(img, 34, 12, 10, 8, WOOD_LIGHT, true, 1)
			_box(img, 42, 14, 14, 4, STEEL, true, 1)
		"m3_grease_gun":
			_box(img, 14, 11, 24, 10, STEEL, true, 1)
			_box(img, 36, 14, 16, 4, GUN_DARK, true, 1)
		"tunnel_rat":
			_box(img, 14, 12, 14, 8, WOOD, true, 1)
			_box(img, 26, 12, 20, 8, STEEL_LIGHT, true, 1)
		"xm177":
			_box(img, 12, 12, 28, 8, GUN_BLACK, true, 1)
			_box(img, 38, 13, 14, 6, GUN_DARK, true, 1)
		"m21":
			_box(img, 6, 12, 30, 8, WOOD_LIGHT, true, 1)
			_box(img, 18, 11, 14, 4, GUN_BLACK, true, 1)
			_box(img, 34, 14, 24, 4, STEEL, true, 1)
		"crossbow":
			_box(img, 10, 14, 34, 4, BAMBOO, true, 1)
			_line(img, 38, 4, 38, 28, 3, BAMBOO)
			_box(img, 40, 13, 10, 6, POISON, true, 1)
		"m1911":
			_box(img, 20, 13, 18, 6, STEEL_LIGHT, true, 1)
		"sw_model_10":
			_box(img, 18, 12, 20, 7, STEEL, true, 1)
			_box(img, 34, 14, 8, 4, YELLOW, true, 1)
		"blooper_m79":
			_box(img, 14, 11, 26, 10, STEEL, true, 1)
			_box(img, 14, 12, 10, 8, WOOD, true, 1)
		"flare_gun":
			_box(img, 18, 12, 20, 8, ORANGE, true, 1)
		"m26":
			_circle(img, 32, 16, 8, OD_GREEN)
		"m18_smoke":
			_box(img, 22, 10, 20, 12, STEEL_LIGHT, true, 1)
			_box(img, 36, 10, 6, 12, SMOKE_CAP, true, 1)
		"m34_wp":
			_box(img, 22, 10, 20, 12, OD_GREEN, true, 1)
			_box(img, 28, 10, 8, 12, YELLOW, true, 1)
		"claymore":
			_box(img, 20, 10, 24, 12, OD_GREEN, true, 1)
		"dynamite":
			_box(img, 20, 10, 24, 12, RED, true, 1)
		"m60":
			_box(img, 6, 11, 36, 10, GUN_BLACK, true, 1)
			_box(img, 24, 17, 6, 8, BRASS, true, 1)
			_box(img, 40, 13, 18, 6, STEEL, true, 1)
		"flamethrower_m2a1":
			_box(img, 6, 6, 14, 9, OD_GREEN, true, 1)
			_box(img, 6, 17, 14, 9, OD_GREEN, true, 1)
			_box(img, 20, 13, 28, 6, STEEL, true, 1)
			_box(img, 46, 11, 8, 10, ORANGE, true, 1)
		"m79_thumper":
			_box(img, 10, 11, 18, 10, WOOD, true, 1)
			_box(img, 26, 10, 26, 12, STEEL, true, 1)
		"m67_recoilless":
			_box(img, 6, 10, 52, 12, OD_GREEN, true, 1)
			_box(img, 26, 7, 10, 4, STEEL, true, 1)
		"m72_law":
			_box(img, 10, 11, 44, 10, OD_GREEN, true, 1)
			_box(img, 26, 12, 12, 8, YELLOW, true, 1)
		_:
			_box(img, 12, 12, 40, 8, STEEL, true, 1)

	return img


func _box(img: Image, x: int, y: int, w: int, h: int, c: Color, with_outline: bool = true, bw: int = 4) -> void:
	if with_outline and c.a > 0.0:
		_fill_rect(img, x - bw, y - bw, w + bw * 2, h + bw * 2, OUTLINE)
	_fill_rect(img, x, y, w, h, c)


func _fill_rect(img: Image, x: int, y: int, w: int, h: int, c: Color) -> void:
	var iw: int = img.get_width()
	var ih: int = img.get_height()
	var x0: int = clampi(x, 0, iw)
	var y0: int = clampi(y, 0, ih)
	var x1: int = clampi(x + w, 0, iw)
	var y1: int = clampi(y + h, 0, ih)
	for py: int in range(y0, y1):
		for px: int in range(x0, x1):
			img.set_pixel(px, py, c)


func _tri_handguard(img: Image, x0: int, y_top: int, x1: int, y_tip: int, y_bot: int, c: Color) -> void:
	var bw: int = 4
	for px: int in range(x0 - bw, x1 + bw):
		var t: float = clampf(float(px - x0) / float(maxi(1, x1 - x0)), 0.0, 1.0)
		var top_y: int = int(roundf(lerpf(float(y_top), float(y_tip), t)))
		var bot_y: int = int(roundf(lerpf(float(y_bot), float(y_tip + 14), t)))
		for py: int in range(clampi(top_y - bw, 0, img.get_height()), clampi(bot_y + bw, 0, img.get_height())):
			img.set_pixel(clampi(px, 0, img.get_width() - 1), py, OUTLINE)
	for px: int in range(x0, x1):
		var t2: float = clampf(float(px - x0) / float(maxi(1, x1 - x0)), 0.0, 1.0)
		var top_y2: int = int(roundf(lerpf(float(y_top), float(y_tip), t2)))
		var bot_y2: int = int(roundf(lerpf(float(y_bot), float(y_tip + 14), t2)))
		for py: int in range(clampi(top_y2, 0, img.get_height()), clampi(bot_y2, 0, img.get_height())):
			img.set_pixel(clampi(px, 0, img.get_width() - 1), py, c)


func _circle(img: Image, cx: int, cy: int, r: int, c: Color) -> void:
	var bw: int = 4 if img.get_width() >= 256 else 1
	var iw: int = img.get_width()
	var ih: int = img.get_height()
	var ro: int = r + bw
	for py: int in range(maxi(0, cy - ro), mini(ih, cy + ro + 1)):
		for px: int in range(maxi(0, cx - ro), mini(iw, cx + ro + 1)):
			var d2: int = (px - cx) * (px - cx) + (py - cy) * (py - cy)
			if d2 <= r * r:
				img.set_pixel(px, py, c)
			elif d2 <= ro * ro:
				img.set_pixel(px, py, OUTLINE)


func _line(img: Image, x0: int, y0: int, x1: int, y1: int, width: int, c: Color) -> void:
	var steps: int = maxi(absi(x1 - x0), absi(y1 - y0))
	if steps <= 0:
		return
	var r: int = maxi(1, width / 2)
	for i: int in range(steps + 1):
		var t: float = float(i) / float(steps)
		var px: int = int(roundf(lerpf(float(x0), float(x1), t)))
		var py: int = int(roundf(lerpf(float(y0), float(y1), t)))
		_fill_rect(img, px - r, py - r, r * 2, r * 2, c)
