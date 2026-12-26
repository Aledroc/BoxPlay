class_name OysterBarHub
extends Control

## Хаб шатра «Голубая устрица» в стиле VietnamTheme:
## синхронизируется со спрайтами бара/стульев/выхода, показывает InviteBanner
## и открывает 21:9 сцену диалогов и напитков с полноэкранным шейдером.

signal invite_accepted
signal invite_declined
signal waiting_cancelled
signal music_selected(track_id:String)
signal music_stopped
signal music_next
signal spectate_requested
signal action_requested(action_id: String)

var _lobby: Node
var _legacy_panel: Control
var _was_seated := false
var _was_near_bar := false
var _was_legacy_visible := false

var _context_mode:=""
var _watch_available:=false
var _context_header:Label
var _tab := "table" # table | npc | drinks
var _selected_npc := "counter"
var _near_story_npc:=""
var _offer_active := false
var _offer_waiting := false
var _offer_title := ""
var _offer_host := ""
var _offer_time_left := 0.0
var _offer_total := 12.0

var _panel: PanelContainer
var _tab_table_btn: Button
var _tab_npc_btn: Button
var _tab_drinks_btn: Button
var _tab_music_btn: Button
var _playing_id:=""
var _music_label:Label
var _content: VBoxContainer
var _seat_status_lbl: Label
var _status_lbl: Label
var _buff_lbl: Label
var _sit_btn: Button
var _toast_btn: Button
var _exit_btn: Button

var _invite_banner: PanelContainer
var _invite_title_lbl: Label
var _invite_sub_lbl: Label
var _invite_bar: ProgressBar
var _invite_accept: Button
var _invite_cancel: Button
var _watch_btn: Button
var _tavern: OysterTavernScene
var _seat_picker:OysterGamePicker
var _after_intro_order:=""
var _pending_drink_reaction:=""

var _drink_fx_rect: ColorRect
var _drink_fx_mat: ShaderMaterial
var _fx_time := 0.0
var _cur_intensity := 0.0
var _fx_particles: Array[Dictionary] = []

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_build_drink_fx()
	_build_ui()
	_tavern = OysterTavernScene.new()
	_tavern.state_changed.connect(_rebuild_content)
	add_child(_tavern)
	_tavern.group_drink_selected.connect(func(id:String):action_requested.emit("toast:"+id))
	_tavern.closed.connect(_on_tavern_closed)
	_tavern.drink_finished.connect(queue_world_drink_effect)
	_seat_picker=OysterGamePicker.new();add_child(_seat_picker)
	_seat_picker.selected.connect(_on_picker_selected)
	_seat_picker.dismissed.connect(func():_seat_picker.hide())
	_switch_tab("table")

func bind_lobby(lobby_ref: Node, legacy_panel: Control) -> void:
	_lobby = lobby_ref
	_legacy_panel = legacy_panel
	if is_instance_valid(_panel):
		_panel.visible = _legacy_panel.visible if is_instance_valid(_legacy_panel) else true

func _build_drink_fx() -> void:
	_drink_fx_rect = ColorRect.new()
	_drink_fx_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_drink_fx_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_drink_fx_rect.z_index = 25
	_drink_fx_mat = ShaderMaterial.new()
	_drink_fx_mat.shader = preload("res://effects/oyster_drink_fx.gdshader")
	_drink_fx_rect.material = _drink_fx_mat
	_drink_fx_rect.visible = false
	add_child(_drink_fx_rect)

func set_offer(title: String, host_name: String, timeout_sec: float = 12.0) -> void:
	_offer_waiting = false
	_offer_active = title.strip_edges() != ""
	_offer_title = title
	_offer_host = host_name if host_name.strip_edges() != "" else "Союзник"
	_offer_total = maxf(.1, timeout_sec)
	_offer_time_left = _offer_total
	_invite_banner.visible = _offer_active
	_invite_accept.show()
	_invite_cancel.text = "ОТКАЗАТЬСЯ"
	if _offer_active:
		_invite_title_lbl.text = "ПРИГЛАШЕНИЕ В ИГРУ · %s" % _offer_title.to_upper()
		_invite_sub_lbl.text = "%s зовёт тебя за стол «Голубой устрицы»" % _offer_host
		_invite_bar.max_value = _offer_total
		_invite_bar.value = _offer_time_left

