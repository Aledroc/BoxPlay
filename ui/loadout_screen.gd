class_name LoadoutScreen
extends Control

## Экран выкладки на 4 игроков со стратагемами (DESIGN_HD1_VIETNAM.md §13, E12, §17.8).
##
## * Сверху — 4 карточки игроков (ник, ранг, статус ГОТОВ / ЖДЁТ / ПУСТО).
## * Слева — выбор оружия (Основное, Вторичное, Гранаты).
## * Справа — 4 слота стратагем с комбо-стрелками, КД, числом использований
##   и жёлтой меткой-дублем «уже у <Ник>», если ту же стратагему выбрал напарник.
## * При смене оружия или стратагемы статус «ГОТОВ» автоматически сбрасывается.

signal loadout_changed(loadout: Array, stratagems: Array)
signal ready_changed(ready: bool)
signal closed

const PRIMARY_WEAPONS: Array[String] = ["pistol", "shotgun", "uzi"]
const SECONDARY_WEAPONS: Array[String] = ["railgun", "mine", "barrel", "rocket"]
const GRENADE_WEAPONS: Array[String] = ["grenade", "m67"]

const WEAPON_NAMES: Dictionary = {
	"pistol": "Пистолет M1911",
	"shotgun": "Дробовик Ithaca 37",
	"uzi": "ПП UZI",
	"railgun": "Рельсогон",
	"mine": "Мина",
	"barrel": "Бочка",
	"rocket": "Ракетница",
	"grenade": "Граната M26",
	"m67": "Граната M67"
}

const DEFAULT_STRATAGEMS: Array[String] = ["turret_m60", "napalm_f4", "m60", "artillery_105"]
const STRATAGEM_SLOT_COUNT: int = 4
const DEFAULT_UTILITY_TOOL:String="machete"
const MAX_PLAYERS: int = 4

var local_slot: int = 1
var is_ready: bool = false
var all_ready: bool = false
var current_weapons: Array[String] = ["shotgun", "railgun", "grenade"]
var current_stratagems: Array[String] = ["turret_m60", "napalm_f4", "m60", "artillery_105"]

var player_cards: Array[Control] = []
var stratagem_cards: Array[Control] = []
var duplicate_labels: Array[Label] = []

var _roster: Dictionary = {}
var _player_name_labels: Array[Label] = []
var _player_rank_labels: Array[Label] = []
var _player_status_labels: Array[Label] = []
var _weapon_options: Dictionary = {}
var _stratagem_options: Array[OptionButton] = []
var _stratagem_icons: Array[TextureRect] = []
var _stratagem_title_labels: Array[Label] = []
var _stratagem_combo_labels: Array[Label] = []
var _stratagem_cd_labels: Array[Label] = []
var _stratagem_uses_labels: Array[Label] = []
var _ready_button: Button = null
var _all_ready_label: Label = null
var _available_stratagem_ids: Array[String] = []
var _suppress_signals: bool = false
## The whole screen is wrapped into a fitted area: when the window is small the
## content is scaled down as a whole instead of being cut off.
var _fit_area: Control = null
var _content: Control = null
var _margin: MarginContainer = null


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_preset(Control.PRESET_FULL_RECT)
	_available_stratagem_ids = _collect_available_stratagems()
	_build_ui()
	_sync_weapon_dropdowns()
	_sync_stratagem_dropdowns()
	_refresh_stratagem_cards()
	_refresh_roster_cards()
	_refresh_ready_button()
	resized.connect(_apply_fit)
	if _margin:
		_margin.minimum_size_changed.connect(_apply_fit)
	_apply_fit.call_deferred()
	visible = false


func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE:
		get_viewport().set_input_as_handled()
		close()


# ==============================================================================
# PUBLIC API
# ==============================================================================

func open_loadout(roster: Dictionary, slot: int = 1) -> void:
	local_slot = clampi(slot, 1, MAX_PLAYERS)
	is_ready = false
	all_ready = false
	_roster = roster.duplicate(true)
	_sync_weapon_dropdowns()
	_sync_stratagem_dropdowns()
	_refresh_roster_cards()
	_refresh_stratagem_cards()
	_refresh_ready_button()
	visible = true


