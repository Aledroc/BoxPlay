extends SceneTree

## Процедурный генератор спрайт-листов (1280x512, 10x4 кадра по 128x128) и SpriteFrames (.tres)
## для 7 новых монстров §25 из docs/DESIGN_HD1_VIETNAM.md:
##   runner, screamer, spitter, swamper, bomber, tank, queen.
##
## Запуск (2 шага):
##   1) godot --headless --path . --script res://tools/generate_enemy_assets.gd
##   2) godot --headless --path . --import --quit
##   3) godot --headless --path . --script res://tools/generate_enemy_assets.gd -- --frames-only
##   4) godot --headless --path . --import --quit

const FRAME_SIZE: int = 128
const COLS: int = 10
const ROWS: int = 4
const ROWS_8: int = 8
const SHEET_W: int = FRAME_SIZE * COLS
const SHEET_H: int = FRAME_SIZE * ROWS
const OUT_DIR: String = "res://assets/enemies"

const ENEMY_IDS: Array[String] = [
	"runner",
	"screamer",
	"spitter",
	"swamper",
	"bomber",
	"tank",
	"queen",
]

# Палитра Boxhead / Vietnam 1968
const OUTLINE: Color = Color("141911")
const SKIN_ZOMBIE: Color = Color("6B7D5A")
const SKIN_ZOMBIE_DARK: Color = Color("4A573E")
const SKIN_SWAMP: Color = Color("4A6648")
const SKIN_SWAMP_DARK: Color = Color("2E422D")
const SKIN_MUTANT: Color = Color("5B3C6E")
const SKIN_MUTANT_DARK: Color = Color("362242")
const SKIN_QUEEN: Color = Color("2E1E3B")
const SKIN_QUEEN_LIGHT: Color = Color("4D3163")
const PURPLE_GLOW: Color = Color("C84BF2")
const PURPLE_DARK: Color = Color("7A2A96")
const ACID_GREEN: Color = Color("6FE04A")
const ORANGE_GLOW: Color = Color("F07A28")
const OD_GREEN: Color = Color("4A5D36")
const OD_DARK: Color = Color("324024")
const SHORTS_DARK: Color = Color("232724")
const STEEL: Color = Color("4B5257")
const STEEL_LIGHT: Color = Color("768087")
const MUD_SHELL: Color = Color("3B3529")
const MUD_DARK: Color = Color("242018")
const ALGAE: Color = Color("3C6B32")
const ROOT_BROWN: Color = Color("3A2C22")
const RED_EYE: Color = Color("F23838")
const PUDDLE_PURPLE: Color = Color("5B2A73")
const SMOKE_PURPLE: Color = Color("A855C7")


func _init() -> void:
	var frames_only: bool = false
	for arg: String in OS.get_cmdline_user_args():
		if arg == "--frames-only":
			frames_only = true
	for arg: String in OS.get_cmdline_args():
		if arg == "--frames-only":
			frames_only = true

	var abs_out: String = ProjectSettings.globalize_path(OUT_DIR)
	DirAccess.make_dir_recursive_absolute(abs_out)

	if frames_only:
		var ok_count: int = 0
		for id: String in ENEMY_IDS:
			if _build_sprite_frames(id):
				ok_count += 1
		print("Generated %d/%d enemy SpriteFrames" % [ok_count, ENEMY_IDS.size()])
		quit(0 if ok_count == ENEMY_IDS.size() else 1)
		return

	var png_ok: int = 0
	for id: String in ENEMY_IDS:
		var sheet: Image = _render_sheet(id)
		var out_path: String = abs_out.path_join(id + "_sheet.png")
		var err: Error = sheet.save_png(out_path)
		if err == OK:
			png_ok += 1
		else:
			push_error("Failed to save enemy sheet %s (err=%d)" % [id, err])

	print("Generated %d/%d enemy sprite sheets" % [png_ok, ENEMY_IDS.size()])
	quit(0 if png_ok == ENEMY_IDS.size() else 1)