func set_waiting(timeout_sec:float) -> void:
	set_offer("ОЖИДАНИЕ ИГРОКОВ","",timeout_sec)
	_offer_waiting=true
	_invite_title_lbl.text="ОЖИДАНИЕ ИГРОКОВ"
	_invite_sub_lbl.text="Партия начнётся когда все приглашённые ответят"
	_invite_accept.hide()
	_invite_cancel.text="ОТМЕНИТЬ"

func set_watch_available(value:bool) -> void:
	_watch_available=value
	if is_instance_valid(_watch_btn):_watch_btn.visible=value

func clear_offer() -> void:
	_offer_active = false
	_offer_waiting = false
	if is_instance_valid(_invite_banner):
		_invite_banner.visible = false

func open_npc_talk(npc_id: String) -> void:
	_selected_npc = npc_id
	if is_instance_valid(_tavern):
		_tavern.set_player_skin(_local_skin())
		_tavern.open_talk(npc_id, _player_callsign())

func open_camp_talk(npc_id:String)->void:
	if is_instance_valid(_tavern):
		_tavern.set_player_skin(_local_skin())
		_tavern.open_camp_talk(npc_id,_player_callsign())

func open_npc_drinks(npc_id: String) -> void:
	_selected_npc = npc_id
	if is_instance_valid(_tavern):
		_tavern.set_player_skin(_local_skin())
		_tavern.open_drinks(npc_id, _player_callsign())

func open_seat_picker()->void:
	if is_instance_valid(_seat_picker) and not is_tavern_open() and not _offer_active:_seat_picker.show()

func is_seat_picker_open()->bool:
	return is_instance_valid(_seat_picker) and _seat_picker.visible

func _on_picker_selected(id:String)->void:
	_seat_picker.hide()
	if id in ["group_beer","solo_beer"]:_open_seated_drinks(id)
	else:action_requested.emit(id)

func _open_seated_drinks(order:String)->void:
	if SaveData.get_oyster_available_chapter("counter")==0:
		_after_intro_order=order
		open_npc_talk("counter")
		return
	_tavern.set_player_skin(_local_skin())
	_tavern.open_drinks("counter",_player_callsign(),Color("c9a24b"),order=="group_beer")

func _on_tavern_closed()->void:
	if _after_intro_order.is_empty():return
	var order:=_after_intro_order;_after_intro_order=""
	if SaveData.get_oyster_available_chapter("counter")!=0 and _was_seated:_open_seated_drinks.call_deferred(order)

func _local_skin()->String:
	if is_instance_valid(_lobby):
		var player=_lobby._get_local_player()
		if is_instance_valid(player):return str(player.skin_id)
	var settings:=get_node_or_null("/root/Settings")
	return str(settings.player_skin) if is_instance_valid(settings) else "boxhead"

func _player_callsign()->String:
	return str(LoreData.get_character(_local_skin()).get("callsign","БОЕЦ"))

func _process(delta: float) -> void:
	if _offer_active and is_instance_valid(_invite_banner):
		_offer_time_left = maxf(0.0, _offer_time_left - delta)
		_invite_bar.value = _offer_time_left
		if _offer_time_left <= 0.0:
			clear_offer()
	_sync_with_lobby()
	_update_drink_fx(delta)
	_play_pending_world_effect()

func queue_world_drink_effect(drink_id:String)->void:
	_pending_drink_reaction=drink_id

func _play_pending_world_effect()->void:
	if _pending_drink_reaction.is_empty() or not is_instance_valid(_lobby) or is_tavern_open() or is_seat_picker_open() or is_instance_valid(_lobby._delta_table):return
	var actor:PlayerEntity=_lobby._get_local_player()
	if not is_instance_valid(actor) or not _lobby.is_in_blue_oyster(actor):
		_pending_drink_reaction="";return
	var effect:=preload("res://ui/oyster_drink_reaction.gd").new(_pending_drink_reaction)
	_pending_drink_reaction=""
	actor.visual_root.add_child(effect)
	effect.follow_actor(actor)

