extends CanvasLayer
## Local navigation strip for ordinary camp interaction screens.
const HEIGHT:=72.0
const PRIMARY_HEIGHT:=40.0
const GROUPS: Array = [
	["operations","Операции",["operations","difficulty"]],
	["squad","Отряд",["skin","camp_loadout"]],
	["arsenal","Арсенал",["armory"]],
	["base","База",["bestiary","join","settings"]]
]
const LABELS:Dictionary={
	"operations":"Карта операций","difficulty":"Сложность",
	"skin":"Оперативники","camp_loadout":"Выкладка",
	"armory":"Оружие и улучшения","bestiary":"Досье","join":"Связь",
	"settings":"Настройки","bar":"Войти в бар"
}
var _lobby: Node
var _panel: PanelContainer
var buttons:Dictionary={}
var group_buttons:Dictionary={}
var _selected_group:=""
var _last_section:Dictionary={}
var _subrow:HBoxContainer
var _selected := ""
var _page: Control
var _page_layout: Dictionary = {}
var _last_width := -1.0
var _guard: Control

func configure(lobby: Node) -> void:
	_lobby = lobby

func _ready() -> void:
	layer = 11
	process_mode = Node.PROCESS_MODE_ALWAYS
	_panel = PanelContainer.new()
	_panel.name = "LobbySectionTabs"
	_panel.anchor_right = 1.0
	_panel.offset_bottom = HEIGHT
	_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	# One quiet field header. Primary groups are always visible; only the
	# selected group's actual station routes appear as a second row.
	var strip:=VietnamTheme.flat_style(Color("#20291d"),Color("#625b42"),0,0,14,0)
	strip.border_width_bottom=1
	_panel.add_theme_stylebox_override("panel",strip)
	add_child(_panel)
	var column:=VBoxContainer.new()
	column.add_theme_constant_override("separation",0)
	_panel.add_child(column)
	var primary:=HBoxContainer.new()
	primary.add_theme_constant_override("separation",7)
	column.add_child(primary)
	_add_key_hint(primary,"Q")
	for spec in GROUPS:
		var group:=str(spec[0])
		var b:=_text_tab(str(spec[1]),15,PRIMARY_HEIGHT)
		b.name=group.capitalize()+"Group"
		b.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		b.pressed.connect(func():_choose_group(group))
		primary.add_child(b)
		group_buttons[group]=b
		_add_active_rule(b)
	_add_key_hint(primary,"E")
	var gap:=ColorRect.new()
	gap.custom_minimum_size.x=1.
	gap.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	gap.custom_minimum_size.y=22.
	gap.color=Color("#595c42")
	gap.mouse_filter=Control.MOUSE_FILTER_IGNORE
	primary.add_child(gap)
	var bar:=_text_tab(str(LABELS.bar),13,PRIMARY_HEIGHT)
	bar.name="Bar"
	bar.icon=load("res://assets/ui/vietnam/bar_entry_arrow.svg") as Texture2D
	bar.icon_alignment=HORIZONTAL_ALIGNMENT_RIGHT
	bar.add_theme_constant_override("icon_max_width",15)
	bar.custom_minimum_size.x=108
	bar.pressed.connect(func():_lobby._navigate_lobby_section("bar"))
	primary.add_child(bar)
	buttons["bar"]=bar
	_add_active_rule(bar)
	var separator:=ColorRect.new()
	separator.color=Color("#4a4b35")
	separator.custom_minimum_size.y=1
	separator.mouse_filter=Control.MOUSE_FILTER_IGNORE
	column.add_child(separator)
	_subrow=HBoxContainer.new()
	_subrow.add_theme_constant_override("separation",13)
	column.add_child(_subrow)
	for spec in GROUPS:
		for route in spec[2]:
			var id:=str(route)
			var b:=_text_tab(str(LABELS[id]),13,PRIMARY_HEIGHT-9.)
			b.name=id.capitalize()
			b.pressed.connect(func():_lobby._navigate_lobby_section(id))
			_subrow.add_child(b)
			buttons[id]=b
			_add_active_rule(b)
			b.hide()
	# Pointer shield is below ordinary full-screen tabs, above base HUD.
	# Modal holders already have a full-screen backdrop and don't use it.
	_guard = Control.new()
	_guard.name = "SectionPointerShield"
	_guard.set_anchors_preset(Control.PRESET_FULL_RECT)
	_guard.mouse_filter = Control.MOUSE_FILTER_STOP
	_lobby._ui_layer.add_child(_guard)
	_lobby._ui_layer.move_child(_guard,1)
	_guard.hide()
	_panel.hide()

