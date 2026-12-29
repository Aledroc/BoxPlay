class_name ArmoryScreen
extends Control

const LoreVoice := preload("res://ui/lore_voice.gd")

const GearFinish := preload("res://scripts/gear_finish_art.gd")
const UpgradeTreeCanvasScript = preload("res://ui/upgrade_tree_canvas.gd")
const LoreDataScript = preload("res://scripts/lore_data.gd")
const ARCHIVE_OPERATIVE_IDS: Array[String] = [
	"boxhead", "gijoe", "bond", "swat", "bambo", "chief", "gordon",
	"mando", "deadpool", "rambo", "robocop", "kratos", "leon", "boykisser"
]

## Armory tent upgrade screen (DESIGN_HD1_VIETNAM.md §12.4).
## Uses VietnamTheme styling and delegates all prices/logic to UpgradeManager.

signal closed
signal loadout_requested

var _active_tab: String = "weapon" # "weapon" | "stratagem" | "archive"
var _selected_id: String = "pistol"
var _selected_archive_key: String = ""

var _balance_label: Label = null
var _tab_weapons_btn: Button = null
var _tab_strats_btn: Button = null
var _tab_archive_btn: Button = null
var _item_list_box: VBoxContainer = null
var _item_title_label: Label = null
var _weapon_preview: HBoxContainer = null
var _weapon_preview_icon:TextureRect=null
var _weapon_preview_class:Label=null
var _weapon_preview_stats:Label=null
var _finish_selector:OptionButton=null
var _finish_row:HBoxContainer=null
var _armorer_lore_label: Label = null
var _archive_panel: PanelContainer = null
var _archive_scroll: ScrollContainer = null
var _archive_stamp_label: Label = null
var _archive_meta_label: Label = null
var _archive_title_label: Label = null
var _archive_body_label: Label = null
var _archive_quote_panel: PanelContainer = null
var _archive_quote_label: Label = null
var _panel:PanelContainer=null
var _tiers_box: VBoxContainer = null
var _branches_container: VBoxContainer = null
var _branches_row: HBoxContainer = null
var _reset_branch_btn: Button = null
var _tree_canvas: Control = null
var _node_detail_panel: PanelContainer = null
var _node_detail_title: Label = null
var _node_detail_desc: Label = null
var _inspected_branch_id: String = ""
var _inspected_tier: int = 1
var _cost_label: Label = null
var _status_label: Label = null
var _buy_btn: Button = null
var _built: bool = false


func _ready() -> void:
	visible = false
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build_ui()