func _sync_with_lobby() -> void:
	if not is_instance_valid(_panel):
		return
	var tavern_open := is_instance_valid(_tavern) and _tavern.visible
	if is_instance_valid(_legacy_panel):
		var show := _legacy_panel.visible and not tavern_open and not is_seat_picker_open()
		_panel.visible = show
		_was_legacy_visible = _legacy_panel.visible
	else:
		_panel.visible = not tavern_open

	if not is_instance_valid(_lobby):
		return

	# Если игрок нажал на бармена/стойку через спрайт — открываем нашу 21:9 сцену
	var legacy_dlg = _lobby.get("_bar_dialogue")
	if is_instance_valid(legacy_dlg) and legacy_dlg is CanvasItem and legacy_dlg.visible:
		legacy_dlg.visible = false
		open_npc_talk("counter")

	var p = _lobby.call("_get_local_player") if _lobby.has_method("_get_local_player") else null
	if is_instance_valid(p):
		var seat_idx:=int(p.get_meta("lobby_bar_seat",-1))
		var is_seated:=seat_idx>=0
		var just_sat:=is_seated and not _was_seated
		if not is_seated and is_seat_picker_open():_seat_picker.hide()
		var near_bar:bool = _lobby.call("_near_bar_counter",p) if _lobby.has_method("_near_bar_counter") else false
		_was_seated=is_seated
		_was_near_bar=near_bar
		var zone:=str(_lobby.get("_active_zone_id"))
		var nearest_story:String=_lobby._bar_room.near_story_npc(p) if is_instance_valid(_lobby._bar_room) else ""
		var story_changed:=nearest_story!=_near_story_npc
		_near_story_npc=nearest_story
		var context:=""
		if _watch_available:context="watch"
		elif is_seated:context="table"
		else:
			match zone:
				"bar_sit":context="seat"
				"bar_talk":context="counter"
				"bar_npc":context="social"
				"bar_radio":context="music"
				"bar_exit":context="exit"
		if context!=_context_mode or (story_changed and context in ["social","music","seat"]):
			_context_mode=context
			if not context.is_empty():_switch_tab(context)
		if just_sat and not tavern_open and not _offer_active:open_seat_picker()
		_panel.visible=_panel.visible and not context.is_empty() and not is_seat_picker_open()
		if is_instance_valid(_toast_btn):
			_toast_btn.disabled=not is_seated or _offer_active
	else:_panel.hide()

	# Синхронизация текстов и доступности кнопок со старыми кнопками лобби
	var legacy_status = _lobby.get("_bar_interact_status")
	if is_instance_valid(legacy_status) and legacy_status is Label and is_instance_valid(_seat_status_lbl):
		_seat_status_lbl.text = (legacy_status as Label).text
	var legacy_seat = _lobby.get("_bar_seat_button")
	if is_instance_valid(legacy_seat) and legacy_seat is Button and is_instance_valid(_sit_btn):
		_sit_btn.text = (legacy_seat as Button).text
		_sit_btn.disabled = (legacy_seat as Button).disabled
	var legacy_exit = _lobby.get("_bar_exit_button")
	if is_instance_valid(legacy_exit) and legacy_exit is Button and is_instance_valid(_exit_btn):
		_exit_btn.disabled = (legacy_exit as Button).disabled

