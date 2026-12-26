extends Control
const Rules = preload("res://world/rooms/delta9_rules.gd")
signal action(index:int,color:String,version:int)
var state := {}
var version := -1
var seat := 0
var names := []
var practice
var locked := false
var started := false

func start_round() -> void:
	started = true
	if not stage.intro:_refresh()
const ATLAS = preload("res://assets/lobby/delta9/delta9_deck.png")
const SUITS = {"leaf":"ЛИСТ", "lantern":"ФОНАРЬ", "wave":"РЕКА", "seal":"ПЕЧАТЬ"}
const COLORS = {"leaf":"798952", "lantern":"da9e43", "wave":"598797", "seal":"b95942"}
const INK = Color("#171a16")
const PAPER = Color("#f5dfac")
var faces: Dictionary
var _texture_cache:Dictionary = {}
var deck := []
var pile := []
var hands := [[], []]
var suit := ""
var turn := 0
var pending := -1
var ended := false

var skin := "boxhead"
var stage := preload("res://ui/delta9_stage.gd").new()
var framing := Control.new()
var board := Control.new()
var clock := Timer.new()
var placing := false
var message := ""
var uno_pending := -1

func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(framing)
	framing.add_child(stage)
	add_child(board)
	add_child(clock)
	clock.one_shot = true
	resized.connect(_fit)
	_fit()
	faces = JSON.parse_string(FileAccess.get_file_as_string("res://assets/lobby/delta9/delta9_deck_manifest.json")).faces
	if state.is_empty():
		started = true
		practice = Rules.new(2)
		state = practice.snapshot(0)
		names = ["ВЫ","СЧЁТЧИК"]
		clock.timeout.connect(_npc)
	_load_state(state)
	stage.ready_to_play.connect(_refresh)
	stage.setup(skin,_texture("back"))
	board.hide()

func _fit() -> void:
	board.scale = Vector2.ONE * minf(size.x/800., size.y/600.)
	board.position = (size - Vector2(800,600)*board.scale)*.5
	framing.scale = board.scale
	framing.position = board.position
	queue_redraw()

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO,size),Color("#101410"))

func _load_state(data:Dictionary) -> void:
	version = data.version
	deck.resize(data.stock)
	pile = [data.top]
	hands.clear()
	for i in data.counts.size():
		var h := []
		h.resize(data.counts[(seat+i)%data.counts.size()])
		hands.append(h)
	hands[0] = data.own
	turn = posmod(data.turn-seat,hands.size())
	ended = data.ended
	message = data.message
	suit = data.suit
	var pending_seat:=int(data.get("uno_pending",-1))
	uno_pending=posmod(pending_seat-seat,hands.size()) if pending_seat>=0 else -1
	pending = -1
	locked = false

func receive(data:Dictionary) -> void:
	if data.version<version:return
	while placing:await get_tree().process_frame
	# Another reliable snapshot may have finished while this one waited.
	if data.version<=version:
		if data.version==version and bool(data.get("rejected",false)) and locked:
			_load_state(data)
			_refresh()
		return
	if stage.intro:stage.begin()
	locked = true
	board.hide()
	if data.played>=0:
		placing = true
		await stage.place(posmod(data.played-seat,hands.size()),_texture(data.top))
		placing = false
	_load_state(data)
	_refresh()

func _legal(id:String) -> bool:
	return Rules.legal(id,suit,pile.back())

func _take() -> void:
	_play(-1)

func _play(index:int,color:String="") -> void:
	if locked or ended or turn!=0 or index>=hands[0].size():return
	if index>=0 and str(hands[0][index]).begins_with("wild_") and not SUITS.has(color):
		pending = index
		_refresh()
		return
	locked = true
	if practice:
		if practice.act(0,index,color,version):receive(practice.snapshot(0))
		else:locked = false
	else:action.emit(index,color,version)

func _uno(index:int) -> void:
	if locked or ended or uno_pending<0:return
	if (index==Rules.CALL_UNO and uno_pending!=0) or (index==Rules.CATCH_UNO and uno_pending==0):return
	locked=true
	if practice:
		if practice.act(0,index,"",version):receive(practice.snapshot(0))
		else:locked=false
	else:action.emit(index,"",version)

func _npc() -> void:
	if ended or turn!=1:return
	practice.bot()
	receive(practice.snapshot(0))

func _label(value:String,y:int) -> void:
	var l := Label.new()
	l.text = value
	l.add_theme_font_override("font",preload("res://assets/fonts/field/Oswald-Bold.ttf"))
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.position = Vector2(0,y)
	l.size.x = 800
	l.add_theme_font_size_override("font_size",17)
	l.add_theme_color_override("font_color",PAPER)
	l.add_theme_color_override("font_outline_color",INK)
	l.add_theme_constant_override("outline_size",5)
	board.add_child(l)

func _button(value:String,pos:Vector2,w:int,cb:Callable,tint:=Color("#384636")) -> void:
	var b := Button.new()
	b.text = value
	b.position = pos
	b.size = Vector2(w,36)
	VietnamTheme.apply_button(b,13)
	b.focus_mode=Control.FOCUS_NONE
	for state_name in ["normal","hover","pressed","disabled","focus"]:
		var shade:=tint if state_name=="normal" else (tint.lightened(.16) if state_name in ["hover","focus"] else tint.darkened(.22))
		var style:=VietnamTheme.flat_style(shade,Color("#171a16") if state_name=="normal" else Color("#bc9a60"),2,3,5,4)
		style.border_width_bottom=3
		b.add_theme_stylebox_override(state_name,style)
	b.size=Vector2(w,36)
	b.pressed.connect(cb)
	board.add_child(b)

