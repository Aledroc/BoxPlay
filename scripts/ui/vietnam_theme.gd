class_name VietnamTheme
extends RefCounted

## Shared Vietnam-style look for every menu screen.
## Buttons and panels are drawn from generated olive plates (assets/ui/vietnam),
## stretched as nine-patch so the corner rivets stay round at any size.

const TEX_BTN_NORMAL: Texture2D = preload("res://assets/ui/vietnam/vn_btn_normal.jpg")
const TEX_BTN_HOVER: Texture2D = preload("res://assets/ui/vietnam/vn_btn_hover.jpg")
const TEX_BTN_PRESSED: Texture2D = preload("res://assets/ui/vietnam/vn_btn_pressed.jpg")
const TEX_PANEL: Texture2D = preload("res://assets/ui/vietnam/vn_panel.jpg")
const TEX_FRAME: Texture2D = preload("res://assets/lobby/vietnam_menu_frame.png")
const TEX_BG_MENU: Texture2D = preload("res://assets/ui/vietnam/vn_bg_menu.jpg")
const TEX_BG_END: Texture2D = preload("res://assets/ui/vietnam/vn_bg_end.jpg")
const TEX_LOGO: Texture2D = preload("res://assets/ui/vietnam/vn_logo.jpg")
const FONT_BOLD: FontFile = preload("res://assets/hud/calibri_bold.ttf")

const COL_GOLD := Color(0.96, 0.85, 0.38, 1.0)
const COL_CREAM := Color(0.96, 0.93, 0.83, 1.0)
const COL_DARK := Color(0.07, 0.09, 0.06, 1.0)
const COL_KHAKI := Color(0.45, 0.39, 0.24, 0.9)
const COL_FIELD_BG := Color(0.11, 0.14, 0.09, 0.96)
const COL_BACKDROP := Color(0.04, 0.07, 0.03, 0.72)

const BTN_PLATE_HEIGHT := 64
const PANEL_PLATE_HEIGHT := 360

static var _plate_cache: Dictionary = {}


## Downscale a generated plate once so nine-patch margins stay small enough for menu-sized controls.
static func _plate(tex: Texture2D, height: int) -> Texture2D:
	var key := "%s@%d" % [tex.resource_path, height]
	if _plate_cache.has(key):
		return _plate_cache[key]
	var img := tex.get_image()
	if img == null:
		return tex
	if img.is_compressed():
		img.decompress()
	img.convert(Image.FORMAT_RGBA8)
	var w := int(round(float(img.get_width()) * float(height) / float(img.get_height())))
	img.resize(maxi(w, 1), height, Image.INTERPOLATE_LANCZOS)
	var out := ImageTexture.create_from_image(img)
	_plate_cache[key] = out
	return out


static func button_stylebox(state: String = "normal") -> StyleBoxTexture:
	var sb := StyleBoxTexture.new()
	match state:
		"hover", "focus":
			sb.texture = _plate(TEX_BTN_HOVER, BTN_PLATE_HEIGHT)
		"pressed":
			sb.texture = _plate(TEX_BTN_PRESSED, BTN_PLATE_HEIGHT)
		"disabled":
			sb.texture = _plate(TEX_BTN_NORMAL, BTN_PLATE_HEIGHT)
			sb.modulate_color = Color(0.62, 0.62, 0.58, 0.78)
		_:
			sb.texture = _plate(TEX_BTN_NORMAL, BTN_PLATE_HEIGHT)
	sb.texture_margin_left = 22.0
	sb.texture_margin_right = 22.0
	sb.texture_margin_top = 18.0
	sb.texture_margin_bottom = 18.0
	sb.content_margin_left = 16.0
	sb.content_margin_right = 16.0
	sb.content_margin_top = 6.0
	sb.content_margin_bottom = 6.0
	return sb


static func panel_stylebox(pad_h: float = 22.0, pad_v: float = 18.0) -> StyleBoxTexture:
	var sb := StyleBoxTexture.new()
	sb.texture = _plate(TEX_PANEL, PANEL_PLATE_HEIGHT)
	sb.texture_margin_left = 44.0
	sb.texture_margin_right = 44.0
	sb.texture_margin_top = 44.0
	sb.texture_margin_bottom = 44.0
	sb.content_margin_left = pad_h
	sb.content_margin_right = pad_h
	sb.content_margin_top = pad_v
	sb.content_margin_bottom = pad_v
	return sb


static func flat_style(bg: Color, border: Color, border_w: int = 2, radius: int = 4, pad_h: int = 12, pad_v: int = 8) -> StyleBoxFlat:
	var st := StyleBoxFlat.new()
	st.bg_color = bg
	st.border_color = border
	st.set_border_width_all(border_w)
	st.set_corner_radius_all(radius)
	st.content_margin_left = pad_h
	st.content_margin_right = pad_h
	st.content_margin_top = pad_v
	st.content_margin_bottom = pad_v
	return st