func _build_ui() -> void:
	if _built:
		return
	_built = true

	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP

	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = VietnamTheme.COL_BACKDROP
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	var panel := PanelContainer.new()
	_panel=panel
	panel.custom_minimum_size = Vector2(900.0, 565.0)
	VietnamTheme.apply_panel(panel, 20.0, 16.0)
	center.add_child(panel)

	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 10)
	panel.add_child(root)

	# Header
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 12)
	root.add_child(header)

	var title := Label.new()
	title.text = "ПАЛАТКА ОРУЖЕЙНИКА"
	VietnamTheme.apply_label(title, true)
	title.add_theme_font_size_override("font_size", 22)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title)

	var loadout_btn:=Button.new()
	loadout_btn.text="ВЫКЛАДКА [L]"
	VietnamTheme.apply_button(loadout_btn,13)
	loadout_btn.pressed.connect(func():loadout_requested.emit())
	header.add_child(loadout_btn)
	var close_btn := Button.new()
	close_btn.text = "ЗАКРЫТЬ [ESC]"
	VietnamTheme.apply_button(close_btn, 13)
	close_btn.pressed.connect(close_screen)
	header.add_child(close_btn)

	# Balance bar
	_balance_label = Label.new()
	VietnamTheme.apply_label(_balance_label, false)
	_balance_label.add_theme_font_size_override("font_size", 14)
	root.add_child(_balance_label)

	# Tabs
	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 8)
	root.add_child(tabs)

	_tab_weapons_btn = Button.new()
	_tab_weapons_btn.text = "ОРУЖИЕ"
	_tab_weapons_btn.custom_minimum_size = Vector2(148.0, 34.0)
	VietnamTheme.apply_button(_tab_weapons_btn, 14)
	_tab_weapons_btn.pressed.connect(func() -> void: select_tab("weapon"))
	tabs.add_child(_tab_weapons_btn)

	_tab_strats_btn = Button.new()
	_tab_strats_btn.text = "СТРАТАГЕМЫ"
	_tab_strats_btn.custom_minimum_size = Vector2(148.0, 34.0)
	VietnamTheme.apply_button(_tab_strats_btn, 14)
	_tab_strats_btn.pressed.connect(func() -> void: select_tab("stratagem"))
	tabs.add_child(_tab_strats_btn)

	_tab_archive_btn = Button.new()
	_tab_archive_btn.text = "АРХИВ «ЛОТОСА»"
	_tab_archive_btn.custom_minimum_size = Vector2(172.0, 34.0)
	VietnamTheme.apply_button(_tab_archive_btn, 14)
	_tab_archive_btn.pressed.connect(func() -> void: select_tab("archive"))
	tabs.add_child(_tab_archive_btn)

	# Content split
	var body := HBoxContainer.new()
	body.add_theme_constant_override("separation", 14)
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_child(body)

	var list_scroll := ScrollContainer.new()
	list_scroll.custom_minimum_size = Vector2(215.0, 300.0)
	list_scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	list_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_child(list_scroll)

	_item_list_box = VBoxContainer.new()
	_item_list_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_item_list_box.add_theme_constant_override("separation", 4)
	list_scroll.add_child(_item_list_box)

	var right := VBoxContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right.add_theme_constant_override("separation", 5)
	body.add_child(right)

	_item_title_label = Label.new()
	_item_title_label.add_theme_font_size_override("font_size", 18)
	_item_title_label.add_theme_color_override("font_color", Color(0.95, 0.88, 0.62))
	right.add_child(_item_title_label)

	# Show existing, independent game artwork and the actual upgraded
	# gameplay values. No baked-in descriptive numbers in the interface.
	_weapon_preview=HBoxContainer.new()
	_weapon_preview.add_theme_constant_override("separation",10)
	right.add_child(_weapon_preview)
	var frame:=PanelContainer.new()
	frame.custom_minimum_size=Vector2(148.,76.)
	frame.add_theme_stylebox_override("panel",VietnamTheme.flat_style(Color(.075,.085,.055,.95),Color(.34,.32,.21),1,3,7,5))
	_weapon_preview.add_child(frame)
	_weapon_preview_icon=TextureRect.new()
	_weapon_preview_icon.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	_weapon_preview_icon.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_weapon_preview_icon.mouse_filter=Control.MOUSE_FILTER_IGNORE
	frame.add_child(_weapon_preview_icon)
	var profile:=VBoxContainer.new()
	profile.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	profile.add_theme_constant_override("separation",5)
	_weapon_preview.add_child(profile)
	_weapon_preview_class=Label.new()
	_weapon_preview_class.add_theme_font_size_override("font_size",13)
	_weapon_preview_class.add_theme_color_override("font_color",Color(.84,.77,.55))
	_weapon_preview_class.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	profile.add_child(_weapon_preview_class)
	_weapon_preview_stats=Label.new()
	_weapon_preview_stats.add_theme_font_size_override("font_size",12)
	_weapon_preview_stats.add_theme_color_override("font_color",VietnamTheme.COL_CREAM)
	_weapon_preview_stats.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	profile.add_child(_weapon_preview_stats)

	_finish_row=HBoxContainer.new()
	_finish_row.add_theme_constant_override("separation",5)
	profile.add_child(_finish_row)
	var finish_title:=Label.new();finish_title.text="ОТДЕЛКА"
	finish_title.add_theme_font_size_override("font_size",12)
	finish_title.add_theme_color_override("font_color",Color("#ddc58c"))
	_finish_row.add_child(finish_title)
	_finish_selector=OptionButton.new()
	_finish_selector.custom_minimum_size=Vector2(145,27)
	_finish_selector.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	VietnamTheme.apply_button(_finish_selector,12)
	_finish_selector.fit_to_longest_item=false
	var finish_popup:=_finish_selector.get_popup()
	finish_popup.add_theme_stylebox_override("panel",VietnamTheme.flat_style(Color("#20291b"),Color("#746d4f"),2,3,7,5))
	finish_popup.add_theme_stylebox_override("hover",VietnamTheme.flat_style(Color("#465632"),Color("#b9aa72"),1,2,5,4))
	finish_popup.add_theme_font_override("font",VietnamTheme.FONT_BOLD)
	finish_popup.add_theme_font_size_override("font_size",13)
	finish_popup.add_theme_color_override("font_color",VietnamTheme.COL_CREAM)
	finish_popup.add_theme_color_override("font_hover_color",VietnamTheme.COL_GOLD)
	finish_popup.add_theme_color_override("font_disabled_color",Color("#929783"))
	_finish_selector.item_selected.connect(_on_finish_selected)
	_finish_selector.tooltip_text="Только внешний рисунок. Доступен на уже приобретённых ступенях ветки."
	_finish_row.add_child(_finish_selector)

	_armorer_lore_label = Label.new()
	_armorer_lore_label.add_theme_font_size_override("font_size", 11)
	_armorer_lore_label.add_theme_color_override("font_color", Color("#d2cca8"))
	_armorer_lore_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_armorer_lore_label.max_lines_visible = 2
	_armorer_lore_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_armorer_lore_label.visible = false
	right.add_child(_armorer_lore_label)
	_armorer_lore_label.mouse_filter=Control.MOUSE_FILTER_STOP
	_armorer_lore_label.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
	_armorer_lore_label.gui_input.connect(func(event:InputEvent):
		if event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_LEFT:
			var table:Dictionary=LoreDataScript.WEAPON_LORE if _active_tab=="weapon" else LoreDataScript.STRATAGEM_LORE
			var id=table.find_key(_armorer_lore_label.text)
			LoreVoice.say(_armorer_lore_label,"gear_"+_active_tab+"_"+(str(id) if id!=null else "default"))
	)

	_archive_panel = PanelContainer.new()
	_archive_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_archive_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_archive_panel.add_theme_stylebox_override("panel", VietnamTheme.flat_style(Color("#192115"), Color("#b9aa72"), 2, 2, 14, 12))
	_archive_panel.visible = false
	right.add_child(_archive_panel)

	_archive_scroll = ScrollContainer.new()
	_archive_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_archive_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_archive_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_archive_panel.add_child(_archive_scroll)

	var archive_vb := VBoxContainer.new()
	archive_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	archive_vb.add_theme_constant_override("separation", 8)
	_archive_scroll.add_child(archive_vb)

	var archive_meta_row := HBoxContainer.new()
	archive_meta_row.add_theme_constant_override("separation", 10)
	archive_vb.add_child(archive_meta_row)

	var stamp_box := PanelContainer.new()
	stamp_box.add_theme_stylebox_override("panel", VietnamTheme.flat_style(Color("#2a1614"), Color("#b84b3e"), 1, 2, 8, 2))
	archive_meta_row.add_child(stamp_box)

	_archive_stamp_label = Label.new()
	VietnamTheme.apply_label(_archive_stamp_label, false)
	_archive_stamp_label.add_theme_font_size_override("font_size", 11)
	_archive_stamp_label.add_theme_color_override("font_color", Color("#e87c6e"))
	stamp_box.add_child(_archive_stamp_label)

	_archive_meta_label = Label.new()
	_archive_meta_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_archive_meta_label.add_theme_font_size_override("font_size", 12)
	_archive_meta_label.add_theme_color_override("font_color", Color("#b9aa72"))
	_archive_meta_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	archive_meta_row.add_child(_archive_meta_label)

	var archive_rule := ColorRect.new()
	archive_rule.custom_minimum_size = Vector2(0.0, 1.0)
	archive_rule.color = Color(0.725, 0.667, 0.447, 0.4)
	archive_vb.add_child(archive_rule)

	_archive_title_label = Label.new()
	VietnamTheme.apply_label(_archive_title_label, true)
	_archive_title_label.add_theme_font_size_override("font_size", 16)
	_archive_title_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	archive_vb.add_child(_archive_title_label)

	_archive_body_label = Label.new()
	_archive_body_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_archive_body_label.add_theme_font_size_override("font_size", 13)
	_archive_body_label.add_theme_color_override("font_color", VietnamTheme.COL_CREAM)
	_archive_body_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	archive_vb.add_child(_archive_body_label)

	_archive_quote_panel = PanelContainer.new()
	_archive_quote_panel.add_theme_stylebox_override("panel", VietnamTheme.flat_style(Color("#232d1c"), Color("#b9aa72"), 1, 2, 10, 7))
	_archive_quote_panel.visible = false
	archive_vb.add_child(_archive_quote_panel)

	_archive_quote_label = Label.new()
	_archive_quote_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_archive_quote_label.add_theme_font_size_override("font_size", 12)
	_archive_quote_label.add_theme_color_override("font_color", Color("#d2cca8"))
	_archive_quote_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_archive_quote_panel.add_child(_archive_quote_label)

	_branches_container = VBoxContainer.new()
	_branches_container.add_theme_constant_override("separation", 6)
	_branches_container.visible = false
	right.add_child(_branches_container)

	var branch_header := HBoxContainer.new()
	branch_header.add_theme_constant_override("separation", 8)
	_branches_container.add_child(branch_header)

	var branch_hdr_lbl := Label.new()
	branch_hdr_lbl.text = "ДРЕВО МОДИФИКАЦИИ (выберите одну ветку · кликните по узлу)"
	branch_hdr_lbl.add_theme_font_size_override("font_size", 12)
	branch_hdr_lbl.add_theme_color_override("font_color", Color(0.84, 0.77, 0.55))
	branch_hdr_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	branch_header.add_child(branch_hdr_lbl)

	_reset_branch_btn = Button.new()
	_reset_branch_btn.text = "СБРОСИТЬ ВЕТКУ"
	VietnamTheme.apply_button(_reset_branch_btn, 11)
	_reset_branch_btn.custom_minimum_size = Vector2(140.0, 26.0)
	_reset_branch_btn.visible = false
	_reset_branch_btn.pressed.connect(_on_reset_branch_pressed)
	branch_header.add_child(_reset_branch_btn)

	_tree_canvas = UpgradeTreeCanvasScript.new()
	_tree_canvas.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_tree_canvas.node_clicked.connect(_on_tree_node_clicked)
	_branches_container.add_child(_tree_canvas)

	_node_detail_panel = PanelContainer.new()
	_node_detail_panel.add_theme_stylebox_override("panel", VietnamTheme.flat_style(Color("#1d2618"), Color("#12170e"), 2, 2, 12, 8))
	_branches_container.add_child(_node_detail_panel)
	var nd_vb := VBoxContainer.new()
	nd_vb.add_theme_constant_override("separation", 3)
	_node_detail_panel.add_child(nd_vb)
	_node_detail_title = Label.new()
	_node_detail_title.add_theme_font_size_override("font_size", 13)
	_node_detail_title.add_theme_color_override("font_color", Color(0.98, 0.88, 0.52))
	_node_detail_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	nd_vb.add_child(_node_detail_title)
	_node_detail_desc = Label.new()
	_node_detail_desc.add_theme_font_size_override("font_size", 12)
	_node_detail_desc.add_theme_color_override("font_color", Color(0.90, 0.90, 0.84))
	_node_detail_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	nd_vb.add_child(_node_detail_desc)

	_branches_row = HBoxContainer.new()
	_branches_row.visible = false
	_branches_container.add_child(_branches_row)

	var tiers_scroll := ScrollContainer.new()
	tiers_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	tiers_scroll.name = "LegacyTiersScroll"
	right.add_child(tiers_scroll)

	_tiers_box = VBoxContainer.new()
	_tiers_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_tiers_box.add_theme_constant_override("separation", 6)
	tiers_scroll.add_child(_tiers_box)

	_cost_label = Label.new()
	_cost_label.add_theme_font_size_override("font_size", 14)
	_cost_label.add_theme_color_override("font_color", Color(0.95, 0.84, 0.45))
	right.add_child(_cost_label)

	_status_label = Label.new()
	_status_label.add_theme_font_size_override("font_size", 13)
	_status_label.add_theme_color_override("font_color", Color(0.86, 0.86, 0.78))
	right.add_child(_status_label)

	_buy_btn = Button.new()
	_buy_btn.text = "УЛУЧШИТЬ"
	VietnamTheme.apply_button(_buy_btn, 15)
	_buy_btn.custom_minimum_size = Vector2(200.0, 36.0)
	_buy_btn.pressed.connect(_on_buy_pressed)
	right.add_child(_buy_btn)


