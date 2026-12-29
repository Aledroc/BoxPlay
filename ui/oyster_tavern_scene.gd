class_name OysterTavernScene
extends Control

## Кинематографическая 21:9 сцена разговора и распития с NPC в шатре «Голубая устрица».

signal closed
signal state_changed
signal group_drink_selected(drink_id:String)
signal drink_finished(drink_id:String)
var _group_order:=false
var _last_idle:Dictionary={}

var npc_id := "counter"
var player_name := "Боец"
var player_accent := Color("c9a24b")
var player_skin:="boxhead"
const LoreVoice=preload("res://ui/lore_voice.gd")
const HERO_PORTRAIT=preload("res://assets/characters/hero_reference_rig.gd")
const NPC_PORTRAIT=preload("res://world/rooms/blue_oyster_npc_rig.gd")
const CAMP_NPCS=preload("res://scripts/camp_npc_data.gd")
var _portrait_layer:=Node2D.new()
var _player_portrait:Node2D
var _npc_portrait:Node2D
var _portrait_key:=""

var mode := "talk" # talk | drinks | toast | sleep | refuse

var _lines: Array[String] = []
var _line_meta:Array[Dictionary]=[]
var _speaker_focus:=0.5
var _focus_target:=0.5
var _line_idx := 0
var _chapter_idx := -1
var _chapter_title := ""
var _char_timer := 0.0
var _voice_started:=false
var _visible_chars := 0
var _toast_sip_played:=false
var _toast_timer := 0.0
var _active_drink: Dictionary = {}
var _active_buff: Dictionary = {}
var _reaction: Node2D

var _panel: PanelContainer
var _title_lbl: Label
var _speaker_lbl: Label
var _text_lbl: RichTextLabel
var _hint_lbl: Label
var _drink_box: GridContainer
var _drink_scroll: ScrollContainer
var _close_btn: Button
var _drink_btn: Button

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	z_index = 40
	add_child(_portrait_layer)
	resized.connect(_fit_portraits)
	resized.connect(_fit_drink_menu)
	_build_ui()
	visible = false

func open_talk(target_npc_id: String, op_name: String = "", op_color: Color = Color("c9a24b")) -> void:
	_group_order=false
	npc_id = target_npc_id
	player_name = _resolve_player_name(op_name)
	player_accent = op_color
	var npc := OysterLoreData.get_npc(npc_id)
	_chapter_idx = SaveData.get_oyster_available_chapter(npc_id) if is_instance_valid(SaveData) else 0
	_lines.clear()
	_line_meta.clear()
	if _chapter_idx >= 0:
		var ch: Dictionary = (npc.get("chapters", []) as Array)[_chapter_idx]
		_chapter_title = String(ch.get("title", npc.get("name", "")))
		for raw in ch.get("lines", []):_append_line(raw)
	else:
		_chapter_title = "%s · Разговор у стойки" % String(npc.get("name", ""))
		var full:bool=is_instance_valid(SaveData) and SaveData.get_oyster_mugs_used()>=OysterLoreData.MAX_MUGS_PER_LOBBY
		var repeat:Array=npc.get("repeat_lines",[])
		var casual:=OysterLoreData.get_bar_idle(npc_id,str(_last_idle.get(npc_id,"")))
		if not casual.is_empty():_last_idle[npc_id]=casual
		for i in repeat.size():
			if i==0 and not casual.is_empty():_append_line({"speaker":"npc","mood":"amused","text":casual})
			elif full and i==repeat.size()-1:
				_append_line({"speaker":"npc","mood":"amused","text":npc.get("refuse_mug_line","На сегодня достаточно.")})
			else:_append_line(repeat[i])
	_line_idx = 0
	_visible_chars = 0
	_char_timer = 0.0
	mode = "talk"
	visible = true
	_refresh_ui()
	queue_redraw()

