class_name VietnamTheme
extends RefCounted

## Native matte field-card interface: reference palette, strong ink edge,
## consistent typography and no metal-rivet or leaf-frame textures.
const TEX_BG_MENU: Texture2D = preload("res://assets/ui/vietnam/vn_bg_menu.jpg")
const TEX_BG_END: Texture2D = preload("res://assets/ui/vietnam/vn_bg_end.jpg")
const TEX_LOGO: Texture2D = preload("res://assets/ui/vietnam/vn_logo.jpg")
const FONT_BOLD: FontFile = preload("res://assets/fonts/field/IBMPlexSans-Bold.ttf")
const FONT_REGULAR: FontFile = preload("res://assets/fonts/field/IBMPlexSans-Regular.ttf")
const FONT_DISPLAY: FontFile = preload("res://assets/fonts/field/Oswald-Bold.ttf")

const COL_GOLD := Color("#ead19a")
const COL_CREAM := Color("#f1e4c4")
const COL_DARK := Color("#12170e")
const COL_KHAKI := Color(0.45, 0.39, 0.24, 0.9)
const COL_FIELD_BG := Color(0.11, 0.14, 0.09, 0.96)
const COL_BACKDROP := Color(0.04, 0.07, 0.03, 0.72)

# StyleBoxFlat is resolution-independent and shares the same proportions
# at 720p and 4K. Muted hover focus communicates state without flashing.
static func button_stylebox(state: String = "normal") -> StyleBoxFlat:
	var bg:=Color("#3d4a2d")
	var edge:=Color("#151a10")
	match state:
		"hover", "focus":
			bg=Color("#68744a")
			edge=Color("#b9aa72")
		"pressed":
			bg=Color("#2a331f")
		"disabled":
			bg=Color("#303528")
	var sb:=flat_style(bg,edge,2,2,13,6)
	sb.border_width_bottom=3
	sb.shadow_color=Color(0,0,0,.24)
	sb.shadow_offset=Vector2(0,2)
	sb.shadow_size=2
	return sb

static func panel_stylebox(pad_h: float = 22.0, pad_v: float = 18.0) -> StyleBoxFlat:
	var sb:=StyleBoxFlat.new()
	sb.bg_color=Color("#283322")
	sb.border_color=Color("#14190f")
	sb.set_border_width_all(3)
	sb.set_corner_radius_all(2)
	sb.content_margin_left=minf(pad_h,30.0)
	sb.content_margin_right=minf(pad_h,30.0)
	sb.content_margin_top=minf(pad_v,26.0)
	sb.content_margin_bottom=minf(pad_v,26.0)
	sb.shadow_color=Color(0,0,0,.35)
	sb.shadow_size=5
	sb.shadow_offset=Vector2(0,3)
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


## Style a Button as a restrained field-card.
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
	btn.add_theme_constant_override("outline_size", 1)
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	var min_height:=32.0 if font_size<=14 else 40.0
	if btn.custom_minimum_size.y < min_height:
		btn.custom_minimum_size.y = min_height


static func apply_panel(panel: PanelContainer, pad_h: float = 22.0, pad_v: float = 18.0) -> void:
	if panel == null:
		return
	panel.add_theme_stylebox_override("panel", panel_stylebox(pad_h, pad_v))


static func apply_label(lbl: Label, is_header: bool = false) -> void:
	if lbl == null:
		return
	lbl.add_theme_font_override("font", FONT_DISPLAY if is_header else FONT_REGULAR)
	lbl.add_theme_color_override("font_color", COL_GOLD if is_header else COL_CREAM)
	lbl.add_theme_color_override("font_outline_color", COL_DARK)
	lbl.add_theme_constant_override("outline_size", 2 if is_header else 1)
	lbl.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.26))
	lbl.add_theme_constant_override("shadow_offset_x", 1)
	lbl.add_theme_constant_override("shadow_offset_y", 2)


static func apply_line_edit(le: LineEdit) -> void:
	if le == null:
		return
	le.add_theme_stylebox_override("normal", flat_style(COL_FIELD_BG, COL_KHAKI, 2, 4, 10, 6))
	le.add_theme_stylebox_override("focus", flat_style(COL_FIELD_BG, COL_GOLD, 2, 4, 10, 6))
	le.add_theme_font_override("font", FONT_REGULAR)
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


## The panel itself supplies a compact ink border. Decorative overlaid
## frames are deliberately removed; callers safely accept a null frame.
static func add_frame(root: Control, _target: Control, _outset: float = 18.0) -> NinePatchRect:
	if root:
		var existing:=root.get_node_or_null("VietnamFrame")
		if existing: existing.queue_free()
	return null

## Dark translucent backdrop for modal overlays.
static func apply_backdrop(rect: ColorRect) -> void:
	if rect:
		rect.color = COL_BACKDROP