func set_roster(roster: Dictionary) -> void:
	_roster = roster.duplicate(true)
	_refresh_roster_cards()
	_refresh_stratagem_cards()


func set_all_ready(flag: bool) -> void:
	all_ready = flag
	if _all_ready_label:
		_all_ready_label.visible = flag
	_refresh_ready_button()


func set_weapon(category: String, weapon_id: String) -> void:
	var changed := false
	match category:
		"primary":
			if PRIMARY_WEAPONS.has(weapon_id) and current_weapons[0] != weapon_id:
				current_weapons[0] = weapon_id
				changed = true
		"secondary":
			if SECONDARY_WEAPONS.has(weapon_id) and current_weapons[1] != weapon_id:
				current_weapons[1] = weapon_id
				changed = true
		"grenade":
			if GRENADE_WEAPONS.has(weapon_id) and current_weapons[2] != weapon_id:
				current_weapons[2] = weapon_id
				changed = true
	if changed:
		_sync_weapon_dropdowns()
		_handle_loadout_modified()


func set_stratagem(slot_index: int, stratagem_id: String) -> void:
	if slot_index < 0 or slot_index >= STRATAGEM_SLOT_COUNT:
		return
	if not StratagemData.STRATAGEMS.has(stratagem_id):
		return
	if current_stratagems[slot_index] == stratagem_id:
		return
	current_stratagems[slot_index] = stratagem_id
	_sync_stratagem_dropdowns()
	_refresh_stratagem_cards()
	_handle_loadout_modified()


func get_utility_loadout()->Array[String]:
	return [DEFAULT_UTILITY_TOOL]

func get_weapon_loadout() -> Array[String]:
	var primary := current_weapons[0]
	var secondary := current_weapons[1]
	var grenade := current_weapons[2]
	var extra := "barrel" if secondary != "barrel" else "mine"
	return [primary, secondary, extra, grenade]


func close() -> void:
	visible = false
	closed.emit()


# ==============================================================================
# INTERNAL LOGIC
# ==============================================================================

func _collect_available_stratagems() -> Array[String]:
	var out: Array[String] = []
	for id in StratagemData.get_turret_ids():
		out.append(id)
	for id in StratagemData.get_strike_ids():
		out.append(id)
	for id in StratagemData.get_equipment_ids():
		out.append(id)
	return out


func _handle_loadout_modified() -> void:
	if _suppress_signals:
		return
	if is_ready:
		is_ready = false
		_refresh_ready_button()
		ready_changed.emit(false)
	loadout_changed.emit(get_weapon_loadout(), current_stratagems.duplicate())


func _on_weapon_option_selected(index: int, category: String, list: Array[String]) -> void:
	if _suppress_signals or index < 0 or index >= list.size():
		return
	set_weapon(category, list[index])


func _on_stratagem_option_selected(index: int, slot_index: int) -> void:
	if _suppress_signals or index < 0 or index >= _available_stratagem_ids.size():
		return
	set_stratagem(slot_index, _available_stratagem_ids[index])


func _on_ready_pressed() -> void:
	if all_ready:
		return
	is_ready = not is_ready
	_refresh_ready_button()
	ready_changed.emit(is_ready)


func _find_duplicate_owner(stratagem_id: String) -> String:
	for key in _roster.keys():
		var slot_num := int(key)
		if slot_num == local_slot:
			continue
		var entry: Dictionary = _roster[key]
		var strats: Array = entry.get("stratagems", [])
		for other_id in strats:
			if str(other_id) == stratagem_id:
				return str(entry.get("name", "ИГРОК %d" % slot_num))
	return ""


# ==============================================================================
# UI REFRESH
# ==============================================================================

