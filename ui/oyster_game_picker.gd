class_name OysterGamePicker
extends Control
## Private bar poster. Four actual game-stage stills, no fake preview rigs.
signal selected(id:String)
signal dismissed
const SIGN_ART=preload("res://assets/lobby/blue_oyster_runtime/entrance_sign.svg")
const PREVIEWS:Dictionary={
	"arm":preload("res://assets/lobby/blue_oyster_runtime/previews/arm.png"),
	"delta":preload("res://assets/lobby/blue_oyster_runtime/previews/delta.png"),
	"foam":preload("res://assets/lobby/blue_oyster_runtime/previews/foam.png"),
	"fate":preload("res://assets/lobby/blue_oyster_runtime/previews/fate.png")
}
const GAMES=[
	["arm","АРМРЕСТЛИНГ","2 бойца","Пробел · сила"],
	["delta","ДЕЛЬТА-9","2–4 бойца","Карточная партия"],
	["foam","ПЕННАЯ ДУЭЛЬ","1–4 бойца","Три клавиши · реакция"],
	["fate","РУЛЕТКА СУДЬБЫ","1–4 бойца","Очередь · удача"]
]
var _panel:PanelContainer
var _cards:Array[Button]=[]
var _photos:Array[TextureRect]=[]

func _label(text:String,font:Font,font_size:int,color:Color)->Label:
	var label:=Label.new();label.text=text;label.mouse_filter=MOUSE_FILTER_IGNORE
	label.add_theme_font_override("font",font);label.add_theme_font_size_override("font_size",font_size)
	label.add_theme_color_override("font_color",color);return label

func _card_style(state:String)->StyleBoxFlat:
	var fill:=Color("#353e2b")
	var edge:=Color("#14190f")
	match state:
		"hover","focus":fill=Color("#48553a");edge=Color("#d4bb79")
		"pressed":fill=Color("#282f21");edge=Color("#bea26a")
	var style:=VietnamTheme.flat_style(fill,edge,2,1,7,5)
	style.border_width_bottom=4
	return style

func _add_game(grid:GridContainer,game:Array)->void:
	var id:=str(game[0])
	var b:=Button.new();b.name="Game_"+id;b.custom_minimum_size=Vector2(236,170);b.tooltip_text=str(game[1])
	b.set_meta("game_id",id);b.size_flags_horizontal=Control.SIZE_EXPAND_FILL;VietnamTheme.apply_button(b,15)
	for state in ["normal","hover","focus","pressed"]:
		b.add_theme_stylebox_override(state,_card_style(state))
	grid.add_child(b);_cards.append(b)
	var inner:=VBoxContainer.new()
	inner.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	inner.offset_left=7;inner.offset_top=6;inner.offset_right=-7;inner.offset_bottom=-7
	inner.mouse_filter=MOUSE_FILTER_IGNORE;inner.add_theme_constant_override("separation",3);b.add_child(inner)
	var photo_frame:=PanelContainer.new();photo_frame.mouse_filter=MOUSE_FILTER_IGNORE
	photo_frame.add_theme_stylebox_override("panel",VietnamTheme.flat_style(Color("#171a11"),Color("#11150f"),2,0,2,2))
	photo_frame.size_flags_vertical=Control.SIZE_EXPAND_FILL;inner.add_child(photo_frame)
	var photo:=TextureRect.new();photo.texture=PREVIEWS[id];photo.custom_minimum_size=Vector2(0,104)
	photo.expand_mode=TextureRect.EXPAND_IGNORE_SIZE;photo.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	photo.mouse_filter=MOUSE_FILTER_IGNORE;photo.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR
	photo_frame.add_child(photo);_photos.append(photo)
	var row:=HBoxContainer.new();row.mouse_filter=MOUSE_FILTER_IGNORE;row.add_theme_constant_override("separation",4);inner.add_child(row)
	var title:=_label(str(game[1]),VietnamTheme.FONT_DISPLAY,17,VietnamTheme.COL_GOLD);title.size_flags_horizontal=Control.SIZE_EXPAND_FILL;row.add_child(title)
	var seats:=_label(str(game[2]),VietnamTheme.FONT_REGULAR,11,Color("#d5c9a0"));seats.vertical_alignment=VERTICAL_ALIGNMENT_CENTER;row.add_child(seats)
	var desc:=_label(str(game[3]),VietnamTheme.FONT_REGULAR,12,Color("#d6dbba"));inner.add_child(desc)
	b.pressed.connect(func():selected.emit(id))

