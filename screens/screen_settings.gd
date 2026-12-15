class_name ScreenSettings
extends Control

signal closed

@export var is_overlay: bool = false

const TEX_MENU_FRAME: Texture2D = preload("res://assets/lobby/vietnam_menu_frame.png")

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
@onready var fps_option_button: OptionButton = $Card/Margin/VBox/VideoSection/VBox/FpsRow/FpsOptionButton
@onready var vsync_toggle: CheckButton = $Card/Margin/VBox/VideoSection/VBox/VsyncRow/VsyncToggle
@onready var reset_button: Button = $Card/Margin/VBox/ButtonsRow/ResetButton
@onready var back_button: Button = $Card/Margin/VBox/ButtonsRow/BackButton

var _syncing_ui: bool = false
var _last_test_click_msec: int = 0
var _menu_frame_rect: TextureRect = null


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_populate_fps_options()
	_connect_signals()
	set_overlay_mode(is_overlay)
	_apply_vietnam_theme()
	_sync_ui_from_settings()


func _make_vietnam_style(bg: Color, border: Color, border_w: int = 2, radius: int = 4, pad_h: int = 12, pad_v: int = 8) -> StyleBoxFlat:
	var st := StyleBoxFlat.new()
	st.bg_color = bg
	st.border_color = border
	st.set_border_width_all(border_w)
	st.set_corner_radius_all(radius)
	st.content_margin_left = pad_h
	st.content_margin_right = pad_h
	st.content_margin_top = pad_v
	st.content_margin_bottom = pad_v
	return st


func _apply_vietnam_theme() -> void:
	var dark_border := Color(0.07, 0.09, 0.06, 1.0)
	var khaki_border := Color(0.45, 0.39, 0.24, 0.85)
	var gold_col := Color(0.95, 0.84, 0.36, 1.0)
	var cream_col := Color(0.95, 0.92, 0.82, 1.0)
	var khaki_bg := Color(0.82, 0.72, 0.50, 1.0)
	var dark_text := Color(0.10, 0.12, 0.08, 1.0)

	if overlay_backdrop:
		overlay_backdrop.color = Color(0.05, 0.09, 0.04, 0.68)

	var card := get_node_or_null("Card") as PanelContainer
	if not card:
		return

	card.add_theme_stylebox_override("panel", _make_vietnam_style(Color(0.18, 0.23, 0.14, 0.98), dark_border, 3, 4, 0, 0))

	for sec_path in ["Margin/VBox/AudioSection", "Margin/VBox/VideoSection"]:
		var sec := card.get_node_or_null(sec_path) as PanelContainer
		if sec:
			sec.add_theme_stylebox_override("panel", _make_vietnam_style(Color(0.13, 0.17, 0.10, 0.94), khaki_border, 2, 4, 16, 12))

	_style_vietnam_labels(card, gold_col, cream_col, dark_border)

	var slider_bg := _make_vietnam_style(Color(0.09, 0.11, 0.07, 1.0), dark_border, 1, 3, 0, 4)
	var slider_fill := _make_vietnam_style(Color(0.84, 0.68, 0.24, 1.0), dark_border, 1, 3, 0, 0)
	for sl in [master_slider, music_slider, sfx_slider]:
		if sl:
			sl.add_theme_stylebox_override("slider", slider_bg)
			sl.add_theme_stylebox_override("grabber_area", slider_fill)
			sl.add_theme_stylebox_override("grabber_area_highlight", slider_fill)

	if fps_option_button:
		fps_option_button.add_theme_stylebox_override("normal", _make_vietnam_style(Color(0.24, 0.30, 0.18, 1.0), khaki_border, 2, 4, 10, 6))
		fps_option_button.add_theme_stylebox_override("hover", _make_vietnam_style(Color(0.30, 0.38, 0.22, 1.0), gold_col, 2, 4, 10, 6))
		fps_option_button.add_theme_stylebox_override("pressed", _make_vietnam_style(Color(0.18, 0.24, 0.14, 1.0), gold_col, 2, 4, 10, 6))
		fps_option_button.add_theme_color_override("font_color", cream_col)
		fps_option_button.add_theme_color_override("font_hover_color", gold_col)

	if vsync_toggle:
		vsync_toggle.add_theme_color_override("font_color", cream_col)
		vsync_toggle.add_theme_color_override("font_pressed_color", gold_col)
		vsync_toggle.add_theme_color_override("font_hover_color", gold_col)

	if reset_button:
		reset_button.add_theme_stylebox_override("normal", _make_vietnam_style(khaki_bg, dark_border, 2, 4))
		reset_button.add_theme_stylebox_override("hover", _make_vietnam_style(khaki_bg.lightened(0.10), dark_border, 2, 4))
		reset_button.add_theme_stylebox_override("pressed", _make_vietnam_style(khaki_bg.darkened(0.12), dark_border, 2, 4))
		reset_button.add_theme_color_override("font_color", dark_text)
		reset_button.add_theme_color_override("font_hover_color", dark_text)

	if back_button:
		var green_bg := Color(0.28, 0.46, 0.20, 1.0)
		back_button.add_theme_stylebox_override("normal", _make_vietnam_style(green_bg, dark_border, 2, 4))
		back_button.add_theme_stylebox_override("hover", _make_vietnam_style(green_bg.lightened(0.10), dark_border, 2, 4))
		back_button.add_theme_stylebox_override("pressed", _make_vietnam_style(green_bg.darkened(0.12), dark_border, 2, 4))
		back_button.add_theme_color_override("font_color", Color.WHITE)
		back_button.add_theme_color_override("font_hover_color", Color.WHITE)

	if TEX_MENU_FRAME and not is_instance_valid(_menu_frame_rect):
		_menu_frame_rect = TextureRect.new()
		_menu_frame_rect.name = "VietnamMenuFrame"
		_menu_frame_rect.texture = TEX_MENU_FRAME
		_menu_frame_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		_menu_frame_rect.stretch_mode = TextureRect.STRETCH_SCALE
		_menu_frame_rect.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		_menu_frame_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_menu_frame_rect.z_index = 2
		_menu_frame_rect.anchor_left = card.anchor_left
		_menu_frame_rect.anchor_right = card.anchor_right
		_menu_frame_rect.anchor_top = card.anchor_top
		_menu_frame_rect.anchor_bottom = card.anchor_bottom
		add_child(_menu_frame_rect)
		move_child(_menu_frame_rect, card.get_index() + 1)
		card.resized.connect(_sync_menu_frame_rect.bind(card))
		call_deferred("_sync_menu_frame_rect", card)


