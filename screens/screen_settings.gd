class_name ScreenSettings
extends Control

signal closed

@export var is_overlay: bool = false

const FPS_OPTIONS: Array[Dictionary] = [
	{"label": "30  FPS", "value": 30},
	{"label": "60  FPS", "value": 60},
	{"label": "120  FPS", "value": 120},
	{"label": "144  FPS", "value": 144},
	{"label": "MONITOR  REFRESH", "value": -1},
	{"label": "UNLIMITED", "value": 0},
]

@onready var background: TextureRect = $Background
@onready var overlay_backdrop: ColorRect = $OverlayBackdrop
@onready var master_slider: HSlider = $Card/Margin/VBox/AudioSection/VBox/MasterRow/MasterSlider
@onready var master_value_label: Label = $Card/Margin/VBox/AudioSection/VBox/MasterRow/MasterValueLabel
@onready var music_slider: HSlider = $Card/Margin/VBox/AudioSection/VBox/MusicRow/MusicSlider
@onready var music_value_label: Label = $Card/Margin/VBox/AudioSection/VBox/MusicRow/MusicValueLabel
@onready var sfx_slider: HSlider = $Card/Margin/VBox/AudioSection/VBox/SfxRow/SfxSlider
@onready var sfx_value_label: Label = $Card/Margin/VBox/AudioSection/VBox/SfxRow/SfxValueLabel
@onready var voice_slider: HSlider = $Card/Margin/VBox/AudioSection/VBox/VoiceRow/VoiceSlider
@onready var voice_value_label: Label = $Card/Margin/VBox/AudioSection/VBox/VoiceRow/VoiceValueLabel
@onready var fps_option_button: OptionButton = $Card/Margin/VBox/VideoSection/VBox/FpsRow/FpsOptionButton
@onready var vsync_toggle: CheckButton = $Card/Margin/VBox/VideoSection/VBox/VsyncRow/VsyncToggle
@onready var reset_button: Button = $Card/Margin/VBox/ButtonsRow/ResetButton
@onready var back_button: Button = $Card/Margin/VBox/ButtonsRow/BackButton

var _syncing_ui: bool = false
var _last_test_click_msec: int = 0
const CONTROL_PROFILE=preload("res://scripts/util/ControlProfile.gd")
const PROFILE_STORAGE=preload("res://scripts/util/PlayerProfileStorage.gd")
var _controls_page:VBoxContainer
var _control_rows:Dictionary={}
var _control_scroll:ScrollContainer
var _controls_tab:Button
var _av_tab:Button
var _controls_reset_button:Button
var _control_status:Label
var _conflict_row:HBoxContainer
var _swap_button:Button
var _capture_action:=""
var _pending_conflict:Dictionary={}
var _page:="av"



func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_populate_fps_options()
	_connect_signals()
	set_overlay_mode(is_overlay)
	_apply_vietnam_theme()
	_build_shared_control_page()
	_build_mixer()
	_sync_ui_from_settings()
	_show_page("av")


func _apply_vietnam_theme() -> void:
	VietnamTheme.set_background(self)
	var shade := get_node_or_null("VietnamShade") as ColorRect
	if shade:
		shade.visible = not is_overlay
	if overlay_backdrop:
		VietnamTheme.apply_backdrop(overlay_backdrop)

	var card := get_node_or_null("Card") as PanelContainer
	if not card:
		return

	VietnamTheme.apply_tree(card)
	VietnamTheme.apply_panel(card, 80.0, 12.0)
	VietnamTheme.add_frame(self, card, 18.0)
	for sec_path in ["Margin/VBox/AudioSection", "Margin/VBox/VideoSection"]:
		var sec := card.get_node_or_null(sec_path) as PanelContainer
		if sec:
			VietnamTheme.apply_panel(sec, 46.0, 14.0)


func set_overlay_mode(overlay: bool) -> void:
	is_overlay = overlay
	if background:
		background.visible = not is_overlay
	var shade := get_node_or_null("VietnamShade") as ColorRect
	if shade:
		shade.visible = not is_overlay
	if overlay_backdrop:
		overlay_backdrop.visible = is_overlay
	if back_button:
		back_button.text = "ЗАКРЫТЬ" if is_overlay else "НАЗАД"