## Style a Button (or any BaseButton that supports theme styleboxes) as an olive plate.
static func apply_button(btn: Button, font_size: int = 20) -> void:
	if btn == null:
		return
	btn.add_theme_stylebox_override("normal", button_stylebox("normal"))
	btn.add_theme_stylebox_override("hover", button_stylebox("hover"))
	btn.add_theme_stylebox_override("hover_pressed", button_stylebox("pressed"))
	btn.add_theme_stylebox_override("pressed", button_stylebox("pressed"))
	btn.add_theme_stylebox_override("focus", button_stylebox("hover"))
	btn.add_theme_stylebox_override("disabled", button_stylebox("disabled"))
	btn.add_theme_font_override("font", FONT_BOLD)
	btn.add_theme_font_size_override("font_size", font_size)
	btn.add_theme_color_override("font_color", COL_CREAM)
	btn.add_theme_color_override("font_hover_color", COL_GOLD)
	btn.add_theme_color_override("font_pressed_color", COL_GOLD)
	btn.add_theme_color_override("font_focus_color", COL_GOLD)
	btn.add_theme_color_override("font_disabled_color", Color(0.75, 0.75, 0.70, 0.7))
	btn.add_theme_color_override("font_outline_color", COL_DARK)
	btn.add_theme_constant_override("outline_size", 4)
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	if btn.custom_minimum_size.y < 40.0:
		btn.custom_minimum_size.y = 40.0


static func apply_panel(panel: PanelContainer, pad_h: float = 22.0, pad_v: float = 18.0) -> void:
	if panel == null:
		return
	panel.add_theme_stylebox_override("panel", panel_stylebox(pad_h, pad_v))


static func apply_label(lbl: Label, is_header: bool = false) -> void:
	if lbl == null:
		return
	lbl.add_theme_font_override("font", FONT_BOLD)
	lbl.add_theme_color_override("font_color", COL_GOLD if is_header else COL_CREAM)
	lbl.add_theme_color_override("font_outline_color", COL_DARK)
	lbl.add_theme_constant_override("outline_size", 5 if is_header else 3)
	lbl.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.45))
	lbl.add_theme_constant_override("shadow_offset_x", 1)
	lbl.add_theme_constant_override("shadow_offset_y", 2)


static func apply_line_edit(le: LineEdit) -> void:
	if le == null:
		return
	le.add_theme_stylebox_override("normal", flat_style(COL_FIELD_BG, COL_KHAKI, 2, 4, 10, 6))
	le.add_theme_stylebox_override("focus", flat_style(COL_FIELD_BG, COL_GOLD, 2, 4, 10, 6))
	le.add_theme_font_override("font", FONT_BOLD)
	le.add_theme_color_override("font_color", COL_CREAM)
	le.add_theme_color_override("caret_color", COL_GOLD)


static func apply_option_button(ob: OptionButton) -> void:
	if ob == null:
		return
	apply_button(ob, ob.get_theme_font_size("font_size") if ob.has_theme_font_size("font_size") else 18)
	var popup := ob.get_popup()
	if popup:
		popup.add_theme_stylebox_override("panel", flat_style(Color(0.13, 0.17, 0.10, 0.98), COL_KHAKI, 2, 4, 8, 8))
		popup.add_theme_stylebox_override("hover", flat_style(Color(0.30, 0.38, 0.22, 1.0), COL_GOLD, 1, 3, 6, 4))
		popup.add_theme_font_override("font", FONT_BOLD)
		popup.add_theme_color_override("font_color", COL_CREAM)
		popup.add_theme_color_override("font_hover_color", COL_GOLD)


static func apply_slider(sl: HSlider) -> void:
	if sl == null:
		return
	var bg := flat_style(Color(0.09, 0.11, 0.07, 1.0), COL_DARK, 1, 3, 0, 4)
	var fill := flat_style(Color(0.84, 0.68, 0.24, 1.0), COL_DARK, 1, 3, 0, 0)
	sl.add_theme_stylebox_override("slider", bg)
	sl.add_theme_stylebox_override("grabber_area", fill)
	sl.add_theme_stylebox_override("grabber_area_highlight", fill)


static func apply_check_button(cb: CheckButton) -> void:
	if cb == null:
		return
	cb.add_theme_font_override("font", FONT_BOLD)
	cb.add_theme_color_override("font_color", COL_CREAM)
	cb.add_theme_color_override("font_pressed_color", COL_GOLD)
	cb.add_theme_color_override("font_hover_color", COL_GOLD)
	cb.add_theme_color_override("font_hover_pressed_color", COL_GOLD)
	cb.add_theme_color_override("font_outline_color", COL_DARK)
	cb.add_theme_constant_override("outline_size", 3)