func _text_tab(label:String,font_size:int,height:float)->Button:
	var b:=Button.new()
	b.text=label
	b.focus_mode=Control.FOCUS_ALL
	b.custom_minimum_size.y=height
	b.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
	b.add_theme_font_override("font",VietnamTheme.FONT_BOLD)
	b.add_theme_font_size_override("font_size",font_size)
	b.add_theme_color_override("font_hover_color",VietnamTheme.COL_GOLD)
	b.add_theme_color_override("font_pressed_color",VietnamTheme.COL_GOLD)
	b.add_theme_color_override("font_focus_color",VietnamTheme.COL_GOLD)
	b.add_theme_color_override("font_disabled_color",Color("#929a87"))
	_style_button(b,"",false)
	return b

func _add_active_rule(b:Button)->void:
	var line:=ColorRect.new()
	line.name="ActiveRule"
	line.color=VietnamTheme.COL_GOLD
	line.mouse_filter=Control.MOUSE_FILTER_IGNORE
	b.add_child(line)
	line.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	line.offset_left=5.
	line.offset_right=-5.
	line.offset_top=-3.
	line.offset_bottom=-1.
	line.hide()

func _add_key_hint(row:HBoxContainer,key:String)->void:
	var hint:=Label.new()
	hint.name="NavigationKey"+key
	hint.text="← Q" if key=="Q" else "E →"
	hint.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	hint.custom_minimum_size.x=34.
	hint.add_theme_font_override("font",VietnamTheme.FONT_BOLD)
	hint.add_theme_font_size_override("font_size",14)
	hint.add_theme_color_override("font_color",Color("#e2d4a9"))
	row.add_child(hint)

func _style_button(b:Button,id:String,selected:bool)->void:
	var transparent:=StyleBoxEmpty.new()
	transparent.content_margin_left=6.
	transparent.content_margin_right=6.
	for state in ["normal","hover","pressed","hover_pressed","disabled","focus"]:
		b.add_theme_stylebox_override(state,transparent)
	b.add_theme_color_override("font_color",VietnamTheme.COL_GOLD if selected or id=="bar" else Color("#ddd8be"))
	var line:=b.get_node_or_null("ActiveRule") as ColorRect
	if line:line.visible=selected

func _group_for(section:String)->String:
	for spec in GROUPS:
		if section in spec[2]:return str(spec[0])
	return ""

func _available_sections(group:String)->Array[String]:
	var result:Array[String]=[]
	for spec in GROUPS:
		if str(spec[0])!=group:continue
		for section in spec[2]:
			var id:=str(section)
			if _lobby._can_navigate_lobby_section(id):result.append(id)
	return result

func _choose_group(group:String)->bool:
	var sections:=_available_sections(group)
	if sections.is_empty():return false
	var chosen:=str(_last_section.get(group,sections.front()))
	if not chosen in sections:chosen=sections[0]
	_lobby._navigate_lobby_section(chosen)
	return true

func handle_section_key(event:InputEventKey)->bool:
	if not is_instance_valid(_panel) or not _panel.visible:return false
	if not event.pressed or event.echo or event.ctrl_pressed or event.alt_pressed or event.meta_pressed:return false
	var focused:=get_viewport().gui_get_focus_owner()
	if focused is LineEdit or focused is TextEdit:return false
	var direction:=0
	if event.physical_keycode==KEY_Q or event.keycode==KEY_Q:direction=-1
	elif event.physical_keycode==KEY_E or event.keycode==KEY_E:direction=1
	if direction==0:return false
	# Q/E cycles primary groups; submenus remember their last local page.
	# Bar is an explicit action, never a keyboard cycle destination.
	var groups:Array[String]=[]
	for spec in GROUPS:
		var group:=str(spec[0])
		if not _available_sections(group).is_empty():groups.append(group)
	if groups.is_empty():return false
	var index:=groups.find(_selected_group)
	var target:String=groups[posmod(index+direction,groups.size())] if index>=0 else (groups.front() if direction>0 else groups.back())
	return _choose_group(target)