func _build_shared_control_page()->void:
	var root:VBoxContainer=$Card/Margin/VBox
	root.add_theme_constant_override("separation",8)
	$Card/Margin/VBox/TitleLabel.text="НАСТРОЙКИ"
	$Card/Margin/VBox/AudioSection/VBox/SectionTitle.text="ЗВУК"
	$Card/Margin/VBox/AudioSection/VBox/MasterRow/Label.text="Общая громкость"
	$Card/Margin/VBox/AudioSection/VBox/MusicRow/Label.text="Музыка"
	$Card/Margin/VBox/AudioSection/VBox/SfxRow/Label.text="Эффекты"
	$Card/Margin/VBox/VideoSection/VBox/SectionTitle.text="ЭКРАН И ПРОИЗВОДИТЕЛЬНОСТЬ"
	reset_button.text="ПО УМОЛЧАНИЮ"
	back_button.text="ЗАКРЫТЬ" if is_overlay else "НАЗАД"
	var tabs:=HBoxContainer.new();tabs.name="SettingsTabs"
	tabs.add_theme_constant_override("separation",22)
	root.add_child(tabs);root.move_child(tabs,1)
	_av_tab=_settings_tab(tabs,"Звук и видео","av")
	_controls_tab=_settings_tab(tabs,"Управление","controls")
	var profile_label:=Label.new();profile_label.name="ProfileLocation"
	profile_label.text=PROFILE_STORAGE.get_status()
	profile_label.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	profile_label.add_theme_font_override("font",VietnamTheme.FONT_REGULAR)
	profile_label.add_theme_font_size_override("font_size",12)
	profile_label.add_theme_color_override("font_color",Color("#d0bd87") if PROFILE_STORAGE.is_fallback() else Color("#a6a88a"))
	root.add_child(profile_label);root.move_child(profile_label,$Card/Margin/VBox/ButtonsRow.get_index())

	_controls_page=VBoxContainer.new();_controls_page.name="ControlBindingsPage"
	_controls_page.size_flags_vertical=Control.SIZE_EXPAND_FILL
	_controls_page.add_theme_constant_override("separation",5)
	root.add_child(_controls_page);root.move_child(_controls_page,$Card/Margin/VBox/Spacer.get_index())
	var help:=Label.new();help.name="BindingHelp"
	help.text="Выберите клавишу справа. Esc отменяет ввод; Backspace очищает необязательную."
	help.add_theme_font_override("font",VietnamTheme.FONT_REGULAR)
	help.add_theme_font_size_override("font_size",12)
	help.add_theme_color_override("font_color",Color("#b9b797"));help.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	_controls_page.add_child(help)
	_control_scroll=ScrollContainer.new();_control_scroll.name="BindingScroll"
	_control_scroll.size_flags_vertical=Control.SIZE_EXPAND_FILL
	_control_scroll.custom_minimum_size.y=210.
	_control_scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	_controls_page.add_child(_control_scroll)
	var bar:=_control_scroll.get_v_scroll_bar()
	bar.add_theme_stylebox_override("scroll",VietnamTheme.flat_style(Color("#20291d"),Color.TRANSPARENT,0,0,3,0))
	bar.add_theme_stylebox_override("grabber",VietnamTheme.flat_style(Color("#94996b"),Color.TRANSPARENT,0,1,3,0))
	bar.add_theme_stylebox_override("grabber_highlight",VietnamTheme.flat_style(Color("#c0aa71"),Color.TRANSPARENT,0,1,3,0))
	var list:=VBoxContainer.new();list.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation",3);_control_scroll.add_child(list)
	var group:=""
	for spec in CONTROL_PROFILE.SPECS:
		if str(spec.group)!=group:
			group=str(spec.group);_group_label(list,group)
		var id:=str(spec.id)
		var row:=_binding_row(list,str(spec.label),str(spec.get("note","")))
		var b:=Button.new();b.name="Key_"+id
		b.custom_minimum_size=Vector2(145,30)
		b.focus_mode=Control.FOCUS_ALL
		VietnamTheme.apply_button(b,14)
		b.pressed.connect(_begin_binding.bind(id))
		row.add_child(b);_control_rows[id]=b
	_group_label(list,"КОНТЕКСТНЫЕ СОЧЕТАНИЯ · ЗАКРЕПЛЕНЫ")
	for entry in CONTROL_PROFILE.FIXED:
		var row:=_binding_row(list,str(entry[0]),"")
		var value:=Label.new();value.text=str(entry[1]);value.custom_minimum_size.x=145
		value.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
		value.add_theme_font_override("font",VietnamTheme.FONT_BOLD)
		value.add_theme_font_size_override("font_size",13)
		value.add_theme_color_override("font_color",Color("#b7b28c"));row.add_child(value)
	_control_status=Label.new();_control_status.name="BindingStatus"
	_control_status.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	_control_status.add_theme_font_override("font",VietnamTheme.FONT_REGULAR)
	_control_status.add_theme_color_override("font_color",VietnamTheme.COL_GOLD)
	_control_status.add_theme_font_size_override("font_size",13)
	_control_status.custom_minimum_size.y=20.;_controls_page.add_child(_control_status)
	_conflict_row=HBoxContainer.new();_conflict_row.name="BindingConflictActions";_conflict_row.add_theme_constant_override("separation",6)
	_controls_page.add_child(_conflict_row)
	_swap_button=Button.new();_swap_button.name="SwapKeys";_swap_button.text="ПОМЕНЯТЬ МЕСТАМИ"
	VietnamTheme.apply_button(_swap_button,13);_swap_button.pressed.connect(_confirm_swap);_conflict_row.add_child(_swap_button)
	var cancel:=Button.new();cancel.name="CancelBinding";cancel.text="ОТМЕНА"
	VietnamTheme.apply_button(cancel,13);cancel.pressed.connect(_cancel_binding);_conflict_row.add_child(cancel)
	_conflict_row.hide()
	_controls_reset_button=Button.new();_controls_reset_button.name="ResetControlsButton";_controls_reset_button.text="ПО УМОЛЧАНИЮ · КЛАВИШИ"
	_controls_reset_button.custom_minimum_size=Vector2(220,40)
	VietnamTheme.apply_button(_controls_reset_button,14)
	_controls_reset_button.pressed.connect(_on_controls_reset)
	$Card/Margin/VBox/ButtonsRow.add_child(_controls_reset_button)
	$Card/Margin/VBox/ButtonsRow.move_child(_controls_reset_button,0)
	var im:=get_node_or_null("/root/InputManager")
	if is_instance_valid(im):im.input_remapped.connect(_refresh_control_rows)
	_refresh_control_rows()