func _sync_weapon_dropdowns() -> void:
	_suppress_signals = true
	var p_opt: OptionButton = _weapon_options.get("primary")
	if p_opt:
		var idx := PRIMARY_WEAPONS.find(current_weapons[0])
		if idx >= 0:
			p_opt.selected = idx
	var s_opt: OptionButton = _weapon_options.get("secondary")
	if s_opt:
		var idx := SECONDARY_WEAPONS.find(current_weapons[1])
		if idx >= 0:
			s_opt.selected = idx
	var g_opt: OptionButton = _weapon_options.get("grenade")
	if g_opt:
		var idx := GRENADE_WEAPONS.find(current_weapons[2])
		if idx >= 0:
			g_opt.selected = idx
	_suppress_signals = false


func _sync_stratagem_dropdowns() -> void:
	_suppress_signals = true
	for i in range(STRATAGEM_SLOT_COUNT):
		if i >= _stratagem_options.size():
			break
		var opt := _stratagem_options[i]
		var idx := _available_stratagem_ids.find(current_stratagems[i])
		if idx >= 0:
			opt.selected = idx
	_suppress_signals = false


func _refresh_roster_cards() -> void:
	for i in range(MAX_PLAYERS):
		var slot := i + 1
		var entry: Dictionary = {}
		if _roster.has(slot):
			entry = _roster[slot]
		elif _roster.has(str(slot)):
			entry = _roster[str(slot)]
		if entry.is_empty():
			_player_name_labels[i].text = "СЛОТ %d" % slot
			_player_rank_labels[i].text = "—"
			_player_status_labels[i].text = "ПУСТО"
			_player_status_labels[i].add_theme_color_override("font_color", VietnamTheme.COL_KHAKI)
		else:
			var p_name := str(entry.get("name", "ИГРОК %d" % slot))
			var rank_val := maxi(1, int(entry.get("rank", 1)))
			var rank_info := ProgressionData.get_rank_entry(rank_val)
			var rank_title := str(rank_info.get("title", ""))
			var ready_flag := bool(entry.get("ready", false))
			_player_name_labels[i].text = p_name
			_player_rank_labels[i].text = "РАНГ %d • %s" % [rank_val, rank_title] if not rank_title.is_empty() else "РАНГ %d" % rank_val
			_player_status_labels[i].text = "ГОТОВ" if ready_flag else "ЖДЁТ"
			_player_status_labels[i].add_theme_color_override(
				"font_color",
				Color(0.55, 0.90, 0.45) if ready_flag else VietnamTheme.COL_CREAM
			)


func _refresh_stratagem_cards() -> void:
	for i in range(STRATAGEM_SLOT_COUNT):
		var sid := current_stratagems[i]
		var def := StratagemData.get_stratagem(sid)
		var s_name := str(def.get("name", sid))
		var combo := StratagemData.format_combo(def.get("combo", []))
		var cd := float(def.get("cooldown", 0.0))
		var max_uses := int(def.get("max_uses", -1))

		if i < _stratagem_icons.size():
			_stratagem_icons[i].texture = StratagemData.load_icon(sid)
		_stratagem_title_labels[i].text = s_name
		_stratagem_combo_labels[i].text = combo
		_stratagem_cd_labels[i].text = "КД: %dс" % int(round(cd)) if cd > 0.0 else "КД: —"
		_stratagem_uses_labels[i].text = "ЗАРЯДЫ: %d" % max_uses if max_uses > 0 else "ЗАРЯДЫ: ∞"

		var dup_owner := _find_duplicate_owner(sid)
		var dup_lbl := duplicate_labels[i]
		if dup_owner.is_empty():
			dup_lbl.text = ""
			dup_lbl.visible = false
		else:
			dup_lbl.text = "уже у %s" % dup_owner
			dup_lbl.visible = true


func _refresh_ready_button() -> void:
	if not _ready_button:
		return
	_ready_button.disabled = all_ready
	_ready_button.text = "ОТМЕНА ГОТОВНОСТИ" if is_ready else "ГОТОВ"


# ==============================================================================
# UI BUILDING
# ==============================================================================

