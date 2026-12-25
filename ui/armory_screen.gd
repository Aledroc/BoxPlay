class_name ArmoryScreen
extends Control

## Armory tent upgrade screen (DESIGN_HD1_VIETNAM.md §12.4).
## Uses VietnamTheme styling and delegates all prices/logic to UpgradeManager.

signal closed

var _active_tab: String = "weapon" # "weapon" | "stratagem"
var _selected_id: String = "pistol"

var _balance_label: Label = null
var _tab_weapons_btn: Button = null
var _tab_strats_btn: Button = null
var _item_list_box: VBoxContainer = null
var _item_title_label: Label = null
var _weapon_preview: HBoxContainer = null
var _weapon_preview_icon:TextureRect=null
var _weapon_preview_class:Label=null
var _weapon_preview_stats:Label=null
var _panel:PanelContainer=null
var _tiers_box: VBoxContainer = null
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
	dim.color = Color(0.05, 0.06, 0.04, 0.80)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	var panel := PanelContainer.new()
	_panel=panel
	panel.custom_minimum_size = Vector2(760.0, 470.0)
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.14, 0.13, 0.09, 0.97)
	style.border_color = Color(0.76, 0.62, 0.30, 0.95)
	style.set_border_width_all(3)
	style.set_corner_radius_all(6)
	style.content_margin_left = 18.0
	style.content_margin_right = 18.0
	style.content_margin_top = 14.0
	style.content_margin_bottom = 14.0
	panel.add_theme_stylebox_override("panel", style)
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
	title.add_theme_font_size_override("font_size", 22)
	title.add_theme_color_override("font_color", Color(0.95, 0.86, 0.56))
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title)

	var close_btn := Button.new()
	close_btn.text = "ЗАКРЫТЬ [ESC]"
	close_btn.pressed.connect(close_screen)
	header.add_child(close_btn)

	# Balance bar
	_balance_label = Label.new()
	_balance_label.add_theme_font_size_override("font_size", 14)
	_balance_label.add_theme_color_override("font_color", Color(0.88, 0.90, 0.78))
	root.add_child(_balance_label)

	# Tabs
	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 8)
	root.add_child(tabs)

	_tab_weapons_btn = Button.new()
	_tab_weapons_btn.text = "ОРУЖИЕ"
	_tab_weapons_btn.custom_minimum_size = Vector2(140.0, 32.0)
	_tab_weapons_btn.pressed.connect(func() -> void: select_tab("weapon"))
	tabs.add_child(_tab_weapons_btn)

	_tab_strats_btn = Button.new()
	_tab_strats_btn.text = "СТРАТАГЕМЫ"
	_tab_strats_btn.custom_minimum_size = Vector2(140.0, 32.0)
	_tab_strats_btn.pressed.connect(func() -> void: select_tab("stratagem"))
	tabs.add_child(_tab_strats_btn)

	# Content split
	var body := HBoxContainer.new()
	body.add_theme_constant_override("separation", 14)
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_child(body)

	var list_scroll := ScrollContainer.new()
	list_scroll.custom_minimum_size = Vector2(240.0, 300.0)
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
	right.add_theme_constant_override("separation", 8)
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

	var tiers_scroll := ScrollContainer.new()
	tiers_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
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
	if tab != "weapon" and tab != "stratagem":
		return
	_active_tab = tab
	var ids := UpgradeManager.get_weapon_ids() if _active_tab == "weapon" else UpgradeManager.get_stratagem_ids()
	if not ids.is_empty() and not ids.has(_selected_id):
		_selected_id = ids[0]
	_status_label.text = ""
	_refresh_all()


func select_item(item_id: String) -> void:
	var def := UpgradeManager.get_item_def(item_id,_active_tab)
	if def.is_empty():
		return
	_selected_id = item_id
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
	var res := UpgradeManager.purchase_upgrade(_selected_id,true,_active_tab)
	if bool(res.get("ok", false)):
		_play_click_sfx()
		_status_label.text = "Улучшение установлено: Ур. %d" % int(res.get("level", 1))
	else:
		_status_label.text = String(res.get("reason", "НЕДОСТУПНО"))
	_refresh_all()


func _refresh_all() -> void:
	_refresh_balance()
	_refresh_list()
	_refresh_details()
	if _tab_weapons_btn:
		_tab_weapons_btn.disabled = (_active_tab == "weapon")
	if _tab_strats_btn:
		_tab_strats_btn.disabled = (_active_tab == "stratagem")


func _refresh_balance() -> void:
	if not _balance_label:
		return
	var sd := get_node_or_null("/root/SaveData")
	var d := int(sd.get_trophy_count("dogtag")) if sd and sd.has_method("get_trophy_count") else 0
	var i := int(sd.get_trophy_count("intel")) if sd and sd.has_method("get_trophy_count") else 0
	var b := int(sd.get_trophy_count("blackbox")) if sd and sd.has_method("get_trophy_count") else 0
	_balance_label.text = "Трофеи — Жетоны: %d  |  Разведпакеты: %d  |  Чёрный ящик: %d" % [d, i, b]


func _refresh_list() -> void:
	if not _item_list_box:
		return
	for ch in _item_list_box.get_children():
		_item_list_box.remove_child(ch)
		ch.queue_free()
	var ids := UpgradeManager.get_weapon_ids() if _active_tab == "weapon" else UpgradeManager.get_stratagem_ids()
	for id in ids:
		var def := UpgradeManager.get_item_def(id,_active_tab)
		var lvl := UpgradeManager.get_level(id,_active_tab)
		var max_lvl := UpgradeManager.get_max_level(id,_active_tab)
		var btn := Button.new()
		btn.text = "%s  (%d/%d)" % [_item_display_name(id,def), lvl, max_lvl]
		btn.tooltip_text=btn.text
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

	var def := UpgradeManager.get_item_def(_selected_id,_active_tab)
	_refresh_weapon_preview()
	if def.is_empty():
		_item_title_label.text = ""
		_cost_label.text = ""
		_buy_btn.disabled = true
		return

	var cur_lvl := UpgradeManager.get_level(_selected_id,_active_tab)
	var max_lvl := UpgradeManager.get_max_level(_selected_id,_active_tab)
	_item_title_label.text = "%s — Ур. %d/%d" % [_item_display_name(_selected_id,def), cur_lvl, max_lvl]

	var tiers: Array = def.get("tiers", [])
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

	var check := UpgradeManager.can_purchase(_selected_id,_active_tab)
	var cost: Dictionary = check.get("cost", {})
	if cost.is_empty():
		_cost_label.text = "Максимальный уровень достигнут"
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
	if _active_tab!="weapon":return
	var weapon:=MissionWorld._make_weapon(_selected_id)
	if not weapon:
		_weapon_preview_stats.text="НЕТ ИГРОВЫХ ДАННЫХ"
		return
	UpgradeManager.apply_to_weapon(weapon,UpgradeManager.get_level(_selected_id,"weapon"))
	var data:=WeaponData.get_weapon(_selected_id)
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
	var resolved:=WeaponData.resolve_id(_selected_id)
	for path in ["res://assets/weapons/held_hd/"+_selected_id+".png","res://assets/weapons/held_hd/"+resolved+".png",WeaponData.get_icon_path(_selected_id)]:
		if not path.is_empty() and ResourceLoader.exists(path):
			_weapon_preview_icon.texture=load(path) as Texture2D
			break
	weapon.free()


func _play_click_sfx() -> void:
	var sm := get_node_or_null("/root/SoundManager")
	if sm and sm.has_method("play_sound"):
		sm.play_sound("pickup")