func _sync_menu_frame_rect(card: Control) -> void:
	if not is_instance_valid(card) or not is_instance_valid(_menu_frame_rect):
		return
	var outset := 16.0
	_menu_frame_rect.offset_left = card.offset_left - outset
	_menu_frame_rect.offset_top = card.offset_top - outset
	_menu_frame_rect.offset_right = card.offset_right + outset
	_menu_frame_rect.offset_bottom = card.offset_bottom + outset


func _style_vietnam_labels(node: Node, gold_col: Color, cream_col: Color, outline_col: Color) -> void:
	if node is Label:
		var lbl := node as Label
		var is_header := (lbl.name == "TitleLabel" or lbl.name == "SectionTitle")
		lbl.add_theme_color_override("font_color", gold_col if is_header else cream_col)
		lbl.add_theme_color_override("font_outline_color", outline_col)
		lbl.add_theme_constant_override("outline_size", 4 if is_header else 2)
	for child in node.get_children():
		_style_vietnam_labels(child, gold_col, cream_col, outline_col)


func set_overlay_mode(overlay: bool) -> void:
	is_overlay = overlay
	if background:
		background.visible = not is_overlay
	if overlay_backdrop:
		overlay_backdrop.visible = is_overlay
	if back_button:
		back_button.text = "CLOSE" if is_overlay else "BACK"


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
		master_slider.drag_ended.connect(_on_audio_drag_ended)
	if music_slider:
		music_slider.value_changed.connect(_on_music_changed)
		music_slider.drag_ended.connect(_on_audio_drag_ended)
	if sfx_slider:
		sfx_slider.value_changed.connect(_on_sfx_changed)
		sfx_slider.drag_ended.connect(_on_audio_drag_ended)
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
	var fps_v := 60
	var vsync_v := true

	if has_node("/root/Settings"):
		var s := get_node("/root/Settings")
		master_v = s.master_volume
		music_v = s.music_volume
		sfx_v = s.sfx_volume
		fps_v = s.fps_limit
		vsync_v = s.vsync_enabled

	if master_slider:
		master_slider.value = master_v
	if music_slider:
		music_slider.value = music_v
	if sfx_slider:
		sfx_slider.value = sfx_v

	_update_volume_label(master_value_label, master_v)
	_update_volume_label(music_value_label, music_v)
	_update_volume_label(sfx_value_label, sfx_v)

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

	_syncing_ui = false


func _update_volume_label(lbl: Label, linear_val: float) -> void:
	if not lbl:
		return
	var pct := int(round(linear_val * 100.0))
	if linear_val <= 0.001:
		lbl.text = "0% (MUTE)"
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


func _on_audio_drag_ended(value_changed: bool) -> void:
	if _syncing_ui:
		return
	if value_changed and has_node("/root/Settings"):
		get_node("/root/Settings").save_settings()
	_play_test_click(true)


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
		s.reset_to_defaults()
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
		get_tree().change_scene_to_file("res://screens/screen_main.tscn")


func _input(event: InputEvent) -> void:
	if not visible:
		return
	if event.is_action_pressed("ui_cancel") or (event is InputEventKey and event.pressed and not event.echo and (event.keycode == KEY_ESCAPE or event.physical_keycode == KEY_ESCAPE)):
		get_viewport().set_input_as_handled()
		_on_back_pressed()