func _render_sheet(id: String) -> Image:
	var row_count: int = ROWS_8 if id == "swamper" else ROWS
	var sheet: Image = Image.create(SHEET_W, FRAME_SIZE * row_count, false, Image.FORMAT_RGBA8)
	sheet.fill(Color(0.0, 0.0, 0.0, 0.0))

	for dir_row: int in range(row_count):
		for col: int in range(COLS):
			var cell: Image = Image.create(FRAME_SIZE, FRAME_SIZE, false, Image.FORMAT_RGBA8)
			cell.fill(Color(0.0, 0.0, 0.0, 0.0))
			if col >= 7:
				_draw_death_frame(cell, id, dir_row, col - 7)
			else:
				_draw_alive_frame(cell, id, dir_row, col)
			sheet.blit_rect(cell, Rect2i(0, 0, FRAME_SIZE, FRAME_SIZE), Vector2i(col * FRAME_SIZE, dir_row * FRAME_SIZE))

	return sheet


func _draw_alive_frame(img: Image, id: String, dir_row: int, col: int) -> void:
	# dir_row: 0=E, 1=S, 2=W, 3=N
	var walk_phase: int = 0
	var bob_y: int = 0
	var arm_reach: int = 0
	var is_attack: bool = col >= 5
	if col >= 1 and col <= 4:
		walk_phase = col - 1
		bob_y = -3 if (walk_phase % 2 == 1) else 1
	elif is_attack:
		arm_reach = 10 if col == 5 else 16
		bob_y = -2

	var cx: int = 64
	var cy: int = 68 + bob_y
	var stride: int = 0
	if walk_phase == 1:
		stride = 6
	elif walk_phase == 3:
		stride = -6

	match id:
		"runner":
			_draw_runner(img, cx, cy, dir_row, stride, arm_reach, is_attack)
		"screamer":
			_draw_screamer(img, cx, cy, dir_row, stride, arm_reach, is_attack)
		"spitter":
			_draw_spitter(img, cx, cy, dir_row, stride, arm_reach, is_attack)
		"swamper":
			_draw_swamper_8dir(img, cx, cy, dir_row, stride, arm_reach, is_attack)
		"bomber":
			_draw_bomber(img, cx, cy, dir_row, stride, arm_reach, is_attack)
		"tank":
			_draw_tank(img, cx, cy, dir_row, stride, arm_reach, is_attack)
		"queen":
			_draw_queen(img, cx, cy, dir_row, col, is_attack)


func _draw_runner(img: Image, cx: int, cy: int, dir_row: int, stride: int, arm_reach: int, is_attack: bool) -> void:
	# Ноги / тёмные шорты-"пижама"
	_box(img, cx - 12, cy + 16 + stride / 2, 10, 18, SKIN_ZOMBIE_DARK)
	_box(img, cx + 2, cy + 16 - stride / 2, 10, 18, SKIN_ZOMBIE_DARK)
	_box(img, cx - 14, cy + 8, 28, 14, SHORTS_DARK)
	# Худой торс без рубашки
	_box(img, cx - 13, cy - 12, 26, 22, SKIN_ZOMBIE)
	# Вытянутые руки по направлению
	var fwd: Vector2i = _dir_vec(dir_row)
	var reach: int = 12 + arm_reach
	_box(img, cx - 18 + fwd.x * reach, cy - 8 + fwd.y * reach, 10, 18, SKIN_ZOMBIE_DARK)
	_box(img, cx + 8 + fwd.x * reach, cy - 8 + fwd.y * reach, 10, 18, SKIN_ZOMBIE_DARK)
	# Кубическая голова
	_box(img, cx - 15, cy - 34, 30, 26, SKIN_ZOMBIE)
	_draw_eyes(img, cx, cy - 22, dir_row, RED_EYE if is_attack else Color("D8E67A"))