func _build_ui() -> void:
	var backdrop := ColorRect.new()
	backdrop.name = "Backdrop"
	backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	backdrop.color = Color(0.06, 0.08, 0.05, 0.94)
	add_child(backdrop)

	# The screen content lives inside a fitted area: on a small window the
	# whole block is scaled down, so nothing is ever cut off.
	_fit_area = Control.new()
	_fit_area.name = "FitArea"
	_fit_area.set_anchors_preset(Control.PRESET_FULL_RECT)
	_fit_area.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_fit_area)

	_content = Control.new()
	_content.name = "Content"
	_content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fit_area.add_child(_content)

	_margin = MarginContainer.new()
	_margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	_margin.add_theme_constant_override("margin_left", 12)
	_margin.add_theme_constant_override("margin_right", 12)
	_margin.add_theme_constant_override("margin_top", 10)
	_margin.add_theme_constant_override("margin_bottom", 10)
	_content.add_child(_margin)

	var root_vb := VBoxContainer.new()
	root_vb.add_theme_constant_override("separation", 8)
	_margin.add_child(root_vb)

	var title := _mk_label("ВЫКЛАДКА ОТРЯДА — US ARMY 1968", 18, VietnamTheme.COL_GOLD)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	root_vb.add_child(title)

	# --- 4 карточки игроков сверху ---
	var cards_hb := HBoxContainer.new()
	cards_hb.name = "PlayerCardsRow"
	cards_hb.add_theme_constant_override("separation", 8)
	root_vb.add_child(cards_hb)

	for i in range(MAX_PLAYERS):
		var card := PanelContainer.new()
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card.add_theme_stylebox_override("panel", VietnamTheme.flat_style(
			Color(0.11, 0.14, 0.09, 0.95), VietnamTheme.COL_KHAKI, 2, 4, 10, 8
		))
		cards_hb.add_child(card)
		player_cards.append(card)

		var cv := VBoxContainer.new()
		cv.add_theme_constant_override("separation", 2)
		card.add_child(cv)

		var n_lbl := _mk_label("СЛОТ %d" % (i + 1), 14, VietnamTheme.COL_GOLD)
		n_lbl.clip_text = true
		cv.add_child(n_lbl)
		_player_name_labels.append(n_lbl)

		var r_lbl := _mk_label("РАНГ 1", 11, VietnamTheme.COL_CREAM)
		r_lbl.clip_text = true
		cv.add_child(r_lbl)
		_player_rank_labels.append(r_lbl)

		var s_lbl := _mk_label("ПУСТО", 12, VietnamTheme.COL_KHAKI)
		cv.add_child(s_lbl)
		_player_status_labels.append(s_lbl)

	# --- Основная часть: оружие слева, 4 стратагемы справа ---
	var body_hb := HBoxContainer.new()
	body_hb.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body_hb.add_theme_constant_override("separation", 10)
	root_vb.add_child(body_hb)

	var weapon_panel := PanelContainer.new()
	weapon_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	weapon_panel.size_flags_stretch_ratio = 0.8
	# The weapon names are long, the column keeps enough room for them.
	weapon_panel.custom_minimum_size = Vector2(230.0, 0.0)
	weapon_panel.add_theme_stylebox_override("panel", VietnamTheme.flat_style(
		Color(0.09, 0.12, 0.07, 0.92), VietnamTheme.COL_KHAKI, 2, 4, 12, 10
	))
	body_hb.add_child(weapon_panel)

	var weapon_vb := VBoxContainer.new()
	weapon_vb.add_theme_constant_override("separation", 8)
	weapon_panel.add_child(weapon_vb)
	weapon_vb.add_child(_mk_label("СНАРЯЖЕНИЕ", 15, VietnamTheme.COL_GOLD))

	_add_weapon_row(weapon_vb, "primary", "ОСНОВНОЕ", PRIMARY_WEAPONS)
	_add_weapon_row(weapon_vb, "secondary", "ВТОРИЧНОЕ", SECONDARY_WEAPONS)
	_add_weapon_row(weapon_vb, "grenade", "ГРАНАТЫ", GRENADE_WEAPONS)
	_add_utility_row(weapon_vb)

	var strat_panel := PanelContainer.new()
	strat_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	strat_panel.size_flags_stretch_ratio = 1.4
	strat_panel.add_theme_stylebox_override("panel", VietnamTheme.flat_style(
		Color(0.09, 0.12, 0.07, 0.92), VietnamTheme.COL_KHAKI, 2, 4, 12, 10
	))
	body_hb.add_child(strat_panel)

	var strat_vb := VBoxContainer.new()
	strat_vb.add_theme_constant_override("separation", 8)
	strat_panel.add_child(strat_vb)
	strat_vb.add_child(_mk_label("СТРАТАГЕМЫ (4 СЛОТА)", 16, VietnamTheme.COL_GOLD))

	var grid := GridContainer.new()
	grid.columns = 2
	grid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
	strat_vb.add_child(grid)

	for i in range(STRATAGEM_SLOT_COUNT):
		var sc := PanelContainer.new()
		sc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
		sc.add_theme_stylebox_override("panel", VietnamTheme.flat_style(
			Color(0.12, 0.16, 0.10, 0.95), VietnamTheme.COL_KHAKI, 1, 4, 8, 6
		))
		grid.add_child(sc)
		stratagem_cards.append(sc)

		var sv := VBoxContainer.new()
		sv.add_theme_constant_override("separation", 3)
		sc.add_child(sv)

		var opt := OptionButton.new()
		opt.focus_mode = Control.FOCUS_NONE
		opt.clip_text = true
		opt.add_theme_font_size_override("font_size", 12)
		opt.get_popup().add_theme_font_size_override("font_size", 11)
		for sid in _available_stratagem_ids:
			var def := StratagemData.get_stratagem(sid)
			opt.add_item(str(def.get("name", sid)))
		opt.item_selected.connect(_on_stratagem_option_selected.bind(i))
		sv.add_child(opt)
		_stratagem_options.append(opt)

		var title_hb := HBoxContainer.new()
		title_hb.add_theme_constant_override("separation", 8)
		sv.add_child(title_hb)

		var icon_rect := TextureRect.new()
		icon_rect.custom_minimum_size = Vector2(30, 30)
		icon_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		title_hb.add_child(icon_rect)
		_stratagem_icons.append(icon_rect)

		var t_lbl := _mk_label("", 12, VietnamTheme.COL_CREAM)
		t_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		t_lbl.clip_text = true
		title_hb.add_child(t_lbl)
		_stratagem_title_labels.append(t_lbl)

		var c_lbl := _mk_label("", 16, VietnamTheme.COL_GOLD)
		sv.add_child(c_lbl)
		_stratagem_combo_labels.append(c_lbl)

		var meta_hb := HBoxContainer.new()
		meta_hb.add_theme_constant_override("separation", 12)
		sv.add_child(meta_hb)

		var cd_lbl := _mk_label("КД: —", 10, VietnamTheme.COL_KHAKI)
		meta_hb.add_child(cd_lbl)
		_stratagem_cd_labels.append(cd_lbl)

		var u_lbl := _mk_label("ЗАРЯДЫ: ∞", 10, VietnamTheme.COL_KHAKI)
		meta_hb.add_child(u_lbl)
		_stratagem_uses_labels.append(u_lbl)

		var dup_lbl := _mk_label("", 10, VietnamTheme.COL_GOLD)
		dup_lbl.visible = false
		sv.add_child(dup_lbl)
		duplicate_labels.append(dup_lbl)

	# --- Нижняя панель действий ---
	var footer_hb := HBoxContainer.new()
	footer_hb.add_theme_constant_override("separation", 12)
	root_vb.add_child(footer_hb)

	var close_btn := Button.new()
	close_btn.text = "ЗАКРЫТЬ [ESC]"
	close_btn.custom_minimum_size = Vector2(150.0, 38.0)
	close_btn.focus_mode = Control.FOCUS_NONE
	VietnamTheme.apply_button(close_btn, 14)
	close_btn.pressed.connect(close)
	footer_hb.add_child(close_btn)

	_all_ready_label = _mk_label("ВСЕ ГОТОВЫ — ВЫСАДКА!", 14, Color(0.55, 0.90, 0.45))
	_all_ready_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_all_ready_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_all_ready_label.visible = false
	footer_hb.add_child(_all_ready_label)

	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	footer_hb.add_child(spacer)

	_ready_button = Button.new()
	_ready_button.name = "ReadyButton"
	_ready_button.text = "ГОТОВ"
	_ready_button.custom_minimum_size = Vector2(170.0, 38.0)
	_ready_button.focus_mode = Control.FOCUS_NONE
	VietnamTheme.apply_button(_ready_button, 15)
	_ready_button.pressed.connect(_on_ready_pressed)
	footer_hb.add_child(_ready_button)