func _texture(id:String) -> AtlasTexture:
	# All card faces share an immutable atlas; reuse its regions on every turn.
	if _texture_cache.has(id):return _texture_cache[id]
	var r:Array = faces[id].rect
	var tex := AtlasTexture.new()
	tex.atlas = ATLAS
	tex.region = Rect2(r[0],r[1],r[2],r[3])
	tex.filter_clip = true
	_texture_cache[id]=tex
	return tex

func _card(id:String,pos:Vector2,w:float,index:=-1) -> Control:
	var tex := _texture(id)
	var c := TextureButton.new()
	c.ignore_texture_size = true
	c.stretch_mode = TextureButton.STRETCH_SCALE
	c.texture_normal = tex
	c.position = pos
	c.size = Vector2(w,w*528./360.)
	c.disabled = index<0
	if index>=0:
		c.pressed.connect(_play.bind(index))
		c.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	board.add_child(c)
	return c

func _seat_tag(i:int) -> void:
	var lane:int = stage.lanes[i]
	var pos:Vector2 = [Vector2(128,218),Vector2(112,93),Vector2(569,93),Vector2(581,218)][lane]
	var tag := Label.new()
	tag.position = pos
	tag.size = Vector2(143,43)
	tag.add_theme_font_override("font",preload("res://assets/fonts/field/Oswald-Bold.ttf"))
	tag.add_theme_font_size_override("font_size",15)
	tag.add_theme_color_override("font_color",PAPER)
	tag.add_theme_stylebox_override("normal",VietnamTheme.flat_style(Color("#18241cea"),Color("#e9c574") if turn==i else Color("#646349"),1,2,8,2))
	tag.text = ("ВЫ" if i==0 else str(names[i]))+"\nКАРТЫ   /   "+str(hands[i].size())
	if turn==i:tag.text = "▶  "+tag.text
	board.add_child(tag)

func _refresh() -> void:
	if not started:return
	board.show()
	clock.stop()
	stage.display_hands(hands,_texture("back"))
	stage.reveal.texture = _texture(pile.back())
	if ended and hands[turn].is_empty():stage.focus_actor(turn,true)
	elif message!="" and pending<0 and not ended:stage.focus_actor(turn,false)
	for c in board.get_children():
		board.remove_child(c)
		c.queue_free()
	if ended:
		if not hands[turn].is_empty():_label(message,405)
		_button("К СТОЛУ БАРА",Vector2(310,445),180,queue_free)
		return
	for i in hands.size():_seat_tag(i)
	_label("КОЛОДА   ·   %d      /      СБРОС   ·   %d"%[deck.size(),108-deck.size()-hands.reduce(func(sum,hand):return sum+hand.size(),0)],13)
	_button("ВЫЙТИ  ×",Vector2(660,12),120,queue_free)
	if uno_pending==0:
		_button("УНО!",Vector2(15,12),125,_uno.bind(Rules.CALL_UNO),Color("#775535"))
	elif uno_pending>0:
		_button("ПОЙМАТЬ УНО",Vector2(15,12),150,_uno.bind(Rules.CATCH_UNO))
	_label("ДЕЛЬТА-9    •    "+SUITS[suit],405)
	# The actual isometric table, discard and card movement belong to the
	# cinematic stage. Do not cover it with a second opaque UI table.
	# Readable upright previews stay in the margins, away from the actors.
	var suit_col := Color(COLORS.get(suit,"c9a24b"))
	var active_frame := ColorRect.new()
	active_frame.color = suit_col
	active_frame.position = Vector2(718,112)
	active_frame.size = Vector2(76,112)
	active_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	board.add_child(active_frame)
	var stock_card:=_card("back",Vector2(22,115),66)
	stock_card.name="StockPreview"
	_card(pile.back(),Vector2(721,115),70)
	if turn==0 and pending<0 and not locked and not hands[0].any(func(id):return _legal(id)):
		var draw_button_pos:=Vector2(8,219)
		_button("ВЗЯТЬ КАРТУ",draw_button_pos,96,_take,Color("#5b653e"))
		board.get_child(board.get_child_count()-1).name="DrawFromStock"

	_label(message,332)
	var active := turn==0 and not ended and pending<0
	var playable := false
	var step := minf(91.,680./maxi(1,hands[0].size()-1))
	for i in hands[0].size():
		var id:String = hands[0][i]
		var ok := active and _legal(id)
		playable = playable or ok
		var pos := Vector2(359+(i-(hands[0].size()-1)*.5)*step,452 if ok else 470)
		if ok:
			var halo := ColorRect.new()
			halo.color = Color("#ffda7c")
			halo.position = pos-Vector2(3,3)
			halo.size = Vector2(88,126)
			board.add_child(halo)
		var card := _card(id,pos,82,i if ok else -1)
		if not ok:card.modulate = Color("#999989")
	if pending>=0:
		var x := 116
		for key in SUITS:
			_button(SUITS[key],Vector2(x,425),135,_play.bind(pending,key),Color(COLORS[key]))
			x+=145
	elif turn!=0:
		_label("Ход  ·  "+names[turn],425)
		if practice:clock.start(3.8 if uno_pending==0 else 1.15)
	elif playable:
		_label("Ваш ход   ·   Выберите подсвеченную карту",425)
	else:
		_label("Ваш ход   ·   Возьмите карту из колоды",425)

func _input(event:InputEvent) -> void:
	if stage.intro and event is InputEventKey and event.pressed and event.keycode==KEY_SPACE:
		get_viewport().set_input_as_handled()
		stage.begin()
	elif event.is_action_pressed("game_pause"):
		get_viewport().set_input_as_handled()
		queue_free()