func _settings_tab(parent:HBoxContainer,label:String,page:String)->Button:
	var b:=Button.new();b.text=label;b.focus_mode=Control.FOCUS_ALL
	b.custom_minimum_size.y=30.;b.add_theme_font_override("font",VietnamTheme.FONT_BOLD)
	b.add_theme_font_size_override("font_size",15)
	b.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
	for state in ["normal","hover","pressed","focus","disabled","hover_pressed"]:b.add_theme_stylebox_override(state,StyleBoxEmpty.new())
	b.add_theme_color_override("font_hover_color",VietnamTheme.COL_CREAM)
	var rule:=ColorRect.new();rule.name="ActiveRule";rule.color=VietnamTheme.COL_GOLD
	rule.mouse_filter=Control.MOUSE_FILTER_IGNORE
	rule.set_anchors_preset(Control.PRESET_BOTTOM_WIDE);rule.offset_top=-2.;rule.offset_bottom=0.
	b.add_child(rule);parent.add_child(b);b.pressed.connect(_show_page.bind(page));return b

func _group_label(parent:VBoxContainer,title:String)->void:
	var lbl:=Label.new();lbl.text=title
	lbl.add_theme_font_override("font",VietnamTheme.FONT_BOLD)
	lbl.add_theme_font_size_override("font_size",12)
	lbl.add_theme_color_override("font_color",VietnamTheme.COL_GOLD)
	lbl.custom_minimum_size.y=23.;parent.add_child(lbl)