func _remember_layout(control: Control) -> void:
	_page_layout = {
		"anchors":[control.anchor_left,control.anchor_top,control.anchor_right,control.anchor_bottom],
		"offsets":[control.offset_left,control.offset_top,control.offset_right,control.offset_bottom],
		"scale":control.scale
	}

func _restore_page() -> void:
	if not is_instance_valid(_page) or _page_layout.is_empty():
		_page=null
		_page_layout.clear()
		return
	var a: Array = _page_layout.anchors
	var o: Array = _page_layout.offsets
	_page.anchor_left=a[0];_page.anchor_top=a[1];_page.anchor_right=a[2];_page.anchor_bottom=a[3]
	_page.offset_left=o[0];_page.offset_top=o[1];_page.offset_right=o[2];_page.offset_bottom=o[3]
	_page.scale=_page_layout.scale
	_page=null
	_page_layout.clear()

func _fit_page(control: Control, minimum: Vector2, viewport_size: Vector2) -> void:
	var available:=Vector2(viewport_size.x,maxf(1.0,viewport_size.y-HEIGHT))
	var target:=available.max(minimum)
	var factor:=minf(1.0,minf(available.x/target.x,available.y/target.y))
	var centered:=(available-target*factor)*0.5+Vector2(0,HEIGHT)
	# Existing full-screen content uses a virtual rectangle; scaling fits
	# fixed-width legacy cards at 800x600 without hiding back/apply buttons.
	control.set_anchors_preset(Control.PRESET_TOP_LEFT,true)
	if not control.size.is_equal_approx(target):control.size=target
	if not control.scale.is_equal_approx(Vector2.ONE*factor):control.scale=Vector2.ONE*factor
	if not control.position.is_equal_approx(centered):control.position=centered

func _process(_delta:float)->void:
	refresh()

func refresh()->void:
	if not is_instance_valid(_lobby) or not is_instance_valid(_panel):return
	var info:Dictionary=_lobby._lobby_navigation_page()
	var current:String=str(info.get("id",""))
	var next:Control=info.get("control") as Control
	if next!=_page:
		_restore_page()
		if is_instance_valid(next):
			_page=next
			_remember_layout(next)
	_panel.visible=is_instance_valid(_page) and not current.is_empty()
	_guard.visible=_panel.visible and bool(info.get("shield",false))
	if not _panel.visible:
		_selected=""
		_selected_group=""
		return
	var viewport_size:=get_viewport().get_visible_rect().size
	_fit_page(_page,info.get("minimum",Vector2(800,510)),viewport_size)
	var group:=_group_for(current)
	if not group.is_empty():_last_section[group]=current
	if _last_width!=viewport_size.x:
		_last_width=viewport_size.x
		for b:Button in group_buttons.values():b.add_theme_font_size_override("font_size",14 if viewport_size.x<850 else 15)
	for id:String in group_buttons:
		var b:Button=group_buttons[id]
		b.disabled=_available_sections(id).is_empty()
		if _selected_group!=group:_style_button(b,id,id==group)
	for id:String in buttons:
		var b:Button=buttons[id]
		var available:bool=_lobby._can_navigate_lobby_section(id)
		b.disabled=not available
		b.visible=id=="bar" or (not group.is_empty() and _group_for(id)==group)
		if id=="bar":b.tooltip_text="Переход подтверждается хостом" if available else "Вход станет доступен после установки комнаты"
		elif id=="operations" and not available:b.tooltip_text="Список операций открывает хост"
		else:b.tooltip_text=""
		if _selected!=current:_style_button(b,id,id==current)
	_selected=current
	_selected_group=group

func _exit_tree()->void:
	_restore_page()
