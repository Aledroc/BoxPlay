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
@onready var fps_option_button: OptionButton = $Card/Margin/VBox/VideoSection/VBox/FpsRow/FpsOptionButton
@onready var vsync_toggle: CheckButton = $Card/Margin/VBox/VideoSection/VBox/VsyncRow/VsyncToggle
@onready var reset_button: Button = $Card/Margin/VBox/ButtonsRow/ResetButton
@onready var back_button: Button = $Card/Margin/VBox/ButtonsRow/BackButton

var _syncing_ui: bool = false
var _last_test_click_msec: int = 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_populate_fps_options()
	_connect_signals()
	set_overlay_mode(is_overlay)
	_apply_vietnam_theme()
	_sync_ui_from_settings()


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
		get_tree().change_scene_to_file("res://world/lobby_world.tscn")


func _input(event: InputEvent) -> void:
	if not visible:
		return
	if event.is_action_pressed("ui_cancel") or (event is InputEventKey and event.pressed and not event.echo and (event.keycode == KEY_ESCAPE or event.physical_keycode == KEY_ESCAPE)):
		get_viewport().set_input_as_handled()
		_on_back_pressed()