func _update_drink_fx(delta: float) -> void:
	if not is_instance_valid(_drink_fx_rect) or _drink_fx_mat == null:
		return
	var mugs := SaveData.get_oyster_intoxication() if is_instance_valid(SaveData) else 0
	var buff_id := SaveData.get_oyster_active_buff() if is_instance_valid(SaveData) else ""
	var target_intensity := 0.0
	if mugs == 1:
		target_intensity = 0.16
	elif mugs == 2:
		target_intensity = 0.31
	elif mugs >= 3:
		target_intensity = 0.49
	_cur_intensity = move_toward(_cur_intensity, target_intensity, delta * 0.9)
	_drink_fx_rect.visible = _cur_intensity > 0.01
	if not _drink_fx_rect.visible:
		if not _fx_particles.is_empty():
			_fx_particles.clear()
			queue_redraw()
		return
	_fx_time += delta
	var vis := OysterLoreData.get_drink_visual(buff_id)
	var tint: Color = vis.get("tint", VietnamTheme.COL_GOLD)
	_drink_fx_mat.set_shader_parameter("time_sec", _fx_time)
	_drink_fx_mat.set_shader_parameter("intensity", _cur_intensity)
	_drink_fx_mat.set_shader_parameter("sway_amp", float(vis.get("sway", 0.4)))
	_drink_fx_mat.set_shader_parameter("double_vision", float(vis.get("double_vision", 0.3)))
	_drink_fx_mat.set_shader_parameter("chroma", float(vis.get("chroma", 0.25)))
	_drink_fx_mat.set_shader_parameter("tint_color", Vector3(tint.r, tint.g, tint.b))
	_drink_fx_mat.set_shader_parameter("tint_strength", 0.24)
	_drink_fx_mat.set_shader_parameter("vignette", float(vis.get("vignette", 0.4)))

	if _fx_particles.size() < 18 and randf() < delta * (4.0 + _cur_intensity * 8.0):
		_fx_particles.append({
			"pos": Vector2(randf() * maxf(1.0, size.x), maxf(1.0, size.y) * randf_range(0.65, 1.0)),
			"vel": Vector2(randf_range(-14.0, 14.0), -randf_range(18.0, 46.0)),
			"r": randf_range(2.0, 5.5),
			"life": randf_range(1.2, 2.6),
			"color": tint
		})
	for i in range(_fx_particles.size() - 1, -1, -1):
		var p: Dictionary = _fx_particles[i]
		p["pos"] = (p["pos"] as Vector2) + (p["vel"] as Vector2) * delta
		p["life"] = float(p["life"]) - delta
		if float(p["life"]) <= 0.0:
			_fx_particles.remove_at(i)
	queue_redraw()

func _draw() -> void:
	for p in _fx_particles:
		var c: Color = p["color"]
		c.a = clampf(float(p["life"]) * 0.22 * _cur_intensity, 0.0, 0.28)
		draw_circle(p["pos"], float(p["r"]), c)