func _binding_row(parent:VBoxContainer,title:String,note:String)->HBoxContainer:
	var row:=HBoxContainer.new();row.add_theme_constant_override("separation",12)
	parent.add_child(row)
	var text_col:=VBoxContainer.new();text_col.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	text_col.add_theme_constant_override("separation",0);row.add_child(text_col)
	var label:=Label.new();label.text=title
	label.add_theme_font_override("font",VietnamTheme.FONT_REGULAR)
	label.add_theme_font_size_override("font_size",14)
	label.add_theme_color_override("font_color",VietnamTheme.COL_CREAM)
	text_col.add_child(label)
	if not note.is_empty():
		var sub:=Label.new();sub.text=note
		sub.add_theme_font_override("font",VietnamTheme.FONT_REGULAR);sub.add_theme_font_size_override("font_size",11)
		sub.add_theme_color_override("font_color",Color("#a6a88a"));text_col.add_child(sub)
	return row

func _show_page(page:String)->void:
	_cancel_binding();_page=page
	var controls:=page=="controls"
	$Card/Margin/VBox/AudioSection.visible=not controls
	$Card/Margin/VBox/VideoSection.visible=not controls
	$Card/Margin/VBox/Spacer.visible=not controls
	_controls_page.visible=controls
	reset_button.visible=not controls
	_controls_reset_button.visible=controls
	for b:Button in [_av_tab,_controls_tab]:
		var active:bool=(b==_controls_tab)==controls
		b.add_theme_color_override("font_color",VietnamTheme.COL_GOLD if active else VietnamTheme.COL_CREAM)
		b.get_node("ActiveRule").visible=active
	if controls:_refresh_control_rows()

func _refresh_control_rows()->void:
	var im:=get_node_or_null("/root/InputManager")
	if not is_instance_valid(im):return
	for id in _control_rows:
		var b:Button=_control_rows[id]
		b.text="Нажмите клавишу…" if str(id)==_capture_action else im.get_control_key_label(str(id))

func _begin_binding(id:String)->void:
	if _page!="controls":return
	_cancel_binding();_capture_action=id
	_control_status.text="Нажмите клавишу для выбранного действия."
	_refresh_control_rows()

func _cancel_binding()->void:
	_capture_action="";_pending_conflict.clear()
	if is_instance_valid(_conflict_row):_conflict_row.hide()
	if is_instance_valid(_control_status):_control_status.text=""
	_refresh_control_rows()

func _capture_key(event:InputEventKey)->void:
	if event.keycode==KEY_ESCAPE or event.physical_keycode==KEY_ESCAPE:_cancel_binding();return
	var key:=int(event.physical_keycode if event.physical_keycode!=0 else event.keycode)
	var spec:=CONTROL_PROFILE.spec(_capture_action)
	if bool(spec.get("optional",false)) and key in [KEY_BACKSPACE,KEY_DELETE]:key=KEY_NONE
	if (event.ctrl_pressed or event.alt_pressed or event.meta_pressed or event.shift_pressed) and key not in [KEY_CTRL,KEY_ALT,KEY_META,KEY_SHIFT]:
		_control_status.text="Нужна одна клавиша, без сочетания.";return
	var im:=get_node_or_null("/root/InputManager")
	if not is_instance_valid(im):return
	var id:=_capture_action
	var outcome:Dictionary=im.apply_control_binding(id,key)
	if bool(outcome.get("ok",false)):
		_cancel_binding();_control_status.text=str(outcome.message)
	elif bool(outcome.get("conflict",false)) and bool(outcome.get("can_swap",false)):
		_capture_action="";_pending_conflict={"id":id,"key":key}
		_control_status.text=str(outcome.message)+". Enter — обменять, Esc — отменить."
		_conflict_row.show();_refresh_control_rows()
	else:_control_status.text=str(outcome.get("message","Не удалось назначить клавишу."))

