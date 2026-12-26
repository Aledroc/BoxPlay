class_name OysterGamePicker
extends Control
## Lightweight, private selection overlay. The table and lobby stay intact.
signal selected(id:String)
signal dismissed
const TABLE_ART=preload("res://assets/lobby/blue_oyster_proposal/game_table.svg")
const MUG_ART=preload("res://assets/lobby/blue_oyster_proposal/beer_mug_amber.svg")
const CARD_ART=preload("res://assets/lobby/delta9/delta9_deck.png")
const GAMES=[
	["arm","АРМРЕСТЛИНГ","2 бойца · пробел"],
	["delta","ДЕЛЬТА-9","2–4 бойца · карты"],
	["foam","ПЕННАЯ ДУЭЛЬ","1–4 бойца · реакция"],
	["fate","РУЛЕТКА СУДЬБЫ","1–4 бойца · удача"]
]
var _panel:PanelContainer
class MiniPreview extends Control:
	var kind:="arm"
	var t:=0.
	func _process(delta:float)->void:
		if is_visible_in_tree():t+=delta;queue_redraw()
	func _draw()->void:
		var unit:=minf(size.x/100.,size.y/72.)
		draw_set_transform(size*.5,0.,Vector2.ONE*unit)
		var ink:=Color("#151b16")
		draw_colored_polygon(PackedVector2Array([Vector2(-45,-2),Vector2(-4,-24),Vector2(45,-2),Vector2(5,23)]),Color("#624b35"))
		draw_polyline(PackedVector2Array([Vector2(-45,-2),Vector2(-4,-24),Vector2(45,-2),Vector2(5,23),Vector2(-45,-2)]),ink,2.)
		if kind=="arm":
			var bend:=sin(t*3.)*5.
			for k in [-1.,1.]:
				var cuff=Vector2(k*38,4)
				var elbow=Vector2(k*24,3)
				var palm=Vector2(bend,-11)
				draw_line(cuff,elbow,ink,13.)
				draw_line(cuff,elbow,Color("#5e7050"),10.)
				draw_line(elbow,palm,ink,10.)
				draw_line(elbow,palm,Color("#b18e67") if k<0 else Color("#d1ac7a"),7.)
				draw_circle(palm,5.,Color("#c8a47a"))
		elif kind=="delta":
			var regions=[Rect2(8,8,360,528),Rect2(384,8,360,528)]
			for i in 2:
				var dx=-16. if i==0 else 10.
				draw_texture_rect_region(CARD_ART,Rect2(Vector2(dx-9,-18+sin(t*2.+i)*2.),Vector2(21,31)),regions[i])
		elif kind=="foam":
			for x in [-22.,19.]:
				draw_texture_rect(MUG_ART,Rect2(Vector2(x-12.,-29.+sin(t*3.+x)*2.),Vector2(28,38)),false)
		else:
			for i in 3:
				var p=Vector2(-19.+i*19.,-3.+sin(t*2.+i)*1.5)
				draw_circle(p,8.,ink)
				draw_circle(p,6.6,Color("#b09b61") if i!=1 else Color("#303b32"))
				draw_arc(p,4.7,0.,TAU,16,Color("#ddd0a0"),.8)
		draw_set_transform(Vector2.ZERO)

func _ready()->void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter=Control.MOUSE_FILTER_STOP
	var shade:=ColorRect.new();shade.color=Color(0.018,0.03,0.022,.76);shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT);shade.mouse_filter=MOUSE_FILTER_STOP;add_child(shade)
	var center:=CenterContainer.new();center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT);add_child(center)
	_panel=PanelContainer.new();_panel.custom_minimum_size=Vector2(528,0);center.add_child(_panel)
	_panel.add_theme_stylebox_override("panel",VietnamTheme.flat_style(Color("#18231c"),Color("#aa9b68"),2,3,14,12))
	var column:=VBoxContainer.new();column.add_theme_constant_override("separation",9);_panel.add_child(column)
	var title:=Label.new();title.text="ГОЛУБАЯ УСТРИЦА  /  ВЕЧЕР ЗА СТОЛОМ";title.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER;VietnamTheme.apply_label(title,true);title.add_theme_font_size_override("font_size",22);column.add_child(title)
	var sub:=Label.new();sub.text="Выбери игру или закажи напиток для компании.";sub.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER;VietnamTheme.apply_label(sub,false);sub.add_theme_font_size_override("font_size",13);column.add_child(sub)
	var grid:=GridContainer.new();grid.columns=2;grid.add_theme_constant_override("h_separation",8);grid.add_theme_constant_override("v_separation",8);column.add_child(grid)
	for game in GAMES:
		var b:=Button.new();b.custom_minimum_size=Vector2(242,88);b.size_flags_horizontal=Control.SIZE_EXPAND_FILL;VietnamTheme.apply_button(b,15);b.tooltip_text=str(game[1]);grid.add_child(b)
		var row:=HBoxContainer.new();row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT);row.offset_left=5;row.offset_right=-4;row.mouse_filter=MOUSE_FILTER_IGNORE;b.add_child(row)
		var preview:=MiniPreview.new();preview.kind=game[0];preview.custom_minimum_size=Vector2(94,71);preview.mouse_filter=MOUSE_FILTER_IGNORE;row.add_child(preview)
		var info:=VBoxContainer.new();info.alignment=BoxContainer.ALIGNMENT_CENTER;info.mouse_filter=MOUSE_FILTER_IGNORE;info.size_flags_horizontal=Control.SIZE_EXPAND_FILL;row.add_child(info)
		var name_label:=Label.new();name_label.text=game[1];name_label.mouse_filter=MOUSE_FILTER_IGNORE;name_label.add_theme_font_override("font",VietnamTheme.FONT_DISPLAY);name_label.add_theme_color_override("font_color",VietnamTheme.COL_GOLD);name_label.add_theme_font_size_override("font_size",16);info.add_child(name_label)
		var desc:=Label.new();desc.text=game[2];desc.mouse_filter=MOUSE_FILTER_IGNORE;desc.add_theme_font_size_override("font_size",12);desc.add_theme_color_override("font_color",VietnamTheme.COL_CREAM);info.add_child(desc)
		var id:=str(game[0]);b.pressed.connect(func():selected.emit(id))
	var drinks:=HBoxContainer.new();column.add_child(drinks)
	for spec in [["group_beer","ЗАКАЗАТЬ ПИВО НА ВСЕХ"],["solo_beer","ВЫПИТЬ ОДНОМУ"]]:
		var b:=Button.new();b.text=spec[1];b.custom_minimum_size.y=34;b.size_flags_horizontal=Control.SIZE_EXPAND_FILL;VietnamTheme.apply_button(b,14);drinks.add_child(b)
		var id:=str(spec[0]);b.pressed.connect(func():selected.emit(id))
	var close:=Button.new();close.text="ОСТАТЬСЯ ЗА СТОЛОМ  [ESC]";close.custom_minimum_size.y=27;VietnamTheme.apply_button(close,12);column.add_child(close);close.pressed.connect(func():dismissed.emit())
	hide()
func _input(event:InputEvent)->void:
	if visible and (event.is_action_pressed("ui_cancel") or event.is_action_pressed("game_pause")):
		get_viewport().set_input_as_handled();dismissed.emit()