func open_screen() -> void:
	_build_ui()
	visible = true
	_status_label.text = ""
	_refresh_all()


func close_screen() -> void:
	if not visible:
		return
	visible = false
	closed.emit()


func select_tab(tab: String) -> void:
	if tab != "weapon" and tab != "stratagem" and tab != "archive":
		return
	_active_tab = tab
	if _active_tab == "archive":
		if _selected_archive_key.is_empty():
			_selected_archive_key = _default_archive_key()
	else:
		var ids := UpgradeManager.get_weapon_ids() if _active_tab == "weapon" else UpgradeManager.get_stratagem_ids()
		if not ids.is_empty() and not ids.has(_selected_id):
			_selected_id = ids[0]
	_status_label.text = ""
	_refresh_all()


	if tab=="archive":_speak_quote()

func _speak_quote()->void:
	if _selected_archive_key.begins_with("op:"):
		LoreVoice.say(_archive_quote_label,"op_"+_selected_archive_key.substr(3))

func select_item(item_id: String) -> void:
	if _active_tab == "archive":
		var resolved_key := _resolve_archive_key(item_id)
		if resolved_key.is_empty():
			return
		_selected_archive_key = resolved_key
		if _archive_scroll:
			_archive_scroll.scroll_vertical = 0
		_status_label.text = ""
		_refresh_details()
		_refresh_list()
		_speak_quote()
		return
	var def := UpgradeManager.get_item_def(item_id,_active_tab)
	if def.is_empty():
		return
	_selected_id = item_id
	_inspected_branch_id = ""
	_inspected_tier = maxi(1, mini(3, UpgradeManager.get_level(_selected_id, _active_tab) + 1))
	_status_label.text = ""
	_refresh_details()
	_refresh_list()