# Same 21:9 conversation presentation, but outdoor staff never use the
# tavern's beer allowance, seating or chapter progress.
func open_camp_talk(target_npc_id:String,op_name:String="",op_color:Color=Color("c9a24b"))->void:
	var npc:=CAMP_NPCS.get_actor(target_npc_id)
	if npc.is_empty():return
	_group_order=false;npc_id=target_npc_id;player_name=_resolve_player_name(op_name);player_accent=op_color
	_chapter_idx=-1;_chapter_title=String(npc.name)+" · "+String(npc.role)
	_lines.clear();_line_meta.clear()
	for raw in npc.lines:_append_line(raw)
	_line_idx=0;_visible_chars=0;_char_timer=0.;mode="camp";visible=true
	_refresh_ui();queue_redraw()

func _current_npc_data()->Dictionary:
	return CAMP_NPCS.get_actor(npc_id) if mode=="camp" else OysterLoreData.get_npc(npc_id)

func open_drinks(target_npc_id: String, op_name: String = "", op_color: Color = Color("c9a24b"), group_order:bool=false) -> void:
	_group_order=group_order
	npc_id = target_npc_id
	player_name = _resolve_player_name(op_name)
	player_accent = op_color
	mode = "drinks"
	visible = true
	_refresh_ui()
	queue_redraw()

func _open_refuse(reason:String="") -> void:
	var npc := OysterLoreData.get_npc(npc_id)
	_chapter_title = "%s · Сегодня достаточно" % String(npc.get("name", ""))
	_lines.clear()
	_line_meta.clear()
	_append_line({"speaker":"npc","mood":"amused","text":reason if not reason.is_empty() else npc.get("refuse_mug_line","Норма на этот вылет закрыта.")})
	_line_idx = 0
	_visible_chars = 0
	_char_timer = 0.0
	mode = "refuse"
	visible = true
	_refresh_ui()
	queue_redraw()

func _select_drink(drink: Dictionary) -> void:
	if mode not in ["drinks","talk"]:return
	var sober:=OysterLoreData.is_sober_drink(str(drink.id))
	if is_instance_valid(SaveData) and not OysterLoreData.unlocked_at_rank(str(drink.id),SaveData.get_rank()):
		return
	if is_instance_valid(SaveData) and not sober and SaveData.get_oyster_mugs_used()>=OysterLoreData.MAX_MUGS_PER_LOBBY:
		_open_refuse()
		return
	if _group_order:
		_group_order=false
		_close()
		group_drink_selected.emit(str(drink.id))
		return
	var buff_id := String(drink.get("buff_id", ""))
	var used:=1
	if is_instance_valid(SaveData):
		used=SaveData.consume_oyster_beer(str(drink.id))
		if used<0:
			_open_refuse("Не получилось сохранить тост. Попробуй ещё раз.")
			return
	_line_meta.clear()
	_active_drink = drink
	_active_buff = OysterLoreData.get_buff(buff_id)
	_toast_timer = 0.0
	_toast_sip_played=false
	SoundManager.play_sound("bar/clink.ogg",.8)
	if is_instance_valid(_reaction):
		_reaction.queue_free()
	if sober:
		mode="toast"
		_chapter_title="Утро без помех"
		_lines=[OysterLoreData.get_bar_toast(str(drink.id)) if npc_id=="counter" else "На душе снова светло. Мир стоит на месте.","Голова ясная, эффект опьянения снят."]
	elif SaveData.get_oyster_intoxication() >= OysterLoreData.MAX_MUGS_PER_LOBBY:
		mode = "sleep"
		_chapter_title = "Усталый вечер · %s" % String(drink.get("name", ""))
		_lines = [
			"Последний тост вышел особенно тёплым...",
			"%s, тебя тихо клонит в сон прямо на лавке «Голубой устрицы». Зато усталость как рукой сняло." % player_name
		]
	else:
		mode = "toast"
		_chapter_title = "Тост · %s" % String(drink.get("name", ""))
		_lines = [
			OysterLoreData.get_bar_toast(str(drink.id)) if npc_id=="counter" else "За тех, кто вернулся с пирса!",
			"Эффект отдыха: %s — %s" % [String(_active_buff.get("name", "")), String(_active_buff.get("desc", ""))]
		]
	_line_meta=[{"speaker":"npc","mood":"warm"},{"speaker":"player","mood":"quiet"}]
	_line_idx = 0
	_visible_chars = 0
	_char_timer = 0.0
	state_changed.emit()
	_refresh_ui()
	queue_redraw()

