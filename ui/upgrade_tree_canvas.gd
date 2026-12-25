class_name UpgradeTreeCanvas
extends Control

## Helldivers 1-style upgrade tree styled in Black Lotus's native VietnamTheme:
## matte army-olive field board, strong ink edges (#14190f), brass/khaki accents
## (#b9aa72 / #ead19a), ordnance stencil stripes, and crisp 90-degree schematic traces.

signal node_clicked(branch_id: String, tier_level: int)

const FONT_REG: FontFile = preload("res://assets/fonts/field/IBMPlexSans-Regular.ttf")
const FONT_BOLD: FontFile = preload("res://assets/fonts/field/IBMPlexSans-Bold.ttf")

const COL_BOARD_BG := Color("#192115")
const COL_INK := Color("#12170e")
const COL_OLIVE_CARD := Color("#2e3a24")
const COL_OLIVE_BOUGHT := Color("#465632")
const COL_OLIVE_LOCKED := Color("#21261c")
const COL_BRASS := Color("#b9aa72")
const COL_GOLD := Color("#ead19a")
const COL_CREAM := Color("#f1e4c4")
const COL_MUTED := Color("#9ea48b")
const COL_STAMP_RED := Color("#b84b3e")

var branches: Array = []
var active_branch_id: String = ""
var current_level: int = 0
var inspected_branch_id: String = ""
var inspected_tier: int = 1
var base_icon: Texture2D = null
var base_label: String = "БАЗА"

var _hit_nodes: Array[Dictionary] = []
var _hover_key: String = ""


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	custom_minimum_size = Vector2(0.0, 200.0)


func configure(
	p_branches: Array,
	p_active_branch: String,
	p_level: int,
	p_inspected_branch: String,
	p_inspected_tier: int,
	p_icon: Texture2D,
	p_base_label: String = "БАЗА"
) -> void:
	branches = p_branches
	active_branch_id = p_active_branch
	current_level = p_level
	inspected_branch_id = p_inspected_branch
	inspected_tier = clampi(p_inspected_tier, 1, 3)
	base_icon = p_icon
	base_label = p_base_label
	queue_redraw()


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		var mpos: Vector2 = (event as InputEventMouseMotion).position
		var next_hover := ""
		for h in _hit_nodes:
			if (h["rect"] as Rect2).has_point(mpos):
				next_hover = "%s:%d" % [h["branch_id"], int(h["tier"])]
				break
		if next_hover != _hover_key:
			_hover_key = next_hover
			mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if not _hover_key.is_empty() else Control.CURSOR_ARROW
			queue_redraw()
	elif event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
			for h in _hit_nodes:
				if (h["rect"] as Rect2).has_point(mb.position):
					node_clicked.emit(String(h["branch_id"]), int(h["tier"]))
					accept_event()
					return


func _muted_ordnance(raw: Color) -> Color:
	# Desaturate neon branch tints into authentic matte Vietnam ordnance paint
	return raw.lerp(Color("#8c8358"), 0.32)


func _draw_field_card(r: Rect2, fill: Color, border: Color, border_w: float = 2.0, stripe_col: Color = Color.TRANSPARENT) -> void:
	# Drop shadow matching VietnamTheme.panel_stylebox
	draw_rect(Rect2(r.position + Vector2(0.0, 2.0), r.size), Color(0.0, 0.0, 0.0, 0.34), true)
	draw_rect(r, fill, true)
	# Ordnance stencil stripe on left edge
	if stripe_col.a > 0.05:
		draw_rect(Rect2(r.position + Vector2(2.0, 2.0), Vector2(5.0, r.size.y - 4.0)), stripe_col, true)
		draw_line(r.position + Vector2(7.0, 2.0), r.position + Vector2(7.0, r.size.y - 2.0), COL_INK, 1.0)
	# Strong ink outer border + subtle bottom depth lip
	draw_rect(r, border, false, border_w)
	draw_line(Vector2(r.position.x, r.end.y - 1.0), Vector2(r.end.x, r.end.y - 1.0), COL_INK, 2.0)


func _draw_text_ink(font: Font, pos: Vector2, txt: String, fsize: int, col: Color, align: int = HORIZONTAL_ALIGNMENT_LEFT, max_w: float = -1.0) -> void:
	draw_string_outline(font, pos, txt, align, max_w, fsize, 2, COL_INK)
	draw_string(font, pos, txt, align, max_w, fsize, col)


func _fit_text(txt: String, max_w: float, font: Font, fsize: int) -> String:
	if font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize).x <= max_w:
		return txt
	var out := txt
	while out.length() > 1 and font.get_string_size(out + "…", HORIZONTAL_ALIGNMENT_LEFT, -1, fsize).x > max_w:
		out = out.left(out.length() - 1)
	return out + "…"