func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_ESCAPE:
			close_screen()
			get_viewport().set_input_as_handled()


func _on_buy_pressed() -> void:
	if not _weapon_unlocked(_selected_id):
		_status_label.text = _weapon_lock_text(_selected_id)
		return
	var res := UpgradeManager.purchase_upgrade(_selected_id,true,_active_tab)
	if bool(res.get("ok", false)):
		_play_click_sfx()
		_status_label.text = "Улучшение установлено: Ур. %d" % int(res.get("level", 1))
	else:
		_status_label.text = String(res.get("reason", "НЕДОСТУПНО"))
	_refresh_all()


func _on_branch_selected(branch_id: String) -> void:
	if UpgradeManager.get_level(_selected_id, _active_tab) > 0:
		return
	UpgradeManager.select_branch(_selected_id, branch_id, _active_tab)
	_inspected_branch_id = branch_id
	_inspected_tier = 1
	_play_click_sfx()
	_status_label.text = ""
	_refresh_details()


func _on_tree_node_clicked(branch_id: String, tier_level: int) -> void:
	var cur_lvl := UpgradeManager.get_level(_selected_id, _active_tab)
	_inspected_branch_id = branch_id
	_inspected_tier = clampi(tier_level, 1, 3)
	if cur_lvl == 0:
		UpgradeManager.select_branch(_selected_id, branch_id, _active_tab)
	_play_click_sfx()
	_status_label.text = ""
	_refresh_details()


func _on_reset_branch_pressed() -> void:
	UpgradeManager.reset_branch(_selected_id, _active_tab)
	_play_click_sfx()
	_status_label.text = "Ветка сброшена"
	_refresh_all()


func _refresh_all() -> void:
	_refresh_balance()
	_refresh_list()
	_refresh_details()
	if _tab_weapons_btn:
		_tab_weapons_btn.disabled = (_active_tab == "weapon")
	if _tab_strats_btn:
		_tab_strats_btn.disabled = (_active_tab == "stratagem")
	if _tab_archive_btn:
		_tab_archive_btn.disabled = (_active_tab == "archive")


func _refresh_balance() -> void:
	if not _balance_label:
		return
	var sd := get_node_or_null("/root/SaveData")
	var d := int(sd.get_trophy_count("dogtag")) if sd and sd.has_method("get_trophy_count") else 0
	var i := int(sd.get_trophy_count("intel")) if sd and sd.has_method("get_trophy_count") else 0
	var b := int(sd.get_trophy_count("blackbox")) if sd and sd.has_method("get_trophy_count") else 0
	var rank := _rank()
	var xp := int(sd.get_xp()) if sd and sd.has_method("get_xp") else 0
	var prog := ProgressionData.get_rank_progress(xp)
	var rank_title := String(ProgressionData.get_rank_entry(rank).get("title", "Рядовой"))
	var xp_text := "%d XP (МАКС)" % xp if bool(prog.get("is_max", false)) else "%d / %d XP" % [xp, int(prog.get("next_threshold", 0))]
	_balance_label.text = "Ранг %d · %s  (%s)   |   Трофеи — Жетоны: %d  |  Разведпакеты: %d  |  Чёрный ящик: %d" % [rank, rank_title, xp_text, d, i, b]


func _rank() -> int:
	var sd := get_node_or_null("/root/SaveData")
	return int(sd.get_rank()) if sd and sd.has_method("get_rank") else 1


func _weapon_required_rank(id: String) -> int:
	if _active_tab=="stratagem":return StratagemData.required_rank(id)
	var data := WeaponData.get_weapon(id)
	return maxi(1, int(data.get("rank", 1)))