## Scales the whole block into the visible area, so the screen fits even a
## small window without cutting the last slot away.
func _apply_fit() -> void:
	if _fit_area == null or _content == null or _margin == null:
		return
	var need: Vector2 = _margin.get_combined_minimum_size()
	var avail: Vector2 = _fit_area.size
	if need.x <= 0.0 or need.y <= 0.0 or avail.x <= 0.0 or avail.y <= 0.0:
		return
	var s: float = minf(1.0, minf(avail.x / need.x, avail.y / need.y))
	_content.scale = Vector2(s, s)
	_content.size = need
	_content.position = Vector2((avail.x - need.x * s) * 0.5, (avail.y - need.y * s) * 0.5)


# Fixed utility slot independent of the four legacy weapon/deployable
# fields and the four stratagem selections. It cannot consume either.
func _add_utility_row(parent:VBoxContainer)->void:
	var name_label:=_mk_label("ИНСТРУМЕНТ",12,VietnamTheme.COL_GOLD)
	parent.add_child(name_label)
	var card:=PanelContainer.new();card.name="DefaultUtilityMachete"
	card.add_theme_stylebox_override("panel",VietnamTheme.flat_style(Color(.13,.16,.09,.96),VietnamTheme.COL_KHAKI,1,3,7,5))
	parent.add_child(card)
	var row:=HBoxContainer.new();row.add_theme_constant_override("separation",7);card.add_child(row)
	var icon:=TextureRect.new();icon.name="MacheteIcon";icon.texture=load("res://assets/utility/machete.svg") as Texture2D
	icon.custom_minimum_size=Vector2(52,36);icon.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED;icon.mouse_filter=Control.MOUSE_FILTER_IGNORE
	row.add_child(icon)
	var info:=VBoxContainer.new();info.size_flags_horizontal=Control.SIZE_EXPAND_FILL;row.add_child(info)
	info.add_child(_mk_label("МАЧЕТЕ",13,VietnamTheme.COL_CREAM))
	info.add_child(_mk_label("ПО УМОЛЧАНИЮ · V",10,VietnamTheme.COL_KHAKI))

func _add_weapon_row(parent: VBoxContainer, category: String, title_text: String, list: Array[String]) -> void:
	var row := VBoxContainer.new()
	row.add_theme_constant_override("separation", 4)
	parent.add_child(row)

	row.add_child(_mk_label(title_text, 13, VietnamTheme.COL_KHAKI))

	var opt := OptionButton.new()
	opt.focus_mode = Control.FOCUS_NONE
	opt.clip_text = true
	opt.add_theme_font_size_override("font_size", 13)
	opt.get_popup().add_theme_font_size_override("font_size", 12)
	for wid in list:
		opt.add_item(str(WEAPON_NAMES.get(wid, wid)))
	opt.item_selected.connect(_on_weapon_option_selected.bind(category, list))
	row.add_child(opt)
	_weapon_options[category] = opt


func _mk_label(text: String, font_size: int, color: Color) -> Label:
	var lbl := Label.new()
	lbl.text = text
	lbl.add_theme_font_size_override("font_size", font_size)
	lbl.add_theme_color_override("font_color", color)
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return lbl