func _confirm_swap()->void:
	if _pending_conflict.is_empty():return
	var im:=get_node_or_null("/root/InputManager")
	if not is_instance_valid(im):return
	var outcome:Dictionary=im.apply_control_binding(str(_pending_conflict.id),int(_pending_conflict.key),true)
	_cancel_binding();_control_status.text=str(outcome.get("message","Не удалось обменять клавиши."))

func _on_controls_reset()->void:
	_cancel_binding();var im:=get_node_or_null("/root/InputManager")
	if is_instance_valid(im):
		_control_status.text="Клавиши восстановлены по умолчанию." if im.reset_personal_controls() else "Не удалось сохранить клавиши."
	_refresh_control_rows()


func _populate_fps_options() -> void:
	if not fps_option_button:
		return
	fps_option_button.clear()
	var monitor_hz := 60
	if has_node("/root/Settings"):
		monitor_hz = get_node("/root/Settings").get_monitor_refresh_rate()

	for i in range(FPS_OPTIONS.size()):
		var opt := FPS_OPTIONS[i]
		var val: int = int(opt["value"])
		var label_text: String = str(opt["label"])
		if val == -1:
			label_text = "MONITOR  (%d  Hz)" % monitor_hz
		fps_option_button.add_item(label_text, i)
		fps_option_button.set_item_metadata(i, val)


func _connect_signals() -> void:
	if master_slider:
		master_slider.value_changed.connect(_on_master_changed)

	if music_slider:
		music_slider.value_changed.connect(_on_music_changed)

	if sfx_slider:
		sfx_slider.value_changed.connect(_on_sfx_changed)
	if voice_slider:
		voice_slider.value_changed.connect(_on_voice_changed)

	if fps_option_button:
		fps_option_button.item_selected.connect(_on_fps_selected)
	if vsync_toggle:
		vsync_toggle.toggled.connect(_on_vsync_toggled)
	if reset_button:
		reset_button.pressed.connect(_on_reset_pressed)
	if back_button:
		back_button.pressed.connect(_on_back_pressed)


func _sync_ui_from_settings() -> void:
	_syncing_ui = true
	var master_v := 0.5
	var music_v := 0.7
	var sfx_v := 0.4
	var voice_v:=.90
	var fps_v := 60
	var vsync_v := true

	if has_node("/root/Settings"):
		var s := get_node("/root/Settings")
		master_v = s.master_volume
		music_v = s.music_volume
		sfx_v = s.sfx_volume
		voice_v=s.voice_volume
		fps_v = s.fps_limit
		vsync_v = s.vsync_enabled

	if master_slider:
		master_slider.value = master_v
	if music_slider:
		music_slider.value = music_v
	if sfx_slider:
		sfx_slider.value = sfx_v
	if voice_slider:voice_slider.value=voice_v

	_update_volume_label(master_value_label, master_v)
	_update_volume_label(music_value_label, music_v)
	_update_volume_label(sfx_value_label, sfx_v)
	_update_volume_label(voice_value_label,voice_v)

	if fps_option_button:
		var matched_idx := 1 # Default 60 FPS
		for i in range(fps_option_button.item_count):
			if int(fps_option_button.get_item_metadata(i)) == fps_v:
				matched_idx = i
				break
		fps_option_button.select(matched_idx)

	if vsync_toggle:
		vsync_toggle.button_pressed = vsync_v
		vsync_toggle.text = "ENABLED" if vsync_v else "DISABLED"

	for channel in _details:
		var level := float(Settings.mix_levels.get(channel, 1.))
		_details[channel].set_value_no_signal(level)
		_update_volume_label(_details[channel].get_parent().get_child(2), level)
	_syncing_ui = false


func _update_volume_label(lbl: Label, linear_val: float) -> void:
	if not lbl:
		return
	var pct := int(round(linear_val * 100.0))
	if linear_val <= 0.001:
		lbl.text = "ВЫКЛ"
	else:
		var db_val := int(round(linear_to_db(linear_val)))
		var sign_str := "+" if db_val > 0 else ""
		lbl.text = "%d%% (%s%d dB)" % [pct, sign_str, db_val]