func _resolve_player_name(explicit: String) -> String:
	if explicit.strip_edges() != "":
		return explicit.strip_edges()
	if is_instance_valid(SaveData) and SaveData.username.strip_edges() != "":
		return SaveData.username.strip_edges()
	return "Боец"

func _build_ui() -> void:
	_panel = PanelContainer.new()
	_panel.z_index=100
	_panel.anchor_left = 0.08
	_panel.anchor_right = 0.92
	_panel.anchor_top = 0.66
	_panel.anchor_bottom = 0.93
	_panel.add_theme_stylebox_override("panel", VietnamTheme.flat_style(Color("#18231cf2"), Color("#8c9168"), 2, 2, 16, 12))
	add_child(_panel)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 8)
	_panel.add_child(vb)

	var top := HBoxContainer.new()
	vb.add_child(top)

	_title_lbl = Label.new()
	_title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_title_lbl.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	VietnamTheme.apply_label(_title_lbl, true)
	_title_lbl.add_theme_font_size_override("font_size", 18)
	top.add_child(_title_lbl)

	_drink_btn = Button.new()
	_drink_btn.text = "ВЫПИТЬ"
	_drink_btn.custom_minimum_size = Vector2(120, 32)
	VietnamTheme.apply_button(_drink_btn, 13)
	_drink_btn.pressed.connect(func():
		if mode=="talk" and _chapter_idx>=0 and _visible_chars>=_current_line().length():
			SaveData.mark_oyster_chapter_read(npc_id,_chapter_idx)
			state_changed.emit()
		open_drinks(npc_id,player_name,player_accent))
	top.add_child(_drink_btn)

	_close_btn = Button.new()
	_close_btn.text = "ЗАКРЫТЬ [ESC]"
	_close_btn.custom_minimum_size = Vector2(140, 32)
	VietnamTheme.apply_button(_close_btn, 13)
	_close_btn.pressed.connect(_close)
	top.add_child(_close_btn)

	_speaker_lbl = Label.new()
	_speaker_lbl.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	VietnamTheme.apply_label(_speaker_lbl, false)
	_speaker_lbl.add_theme_font_override("font", VietnamTheme.FONT_BOLD)
	_speaker_lbl.add_theme_color_override("font_color", VietnamTheme.COL_GOLD)
	_speaker_lbl.add_theme_font_size_override("font_size", 13)
	vb.add_child(_speaker_lbl)

	_text_lbl = RichTextLabel.new()
	_text_lbl.bbcode_enabled=true
	_text_lbl.scroll_active=true
	_text_lbl.fit_content=false
	_text_lbl.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	_text_lbl.size_flags_vertical=Control.SIZE_EXPAND_FILL
	_text_lbl.custom_minimum_size.y=50
	_text_lbl.mouse_filter=Control.MOUSE_FILTER_PASS
	_text_lbl.add_theme_font_override("normal_font",VietnamTheme.FONT_REGULAR)
	_text_lbl.add_theme_font_override("bold_font",VietnamTheme.FONT_DISPLAY)
	_text_lbl.add_theme_color_override("default_color",VietnamTheme.COL_CREAM)
	_text_lbl.add_theme_font_size_override("normal_font_size",20)
	_text_lbl.add_theme_font_size_override("bold_font_size",22)
	vb.add_child(_text_lbl)

	_drink_scroll=ScrollContainer.new()
	_drink_scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	_drink_scroll.size_flags_vertical=Control.SIZE_EXPAND_FILL
	_drink_scroll.custom_minimum_size.y=100
	vb.add_child(_drink_scroll)
	_drink_box = GridContainer.new()
	_drink_box.columns = 4
	_drink_box.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	_drink_box.add_theme_constant_override("h_separation", 8)
	_drink_box.add_theme_constant_override("v_separation", 6)
	_drink_scroll.add_child(_drink_box)

	var sorted_drinks:Array=OysterLoreData.DRINKS.duplicate()
	sorted_drinks.sort_custom(func(a,b):return OysterLoreData.required_rank(str(a.id))<OysterLoreData.required_rank(str(b.id)))
	for d in sorted_drinks:
		var btn := Button.new()
		btn.text = String(d.get("name", ""))
		btn.tooltip_text = String(d.get("note", ""))
		btn.set_meta("drink_id",str(d.id))
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.custom_minimum_size = Vector2(0, 50)
		btn.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
		VietnamTheme.apply_button(btn, 13)
		var drink_copy: Dictionary = d
		btn.pressed.connect(func(): _select_drink(drink_copy))
		_drink_box.add_child(btn)

	_hint_lbl = Label.new()
	_hint_lbl.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	_hint_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	VietnamTheme.apply_label(_hint_lbl, false)
	_hint_lbl.add_theme_color_override("font_color", Color(0.85, 0.80, 0.68, 0.82))
	_hint_lbl.add_theme_font_size_override("font_size", 11)
	vb.add_child(_hint_lbl)