func _draw_screamer(img: Image, cx: int, cy: int, dir_row: int, stride: int, arm_reach: int, is_attack: bool) -> void:
	# Ноги
	_box(img, cx - 14, cy + 18 + stride / 2, 11, 16, OD_DARK)
	_box(img, cx + 3, cy + 18 - stride / 2, 11, 16, OD_DARK)
	# Торс
	_box(img, cx - 16, cy - 10, 32, 30, OD_GREEN)
	# Рупор-рация на спине
	if dir_row == 3:
		_box(img, cx - 14, cy - 8, 28, 22, STEEL)
		_box(img, cx - 6, cy - 26, 12, 18, STEEL_LIGHT)
	elif dir_row == 0:
		_box(img, cx - 26, cy - 10, 14, 24, STEEL)
	elif dir_row == 2:
		_box(img, cx + 12, cy - 10, 14, 24, STEEL)
	# Раздутое пурпурное горло-мешок
	var throat_pad: int = 6 if is_attack else 0
	_disc(img, cx, cy - 6, 14 + throat_pad, PURPLE_GLOW if is_attack else PURPLE_DARK)
	# Голова
	_box(img, cx - 16, cy - 36, 32, 26, SKIN_ZOMBIE)
	_box(img, cx - 4, cy - 28, 4, 14, PURPLE_GLOW, false)
	_draw_eyes(img, cx, cy - 24, dir_row, PURPLE_GLOW)
	if is_attack:
		_ring(img, cx + _dir_vec(dir_row).x * (18 + arm_reach), cy - 14 + _dir_vec(dir_row).y * 10, 12, PURPLE_GLOW)


func _draw_spitter(img: Image, cx: int, cy: int, dir_row: int, stride: int, arm_reach: int, is_attack: bool) -> void:
	# Ноги
	_box(img, cx - 14, cy + 20 + stride / 2, 12, 16, SKIN_ZOMBIE_DARK)
	_box(img, cx + 2, cy + 20 - stride / 2, 12, 16, SKIN_ZOMBIE_DARK)
	# Сгорбленный раздутый живот
	_disc(img, cx, cy + 4, 22, SKIN_MUTANT)
	_disc(img, cx, cy + 6, 14, ACID_GREEN)
	# Пурпурные пятна
	_disc(img, cx - 10, cy - 2, 5, PURPLE_GLOW)
	_disc(img, cx + 10, cy + 8, 4, PURPLE_GLOW)
	# Голова ниже (сгорбленная)
	var fwd: Vector2i = _dir_vec(dir_row)
	_box(img, cx - 15 + fwd.x * 6, cy - 28 + fwd.y * 4, 30, 24, SKIN_ZOMBIE)
	_draw_eyes(img, cx + fwd.x * 6, cy - 18 + fwd.y * 4, dir_row, ACID_GREEN)
	if is_attack:
		_disc(img, cx + fwd.x * (22 + arm_reach), cy - 8 + fwd.y * (12 + arm_reach), 7, ACID_GREEN)