func _play_test_click(force: bool = false) -> void:
	var now := Time.get_ticks_msec()
	if not force and (now - _last_test_click_msec) < 120:
		return
	_last_test_click_msec = now
	if has_node("/root/SoundManager"):
		get_node("/root/SoundManager").play_sound(SoundManager.SOUND_CLICK)


func _on_master_changed(val: float) -> void:
	_update_volume_label(master_value_label, val)
	if _syncing_ui:
		return
	if has_node("/root/Settings"):
		get_node("/root/Settings").master_volume = val


func _on_music_changed(val: float) -> void:
	_update_volume_label(music_value_label, val)
	if _syncing_ui:
		return
	if has_node("/root/Settings"):
		get_node("/root/Settings").music_volume = val


func _on_sfx_changed(val: float) -> void:
	_update_volume_label(sfx_value_label, val)
	if _syncing_ui:
		return
	if has_node("/root/Settings"):
		get_node("/root/Settings").sfx_volume = val

func _on_voice_changed(val:float)->void:
	_update_volume_label(voice_value_label,val)
	if not _syncing_ui and has_node("/root/Settings"):Settings.voice_volume=val


const SAMPLES := {
	"Master":"Object.Pickup.wav", "Music":"airlift/insertion.ogg",
	"SFX":"Weapon.Reload.rifle.Finish.wav", "Weapons":"Weapon.ak47.Fire.wav",
	"Creatures":"Creature.Zombie.Attack.wav", "Environment":"footsteps/gravel_1.ogg",
	"Interface":"CLICK.wav"
}
var _details := {}
var _preview := AudioStreamPlayer.new()
var _end_preview := Timer.new()
var _save_mix := Timer.new()

func _build_mixer() -> void:
	var box := $Card/Margin/VBox/AudioSection/VBox
	box.add_theme_constant_override("separation", 5)
	add_child(_preview)
	for timer in [_end_preview, _save_mix]:
		timer.one_shot = true
		add_child(timer)
	_end_preview.timeout.connect(func():
		if _preview.playing:
			var fade := create_tween()
			fade.tween_property(_preview, "volume_db", -60., .18)
			fade.tween_callback(_preview.stop)
			_preview_fade = fade
	)
	_save_mix.timeout.connect(func(): Settings.save_settings())
	var switch := Button.new()
	switch.toggle_mode = true
	switch.text = "МИКШЕР   /   НАСТРОИТЬ ЭФФЕКТЫ  ›"
	switch.add_theme_font_override("font", VietnamTheme.FONT_REGULAR)
	switch.add_theme_font_size_override("font_size", 14)
	box.get_node("SectionTitle").hide()
	box.add_child(switch)
	box.move_child(switch, 0)
	var sliders := {"Master":master_slider,"Music":music_slider,"SFX":sfx_slider,"Voice":voice_slider}
	var titles := ["Оружие и взрывы","Существа","Мир и шаги","Интерфейс"]
	for index in SoundManager.GROUPS.size():
		var channel: String = SoundManager.GROUPS[index]
		var row := sfx_slider.get_parent().duplicate(0) as HBoxContainer
		row.name = channel + "Row"
		row.get_child(0).text = titles[index]
		box.add_child(row)
		row.hide()
		var slider := row.get_child(1) as HSlider
		_details[channel] = slider
		sliders[channel] = slider
		slider.value_changed.connect(_group_changed.bind(channel, row.get_child(2)))
	for channel in sliders:
		var slider: HSlider = sliders[channel]
		slider.step = .01
		slider.custom_minimum_size.y = 25
		for style in ["slider","grabber_area","grabber_area_highlight"]:
			var bar := StyleBoxFlat.new()
			bar.bg_color = Color("#353d31") if style=="slider" else Color("#e0ba72")
			bar.content_margin_top = 4
			bar.content_margin_bottom = 4
			slider.add_theme_stylebox_override(style, bar)
		var listen := Button.new()
		listen.text = "Слушать"
		listen.add_theme_font_override("font", VietnamTheme.FONT_REGULAR)
		listen.add_theme_font_size_override("font_size", 13)
		slider.get_parent().add_child(listen)
		listen.pressed.connect(_listen.bind(channel))
		slider.drag_ended.connect(_on_audio_drag_ended.bind(channel))
		slider.value_changed.connect(_schedule_save)
	switch.toggled.connect(func(detail: bool):
		switch.text = "‹   НАЗАД   /   КАНАЛЫ ЭФФЕКТОВ" if detail else "МИКШЕР   /   НАСТРОИТЬ ЭФФЕКТЫ  ›"
		for channel in sliders:
			sliders[channel].get_parent().visible = detail == _details.has(channel)
		_preview.stop()
	)