func _refresh_ui() -> void:
	LoreVoice.silence(_text_lbl)
	LoreVoice.silence(_speaker_lbl)
	_voice_started=false
	_refresh_portraits()
	var npc := _current_npc_data()
	var used := SaveData.get_oyster_mugs_used() if is_instance_valid(SaveData) else 0
	var is_drinks := mode == "drinks"
	_drink_scroll.visible = is_drinks
	_drink_box.visible = is_drinks
	_fit_drink_menu()
	_fit_portraits()
	_text_lbl.visible = not is_drinks
	_drink_btn.visible=(mode=="talk" and _line_idx==_lines.size()-1 and _visible_chars>=_current_line().length())
	_drink_btn.text = "ВЫПИТЬ ВДВОЁМ"
	if is_drinks:
		_title_lbl.text = "ЗАКАЗ НА КОМПАНИЮ" if _group_order else "БАР «ГОЛУБАЯ УСТРИЦА» · ВЫБОР НАПИТКА"
		_speaker_lbl.text = "%s: «Выбирай, что согреет перед вылетом»" % String(npc.get("name", ""))
		_hint_lbl.text = "Выбери сорт для всех сидящих · ESC — закрыть" if _group_order else "Клик по напитку — налить кружку · ESC — закрыть"
		if used>=OysterLoreData.MAX_MUGS_PER_LOBBY:
			_speaker_lbl.text="СЧЁТЧИК: «Передохни. Утро без помех — и снова выбирай»."
			_hint_lbl.text="«Утро без помех» снимает опьянение и возвращает доступные сорта · ESC — закрыть"
		var rank:=SaveData.get_rank()
		for button in _drink_box.get_children():
			var id:=str(button.get_meta("drink_id",""))
			var drink:=OysterLoreData.get_drink(id)
			var required:=OysterLoreData.required_rank(id)
			var locked:=rank<required
			button.disabled=locked or (used>=OysterLoreData.MAX_MUGS_PER_LOBBY and not OysterLoreData.is_sober_drink(id))
			button.text=str(drink.name)+("\nРАНГ %02d"%required if locked else "")
			button.tooltip_text=("%s\nОткроется на ранге %d"%[str(drink.note),required]) if locked else str(drink.note)
			if not button.disabled and OysterLoreData.is_sober_drink(id):
				button.add_theme_color_override("font_color",Color("#c4e7cd"))
		LoreVoice.say(_speaker_lbl,npc_id+"_choose")
	else:
		_title_lbl.text = _chapter_title
		var meta:=_current_meta()
		var speaker:=str(meta.get("speaker","npc"))
		_speaker_lbl.text=player_name if speaker=="player" else str(npc.get("name","")).to_upper()
		_speaker_lbl.modulate=player_accent if speaker=="player" else npc.get("color",Color("c9a24b"))
		_focus_target=0. if speaker=="player" else 1.
		var full:=_current_line().replace("[","［").replace("]","］")
		var mood:=str(meta.get("mood","quiet"))
		match mood:
			"angry":_text_lbl.text="[color=#e6b18b][b]"+full+"[/b][/color]"
			"tense":_text_lbl.text="[color=#efc487]"+full+"[/color]"
			"amused":_text_lbl.text="[color=#f0d7a4]"+full+"[/color]"
			"warm":_text_lbl.text="[color=#ead19a]"+full+"[/color]"
			_:_text_lbl.text=full
		_text_lbl.visible_characters=mini(_visible_chars,_current_line().length())
		_hint_lbl.text="SPACE / Клик — далее · ESC — выйти"
		var key:=LoreVoice.key_for(player_skin if speaker=="player" else npc_id,_current_line())
		if mode=="sleep":key="sleep" if _line_idx==0 else "sleep_"+player_skin
		if mode=="toast" and _line_idx==0 and key.is_empty() and not OysterLoreData.is_sober_drink(str(_active_drink.get("id",""))):key=npc_id+"_toast"
		_voice_started=LoreVoice.say(_text_lbl,key,true,0,mood)>0.