static func apply_item_list(il: ItemList) -> void:
	if il == null:
		return
	il.add_theme_stylebox_override("panel", flat_style(COL_FIELD_BG, COL_KHAKI, 2, 4, 8, 8))
	il.add_theme_stylebox_override("selected", flat_style(Color(0.30, 0.38, 0.22, 1.0), COL_GOLD, 1, 3, 6, 3))
	il.add_theme_stylebox_override("selected_focus", flat_style(Color(0.34, 0.43, 0.24, 1.0), COL_GOLD, 1, 3, 6, 3))
	il.add_theme_font_override("font", FONT_BOLD)
	il.add_theme_color_override("font_color", COL_CREAM)
	il.add_theme_color_override("font_selected_color", COL_GOLD)
	il.add_theme_color_override("font_outline_color", COL_DARK)
	il.add_theme_constant_override("outline_size", 3)


static func _is_header_label(node: Node) -> bool:
	var n := String(node.name).to_lower()
	return n.contains("title") or n.contains("header") or n.contains("objective") or n.contains("sectiontitle")


## Walk a subtree and restyle every standard control found in it.
static func apply_tree(root: Node, header_font_size: int = 0) -> void:
	if root == null:
		return
	if root is Button and not (root is OptionButton) and not (root is CheckButton):
		var b := root as Button
		var fs := b.get_theme_font_size("font_size")
		apply_button(b, clampi(fs if fs > 0 else 20, 16, 26))
	elif root is OptionButton:
		apply_option_button(root as OptionButton)
	elif root is CheckButton:
		apply_check_button(root as CheckButton)
	elif root is LineEdit:
		apply_line_edit(root as LineEdit)
	elif root is HSlider:
		apply_slider(root as HSlider)
	elif root is ItemList:
		apply_item_list(root as ItemList)
	elif root is PanelContainer:
		apply_panel(root as PanelContainer)
	elif root is Label:
		var lbl := root as Label
		apply_label(lbl, _is_header_label(lbl))
		if header_font_size > 0 and _is_header_label(lbl):
			lbl.add_theme_font_size_override("font_size", header_font_size)
	for child in root.get_children():
		apply_tree(child, header_font_size)


## Full-screen jungle background. Reuses an existing "Background" TextureRect when present.
static func set_background(root: Control, end_screen: bool = false, dim: float = 0.28) -> void:
	if root == null:
		return
	var bg := root.get_node_or_null("Background") as TextureRect
	if bg == null:
		bg = TextureRect.new()
		bg.name = "Background"
		bg.set_anchors_preset(Control.PRESET_FULL_RECT)
		root.add_child(bg)
		root.move_child(bg, 0)
	bg.texture = TEX_BG_END if end_screen else TEX_BG_MENU
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var shade := root.get_node_or_null("VietnamShade") as ColorRect
	if shade == null:
		shade = ColorRect.new()
		shade.name = "VietnamShade"
		shade.set_anchors_preset(Control.PRESET_FULL_RECT)
		shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
		root.add_child(shade)
		root.move_child(shade, bg.get_index() + 1)
	shade.color = Color(0.03, 0.06, 0.03, dim)


static func apply_logo(logo: TextureRect) -> void:
	if logo == null:
		return
	logo.texture = TEX_LOGO
	logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	logo.mouse_filter = Control.MOUSE_FILTER_IGNORE


## Leaf-and-barbed-wire frame around a panel, kept undistorted at the corners.
static func add_frame(root: Control, target: Control, outset: float = 18.0) -> NinePatchRect:
	if root == null or target == null:
		return null
	var frame := root.get_node_or_null("VietnamFrame") as NinePatchRect
	if frame == null:
		frame = NinePatchRect.new()
		frame.name = "VietnamFrame"
		frame.texture = TEX_FRAME
		frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
		frame.axis_stretch_horizontal = NinePatchRect.AXIS_STRETCH_MODE_STRETCH
		frame.axis_stretch_vertical = NinePatchRect.AXIS_STRETCH_MODE_STRETCH
		frame.patch_margin_left = 150
		frame.patch_margin_right = 150
		frame.patch_margin_top = 150
		frame.patch_margin_bottom = 150
		root.add_child(frame)
	frame.z_index = 5
	_sync_frame(frame, target, outset)
	target.resized.connect(func(): _sync_frame(frame, target, outset))
	root.resized.connect(func(): _sync_frame(frame, target, outset))
	return frame


static func _sync_frame(frame: NinePatchRect, target: Control, outset: float) -> void:
	if not is_instance_valid(frame) or not is_instance_valid(target):
		return
	var rect := target.get_global_rect()
	var root := frame.get_parent() as Control
	if root:
		var base := root.get_global_rect()
		rect.position -= base.position
	frame.position = rect.position - Vector2(outset, outset)
	frame.size = rect.size + Vector2(outset * 2.0, outset * 2.0)


## Dark translucent backdrop for modal overlays.
static func apply_backdrop(rect: ColorRect) -> void:
	if rect:
		rect.color = COL_BACKDROP