func _schedule_save(_value: float) -> void:
	if not _syncing_ui:
		_save_mix.start(.45)

func _group_changed(value: float, channel: String, label: Label) -> void:
	_update_volume_label(label, value)
	if not _syncing_ui:
		Settings.set_mix_level(channel, value)

var _preview_fade: Tween

func _listen(channel: String) -> void:
	if _preview_fade and _preview_fade.is_valid():
		_preview_fade.kill()
	_preview.stop()
	_preview.bus = channel
	_preview.stream = preload("res://ui/lore_voice.gd").load_clip("bar_3") if channel=="Voice" else SoundManager.get_sound_stream(SAMPLES[channel])
	_preview.volume_db = 0. if channel=="Voice" else (-6. if channel=="Master" else -3.)
	_preview.play()
	_end_preview.start(3.)

func _on_audio_drag_ended(value_changed: bool, channel: String) -> void:
	if _syncing_ui:
		return
	if value_changed and has_node("/root/Settings"):
		_save_mix.stop()
		get_node("/root/Settings").save_settings()
		_listen(channel)


func _on_fps_selected(idx: int) -> void:
	if _syncing_ui or not fps_option_button:
		return
	var fps_val := int(fps_option_button.get_item_metadata(idx))
	if has_node("/root/Settings"):
		var s := get_node("/root/Settings")
		s.fps_limit = fps_val
		s.save_settings()
	_play_test_click()


func _on_vsync_toggled(pressed: bool) -> void:
	if vsync_toggle:
		vsync_toggle.text = "ENABLED" if pressed else "DISABLED"
	if _syncing_ui:
		return
	if has_node("/root/Settings"):
		var s := get_node("/root/Settings")
		s.vsync_enabled = pressed
		s.save_settings()
	_play_test_click()


func _on_reset_pressed() -> void:
	if has_node("/root/Settings"):
		var s := get_node("/root/Settings")
		s.reset_audio_video_to_defaults()
		s.save_settings()
	_sync_ui_from_settings()
	_play_test_click(true)


func _on_back_pressed() -> void:
	_play_test_click(true)
	if has_node("/root/Settings"):
		get_node("/root/Settings").save_settings()
	closed.emit()
	if is_overlay:
		queue_free()
	else:
		get_tree().change_scene_to_file("res://world/lobby_world.tscn")


func _input(event: InputEvent) -> void:
	if not visible or not is_visible_in_tree():
		return
	if _page=="controls" and (not _capture_action.is_empty() or not _pending_conflict.is_empty()) and event is InputEventKey:
		get_viewport().set_input_as_handled()
		if event.pressed and not event.echo:
			if not _pending_conflict.is_empty():
				if event.keycode==KEY_ESCAPE or event.physical_keycode==KEY_ESCAPE:_cancel_binding()
				elif event.keycode in [KEY_ENTER,KEY_KP_ENTER] or event.physical_keycode in [KEY_ENTER,KEY_KP_ENTER]:_confirm_swap()
			else:_capture_key(event)
		return
	if event.is_action_pressed("ui_cancel") or (event is InputEventKey and event.pressed and not event.echo and (event.keycode == KEY_ESCAPE or event.physical_keycode == KEY_ESCAPE)):
		get_viewport().set_input_as_handled()
		_on_back_pressed()