func _fit_drink_menu()->void:
	if not is_instance_valid(_panel) or not is_instance_valid(_drink_box):return
	# Reserve a proper selection area. The old dialogue-height container
	# forced its third row beyond the bottom of smaller game windows.
	var choosing:=mode=="drinks"
	_panel.anchor_top=.43 if choosing else (.55 if size.x<945. else .62)
	_panel.anchor_bottom=.94 if choosing else .93
	_panel.offset_top=0.;_panel.offset_bottom=0.
	_drink_box.columns=3 if size.x<1100. else 4
	if choosing:_drink_scroll.scroll_vertical=0

func _append_line(raw:Variant)->void:
	var line:Dictionary=raw if raw is Dictionary else {"speaker":"npc","mood":"quiet","text":str(raw)}
	_lines.append(OysterLoreData.resolve_line(str(line.get("text","")),player_name))
	_line_meta.append({"speaker":str(line.get("speaker","npc")),"mood":str(line.get("mood","quiet"))})

func _current_meta()->Dictionary:
	return _line_meta[_line_idx] if _line_idx>=0 and _line_idx<_line_meta.size() else {"speaker":"npc","mood":"quiet"}

func _current_line() -> String:
	if _line_idx >= 0 and _line_idx < _lines.size():
		return _lines[_line_idx]
	return ""

func _process(delta: float) -> void:
	if not visible:
		return
	if mode != "drinks":
		var full := _current_line()
		if _voice_started:
			if LoreVoice.is_speaking(_text_lbl):_visible_chars=mini(full.length(),LoreVoice.caption_count(_text_lbl))
			else:
				_visible_chars=full.length()
				_text_lbl.visible_characters=full.length()
		elif _visible_chars < full.length():
			_char_timer+=delta
			var speed:float={"quiet":36.,"dry":55.,"tense":44.,"angry":68.,"warm":43.,"amused":59.}.get(_current_meta().get("mood","quiet"),43.)
			var step:=int(_char_timer*speed)
			if step>0:
				_char_timer-=float(step)/speed
				_visible_chars=mini(full.length(),_visible_chars+step)
				_text_lbl.visible_characters=_visible_chars
		if mode=="talk" and _line_idx==_lines.size()-1:_drink_btn.visible=_visible_chars>=full.length()
		# Camera emphasis is local to this cinematic: the current speaker grows
		# gently while the listener remains visible and the lobby stays locked.
		_speaker_focus=lerpf(_speaker_focus,_focus_target,1.-exp(-delta*7.))
		_fit_portraits()
	if mode == "toast" or mode == "sleep":
		_toast_timer += delta
		if not _toast_sip_played and _toast_timer>=.65:
			_toast_sip_played=true
			SoundManager.play_sound("bar/sip1.ogg",.7)
		queue_redraw()

func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	if event.is_action_pressed("ui_cancel"):
		_close()
		get_viewport().set_input_as_handled()
	elif mode != "drinks" and (event.is_action_pressed("ui_accept") or (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT)):
		_advance()
		get_viewport().set_input_as_handled()

func _advance() -> void:
	var full := _current_line()
	if _visible_chars < full.length():
		LoreVoice.silence(_text_lbl,true)
		_visible_chars = full.length()
		_text_lbl.visible_characters=full.length()
		return
	_line_idx += 1
	if _line_idx >= _lines.size():
		if mode == "talk" and _chapter_idx >= 0 and is_instance_valid(SaveData):
			SaveData.mark_oyster_chapter_read(npc_id, _chapter_idx)
			state_changed.emit()
		_close()
		return
	_visible_chars = 0
	_char_timer = 0.0
	_refresh_ui()