func _draw_swamper_8dir(img: Image, cx: int, cy: int, d8: int, stride: int, arm_reach: int, is_attack: bool) -> void:
	# d8: 0=E, 1=SE, 2=S, 3=SW, 4=W, 5=NW, 6=N, 7=NE
	match d8:
		0:
			_draw_swamper(img, cx, cy, 0, stride, arm_reach, is_attack)
			return
		2:
			_draw_swamper(img, cx, cy, 1, stride, arm_reach, is_attack)
			return
		4:
			_draw_swamper(img, cx, cy, 2, stride, arm_reach, is_attack)
			return
		6:
			_draw_swamper(img, cx, cy, 3, stride, arm_reach, is_attack)
			return

	# Угловые (диагональные) 3/4-ракурсы для Болотника
	var sx: int = 1 if (d8 == 1 or d8 == 7) else -1   # +1 = восток, -1 = запад
	var sy: int = 1 if (d8 == 1 or d8 == 3) else -1   # +1 = юг (лицом), -1 = север (спиной)
	var eye_col := Color("B6F05C")

	# Ноги со смещением по диагонали
	_box(img, cx - 15 + sx * 2, cy + 18 + stride / 2, 12, 18, SKIN_SWAMP_DARK)
	_box(img, cx + 3 + sx * 2, cy + 18 - stride / 2, 12, 18, SKIN_SWAMP_DARK)

	# Панцирь из ила за спиной в 3/4-ракурсе
	if sy > 0:
		# SE (1) / SW (3): панцирь виден сбоку-сзади у противоположного от взгляда плеча
		var sh_x: int = cx - 26 if sx > 0 else cx + 6
		_box(img, sh_x, cy - 16, 20, 34, MUD_SHELL)
		_box(img, sh_x + 4, cy - 8, 12, 18, MUD_DARK, false)
	else:
		# NW (5) / NE (7): крупный диагональный панцирь на спине
		var sh_x: int = cx - 26 if sx > 0 else cx - 18
		_box(img, sh_x, cy - 18, 44, 36, MUD_SHELL)
		_box(img, sh_x + (6 if sx > 0 else 10), cy - 10, 28, 20, MUD_DARK, false)

	# Раздутое тело
	_box(img, cx - 20 + sx * 2, cy - 12, 40, 36, SKIN_SWAMP)

	# Водоросли, свисающие по диагональному силуэту
	_box(img, cx - 16 + sx * 3, cy - 4, 6, 22, ALGAE, false)
	_box(img, cx + 10 + sx * 2, cy - 6, 6, 20, ALGAE, false)
	if sy < 0:
		_box(img, cx - 2, cy - 2, 6, 18, ALGAE, false)

	# Голова со смещением в сторону взгляда
	var hx: int = cx - 16 + sx * 3
	var hy: int = cy - 36 + sy * 1
	_box(img, hx, hy, 32, 26, SKIN_SWAMP)

	# Глаза: SE/SW — оба глаза в 3/4-перспективе; NW/NE — только крайний боковой глаз
	if sy > 0:
		if sx > 0:
			_box(img, hx + 12, hy + 12, 4, 4, eye_col, false)
			_box(img, hx + 22, hy + 12, 5, 4, eye_col, false)
		else:
			_box(img, hx + 5, hy + 12, 5, 4, eye_col, false)
			_box(img, hx + 16, hy + 12, 4, 4, eye_col, false)
	else:
		var side_eye_x: int = hx + (24 if sx > 0 else 3)
		_box(img, side_eye_x, hy + 11, 4, 4, eye_col, false)

	# Диагональный выпад при атаке
	if is_attack:
		var reach: int = 12 + arm_reach
		_box(img, cx - 10 + sx * reach, cy + sy * (8 + arm_reach / 2), 20, 12, ALGAE)


func _draw_swamper(img: Image, cx: int, cy: int, dir_row: int, stride: int, arm_reach: int, is_attack: bool) -> void:
	# Ноги
	_box(img, cx - 16, cy + 18 + stride / 2, 13, 18, SKIN_SWAMP_DARK)
	_box(img, cx + 3, cy + 18 - stride / 2, 13, 18, SKIN_SWAMP_DARK)
	# Раздутое тело
	_box(img, cx - 22, cy - 12, 44, 36, SKIN_SWAMP)
	# Панцирь из ила на спине (хорошо виден сзади и сбоку)
	if dir_row == 3:
		_box(img, cx - 24, cy - 18, 48, 36, MUD_SHELL)
		_box(img, cx - 16, cy - 10, 32, 20, MUD_DARK, false)
	elif dir_row == 0:
		_box(img, cx - 26, cy - 14, 16, 32, MUD_SHELL)
	elif dir_row == 2:
		_box(img, cx + 10, cy - 14, 16, 32, MUD_SHELL)
	# Водоросли
	_box(img, cx - 18, cy - 4, 6, 22, ALGAE, false)
	_box(img, cx + 12, cy - 6, 6, 20, ALGAE, false)
	# Голова
	_box(img, cx - 17, cy - 36, 34, 26, SKIN_SWAMP)
	_draw_eyes(img, cx, cy - 24, dir_row, Color("B6F05C"))
	if is_attack:
		var fwd: Vector2i = _dir_vec(dir_row)
		_box(img, cx - 12 + fwd.x * (16 + arm_reach), cy + fwd.y * (10 + arm_reach), 24, 12, ALGAE)


