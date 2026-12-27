extends Node

signal settings_updated

const PROFILE_STORAGE=preload("res://scripts/util/PlayerProfileStorage.gd")
var SAVE_PATH: String = PROFILE_STORAGE.get_profile_path()
const FPS_MONITOR: int = -1
# Must stay in sync with NetworkManager.VALID_SKINS and the lobby SKIN_OPTIONS lists
# (tests/verify_lan_loopback.gd checks that every lobby skin survives set_player_skin).
const VALID_SKINS: Array[String] = [
	"boxhead", "gijoe", "bond", "swat", "bambo",
	"chief", "gordon", "mando", "deadpool", "rambo", "robocop", "kratos", "leon", "boykisser"
]
const MAX_PLAYER_NAME_LEN: int = 16

var _is_applying: bool = false

var mix_levels := {}

func set_mix_level(channel: String, gain: float) -> void:
	if channel not in SoundManager.GROUPS:
		return
	mix_levels[channel] = clampf(gain, 0., 1.)
	SoundManager.set_level(channel, mix_levels[channel])

var master_volume: float = 0.5:
	set(val):
		master_volume = clampf(val, 0.0, 1.0)
		if not _is_applying:
			apply_audio()
			settings_updated.emit()

var music_volume: float = 0.7:
	set(val):
		music_volume = clampf(val, 0.0, 1.0)
		if not _is_applying:
			apply_audio()
			settings_updated.emit()

var sfx_volume: float = 0.4:
	set(val):
		sfx_volume = clampf(val, 0.0, 1.0)
		if not _is_applying:
			apply_audio()
			settings_updated.emit()

# Dialogue has its own bus directly under Master; legacy profiles default
# to a clearly audible level without depending on the SFX slider.
var voice_volume:float=.90:
	set(val):
		voice_volume=clampf(val,0.,1.)
		if not _is_applying:
			apply_audio()
			settings_updated.emit()

# -1 = Monitor refresh rate, 0 = Unlimited, >0 = explicit FPS cap (30, 60, 120, 144, ...)
var fps_limit: int = 0:
	set(val):
		if val < 0:
			fps_limit = FPS_MONITOR
		else:
			fps_limit = clampi(val, 0, 1000)
		if not _is_applying:
			apply_video()
			settings_updated.emit()

var vsync_enabled: bool = false:
	set(val):
		vsync_enabled = val
		if not _is_applying:
			apply_video()
			settings_updated.emit()

var player_name: String = "Player":
	set(val):
		player_name = _sanitize_player_name(val)
		if not _is_applying:
			settings_updated.emit()

var player_skin: String = "gijoe":
	set(val):
		player_skin = _sanitize_player_skin(val)
		if not _is_applying:
			settings_updated.emit()


func _ready() -> void:
	load_settings()
	apply_all()


func _sanitize_player_name(raw_name: String) -> String:
	var cleaned := raw_name.strip_edges()
	if cleaned.length() > MAX_PLAYER_NAME_LEN:
		cleaned = cleaned.substr(0, MAX_PLAYER_NAME_LEN)
	if cleaned.is_empty():
		return "Player"
	return cleaned


func _sanitize_player_skin(raw_skin: String) -> String:
	var lowered := raw_skin.strip_edges().to_lower()
	if lowered in VALID_SKINS:
		return lowered
	return "gijoe"


func get_player_name() -> String:
	return player_name


func set_player_name(value: String) -> void:
	player_name = value


func get_player_skin() -> String:
	return player_skin


func set_player_skin(value: String) -> void:
	player_skin = value


func get_monitor_refresh_rate() -> int:
	if DisplayServer.get_name() == "headless":
		return 60
	var rate := DisplayServer.screen_get_refresh_rate()
	if rate <= 0.0:
		return 60
	return maxi(30, int(round(rate)))


func get_effective_fps_limit() -> int:
	if fps_limit == FPS_MONITOR:
		return get_monitor_refresh_rate()
	return maxi(0, fps_limit)


func apply_all() -> void:
	apply_audio()
	apply_video()