func _close() -> void:
	if mode in ["toast","sleep"] and not _active_drink.is_empty():
		drink_finished.emit(str(_active_drink.id))
		_active_drink={}
	LoreVoice.silence(_text_lbl)
	LoreVoice.silence(_speaker_lbl)
	if is_instance_valid(_reaction):
		_reaction.queue_free()
	visible = false
	closed.emit()

# Use the actual, current operative skin and the same bartender rig as
# the physical room and pouring close-ups; no generic substitute face.
func set_player_skin(id:String)->void:
	player_skin=id if not id.is_empty() else "boxhead"

func _refresh_portraits()->void:
	var social_skin:String={"counter":"oyster_counter","mai_lan":"oyster_ripple","filing":"oyster_filing","seam":"oyster_seam"}.get(npc_id,"oyster_counter")
	if mode=="camp":social_skin=npc_id
	var signature:=player_skin+"|"+social_skin
	if signature==_portrait_key and is_instance_valid(_player_portrait):return
	_portrait_key=signature
	for child in _portrait_layer.get_children():
		_portrait_layer.remove_child(child);child.queue_free()
	_player_portrait=HERO_PORTRAIT.new()
	_portrait_layer.add_child(_player_portrait)
	if not _player_portrait.configure(player_skin,Vector2.ONE,Vector2.ZERO):
		_player_portrait.configure("boxhead",Vector2.ONE,Vector2.ZERO)
	_player_portrait.update_pose(1,Vector2(1,.5),Vector2.ZERO,false,false,.035,Color(.99,.96,.89))
	_npc_portrait=NPC_PORTRAIT.new()
	_portrait_layer.add_child(_npc_portrait)
	if _npc_portrait.configure_social(social_skin):
		_npc_portrait.update_pose(3,Vector2(-1,.5),Vector2.ZERO,false,false,.035,Color(.99,.96,.89))
		_npc_portrait.fix_elbow_layers()
	_fit_portraits()

func _fit_portraits()->void:
	var magnify:=clampf(size.y/130.,3.2,6.0)
	var portrait_y:=.42 if mode=="drinks" else .625
	if is_instance_valid(_player_portrait):
		_player_portrait.position=Vector2(size.x*(.25+.025*(1.-_speaker_focus)),size.y*portrait_y)
		_player_portrait.scale=Vector2.ONE*magnify*lerpf(1.11,.94,_speaker_focus)
		_player_portrait.modulate=Color.WHITE.lerp(Color(.76,.78,.72),_speaker_focus*.65)
	if is_instance_valid(_npc_portrait):
		_npc_portrait.position=Vector2(size.x*(.75-.025*_speaker_focus),size.y*portrait_y)
		_npc_portrait.scale=Vector2.ONE*magnify*lerpf(.94,1.11,_speaker_focus)
		_npc_portrait.modulate=Color.WHITE.lerp(Color(.76,.78,.72),(1.-_speaker_focus)*.65)
	if is_instance_valid(_reaction) and is_instance_valid(_player_portrait):
		var head:Sprite2D=_player_portrait.get_part("head")
		if is_instance_valid(head):_reaction.position=get_global_transform().affine_inverse()*head.global_position
	queue_redraw()

func _draw_native_caption(center:Vector2,text:String,accent:Color)->void:
	draw_circle(center-Vector2(0,size.y*.20),size.y*.14,Color(accent.r,accent.g,accent.b,.12))
	var box:=Rect2(center.x-84.,center.y+4.,168.,26.)
	draw_rect(box,Color("#18231ce6"),true)
	draw_rect(box,Color("#8c9168"),false,1.)
	draw_string(VietnamTheme.FONT_DISPLAY,box.position+Vector2(5,18),text,HORIZONTAL_ALIGNMENT_CENTER,158,14,VietnamTheme.COL_CREAM)