func _draw_bomber(img: Image, cx: int, cy: int, dir_row: int, stride: int, arm_reach: int, is_attack: bool) -> void:
	# Ноги
	_box(img, cx - 13, cy + 18 + stride / 2, 11, 16, OD_DARK)
	_box(img, cx + 2, cy + 18 - stride / 2, 11, 16, OD_DARK)
	# Солдат в рваной оливковой форме
	_box(img, cx - 16, cy - 12, 32, 32, OD_GREEN)
	# Светящаяся бочка "Агента" на спине
	var barrel_x: int = cx - 11
	var barrel_y: int = cy - 14
	if dir_row == 0:
		barrel_x = cx - 26
	elif dir_row == 2:
		barrel_x = cx + 4
	elif dir_row == 1:
		barrel_y = cy - 22
	_box(img, barrel_x, barrel_y, 22, 26, ORANGE_GLOW if is_attack else PURPLE_DARK)
	_box(img, barrel_x + 3, barrel_y + 8, 16, 10, PURPLE_GLOW, false)
	# Голова с каской
	_box(img, cx - 15, cy - 36, 30, 26, SKIN_ZOMBIE)
	_box(img, cx - 17, cy - 40, 34, 12, OD_DARK)
	_draw_eyes(img, cx, cy - 22, dir_row, ORANGE_GLOW)
	if is_attack:
		_ring(img, cx, cy - 4, 24 + arm_reach / 2, ORANGE_GLOW)


func _draw_tank(img: Image, cx: int, cy: int, dir_row: int, stride: int, arm_reach: int, is_attack: bool) -> void:
	# Массивные ноги
	_box(img, cx - 28, cy + 20 + stride / 2, 22, 22, SKIN_MUTANT_DARK)
	_box(img, cx + 6, cy + 20 - stride / 2, 22, 22, SKIN_MUTANT_DARK)
	# Огромный торс
	_box(img, cx - 34, cy - 22, 68, 48, SKIN_MUTANT)
	# Пурпурные пузыри
	_disc(img, cx - 20, cy - 8, 8, PURPLE_GLOW)
	_disc(img, cx + 22, cy + 6, 7, PURPLE_GLOW)
	# Бронеплита / обломки джипа спереди
	var fwd: Vector2i = _dir_vec(dir_row)
	if dir_row == 1:
		_box(img, cx - 32, cy + 2 + arm_reach / 2, 64, 22, STEEL)
		_box(img, cx - 24, cy + 8 + arm_reach / 2, 48, 8, STEEL_LIGHT, false)
	elif dir_row == 0:
		_box(img, cx + 10 + arm_reach / 2, cy - 20, 22, 44, STEEL)
	elif dir_row == 2:
		_box(img, cx - 32 - arm_reach / 2, cy - 20, 22, 44, STEEL)
	else:
		# Слабая спина — светящийся пурпурный нарост
		_disc(img, cx, cy + 2, 16, PURPLE_GLOW)
	# Маленькая голова
	_box(img, cx - 12 + fwd.x * 4, cy - 40, 24, 20, SKIN_ZOMBIE_DARK)
	_draw_eyes(img, cx + fwd.x * 4, cy - 30, dir_row, RED_EYE)
	if is_attack:
		_ring(img, cx, cy, 44, ORANGE_GLOW)