func _ready()->void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter=Control.MOUSE_FILTER_STOP
	var shade:=ColorRect.new();shade.color=Color(0.018,0.03,0.022,.70);shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT);shade.mouse_filter=MOUSE_FILTER_STOP;add_child(shade)
	var center:=CenterContainer.new();center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT);add_child(center)
	_panel=PanelContainer.new();_panel.custom_minimum_size=Vector2(518,0);center.add_child(_panel)
	_panel.add_theme_stylebox_override("panel",VietnamTheme.panel_stylebox(13,10))
	var column:=VBoxContainer.new();column.add_theme_constant_override("separation",7);_panel.add_child(column)
	var header:=HBoxContainer.new();header.add_theme_constant_override("separation",10);column.add_child(header)
	var sign:=TextureRect.new();sign.texture=SIGN_ART;sign.custom_minimum_size=Vector2(70,44);sign.expand_mode=TextureRect.EXPAND_IGNORE_SIZE;sign.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED;sign.mouse_filter=MOUSE_FILTER_IGNORE;header.add_child(sign)
	var titles:=VBoxContainer.new();titles.size_flags_horizontal=Control.SIZE_EXPAND_FILL;titles.add_theme_constant_override("separation",0);header.add_child(titles)
	var title:=_label("ГОЛУБАЯ УСТРИЦА",VietnamTheme.FONT_DISPLAY,23,VietnamTheme.COL_GOLD);titles.add_child(title)
	var sub:=_label("Вечер за столом · выберите игру",VietnamTheme.FONT_REGULAR,13,VietnamTheme.COL_CREAM);titles.add_child(sub)
	var close:=Button.new();close.text="ESC  ×";close.custom_minimum_size=Vector2(62,32);close.size_flags_vertical=Control.SIZE_SHRINK_CENTER;VietnamTheme.apply_button(close,12);close.tooltip_text="Остаться за столом";close.pressed.connect(func():dismissed.emit());header.add_child(close)
	var grid:=GridContainer.new();grid.columns=2;grid.add_theme_constant_override("h_separation",7);grid.add_theme_constant_override("v_separation",7);column.add_child(grid)
	for game in GAMES:_add_game(grid,game)
	var divider:=HSeparator.new();divider.add_theme_stylebox_override("separator",VietnamTheme.flat_style(Color("#65704a"),Color("#65704a"),0,0,0,0));column.add_child(divider)
	column.add_child(_label("ЗАКАЗ У БАРМЕНА",VietnamTheme.FONT_DISPLAY,13,VietnamTheme.COL_GOLD))
	var drinks:=HBoxContainer.new();drinks.add_theme_constant_override("separation",7);column.add_child(drinks)
	for spec in [["group_beer","ЗАКАЗАТЬ ПИВО НА ВСЕХ"],["solo_beer","ВЫПИТЬ ОДНОМУ"]]:
		var b:=Button.new();b.text=spec[1];b.custom_minimum_size.y=34;b.size_flags_horizontal=Control.SIZE_EXPAND_FILL;VietnamTheme.apply_button(b,14);drinks.add_child(b)
		var id:=str(spec[0]);b.set_meta("game_id",id);b.pressed.connect(func():selected.emit(id))
	resized.connect(_fit)
	_fit()
	hide()

func _fit()->void:
	# Leave the bar visible around the poster; lower-resolution windows
	# keep all four cards and both orders on screen.
	var compact:=size.y<600.
	for i in _cards.size():
		_cards[i].custom_minimum_size.y=137 if compact else 170
		_photos[i].custom_minimum_size.y=71 if compact else 104

func _input(event:InputEvent)->void:
	if visible and (event.is_action_pressed("ui_cancel") or event.is_action_pressed("game_pause")):
		get_viewport().set_input_as_handled();dismissed.emit()