func _build_ui() -> void:
	# Верхний баннер-приглашение в стиле VietnamTheme
	_invite_banner = PanelContainer.new()
	_invite_banner.anchor_left = 0.28
	_invite_banner.anchor_right = 0.72
	_invite_banner.anchor_top = 0.03
	_invite_banner.anchor_bottom = 0.03
	_invite_banner.offset_bottom = 104
	_invite_banner.visible = false
	_invite_banner.mouse_filter = Control.MOUSE_FILTER_STOP
	_invite_banner.add_theme_stylebox_override("panel", VietnamTheme.flat_style(Color("#18231cf5"), VietnamTheme.COL_GOLD, 2, 2, 14, 10))
	add_child(_invite_banner)

	var ivb := VBoxContainer.new()
	ivb.add_theme_constant_override("separation", 6)
	_invite_banner.add_child(ivb)

	_invite_title_lbl = Label.new()
	_invite_title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	VietnamTheme.apply_label(_invite_title_lbl, true)
	_invite_title_lbl.add_theme_font_size_override("font_size", 16)
	ivb.add_child(_invite_title_lbl)

	_invite_sub_lbl = Label.new()
	_invite_sub_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	VietnamTheme.apply_label(_invite_sub_lbl, false)
	_invite_sub_lbl.add_theme_font_size_override("font_size", 12)
	ivb.add_child(_invite_sub_lbl)

	_invite_bar = ProgressBar.new()
	_invite_bar.show_percentage = false
	_invite_bar.custom_minimum_size = Vector2(0, 6)
	_invite_bar.add_theme_stylebox_override("background", VietnamTheme.flat_style(Color("#12170e"), Color("#8c9168"), 1, 1, 0, 0))
	_invite_bar.add_theme_stylebox_override("fill", VietnamTheme.flat_style(VietnamTheme.COL_GOLD, VietnamTheme.COL_GOLD, 0, 1, 0, 0))
	ivb.add_child(_invite_bar)

	var ihb := HBoxContainer.new()
	ihb.alignment = BoxContainer.ALIGNMENT_CENTER
	ihb.add_theme_constant_override("separation", 12)
	ivb.add_child(ihb)

	var acc := Button.new()
	_invite_accept=acc
	acc.text = "ПРИНЯТЬ"
	acc.custom_minimum_size = Vector2(128, 30)
	VietnamTheme.apply_button(acc, 13)
	acc.pressed.connect(func():
		clear_offer()
		invite_accepted.emit()
	)
	ihb.add_child(acc)

	var dec := Button.new()
	_invite_cancel=dec
	dec.text = "ОТКАЗАТЬСЯ"
	dec.custom_minimum_size = Vector2(128, 30)
	VietnamTheme.apply_button(dec, 13)
	dec.pressed.connect(func():
		var cancelling:=_offer_waiting
		clear_offer()
		if cancelling:waiting_cancelled.emit()
		else:invite_declined.emit()
	)
	ihb.add_child(dec)

	# Левая полевая карточка «Голубой устрицы» в стиле VietnamTheme
	_panel = PanelContainer.new()
	_panel.position = Vector2(12, 118)
	_panel.custom_minimum_size = Vector2(216, 0)
	_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	_panel.add_theme_stylebox_override("panel", VietnamTheme.flat_style(Color("#18231cd9"), Color("#8c9168"), 1, 2, 8, 6))
	add_child(_panel)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 4)
	_panel.add_child(vb)

	var hdr := Label.new()
	_context_header=hdr
	hdr.text = "ГОЛУБАЯ УСТРИЦА"
	VietnamTheme.apply_label(hdr, true)
	hdr.add_theme_font_size_override("font_size", 15)
	vb.add_child(hdr)

	_seat_status_lbl = Label.new()
	_seat_status_lbl.text = "СВОБОДНЫЕ МЕСТА: 4 / 4"
	VietnamTheme.apply_label(_seat_status_lbl, false)
	_seat_status_lbl.add_theme_font_size_override("font_size", 12)
	vb.add_child(_seat_status_lbl)
	_watch_btn=Button.new()
	_watch_btn.text="НАБЛЮДАТЬ [E]"
	VietnamTheme.apply_button(_watch_btn,13)
	_watch_btn.custom_minimum_size=Vector2(0,30)
	_watch_btn.hide()
	_watch_btn.pressed.connect(func():spectate_requested.emit())
	vb.add_child(_watch_btn)

	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 4)
	vb.add_child(tabs)
	tabs.hide()

	_tab_table_btn = _make_tab_btn("СТОЛ", "table")
	_tab_npc_btn = _make_tab_btn("NPC", "npc")
	_tab_drinks_btn = _make_tab_btn("НАПИТКИ", "drinks")
	tabs.add_child(_tab_table_btn)
	tabs.add_child(_tab_npc_btn)
	tabs.add_child(_tab_drinks_btn)
	_tab_music_btn=_make_tab_btn("РАДИО","music")
	tabs.add_child(_tab_music_btn)

	_content = VBoxContainer.new()
	_content.add_theme_constant_override("separation", 5)
	vb.add_child(_content)

	_buff_lbl = Label.new()
	_buff_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	VietnamTheme.apply_label(_buff_lbl, false)
	_buff_lbl.add_theme_color_override("font_color", VietnamTheme.COL_GOLD)
	_buff_lbl.add_theme_font_size_override("font_size", 11)
	vb.add_child(_buff_lbl)

	_status_lbl = Label.new()
	VietnamTheme.apply_label(_status_lbl, false)
	_status_lbl.add_theme_font_size_override("font_size", 11)
	vb.add_child(_status_lbl)

func _make_tab_btn(title: String, id: String) -> Button:
	var b := Button.new()
	b.text = title
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	VietnamTheme.apply_button(b, 12)
	b.custom_minimum_size = Vector2(0, 30)
	b.pressed.connect(func(): _switch_tab(id))
	return b

func _switch_tab(id: String) -> void:
	_tab = id
	_rebuild_content()

func _style_tab(btn: Button, active: bool) -> void:
	if not is_instance_valid(btn):
		return
	var sb := VietnamTheme.flat_style(
		Color("#54633c") if active else Color("#2f3a24"),
		VietnamTheme.COL_GOLD if active else Color("#151a10"),
		2 if active else 1,
		2, 8, 4
	)
	btn.add_theme_stylebox_override("normal", sb)
	btn.add_theme_color_override("font_color", VietnamTheme.COL_GOLD if active else VietnamTheme.COL_CREAM)