func _weapon_unlocked(id: String) -> bool:
	if _active_tab=="stratagem":return StratagemData.unlocked_at_rank(id,_rank(),SaveData.get_unlocked_ids())
	if _active_tab != "weapon":return true
	if id in ["pistol", "shotgun", "uzi", "grenade"]:
		return true
	var data := WeaponData.get_weapon(id)
	if data.is_empty():
		return true
	var sd := get_node_or_null("/root/SaveData")
	return _weapon_required_rank(id) <= _rank() or (sd != null and (sd.is_unlocked(id) or sd.is_unlocked(WeaponData.resolve_id(id))))


func _weapon_lock_text(id: String) -> String:
	var req := _weapon_required_rank(id)
	var r_title := String(ProgressionData.get_rank_entry(req).get("title", ""))
	return "🔒 РАНГ %d · %s" % [req, r_title] if not r_title.is_empty() else "🔒 РАНГ %d" % req


func _refresh_list() -> void:
	if not _item_list_box:
		return
	for ch in _item_list_box.get_children():
		_item_list_box.remove_child(ch)
		ch.queue_free()
	if _active_tab == "archive":
		_populate_archive_list()
		return
	var ids := UpgradeManager.get_weapon_ids() if _active_tab == "weapon" else UpgradeManager.get_stratagem_ids()
	var ordered:=ids.duplicate()
	ids.sort_custom(func(a:String,b:String)->bool:
		var aa:=_weapon_unlocked(a);var bb:=_weapon_unlocked(b)
		if aa!=bb:return aa
		var ra:=_weapon_required_rank(a);var rb:=_weapon_required_rank(b)
		return ra<rb if ra!=rb else ordered.find(a)<ordered.find(b))
	for id in ids:
		var def := UpgradeManager.get_item_def(id,_active_tab)
		var lvl := UpgradeManager.get_level(id,_active_tab)
		var max_lvl := UpgradeManager.get_max_level(id,_active_tab)
		var unlocked := _weapon_unlocked(id)
		var btn := Button.new()
		btn.text = "%s  (%d/%d)" % [_item_display_name(id,def), lvl, max_lvl] if unlocked else "🔒 %d · %s" % [_weapon_required_rank(id), _item_display_name(id,def)]
		btn.tooltip_text = btn.text if unlocked else "%s — %s" % [_item_display_name(id,def), _weapon_lock_text(id)]
		btn.clip_text=true
		btn.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		btn.disabled = (id == _selected_id)
		var captured_id := id
		btn.pressed.connect(func() -> void: select_item(captured_id))
		_item_list_box.add_child(btn)