func apply_audio() -> void:
	var master_idx := AudioServer.get_bus_index("Master")
	if master_idx != -1:
		var clamped_master := clampf(master_volume, 0.0, 1.0)
		AudioServer.set_bus_volume_db(master_idx, linear_to_db(maxf(clamped_master, 0.0001)))
		AudioServer.set_bus_mute(master_idx, clamped_master <= 0.0001)

	if has_node("/root/SoundManager"):
		var sm := get_node("/root/SoundManager")
		sm.sfx_volume = sfx_volume
		sm.music_volume = music_volume
		sm.set_level("Voice",voice_volume)
		for channel in sm.GROUPS:
			sm.set_level(channel, mix_levels.get(channel, 1.))


func apply_video() -> void:
	var effective_fps := get_effective_fps_limit()
	var monitor_hz := get_monitor_refresh_rate()
	if vsync_enabled and (effective_fps == 0 or effective_fps >= monitor_hz):
		Engine.max_fps = 0
	else:
		Engine.max_fps = effective_fps
	if DisplayServer.get_name() != "headless":
		var mode := DisplayServer.VSYNC_ENABLED if vsync_enabled else DisplayServer.VSYNC_DISABLED
		DisplayServer.window_set_vsync_mode(mode)


func load_settings(path: String = "") -> bool:
	if path.is_empty():path=SAVE_PATH
	var config := SafeConfigStorage.load_config(path)
	if config == null:
		apply_all()
		return false

	_is_applying = true
	for channel in SoundManager.GROUPS:
		mix_levels[channel] = clampf(float(config.get_value("audio", channel, 1.)), 0., 1.)
	master_volume = float(config.get_value("audio", "master_volume", 0.5))
	music_volume = float(config.get_value("audio", "music_volume", 0.7))
	sfx_volume = float(config.get_value("audio", "sfx_volume", 0.4))
	voice_volume = float(config.get_value("audio", "voice_volume", 0.9))
	fps_limit = int(config.get_value("display", "fps_limit", 60))
	vsync_enabled = bool(config.get_value("display", "vsync_enabled", true))
	player_name = str(config.get_value("profile", "player_name", "Player"))
	player_skin = str(config.get_value("profile", "player_skin", "gijoe"))
	_is_applying = false

	apply_all()
	settings_updated.emit()
	return true


func save_settings(path: String = "") -> bool:
	if path.is_empty():path=SAVE_PATH
	var config := SafeConfigStorage.load_config(path)
	if config == null:
		config = ConfigFile.new()

	for channel in SoundManager.GROUPS:
		config.set_value("audio", channel, mix_levels.get(channel, 1.))
	config.set_value("audio", "master_volume", master_volume)
	config.set_value("audio", "music_volume", music_volume)
	config.set_value("audio", "sfx_volume", sfx_volume)
	config.set_value("audio","voice_volume",voice_volume)
	config.set_value("display", "fps_limit", fps_limit)
	config.set_value("display", "vsync_enabled", vsync_enabled)
	config.set_value("profile", "player_name", player_name)
	config.set_value("profile", "player_skin", player_skin)

	var err := SafeConfigStorage.save_config(config, path)
	if err == OK:
		settings_updated.emit()
		return true
	return false


# The shared audio/video tab must not erase the operative's identity or
# any progression just because the user restores volume/display defaults.
func reset_audio_video_to_defaults()->void:
	mix_levels.clear()
	_is_applying=true
	master_volume=.5;music_volume=.7;sfx_volume=.4;voice_volume=.9;fps_limit=0;vsync_enabled=false
	_is_applying=false
	apply_all();settings_updated.emit()


func reset_to_defaults() -> void:
	mix_levels.clear()
	_is_applying = true
	master_volume = 0.5
	music_volume = 0.7
	sfx_volume = 0.4
	voice_volume = .90
	fps_limit = 60
	vsync_enabled = false
	player_name = "Player"
	player_skin = "gijoe"
	_is_applying = false
	apply_all()
	settings_updated.emit()