func _draw() -> void:
	if not visible:
		return
	var w := size.x
	var h := size.y
	# Кинематографическое затемнение и полосы 21:9
	draw_rect(Rect2(0, 0, w, h), Color(0.03, 0.025, 0.02, 0.72), true)
	var bar_h:=maxf(0.,(h-w*9./21.)*.5)
	draw_rect(Rect2(0,0,w,bar_h),Color("#080a08"))
	draw_rect(Rect2(0,h-bar_h,w,bar_h),Color("#080a08"))

	# Preserve the cinematic composition without covering the drink controls.
	var portrait_y:=.42 if mode=="drinks" else .625
	var npc := _current_npc_data()
	var npc_col: Color = npc.get("color", Color("c9a24b"))
	if is_instance_valid(_player_portrait):
		_draw_native_caption(Vector2(w*.25,h*portrait_y),player_name,player_accent)
	if is_instance_valid(_npc_portrait):
		_draw_native_caption(Vector2(w*.75,h*portrait_y),str(npc.get("name","")).to_upper(),npc_col)
	else:
		_draw_portrait(Vector2(w*.75,h*.43),npc_col,String(npc.get("name","")),false,false)

	if mode == "sleep":
		draw_string(ThemeDB.fallback_font, Vector2(w * 0.5 - 38, h * 0.34), "Zzz...", HORIZONTAL_ALIGNMENT_LEFT, -1, 36, Color("e4c983"))

func _draw_portrait(center: Vector2, accent: Color, label: String, flip: bool, sleeping: bool) -> void:
	var dir := 1.0 if flip else -1.0
	var skin := Color("cfa07e")
	var dark := Color("181410")
	# Ореол лампы
	draw_circle(center + Vector2(0, -18), 96.0, Color(accent.r, accent.g, accent.b, 0.14))
	# Плечи / куртка
	var torso := PackedVector2Array([
		center + Vector2(-78, 128),
		center + Vector2(-62, 34),
		center + Vector2(0, 18),
		center + Vector2(62, 34),
		center + Vector2(78, 128)
	])
	draw_colored_polygon(torso, Color(0.18, 0.20, 0.16))
	draw_polyline(torso, dark, 3.0)
	# Шея и голова
	draw_rect(Rect2(center.x - 16, center.y - 12, 32, 34), skin.darkened(0.15), true)
	var head := PackedVector2Array([
		center + Vector2(-34, -84),
		center + Vector2(34, -84),
		center + Vector2(40, -28),
		center + Vector2(20, 2),
		center + Vector2(-20, 2),
		center + Vector2(-40, -28)
	])
	draw_colored_polygon(head, skin)
	draw_polyline(head, dark, 3.0)
	# Берет / кепка (непересекающийся полигон для обоих направлений)
	var hat_top_l := -34.0 if dir > 0.0 else -40.0
	var hat_top_r := 40.0 if dir > 0.0 else 34.0
	var hat := PackedVector2Array([
		center + Vector2(-46, -74),
		center + Vector2(46, -74),
		center + Vector2(hat_top_r, -102),
		center + Vector2(hat_top_l, -98)
	])
	draw_colored_polygon(hat, accent.darkened(0.28))
	draw_polyline(hat, dark, 3.0)
	# Глаза
	if sleeping:
		draw_line(center + Vector2(-18, -48), center + Vector2(-6, -48), dark, 3.0)
		draw_line(center + Vector2(6, -48), center + Vector2(18, -48), dark, 3.0)
	else:
		draw_circle(center + Vector2(-12 + 4 * dir, -48), 4.2, dark)
		draw_circle(center + Vector2(12 + 4 * dir, -48), 4.2, dark)
	# Табличка имени
	draw_rect(Rect2(center.x - 70, center.y + 88, 140, 26), Color("#18231ce6"), true)
	draw_rect(Rect2(center.x - 70, center.y + 88, 140, 26), Color("#8c9168"), false, 1.5)
	draw_string(VietnamTheme.FONT_DISPLAY, Vector2(center.x - 62, center.y + 106), label, HORIZONTAL_ALIGNMENT_CENTER, 124, 14, VietnamTheme.COL_CREAM)

static func _make_box(bg: Color, border: Color, bw: int) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(bw)
	sb.set_corner_radius_all(6)
	return sb