func _refresh_details() -> void:
	if not _tiers_box or not _item_title_label:
		return
	for ch in _tiers_box.get_children():
		_tiers_box.remove_child(ch)
		ch.queue_free()

	var legacy_scroll := _tiers_box.get_parent() as Control
	if _active_tab == "archive":
		if _weapon_preview:
			_weapon_preview.visible = false
		if _armorer_lore_label:
			_armorer_lore_label.visible = false
		if _branches_container:
			_branches_container.visible = false
		if legacy_scroll:
			legacy_scroll.visible = false
		if _cost_label:
			_cost_label.visible = false
		if _status_label:
			_status_label.visible = false
		if _buy_btn:
			_buy_btn.visible = false
		if _archive_panel:
			_archive_panel.visible = true
		_refresh_archive_details()
		return

	if _archive_panel:
		_archive_panel.visible = false
	if _cost_label:
		_cost_label.visible = true
	if _status_label:
		_status_label.visible = true
	if _buy_btn:
		_buy_btn.visible = true

	var def := UpgradeManager.get_item_def(_selected_id,_active_tab)
	_refresh_weapon_preview()
	_refresh_armorer_lore()
	if def.is_empty():
		_item_title_label.text = ""
		_cost_label.text = ""
		_buy_btn.disabled = true
		return

	var cur_lvl := UpgradeManager.get_level(_selected_id,_active_tab)
	var max_lvl := UpgradeManager.get_max_level(_selected_id,_active_tab)
	_item_title_label.text = "%s — Ур. %d/%d" % [_item_display_name(_selected_id,def), cur_lvl, max_lvl]

	var branches: Array = UpgradeManager.get_branches(_selected_id, _active_tab)
	var active_branch_id: String = ""
	var tiers: Array = def.get("tiers", [])

	if _branches_container and _tree_canvas:
		if branches.is_empty():
			_branches_container.visible = false
			if legacy_scroll:
				legacy_scroll.visible = true
		else:
			_branches_container.visible = true
			if legacy_scroll:
				legacy_scroll.visible = false
			active_branch_id = String(UpgradeManager.get_selected_branch(_selected_id, _active_tab))
			if active_branch_id.is_empty() and branches.size() > 0:
				active_branch_id = String(branches[0].get("id", ""))
			if _inspected_branch_id.is_empty():
				_inspected_branch_id = active_branch_id
			var is_locked_in := cur_lvl > 0
			if _reset_branch_btn:
				_reset_branch_btn.visible = is_locked_in

			var base_tex: Texture2D = _weapon_preview_icon.texture if _weapon_preview_icon else null
			if base_tex == null and _active_tab == "stratagem":
				base_tex = StratagemData.load_icon(_selected_id)
			_tree_canvas.configure(
				branches,
				active_branch_id,
				cur_lvl,
				_inspected_branch_id,
				_inspected_tier,
				base_tex,
				"БАЗА"
			)

			# Populate inspected node card below the tree
			var inspected_b: Dictionary = {}
			for b in branches:
				if String(b.get("id", "")) == _inspected_branch_id:
					inspected_b = b
					break
			if inspected_b.is_empty() and not branches.is_empty():
				inspected_b = branches[0]
			var b_tiers: Array = inspected_b.get("tiers", [])
			var t_idx := clampi(_inspected_tier - 1, 0, maxi(0, b_tiers.size() - 1))
			var t_dict: Dictionary = b_tiers[t_idx] if t_idx < b_tiers.size() else {}
			var raw_col = inspected_b.get("accent_color", Color(0.88, 0.74, 0.34))
			var accent: Color = raw_col if raw_col is Color else Color(0.88, 0.74, 0.34)
			var is_b_active := String(inspected_b.get("id", "")) == active_branch_id
			var is_b_blocked := is_locked_in and not is_b_active
			var roman := ["I", "II", "III"]
			var r_lbl: String = roman[clampi(t_idx, 0, 2)]
			var status_tag := "ЗАБЛОКИРОВАНО" if is_b_blocked else ("КУПЛЕНО" if (is_b_active and _inspected_tier <= cur_lvl) else ("ДОСТУПНО" if (is_b_active and _inspected_tier == cur_lvl + 1) or (not is_locked_in and _inspected_tier == 1) else "ЗАКРЫТО"))

			if _node_detail_panel:
				_node_detail_panel.add_theme_stylebox_override("panel", VietnamTheme.flat_style(
					Color("#1d2618") if not is_b_blocked else Color("#1b1a16"),
					Color("#b9aa72") if not is_b_blocked else Color("#6e362e"),
					2, 2, 12, 8
				))
			if _node_detail_title:
				_node_detail_title.text = "%s · Ур. %s — %s  [%s]" % [
					String(inspected_b.get("title", "")).to_upper(),
					r_lbl,
					String(t_dict.get("title", "")),
					status_tag
				]
				_node_detail_title.add_theme_color_override("font_color", Color("#b84b3e") if is_b_blocked else VietnamTheme.COL_GOLD)
			if _node_detail_desc:
				var desc_parts: Array[String] = []
				var d_str := String(t_dict.get("desc", ""))
				if not d_str.is_empty():
					desc_parts.append(d_str)
				var vis_str := String(inspected_b.get("visual_style", ""))
				if not vis_str.is_empty():
					desc_parts.append("Стиль ветки: %s" % vis_str)
				_node_detail_desc.text = "\n".join(desc_parts)

	if branches.is_empty():
		for t in tiers:
			var t_lvl := int(t.get("level", 1))
			var row := PanelContainer.new()
			var rs := StyleBoxFlat.new()
			var bought := t_lvl <= cur_lvl
			var is_next := t_lvl == cur_lvl + 1
			rs.bg_color = Color(0.18, 0.25, 0.14, 0.9) if bought else (Color(0.24, 0.20, 0.12, 0.95) if is_next else Color(0.12, 0.12, 0.10, 0.85))
			rs.border_color = Color(0.45, 0.80, 0.38) if bought else (Color(0.88, 0.72, 0.32) if is_next else Color(0.32, 0.32, 0.28))
			rs.set_border_width_all(1)
			rs.content_margin_left = 10.0
			rs.content_margin_right = 10.0
			rs.content_margin_top = 6.0
			rs.content_margin_bottom = 6.0
			row.add_theme_stylebox_override("panel", rs)

			var lbl := Label.new()
			var state_txt := "КУПЛЕНО" if bought else ("ДОСТУПНО" if is_next else "ЗАКРЫТО")
			lbl.text = "Ур. %d — %s: %s  [%s]" % [
				t_lvl,
				String(t.get("title", "")),
				String(t.get("desc", "")),
				state_txt
			]
			lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			lbl.add_theme_font_size_override("font_size", 13)
			row.add_child(lbl)
			_tiers_box.add_child(row)

	var unlocked := _weapon_unlocked(_selected_id)
	var check := UpgradeManager.can_purchase(_selected_id,_active_tab)
	var cost: Dictionary = check.get("cost", {})
	if not unlocked:
		_cost_label.text = _weapon_lock_text(_selected_id)
		_buy_btn.disabled = true
	elif cost.is_empty():
		_cost_label.text = "Максимальный уровень достигнут"
		_buy_btn.disabled = not bool(check.get("ok", false))
	else:
		_cost_label.text = "Цена следующего уровня: %s" % UpgradeManager.format_cost(cost)
		_buy_btn.disabled = not bool(check.get("ok", false))


func _item_display_name(id:String,definition:Dictionary)->String:
	if _active_tab!="weapon":return str(definition.get("name",id))
	# The old progression families grouped unrelated legacy IDs in a title.
	# Display the actual selected game item, not that combined family name.
	const LEGACY_NAMES={"pistol":"Пистолет","shotgun":"Дробовик","uzi":"ПП UZI","grenade":"Граната","mine":"Мина","barrel":"Бочка","fake_wall":"Заграждение","rocket":"Ракетница","railgun":"Рельсогон"}
	if LEGACY_NAMES.has(id):return str(LEGACY_NAMES[id])
	return str(WeaponData.get_weapon(id).get("name",definition.get("name",id)))