func _draw_queen(img: Image, cx: int, cy: int, _dir_row: int, col: int, is_attack: bool) -> void:
	# Корни и основание
	_disc(img, cx, cy + 8, 46, ROOT_BROWN)
	# 4 щупальца-лианы по кругу
	var sway: int = -4 if (col % 2 == 0) else 4
	var reach: int = 10 if is_attack else 0
	_box(img, cx - 54 - reach, cy - 6 + sway, 22, 12, ALGAE)
	_box(img, cx + 32 + reach, cy - 6 - sway, 22, 12, ALGAE)
	_box(img, cx - 8 + sway, cy - 54 - reach, 16, 22, ALGAE)
	_box(img, cx - 8 - sway, cy + 32 + reach, 16, 22, ALGAE)
	# Раздутая фиолетово-тёмная масса
	_disc(img, cx, cy, 38, SKIN_QUEEN)
	_disc(img, cx, cy - 4, 28, SKIN_QUEEN_LIGHT, false)
	# 6 светящихся пурпурных пузырей (как в §25)
	var offsets: Array[Vector2i] = [
		Vector2i(-18, -16), Vector2i(18, -16),
		Vector2i(-22, 4), Vector2i(22, 4),
		Vector2i(-12, 20), Vector2i(12, 20),
	]
	for o: Vector2i in offsets:
		_disc(img, cx + o.x, cy + o.y, 7 + (1 if is_attack else 0), PURPLE_GLOW)
	# Центральные глаза/пасть
	_disc(img, cx - 8, cy - 4, 4, RED_EYE, false)
	_disc(img, cx + 8, cy - 4, 4, RED_EYE, false)


func _draw_death_frame(img: Image, id: String, _dir_row: int, stage: int) -> void:
	# stage: 0=dying start, 1=collapse, 2=dead puddle + purple smoke
	var cx: int = 64
	var cy: int = 74
	var puddle_r: int = 18 + stage * 12
	if id == "tank":
		puddle_r += 10
	elif id == "queen":
		puddle_r += 18
	puddle_r = mini(puddle_r, 52)

	# Лужа
	_disc(img, cx, cy + 6, puddle_r, PUDDLE_PURPLE)
	_disc(img, cx - 6, cy + 4, maxi(6, puddle_r - 10), SKIN_MUTANT_DARK, false)
	# Остатки тела (уменьшаются к stage 2)
	if stage == 0:
		_box(img, cx - 18, cy - 16, 36, 26, SKIN_MUTANT)
		_disc(img, cx, cy - 22, 10, SMOKE_PURPLE, false)
	elif stage == 1:
		_box(img, cx - 14, cy - 4, 28, 16, SKIN_MUTANT_DARK)
		_disc(img, cx - 10, cy - 14, 12, SMOKE_PURPLE, false)
		_disc(img, cx + 12, cy - 10, 9, PURPLE_GLOW, false)
	else:
		# Финальный кадр dead: пурпурный дым над лужей
		_disc(img, cx - 12, cy - 6, 8, SMOKE_PURPLE, false)
		_disc(img, cx + 10, cy - 4, 6, PURPLE_GLOW, false)


func _draw_eyes(img: Image, cx: int, cy: int, dir_row: int, color: Color) -> void:
	if dir_row == 3:
		return # спиной к камере
	if dir_row == 1:
		_box(img, cx - 8, cy, 4, 4, color, false)
		_box(img, cx + 4, cy, 4, 4, color, false)
	elif dir_row == 0:
		_box(img, cx + 4, cy, 5, 4, color, false)
	else:
		_box(img, cx - 9, cy, 5, 4, color, false)


func _dir_vec(dir_row: int) -> Vector2i:
	match dir_row:
		0:
			return Vector2i(1, 0)
		1:
			return Vector2i(0, 1)
		2:
			return Vector2i(-1, 0)
		_:
			return Vector2i(0, -1)


