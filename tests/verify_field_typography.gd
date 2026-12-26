extends Node
## Typography/cursor presentation only. Run after a Godot import.
const SETTINGS := preload("res://screens/screen_settings.tscn")
const LOADOUT := preload("res://ui/loadout_screen.tscn")
const MISSION := preload("res://world/missions/mission_world.tscn")
const CURSOR := preload("res://assets/ui/cursors/field_reticle.png")
const CHARS := "АБВГДЕЁЖЗИЙКЛМНОПРСТУФХЦЧШЩЪЫЬЭЮЯабвгдеёжзийклмнопрстуфхцчшщъыьэюяABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789"
var n := 0
var failures := 0

func check(ok: bool, label: String) -> void:
	n += 1
	print("FIELD_UI ", label, " = ", ok)
	if not ok:
		failures += 1

func _ready() -> void:
	call_deferred("run")

func frames() -> void:
	for i in 8:
		await get_tree().process_frame

func in_frame(node: Control, dims: Vector2i) -> bool:
	var box := node.get_global_transform() * Rect2(Vector2.ZERO, node.size)
	return Rect2(Vector2.ZERO, Vector2(dims)).grow(1.0).encloses(box)

func fits_text(control: Control) -> bool:
	var font: Font = control.get_theme_font("font")
	var font_size := control.get_theme_font_size("font_size")
	var width: float = font.get_string_size(control.text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	if control is Button:
		width += control.get_theme_stylebox("normal").get_minimum_size().x
	return width <= control.size.x + 1.0

func run() -> void:
	for font in [VietnamTheme.FONT_REGULAR, VietnamTheme.FONT_BOLD, VietnamTheme.FONT_DISPLAY]:
		var missing := ""
		for character in CHARS:
			if not font.has_char(character.unicode_at(0)):
				missing += character
		check(missing.is_empty(), "%s: %d Latin / Cyrillic / numeric glyphs; missing=%s" % [font.get_font_name(), CHARS.length(), missing])
	for font in [VietnamTheme.FONT_REGULAR,VietnamTheme.FONT_BOLD]:
		var reference: float = font.get_string_size("00:00",HORIZONTAL_ALIGNMENT_LEFT,-1,15).x
		var tabular := true
		for i in 10:
			var digit := str(i)
			tabular = tabular and is_equal_approx(reference,font.get_string_size(digit+digit+":"+digit+digit,HORIZONTAL_ALIGNMENT_LEFT,-1,15).x)
		check(tabular, "%s timer and reserve use tabular figures" % font.get_font_name())
	var tex := CURSOR.get_image()
	check(ProjectSettings.get_setting("display/mouse_cursor/custom_image") == InputManager.MENU_POINTER.resource_path, "menu pointer configured")
	check(ProjectSettings.get_setting("display/mouse_cursor/custom_image_hotspot") == Vector2(2, 2) and not InputManager._wants_aim_cursor(self), "menu pointer tip")
	check(InputManager.AIM_POINTER == CURSOR and tex.get_size() == Vector2i(33, 33), "combat reticle")
	var clear := true
	for x in range(12,21):
		for y in range(12,21):
			clear = clear and (tex.get_pixel(x,y).a < 0.01)
	check(clear, "central 9x9 is unobstructed")
	check(tex.get_pixel(14,6).get_luminance() < 0.18 and tex.get_pixel(16,7).get_luminance() > 0.7, "light and dark keylines")
	for dims in [Vector2i(800,600), Vector2i(1280,720)]:
		var vp := SubViewport.new()
		vp.size = dims
		add_child(vp)
		var settings := SETTINGS.instantiate() as Control
		vp.add_child(settings)
		await frames()
		var card := settings.get_node("Card") as Control
		var title := card.get_node("Margin/VBox/TitleLabel") as Label
		var back := card.get_node("Margin/VBox/ButtonsRow/BackButton") as Button
		check(in_frame(card,dims) and in_frame(back,dims), "%s settings panel and Back visible" % dims)
		check(title.get_theme_font("font") == VietnamTheme.FONT_DISPLAY and fits_text(title) and fits_text(back), "%s settings heading/font and action fit" % dims)
		check(back.mouse_default_cursor_shape == Control.CURSOR_POINTING_HAND, "menus retain native action affordance")
		settings.queue_free()
		await frames()
		var loadout := LOADOUT.instantiate() as LoadoutScreen
		vp.add_child(loadout)
		loadout.open_camp_loadout({1: {"name":"БЕРЁЗА","ready":false}},1)
		await frames()
		loadout._apply_fit()
		check(loadout.player_cards.size() == 4 and in_frame(loadout.player_cards[0],dims) and in_frame(loadout.player_cards[3],dims), "%s all four squad cards contained" % dims)
		check(in_frame(loadout._notice,dims) and fits_text(loadout._notice) and fits_text(loadout._mission_label) and fits_text(loadout._balance_label), "%s camp text and footer fit" % dims)
		var my_card: Dictionary = loadout._cards[0]
		var caption: Label = my_card.weapons[0].sub
		var text_px := caption.get_theme_font_size("font_size") * caption.get_global_transform().get_scale().y
		check(text_px >= 9.0, "%s small loadout caption legible (%.2f physical px)" % [dims,text_px])
		var combos_fit := true
		for row in my_card.stratagems:
			var sub: Label = row.sub
			var btn: Control = row.button
			combos_fit = combos_fit and sub.get_visible_line_count() >= sub.get_line_count() and btn.get_global_rect().grow(1).encloses(sub.get_global_rect())
		check(combos_fit, "%s full direction sequences contained across all four cards" % dims)
		var status: Label = my_card.status
		check(status.get_theme_font_size("font_size") * status.get_global_transform().get_scale().y >= 10.0 and fits_text(status), "%s readiness is legible and not clipped" % dims)
		loadout._open_stratagem(0)
		await frames()
		check(in_frame(loadout._drawer,dims) and in_frame(loadout._drawer_pick,dims), "%s details drawer and action fit" % dims)
		loadout.queue_free()
		await frames()
		var mission := MISSION.instantiate() as MissionWorld
		vp.add_child(mission)
		await frames()
		var labels := mission.hud.find_children("*","Label",true,false)
		var player := mission._get_local_player()
		if is_instance_valid(player):
			var locked := player.input_locked
			var airborne := player.airlift_active
			player.airlift_active = false
			player.input_locked = false
			check(InputManager._wants_aim_cursor(mission), "combat aiming")
			player.map_open = true
			check(not InputManager._wants_aim_cursor(mission), "map pointer")
			player.map_open = false
			mission.hud.is_paused = true
			check(not InputManager._wants_aim_cursor(mission), "pause pointer")
			mission.hud.is_paused = false
			player.input_locked = locked
			player.airlift_active = airborne
		var matched := 0
		for label: Label in labels:
			if label.get_theme_font("font") == VietnamTheme.FONT_BOLD or label.get_theme_font("font") == VietnamTheme.FONT_REGULAR:
				matched += 1
		check(matched >= 30, "%s live HUD uses field text (%d labels)" % [dims,matched])
		var panel: Control = mission._hud.command_surface
		var shortened: String = panel._fit("ПОДКРЕПЛЕНИЕ: РАДИОСВЯЗЬ ПОДАВЛЕНА",121.0,panel.B,13)
		check(panel.B == VietnamTheme.FONT_BOLD and panel.F == VietnamTheme.FONT_REGULAR and panel.B.get_string_size(shortened,HORIZONTAL_ALIGNMENT_LEFT,-1,13).x <= 121.0, "%s radio HUD truncates long Russian text to its own plate" % dims)
		var vanilla := Label.new()
		vp.add_child(vanilla)
		var theme_font: Font = vanilla.get_theme_font("font")
		if theme_font is FontVariation:
			theme_font = (theme_font as FontVariation).base_font
		check(theme_font != null and theme_font.resource_path == VietnamTheme.FONT_REGULAR.resource_path, "unoverridden text uses portable field font")
		vp.queue_free()
		await frames()
	print("FIELD_UI_RESULT ", n-failures,"/",n)
	get_tree().quit(1 if failures else 0)