func _refresh_weapon_preview()->void:
	if not _weapon_preview:return
	_weapon_preview.visible=_active_tab=="weapon"
	_weapon_preview_icon.texture=null
	_weapon_preview_class.text=""
	_weapon_preview_stats.text=""
	if _finish_row:_finish_row.visible=false
	if _active_tab!="weapon":return
	var weapon:=MissionWorld._make_weapon(_selected_id)
	if not weapon:
		_weapon_preview_stats.text="НЕТ ИГРОВЫХ ДАННЫХ"
		return
	var data:=WeaponData.get_weapon(_selected_id)
	if _selected_id=="grenade" or data.get("category","")==WeaponData.CAT_GRENADE:WeaponData.prepare_operation_grenade(weapon)
	UpgradeManager.apply_to_weapon(weapon,UpgradeManager.get_level(_selected_id,"weapon"))
	var category:=str(data.get("category",weapon.weapon_category))
	if _selected_id in ["railgun","rocket","m60","m79","m67","flamethrower_m2a1"]:category=WeaponData.CAT_HEAVY
	elif _selected_id in ["mine","barrel","fake_wall","grenade"]:category=WeaponData.CAT_GRENADE
	var label:String=str({"primary":"ОСНОВНОЕ","secondary":"ВТОРИЧНОЕ","heavy":"ПОДДЕРЖКА · В МИССИИ","grenade":"СНАРЯЖЕНИЕ"}.get(category,"ИГРОВОЙ ПРЕДМЕТ"))
	var kind:=WeaponData.game_penetration_label(weapon.penetration)
	if weapon.ignores_armor or DamageSystem.ignores_armor(StringName(weapon.damage_type)):kind="СТАТУСНЫЙ ЭФФЕКТ"
	elif category==WeaponData.CAT_GRENADE or weapon.damage_type=="explosive":kind="ЗОНАЛЬНЫЙ ЭФФЕКТ"
	_weapon_preview_class.text=label+"
ИГРОВОЕ ПРОБИТИЕ: "+kind
	var reserve:="∞" if weapon.max_ammo>=WeaponBase.INFINITE_AMMO or weapon.max_ammo<0 else str(weapon.max_ammo)
	var mag:="—" if weapon.mag_size<=0 else str(weapon.mag_size)
	_weapon_preview_stats.text="УРОН %.1f HP   ·   ЗАПАС %s
МАГАЗИН %s   ·   ПЕРЕЗАРЯДКА %.1f с"%[weapon.damage,reserve,mag,weapon.reload_time]
	if _selected_id=="signal_decoy":
		_weapon_preview_class.text="СНАРЯЖЕНИЕ
ЗВУКОВАЯ ПРИМАНКА"
		_weapon_preview_stats.text="НА ВЫСАДКУ · %s ШТ.
ДЛИТЕЛЬНОСТЬ СИГНАЛА %.1f с · БЕЗ УРОНА"%[reserve,8.0*weapon.game_effect_time_mult]
	var resolved:=WeaponData.resolve_id(_selected_id)
	for path in ["res://assets/weapons/held_hd/"+_selected_id+".png","res://assets/weapons/held_hd/"+resolved+".png",WeaponData.get_icon_path(_selected_id)]:
		if not path.is_empty() and ResourceLoader.exists(path):
			_weapon_preview_icon.texture=load(path) as Texture2D
			break
	weapon.free()
	_refresh_finish_picker()
	var decorated:=GearFinish.selected_texture(_selected_id)
	if decorated:_weapon_preview_icon.texture=decorated


func _refresh_finish_picker()->void:
	if not is_instance_valid(_finish_selector) or not is_instance_valid(_finish_row):return
	_finish_row.visible=_active_tab=="weapon" and GearFinish.supports(_selected_id)
	if not _finish_row.visible:return
	_finish_selector.clear()
	var current:=GearFinish.selected(_selected_id)
	var active_index:=0
	var finishes:=GearFinish.choices(_selected_id)
	for finish in finishes:
		var allowed:=GearFinish.unlocked(_selected_id,finish)
		var idx:=_finish_selector.item_count
		_finish_selector.add_item(GearFinish.label(finish)+(" · ЗАКР." if not allowed else ""))
		_finish_selector.set_item_metadata(idx,finish)
		_finish_selector.set_item_disabled(idx,not allowed)
		if current==finish:active_index=idx
	_finish_selector.select(active_index)


func _on_finish_selected(index:int)->void:
	if _active_tab!="weapon" or not is_instance_valid(_finish_selector) or index<0 or index>=_finish_selector.item_count:return
	var finish:=str(_finish_selector.get_item_metadata(index))
	if GearFinish.select(_selected_id,finish):
		_play_click_sfx()
		_status_label.text="Отделка: "+GearFinish.label(finish)
	else:
		_status_label.text="Отделка не сохранена: проверьте доступность и профиль."
	_refresh_details()


func _play_click_sfx() -> void:
	var sm := get_node_or_null("/root/SoundManager")
	if sm and sm.has_method("play_sound"):
		sm.play_sound("pickup")


func _refresh_armorer_lore() -> void:
	if not _armorer_lore_label:
		return
	var lore_text: String = ""
	if _active_tab == "weapon":
		lore_text = String(LoreDataScript.get_weapon_lore(WeaponData.resolve_id(_selected_id)))
		if lore_text.is_empty():
			lore_text = String(LoreDataScript.get_weapon_lore(_selected_id))
	elif _active_tab == "stratagem":
		lore_text = String(LoreDataScript.get_stratagem_lore(_selected_id))
	_armorer_lore_label.text = lore_text
	_armorer_lore_label.tooltip_text = "▶ Нажми, чтобы услышать оружейника\n"+lore_text
	_armorer_lore_label.visible = not lore_text.is_empty()