func _build_sprite_frames(id: String) -> bool:
	var png_path: String = "%s/%s_sheet.png" % [OUT_DIR, id]
	var tex: Texture2D = load(png_path) as Texture2D
	if tex == null:
		push_error("Enemy sheet not imported yet: %s" % png_path)
		return false

	var sf: SpriteFrames = SpriteFrames.new()
	if sf.has_animation(&"default"):
		sf.remove_animation(&"default")

	# Для swamper используем полноценный 8-строчный лист с угловыми вариациями
	if id == "swamper":
		for d8: int in range(8):
			_add_anim(sf, "stand_%d" % d8, tex, d8, [0], 1.0, false)
			_add_anim(sf, "walk_%d" % d8, tex, d8, [1, 2, 3, 4], 8.0, true)
			_add_anim(sf, "attack_%d" % d8, tex, d8, [5, 6], 10.0, false)
		var death_rows: Array[int] = [0, 2, 4, 6]
		for d4: int in range(4):
			_add_anim(sf, "dying_%d" % d4, tex, death_rows[d4], [7, 8, 9], 8.0, false)
			_add_anim(sf, "dead_%d" % d4, tex, death_rows[d4], [9], 1.0, false)
	else:
		# 8 направлений ссылаются на 4 строки спрайт-листа
		var row_for_dir8: Array[int] = [0, 1, 1, 2, 2, 3, 3, 0]
		for d8: int in range(8):
			var row: int = row_for_dir8[d8]
			_add_anim(sf, "stand_%d" % d8, tex, row, [0], 1.0, false)
			_add_anim(sf, "walk_%d" % d8, tex, row, [1, 2, 3, 4], 8.0, true)
			_add_anim(sf, "attack_%d" % d8, tex, row, [5, 6], 10.0, false)

		for d4: int in range(4):
			_add_anim(sf, "dying_%d" % d4, tex, d4, [7, 8, 9], 8.0, false)
			_add_anim(sf, "dead_%d" % d4, tex, d4, [9], 1.0, false)

	var out_tres: String = "%s/%s_frames.tres" % [OUT_DIR, id]
	var err: Error = ResourceSaver.save(sf, out_tres)
	if err != OK:
		push_error("Failed to save SpriteFrames %s (err=%d)" % [out_tres, err])
		return false
	return true


func _add_anim(sf: SpriteFrames, anim_name: String, tex: Texture2D, row: int, cols: Array[int], fps: float, loop: bool) -> void:
	var key: StringName = StringName(anim_name)
	sf.add_animation(key)
	sf.set_animation_speed(key, fps)
	sf.set_animation_loop(key, loop)
	for col: int in cols:
		var at: AtlasTexture = AtlasTexture.new()
		at.atlas = tex
		at.region = Rect2(col * FRAME_SIZE, row * FRAME_SIZE, FRAME_SIZE, FRAME_SIZE)
		sf.add_frame(key, at)


func _box(img: Image, x: int, y: int, w: int, h: int, color: Color, outline: bool = true) -> void:
	if outline:
		_rect(img, x - 2, y - 2, w + 4, h + 4, OUTLINE)
	_rect(img, x, y, w, h, color)


func _rect(img: Image, x: int, y: int, w: int, h: int, color: Color) -> void:
	var iw: int = img.get_width()
	var ih: int = img.get_height()
	var x0: int = maxi(0, x)
	var y0: int = maxi(0, y)
	var x1: int = mini(iw, x + w)
	var y1: int = mini(ih, y + h)
	for py: int in range(y0, y1):
		for px: int in range(x0, x1):
			img.set_pixel(px, py, color)


func _disc(img: Image, cx: int, cy: int, r: int, color: Color, outline: bool = true) -> void:
	if outline:
		_fill_circle(img, cx, cy, r + 2, OUTLINE)
	_fill_circle(img, cx, cy, r, color)


func _fill_circle(img: Image, cx: int, cy: int, r: int, color: Color) -> void:
	var iw: int = img.get_width()
	var ih: int = img.get_height()
	var r2: int = r * r
	for py: int in range(maxi(0, cy - r), mini(ih, cy + r + 1)):
		var dy: int = py - cy
		for px: int in range(maxi(0, cx - r), mini(iw, cx + r + 1)):
			var dx: int = px - cx
			if dx * dx + dy * dy <= r2:
				img.set_pixel(px, py, color)


func _ring(img: Image, cx: int, cy: int, r: int, color: Color) -> void:
	var iw: int = img.get_width()
	var ih: int = img.get_height()
	var r_out2: int = (r + 2) * (r + 2)
	var r_in2: int = maxi(0, r - 2) * maxi(0, r - 2)
	for py: int in range(maxi(0, cy - r - 2), mini(ih, cy + r + 3)):
		var dy: int = py - cy
		for px: int in range(maxi(0, cx - r - 2), mini(iw, cx + r + 3)):
			var dx: int = px - cx
			var d2: int = dx * dx + dy * dy
			if d2 <= r_out2 and d2 >= r_in2:
				img.set_pixel(px, py, color)