func _rebuild_content() -> void:
	if not is_instance_valid(_content):
		return
	for c in _content.get_children():
		_content.remove_child(c)
		c.queue_free()
	_sit_btn = null
	_toast_btn = null
	_exit_btn = null
	var used := SaveData.get_oyster_mugs_used() if is_instance_valid(SaveData) else 0
	var active_buff_id := SaveData.get_oyster_active_buff() if is_instance_valid(SaveData) else ""
	var buff := OysterLoreData.get_buff(active_buff_id)
	_buff_lbl.text = ("Бонус: %s" % String(buff.get("name", ""))) if not buff.is_empty() else "Бонус отдыха: не активен"
	_status_lbl.text = ""
	_status_lbl.hide()
	_buff_lbl.hide()
	_seat_status_lbl.hide()
	_context_header.text={"table":"СТОЛ","seat":"СВОБОДНОЕ МЕСТО","counter":"СТОЙКА","npc":"СОБЕСЕДНИКИ","social":"СОБЕСЕДНИК","music":"МУЗЫКАЛЬНЫЙ АВТОМАТ","exit":"ВЫХОД","watch":"СТОЛ ЗАНЯТ","drinks":"НАПИТКИ"}.get(_tab,"ГОЛУБАЯ УСТРИЦА")
	_panel.set_deferred("size",Vector2(216,0))

	_style_tab(_tab_table_btn, _tab == "table")
	_style_tab(_tab_npc_btn, _tab == "npc")
	_style_tab(_tab_drinks_btn, _tab == "drinks")
	_style_tab(_tab_music_btn, _tab == "music")

	if _tab=="seat":
		_sit_btn=_add_action_btn("СЕСТЬ [E]","sit")
		if not _near_story_npc.is_empty():
			_add_action_btn("ПОГОВОРИТЬ · "+str(OysterLoreData.get_npc(_near_story_npc).name).to_upper(),"talk_near")
	elif _tab=="exit":
		_exit_btn=_add_action_btn("ВЫЙТИ [E]","exit")
	elif _tab=="watch":
		pass
	elif _tab=="counter":
		_add_action_btn("ПОГОВОРИТЬ [E]","talk_counter")
		_add_action_btn("НАПИТКИ","open_drinks")
		_add_action_btn("СОБЕСЕДНИКИ","npc")
	elif _tab=="social" and not _near_story_npc.is_empty():
		var npc:=OysterLoreData.get_npc(_near_story_npc)
		var title:=("• " if SaveData.get_oyster_available_chapter(_near_story_npc)>=0 else "")+str(npc.name).to_upper()
		_add_action_btn(title+" [E]","talk_near")
		_add_action_btn("ПРЕДЛОЖИТЬ ВЫПИТЬ","drink_near")
	elif _tab == "table":
		_sit_btn = _add_action_btn("ВСТАТЬ [E]", "sit")
		_add_action_btn("ИГРЫ И НАПИТКИ", "seat_picker")
		_toast_btn=_add_action_btn("ПИВО ДЛЯ ВСЕХ","group_beer")
		_add_action_btn("ВЫПИТЬ ОДНОМУ","solo_beer")
		_add_action_btn("ПОГОВОРИТЬ СО СЧЁТЧИКОМ","talk_counter")
	elif _tab == "npc":
		_add_action_btn("← НАЗАД","back_counter")
		for npc in OysterLoreData.NPCS:
			var nid := String(npc.get("id", ""))
			var row := HBoxContainer.new()
			row.add_theme_constant_override("separation", 5)
			_content.add_child(row)
			var talk := Button.new()
			talk.text = ("• " if is_instance_valid(SaveData) and SaveData.get_oyster_available_chapter(nid)>=0 else "")+String(npc.get("name", ""))
			talk.tooltip_text="Новая глава" if is_instance_valid(SaveData) and SaveData.get_oyster_available_chapter(nid)>=0 else "Повторный разговор"
			talk.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			VietnamTheme.apply_button(talk, 13)
			talk.custom_minimum_size = Vector2(0, 32)
			talk.pressed.connect(func(): open_npc_talk(nid))
			row.add_child(talk)
			var mug := Button.new()
			mug.text = "ВЫПИТЬ"
			VietnamTheme.apply_button(mug, 12)
			mug.custom_minimum_size = Vector2(76, 32)
			mug.pressed.connect(func(): open_npc_drinks(nid))
			row.add_child(mug)
	elif _tab=="music":
		_build_music_menu()
		if not _near_story_npc.is_empty():
			_add_action_btn("ПОГОВОРИТЬ · "+str(OysterLoreData.get_npc(_near_story_npc).name).to_upper(),"talk_near")
	else:
		var lbl := Label.new()
		lbl.text = "Меню бара"
		VietnamTheme.apply_label(lbl, false)
		lbl.add_theme_font_size_override("font_size", 13)
		_content.add_child(lbl)
		_add_action_btn("ВЫБРАТЬ НАПИТОК", "open_drinks")
		_toast_btn=_add_action_btn("ЗАКАЗАТЬ НА ВСЕХ · ТОСТ","group_beer")
		_toast_btn.disabled=not _was_seated