func _default_archive_key() -> String:
	var files: Array = LoreDataScript.get_organization_files()
	if not files.is_empty():
		var first: Dictionary = files[0] as Dictionary
		var code := String(first.get("code", "0"))
		return "doc:" + (code if not code.is_empty() else "0")
	return "op:" + ARCHIVE_OPERATIVE_IDS[0]


func _resolve_archive_key(raw_id: String) -> String:
	if raw_id.begins_with("doc:") or raw_id.begins_with("op:"):
		return raw_id
	var files: Array = LoreDataScript.get_organization_files()
	for i in range(files.size()):
		var f: Dictionary = files[i] as Dictionary
		var code := String(f.get("code", str(i)))
		if raw_id == code or raw_id == str(i):
			return "doc:" + code
	if ARCHIVE_OPERATIVE_IDS.has(raw_id):
		return "op:" + raw_id
	return ""


func _add_archive_section_header(text: String, top_pad: bool = false) -> void:
	if top_pad:
		var sp := Control.new()
		sp.custom_minimum_size = Vector2(0.0, 6.0)
		_item_list_box.add_child(sp)
	var hdr := Label.new()
	hdr.text = text
	VietnamTheme.apply_label(hdr, true)
	hdr.add_theme_font_size_override("font_size", 11)
	hdr.add_theme_color_override("font_color", Color("#b9aa72"))
	_item_list_box.add_child(hdr)


func _populate_archive_list() -> void:
	if _selected_archive_key.is_empty():
		_selected_archive_key = _default_archive_key()
	_add_archive_section_header("ДОКУМЕНТЫ «ЧЁРНОГО ЛОТОСА»", false)
	var files: Array = LoreDataScript.get_organization_files()
	for i in range(files.size()):
		var entry: Dictionary = files[i] as Dictionary
		var code := String(entry.get("code", str(i)))
		var title := String(entry.get("title", code))
		var key := "doc:" + (code if not code.is_empty() else str(i))
		var btn := Button.new()
		btn.text = "%s · %s" % [code, title] if not code.is_empty() else title
		btn.tooltip_text = btn.text
		btn.clip_text = true
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		btn.disabled = (key == _selected_archive_key)
		var captured_key := key
		btn.pressed.connect(func() -> void:
			_play_click_sfx()
			select_item(captured_key)
		)
		_item_list_box.add_child(btn)

	_add_archive_section_header("ДОСЬЕ ОПЕРАТИВНИКОВ", true)
	for skin_id in ARCHIVE_OPERATIVE_IDS:
		var ch: Dictionary = LoreDataScript.get_character(skin_id)
		if ch.is_empty():
			continue
		var callsign := String(ch.get("callsign", skin_id.to_upper()))
		var key := "op:" + skin_id
		var btn := Button.new()
		btn.text = callsign
		btn.tooltip_text = "%s — %s" % [callsign, String(ch.get("role", ""))]
		btn.clip_text = true
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		btn.disabled = (key == _selected_archive_key)
		var captured_key := key
		btn.pressed.connect(func() -> void:
			_play_click_sfx()
			select_item(captured_key)
		)
		_item_list_box.add_child(btn)


func _refresh_archive_details() -> void:
	if _selected_archive_key.is_empty():
		_selected_archive_key = _default_archive_key()
	if _selected_archive_key.begins_with("op:"):
		var skin_id := _selected_archive_key.substr(3)
		var ch: Dictionary = LoreDataScript.get_character(skin_id)
		var callsign := String(ch.get("callsign", skin_id.to_upper()))
		var role := String(ch.get("role", ""))
		var dossier := String(ch.get("dossier", ""))
		var quote := String(ch.get("quote", ""))
		_item_title_label.text = "ДОСЬЕ ОПЕРАТИВНИКА — %s" % callsign
		_archive_stamp_label.text = "ЛИЧНОЕ ДЕЛО"
		_archive_meta_label.text = "ПОЗЫВНОЙ: %s  ·  %s" % [callsign, role] if not role.is_empty() else "ПОЗЫВНОЙ: %s" % callsign
		_archive_title_label.text = callsign
		_archive_body_label.text = dossier
		if _archive_quote_panel and _archive_quote_label:
			_archive_quote_panel.visible = not quote.is_empty()
			_archive_quote_label.text = "«%s»" % quote
		return

	var target_code := _selected_archive_key.substr(4) if _selected_archive_key.begins_with("doc:") else _selected_archive_key
	var files: Array = LoreDataScript.get_organization_files()
	var doc: Dictionary = {}
	for i in range(files.size()):
		var entry: Dictionary = files[i] as Dictionary
		var code := String(entry.get("code", str(i)))
		if code == target_code or str(i) == target_code:
			doc = entry
			break
	if doc.is_empty() and not files.is_empty():
		doc = files[0] as Dictionary

	var code_txt := String(doc.get("code", ""))
	var title_txt := String(doc.get("title", "АРХИВ «ЧЁРНОГО ЛОТОСА»"))
	var date_txt := String(doc.get("date", ""))
	var cls_txt := String(doc.get("classification", "РАССЕКРЕЧЕНО"))
	var body_txt := String(doc.get("body", ""))

	_item_title_label.text = "АРХИВ «ЧЁРНОГО ЛОТОСА»"
	_archive_stamp_label.text = cls_txt.to_upper()
	var meta_parts: Array[String] = []
	if not code_txt.is_empty():
		meta_parts.append(code_txt)
	if not date_txt.is_empty():
		meta_parts.append(date_txt)
	_archive_meta_label.text = "  ·  ".join(meta_parts)
	_archive_title_label.text = title_txt
	_archive_body_label.text = body_txt
	if _archive_quote_panel:
		_archive_quote_panel.visible = false