func _draw() -> void:
	_hit_nodes.clear()
	var sz := size
	if sz.x < 40.0 or sz.y < 40.0:
		return

	# Matte field-manual board with strong ink frame & inner brass rule
	var bg_rect := Rect2(Vector2.ZERO, sz)
	draw_rect(bg_rect, COL_BOARD_BG, true)
	draw_rect(bg_rect.grow(-3.0), Color(COL_BRASS, 0.25), false, 1.0)
	draw_rect(bg_rect, COL_INK, false, 3.0)

	# Subtle field-map coordinate ticks (olive drafting paper, not sci-fi grid)
	var tick_col := Color(COL_BRASS, 0.14)
	var gx := 36.0
	while gx < sz.x - 16.0:
		draw_line(Vector2(gx, 4.0), Vector2(gx, 9.0), tick_col, 1.0)
		draw_line(Vector2(gx, sz.y - 9.0), Vector2(gx, sz.y - 4.0), tick_col, 1.0)
		gx += 36.0

	if branches.is_empty():
		return

	var count := branches.size()
	var is_locked_in := current_level > 0

	# Root BASE field card on the left
	var root_size := Vector2(82.0, 58.0)
	var root_center := Vector2(56.0, sz.y * 0.5)
	var root_rect := Rect2(root_center - root_size * 0.5, root_size)

	# Layout columns for Tiers I, II, III
	var bus_x := root_rect.end.x + 22.0
	var first_col_x := bus_x + 76.0
	var right_margin := 78.0
	var col_span := maxf(90.0, (sz.x - first_col_x - right_margin) / 2.0)
	var node_w := clampf(col_span - 24.0, 88.0, 128.0)
	var node_h := 38.0 if count >= 3 else 46.0

	var top_pad := 29.0 if count >= 3 else 44.0
	var bot_pad := 23.0 if count >= 3 else 36.0
	var usable_h := maxf(40.0, sz.y - top_pad - bot_pad)

	# 1. Crisp 90-degree military manual traces (ink backing + brass/ordnance core)
	for bi in range(count):
		var b: Dictionary = branches[bi]
		var b_id := String(b.get("id", ""))
		var raw_col = b.get("accent_color", COL_GOLD)
		var paint: Color = _muted_ordnance(raw_col if raw_col is Color else COL_GOLD)
		var is_active := b_id == active_branch_id
		var is_blocked := is_locked_in and not is_active

		var row_y := root_center.y if count == 1 else (top_pad + usable_h * (float(bi) / float(count - 1)))
		var first_left_x := first_col_x - node_w * 0.5

		var trace_pts := PackedVector2Array([
			Vector2(root_rect.end.x, root_center.y),
			Vector2(bus_x, root_center.y),
			Vector2(bus_x, row_y),
			Vector2(first_left_x, row_y),
		])
		var trace_col := Color(0.28, 0.30, 0.24, 0.55) if is_blocked else (COL_GOLD if (is_active and current_level >= 1) else Color(COL_BRASS, 0.72))
		var trace_w := 3.0 if (is_active and current_level >= 1) else 2.0
		draw_polyline(trace_pts, COL_INK, trace_w + 2.0, false)
		draw_polyline(trace_pts, trace_col, trace_w, false)
		# Junction rivet dot at bus split
		draw_circle(Vector2(bus_x, row_y), 3.0, COL_INK)
		draw_circle(Vector2(bus_x, row_y), 1.8, trace_col)

		# Stencil branch label above the branch row
		var tag_txt := _fit_text(String(b.get("title", b_id)).to_upper(), first_left_x + node_w - bus_x + 28.0, FONT_BOLD, 10)
		var tag_col := Color(0.55, 0.56, 0.48, 0.65) if is_blocked else (COL_GOLD if is_active else COL_CREAM)
		_draw_text_ink(FONT_BOLD, Vector2(first_left_x, row_y - node_h * 0.5 - 4.0), tag_txt, 10, tag_col)

		# Inter-tier traces (I -> II -> III)
		var tiers: Array = b.get("tiers", [])
		for ti in range(mini(3, tiers.size()) - 1):
			var x_from := first_col_x + float(ti) * col_span + node_w * 0.5
			var x_to := first_col_x + float(ti + 1) * col_span - node_w * 0.5
			var seg_bought := is_active and current_level >= (ti + 2)
			var seg_next := is_active and current_level == (ti + 1)
			var seg_col := Color(0.28, 0.30, 0.24, 0.50) if is_blocked else (COL_GOLD if seg_bought else (COL_BRASS if seg_next else Color(0.42, 0.45, 0.35, 0.75)))
			var seg_w := 3.0 if seg_bought else 2.0
			draw_line(Vector2(x_from, row_y), Vector2(x_to, row_y), COL_INK, seg_w + 2.0)
			draw_line(Vector2(x_from, row_y), Vector2(x_to, row_y), seg_col, seg_w)

	# 2. Root BASE card
	_draw_field_card(root_rect, Color("#354228"), COL_BRASS, 2.0)
	if base_icon != null:
		var pad := Vector2(8.0, 6.0)
		var ir := Rect2(root_rect.position + pad, root_rect.size - pad * 2.0 - Vector2(0.0, 12.0))
		var tsz := base_icon.get_size()
		if tsz.x > 0.0 and tsz.y > 0.0:
			var sc := minf(ir.size.x / tsz.x, ir.size.y / tsz.y)
			var dst_sz := tsz * sc
			draw_texture_rect(base_icon, Rect2(ir.get_center() - dst_sz * 0.5, dst_sz), false)
	_draw_text_ink(FONT_BOLD, Vector2(root_rect.position.x, root_rect.end.y - 5.0), base_label, 10, COL_GOLD, HORIZONTAL_ALIGNMENT_CENTER, root_rect.size.x)

	# 3. Branch tier cards (I, II, III)
	var roman := ["I", "II", "III"]
	for bi in range(count):
		var b: Dictionary = branches[bi]
		var b_id := String(b.get("id", ""))
		var raw_col = b.get("accent_color", COL_GOLD)
		var paint: Color = _muted_ordnance(raw_col if raw_col is Color else COL_GOLD)
		var is_active := b_id == active_branch_id
		var is_blocked := is_locked_in and not is_active
		var row_y := root_center.y if count == 1 else (top_pad + usable_h * (float(bi) / float(count - 1)))

		var tiers: Array = b.get("tiers", [])
		for ti in range(mini(3, tiers.size())):
			var t: Dictionary = tiers[ti]
			var t_lvl := ti + 1
			var cx := first_col_x + float(ti) * col_span
			var r := Rect2(Vector2(cx - node_w * 0.5, row_y - node_h * 0.5), Vector2(node_w, node_h))
			_hit_nodes.append({"rect": r, "branch_id": b_id, "tier": t_lvl})

			var bought := is_active and t_lvl <= current_level
			var is_next := (not is_blocked) and ((is_active and t_lvl == current_level + 1) or (not is_locked_in and t_lvl == 1))
			var is_inspected := (b_id == inspected_branch_id and t_lvl == inspected_tier)
			var is_hovered := _hover_key == ("%s:%d" % [b_id, t_lvl])

			var fill: Color
			var border: Color
			var stripe: Color = Color(paint.r, paint.g, paint.b, 0.35) if is_blocked else paint
			if is_blocked:
				fill = COL_OLIVE_LOCKED
				border = COL_INK
			elif bought:
				fill = COL_OLIVE_BOUGHT
				border = COL_GOLD
			elif is_next:
				fill = Color("#3e4c2d") if is_active else COL_OLIVE_CARD
				border = COL_GOLD if is_active else COL_BRASS
			else:
				fill = COL_OLIVE_CARD
				border = COL_INK

			if is_hovered and not is_blocked:
				fill = fill.lightened(0.10)
				border = COL_GOLD

			_draw_field_card(r, fill, border, 2.0, stripe)

			# Subtle diagonal hatch over locked branches
			if is_blocked:
				draw_line(r.position + Vector2(8.0, r.size.y - 3.0), r.position + Vector2(r.size.x - 3.0, 3.0), Color(COL_STAMP_RED, 0.35), 1.5)

			var badge_txt: String = str(roman[ti])
			if bought:
				badge_txt += "  [✓]"
			elif is_blocked:
				badge_txt += "  [✕]"
			elif is_next:
				badge_txt += "  [●]"
			var badge_col := COL_STAMP_RED if is_blocked else (COL_GOLD if (bought or is_next) else COL_MUTED)
			_draw_text_ink(FONT_BOLD, r.position + Vector2(12.0, 14.0), badge_txt, 11, badge_col)

			var title_txt := _fit_text(String(t.get("title", "")), r.size.x - 16.0, FONT_REG, 10)
			var title_col := Color(0.56, 0.56, 0.50, 0.75) if is_blocked else COL_CREAM
			_draw_text_ink(FONT_REG, r.position + Vector2(12.0, r.size.y - 7.0), title_txt, 10, title_col)

			# Clean brass selection frame around inspected node
			if is_inspected:
				var sel := r.grow(2.5)
				draw_rect(sel, COL_STAMP_RED if is_blocked else COL_GOLD, false, 2.0)