func _add_action_btn(title: String, id: String) -> Button:
	var b := Button.new()
	b.text = title
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	VietnamTheme.apply_button(b, 12)
	b.custom_minimum_size = Vector2(0, 26)
	b.pressed.connect(func():
		if id=="talk_counter":open_npc_talk("counter")
		elif id=="drink_near":
			if not _near_story_npc.is_empty():open_npc_drinks(_near_story_npc)
		elif id=="talk_near":
			if is_instance_valid(_lobby):
				var near:String=_lobby._bar_room.near_story_npc(_lobby._get_local_player())
				if not near.is_empty():open_npc_talk(near)
		elif id=="seat_picker":open_seat_picker()
		elif id in ["group_beer","solo_beer"]:_open_seated_drinks(id)
		elif id=="npc":_switch_tab("npc")
		elif id=="back_counter":_switch_tab("counter")
		elif id == "open_drinks":
			open_npc_drinks("counter")
		else:
			action_requested.emit(id)
	)
	_content.add_child(b)
	return b

const RadioCatalog=preload("res://effects/field_music_catalog.gd")
func set_music_status(id:String)->void:
	_playing_id=id
	if is_instance_valid(_music_label):_music_label.text="ИГРАЕТ: "+RadioCatalog.title(id)

func _build_music_menu()->void:
	_music_label=Label.new()
	_music_label.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	VietnamTheme.apply_label(_music_label,false)
	_content.add_child(_music_label)
	set_music_status(_playing_id)
	var tracks:=RadioCatalog.ids()
	var choices:=OptionButton.new()
	choices.fit_to_longest_item=false
	choices.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	choices.custom_minimum_size=Vector2(200,30)
	VietnamTheme.apply_button(choices,12)
	_content.add_child(choices)
	for id in tracks:choices.add_item(RadioCatalog.title(str(id)))
	if tracks.has(_playing_id):choices.select(tracks.find(_playing_id))
	var play_button:=Button.new()
	play_button.text="ПОСТАВИТЬ ПЛАСТИНКУ"
	VietnamTheme.apply_button(play_button,13)
	_content.add_child(play_button)
	play_button.disabled=tracks.is_empty()
	play_button.pressed.connect(func():
		if choices.selected>=0 and choices.selected<tracks.size():music_selected.emit(str(tracks[choices.selected])))
	var next_button:=Button.new()
	next_button.text="СЛЕДУЮЩАЯ"
	VietnamTheme.apply_button(next_button,13)
	next_button.disabled=tracks.is_empty()
	next_button.pressed.connect(func():music_next.emit())
	_content.add_child(next_button)
	var stop_button:=Button.new()
	stop_button.text="ВЫКЛЮЧИТЬ"
	VietnamTheme.apply_button(stop_button,13)
	stop_button.pressed.connect(func():music_stopped.emit())
	_content.add_child(stop_button)
	if tracks.is_empty():
		var hint:=Label.new()
		hint.text="Нет записей. Добавь OGG, MP3 или WAV в Документы / Black Lotus / Music."
		hint.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
		VietnamTheme.apply_label(hint,false)
		_content.add_child(hint)


func show_toast_notice(text:String)->void:
	if is_instance_valid(_status_lbl):
		_status_lbl.text=text
		_status_lbl.show()


func open_music()->void:
	if not is_instance_valid(_lobby):return
	var p=_lobby._get_local_player()
	if is_instance_valid(p) and _lobby._bar_room.near_jukebox(p):_switch_tab("music")

func is_tavern_open()->bool:
	return is_instance_valid(_tavern) and _tavern.visible
