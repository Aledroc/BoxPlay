extends Control
## Original fictional training puzzle. World continues running while open.
signal leave_requested
signal solved
const GLYPHS:=["▲","◆","●","■"]
const ARROWS:=["↑","→","↓","←"]
var puzzle:Dictionary={}
var cursor:=0
var _title:Label
var _instruction:Label
var _tiles:HBoxContainer
var _status:Label
var _reference:Label
var _panel:PanelContainer

static func make_puzzle(seed_value:int,kind:String)->Dictionary:
	var rng:=RandomNumberGenerator.new()
	rng.seed=seed_value
	var target:Array[int]=[]
	var values:Array[int]=[]
	for i in 3:
		var v:=rng.randi_range(0,3)
		target.append(v)
		values.append((v+rng.randi_range(1,3))%4 if kind=="rotate" else -1)
	return {"kind":kind,"target":target,"values":values,"solved":false}

func _ready()->void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter=Control.MOUSE_FILTER_STOP
	var center:=CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	_panel=PanelContainer.new()
	_panel.custom_minimum_size=Vector2(420,0)
	_panel.add_theme_stylebox_override("panel",VietnamTheme.flat_style(Color("#20291d"),Color("#a89963"),2,3,14,12))
	center.add_child(_panel)
	var col:=VBoxContainer.new()
	col.add_theme_constant_override("separation",10)
	_panel.add_child(col)
	_title=Label.new();_title.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER;VietnamTheme.apply_label(_title,true);_title.add_theme_font_size_override("font_size",19);col.add_child(_title)
	_instruction=Label.new();_instruction.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER;VietnamTheme.apply_label(_instruction,false);_instruction.add_theme_font_size_override("font_size",14);col.add_child(_instruction)
	_reference=Label.new();_reference.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER;_reference.add_theme_font_size_override("font_size",22);_reference.add_theme_color_override("font_color",Color("#cfcb9b"));col.add_child(_reference)
	_tiles=HBoxContainer.new();_tiles.alignment=BoxContainer.ALIGNMENT_CENTER;_tiles.add_theme_constant_override("separation",8);col.add_child(_tiles)
	_status=Label.new();_status.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER;_status.add_theme_font_size_override("font_size",14);_status.add_theme_color_override("font_color",Color("#d2b778"));col.add_child(_status)
	var buttons:=HBoxContainer.new();buttons.alignment=BoxContainer.ALIGNMENT_CENTER;col.add_child(buttons)
	var confirm:=Button.new();confirm.text="ПОДТВЕРДИТЬ [ENTER]";VietnamTheme.apply_button(confirm,14);buttons.add_child(confirm);confirm.pressed.connect(func():command("confirm"))
	var close:=Button.new();close.text="ВЫЙТИ [ESC]";VietnamTheme.apply_button(close,14);buttons.add_child(close);close.pressed.connect(func():leave_requested.emit())
	hide()

func open_panel(data:Dictionary,stage:int)->void:
	puzzle=data
	cursor=0
	_title.text="ЛАБОРАТОРИЯ-4  /  УЧЕБНАЯ ПАНЕЛЬ %d"%(stage)
	_refresh()
	show()

func _refresh(note:String="")->void:
	for child in _tiles.get_children():
		_tiles.remove_child(child);child.queue_free()
	var rotate:bool=puzzle.get("kind")=="rotate"
	var glyphs:Array=ARROWS if rotate else GLYPHS
	var target:Array=puzzle.target
	var values:Array=puzzle.values
	_instruction.text="Поверните три плитки до совпадения с образцом." if rotate else "Выбирайте значки по образцу, слева направо."
	_reference.text="ОБРАЗЕЦ   "+"    ".join([glyphs[target[0]],glyphs[target[1]],glyphs[target[2]]])
	if rotate:
		for i in 3:
			var b:=Button.new();b.custom_minimum_size=Vector2(70,54);b.text=String(glyphs[int(values[i])]);VietnamTheme.apply_button(b,23);_tiles.add_child(b)
			if i==cursor:b.add_theme_color_override("font_color",Color("#ffe496"))
			b.pressed.connect(func():cursor=i;command("up"))
	else:
		for i in 4:
			var b:=Button.new();b.custom_minimum_size=Vector2(70,54);b.text=String(glyphs[i]);VietnamTheme.apply_button(b,23);_tiles.add_child(b)
			if i==cursor:b.add_theme_color_override("font_color",Color("#ffe496"))
			b.pressed.connect(func():cursor=i;command("confirm"))
	var confirmed:=0
	for i in 3:
		if int(values[i])==int(target[i]):confirmed+=1
	_status.text="Совпало %d/3 · A/D выбрать · %s" % [confirmed,"W/S повернуть" if rotate else "ENTER вписать"] if note.is_empty() else note

func command(action:String)->void:
	if not visible or puzzle.is_empty() or bool(puzzle.get("solved",false)):return
	var rotate:bool=puzzle.kind=="rotate"
	if action=="left":cursor=posmod(cursor-1,3 if rotate else 4)
	elif action=="right":cursor=posmod(cursor+1,3 if rotate else 4)
	elif rotate and action in ["up","down"]:
		puzzle.values[cursor]=posmod(int(puzzle.values[cursor])+(1 if action=="up" else -1),4)
	elif action=="confirm":
		if not rotate:
			for i in 3:
				if int(puzzle.values[i])<0:
					if int(puzzle.target[i])!=cursor:
						_refresh("НЕ СОВПАЛО · ПОПРОБУЙТЕ СНОВА")
						return
					puzzle.values[i]=cursor
					break
		if puzzle.values==puzzle.target:
			puzzle.solved=true
			solved.emit()
			return
		elif rotate:
			_refresh("ПРОВЕРЬТЕ ПОЛОЖЕНИЕ ПЛИТОК")
			return
	_refresh()

func _input(event:InputEvent)->void:
	if not visible or not event is InputEventKey or not event.pressed or event.echo:return
	var key:int=int(event.physical_keycode) if event.physical_keycode!=0 else int(event.keycode)
	match key:
		KEY_ESCAPE,KEY_E:leave_requested.emit()
		KEY_A,KEY_LEFT:command("left")
		KEY_D,KEY_RIGHT:command("right")
		KEY_W,KEY_UP:command("up")
		KEY_S,KEY_DOWN:command("down")
		KEY_ENTER,KEY_SPACE:command("confirm")
	get_viewport().set_input_as_handled()
