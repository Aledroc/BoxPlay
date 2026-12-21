extends Node

## Auto-updater (OTA) via GitHub Releases.
## Configure GITHUB_OWNER and GITHUB_REPO below before shipping a release.

const GITHUB_OWNER: String = "Aledroc"
const GITHUB_REPO: String = "BoxPlay"

var github_owner: String = GITHUB_OWNER
var github_repo: String = GITHUB_REPO

const GITHUB_API_URL_TEMPLATE: String = "https://api.github.com/repos/%s/%s/releases/latest"
const USER_AGENT: String = "Boxhead2Play-Updater"
const NEW_EXE_FILENAME: String = "Boxhead2Play_new.exe"
const UPDATE_BAT_FILENAME: String = "boxhead2play_update.bat"
const FONT_PATH: String = "res://assets/fonts/arial_rounded_mt_bold.ttf"
const AUTO_CHECK_DELAY_SEC: float = 1.5

enum RequestMode {
	NONE,
	CHECK_LATEST,
	DOWNLOAD_EXE,
}

signal update_check_finished(update_available: bool, remote_version: String)

var _http_request: HTTPRequest = null
var _request_mode: RequestMode = RequestMode.NONE
var _is_manual_check: bool = false

var _pending_version: String = ""
var _pending_notes: String = ""
var _pending_download_url: String = ""
var _pending_asset_name: String = ""
var _pending_asset_size: int = 0
var _pending_new_exe_path: String = ""

var _dialog_layer: CanvasLayer = null
var _title_label: Label = null
var _version_label: Label = null
var _notes_panel: PanelContainer = null
var _notes_label: Label = null
var _status_label: Label = null
var _progress_bar: ProgressBar = null
var _update_button: Button = null
var _later_button: Button = null
var _ui_font: Font = null


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_ensure_http_request()

	if github_owner.strip_edges().is_empty() or github_repo.strip_edges().is_empty():
		return

	var timer := get_tree().create_timer(AUTO_CHECK_DELAY_SEC, true)
	timer.timeout.connect(_on_auto_check_timeout)


func _on_auto_check_timeout() -> void:
	if not is_instance_valid(self) or not is_inside_tree():
		return
	check_for_updates(false)


func _input(event: InputEvent) -> void:
	if _dialog_layer != null and _dialog_layer.visible and event.is_action_pressed("ui_cancel"):
		_on_later_pressed()
		if get_viewport() != null:
			get_viewport().set_input_as_handled()


func _ensure_http_request() -> void:
	if _http_request != null and is_instance_valid(_http_request):
		return
	_http_request = HTTPRequest.new()
	_http_request.name = "UpdaterHTTPRequest"
	_http_request.process_mode = Node.PROCESS_MODE_ALWAYS
	_http_request.use_threads = true
	_http_request.timeout = 20.0
	add_child(_http_request)
	_http_request.request_completed.connect(_on_http_request_completed)


func _process(_delta: float) -> void:
	if _request_mode != RequestMode.DOWNLOAD_EXE or _http_request == null:
		return
	var downloaded: int = _http_request.get_downloaded_bytes()
	var total: int = _http_request.get_body_size()
	if total <= 0:
		total = _pending_asset_size
	if _progress_bar != null:
		if total > 0:
			var pct: float = clampf(float(downloaded) / float(total) * 100.0, 0.0, 100.0)
			_progress_bar.value = pct
			if _status_label != null:
				_status_label.text = "Downloading %s... %.0f%% (%.1f / %.1f MB)" % [
					_pending_asset_name,
					pct,
					float(downloaded) / 1048576.0,
					float(total) / 1048576.0,
				]
		else:
			_progress_bar.value = 0.0
			if _status_label != null:
				_status_label.text = "Downloading %s... %.1f MB" % [
					_pending_asset_name,
					float(downloaded) / 1048576.0,
				]


func check_for_updates(manual: bool = false) -> void:
	var owner := github_owner.strip_edges()
	var repo := github_repo.strip_edges()

	if owner.is_empty() or repo.is_empty():
		if manual:
			_show_status_dialog(
				"UPDATER NOT CONFIGURED",
				"Current version: v%s" % get_current_version(),
				"GitHub repository is not configured in Updater.gd.",
				false
			)
		return

	_ensure_http_request()

	if _request_mode == RequestMode.DOWNLOAD_EXE:
		if manual:
			_ensure_dialog()
			_dialog_layer.visible = true
		return

	if _request_mode == RequestMode.CHECK_LATEST:
		if manual:
			_is_manual_check = true
			_show_status_dialog(
				"CHECKING FOR UPDATES",
				"Current version: v%s" % get_current_version(),
				"Contacting GitHub Releases...",
				false
			)
		return

	_is_manual_check = manual
	_request_mode = RequestMode.CHECK_LATEST
	_http_request.download_file = ""
	_http_request.timeout = 20.0

	if manual:
		_show_status_dialog(
			"CHECKING FOR UPDATES",
			"Current version: v%s" % get_current_version(),
			"Contacting GitHub Releases...",
			false
		)

	var url := GITHUB_API_URL_TEMPLATE % [owner, repo]
	var headers := PackedStringArray([
		"User-Agent: " + USER_AGENT,
		"Accept: application/vnd.github+json",
	])
	var err := _http_request.request(url, headers)
	if err != OK:
		_request_mode = RequestMode.NONE
		if manual:
			_show_status_dialog(
				"UPDATE CHECK FAILED",
				"Current version: v%s" % get_current_version(),
				"Failed to start update request (error %d)." % err,
				false
			)
		update_check_finished.emit(false, "")


func _on_http_request_completed(result: int, response_code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	var mode := _request_mode
	_request_mode = RequestMode.NONE

	if mode == RequestMode.CHECK_LATEST:
		_handle_release_check_response(result, response_code, body)
	elif mode == RequestMode.DOWNLOAD_EXE:
		_handle_download_response(result, response_code)


func _handle_release_check_response(result: int, response_code: int, body: PackedByteArray) -> void:
	var local_ver := get_current_version()

	if result != HTTPRequest.RESULT_SUCCESS or response_code < 200 or response_code >= 300:
		if _is_manual_check:
			var msg := "Could not reach GitHub Releases (result %d, HTTP %d)." % [result, response_code]
			if response_code == 404:
				msg = "No published releases found on GitHub (HTTP 404)."
			elif response_code == 403 or response_code == 429:
				msg = "GitHub API rate limit exceeded (HTTP %d). Try again later." % response_code
			_show_status_dialog(
				"UPDATE CHECK FAILED",
				"Current version: v%s" % local_ver,
				msg,
				false
			)
		update_check_finished.emit(false, "")
		return

	var json := JSON.new()
	var parse_err := json.parse(body.get_string_from_utf8())
	if parse_err != OK or typeof(json.data) != TYPE_DICTIONARY:
		if _is_manual_check:
			_show_status_dialog(
				"UPDATE CHECK FAILED",
				"Current version: v%s" % local_ver,
				"Invalid response received from GitHub Releases.",
				false
			)
		update_check_finished.emit(false, "")
		return

	var release: Dictionary = json.data
	var remote_tag := str(release.get("tag_name", "")).strip_edges()
	if remote_tag.is_empty():
		if _is_manual_check:
			_show_status_dialog(
				"UP TO DATE",
				"Current version: v%s" % local_ver,
				"No release version tag found.",
				false
			)
		update_check_finished.emit(false, "")
		return

	var cmp := compare_versions(remote_tag, local_ver)
	if cmp <= 0:
		if _is_manual_check:
			_show_status_dialog(
				"UP TO DATE",
				"Current version: v%s (latest: %s)" % [local_ver, remote_tag],
				"You already have the latest version installed.",
				false
			)
		update_check_finished.emit(false, remote_tag)
		return

	var assets_raw = release.get("assets", [])
	var assets: Array = assets_raw if assets_raw is Array else []
	var exe_asset := find_exe_asset(assets)
	if exe_asset.is_empty():
		if _is_manual_check:
			_show_status_dialog(
				"UPDATE AVAILABLE (%s)" % remote_tag,
				"Current: v%s  ->  Latest: %s" % [local_ver, remote_tag],
				"A new release (%s) was found, but no Windows .exe asset is attached." % remote_tag,
				false
			)
		update_check_finished.emit(false, remote_tag)
		return

	_pending_version = remote_tag
	_pending_notes = str(release.get("body", "")).strip_edges()
	if _pending_notes.is_empty():
		_pending_notes = "No release notes provided."
	_pending_download_url = str(exe_asset.get("browser_download_url", ""))
	_pending_asset_name = str(exe_asset.get("name", "Boxhead2Play.exe"))
	_pending_asset_size = int(exe_asset.get("size", 0))

	_show_update_available_dialog()
	update_check_finished.emit(true, remote_tag)


func _on_update_pressed() -> void:
	if _pending_download_url.is_empty():
		return

	if is_editor_or_non_standalone():
		_show_status_dialog(
			"EDITOR MODE",
			"Current: v%s  ->  Target: %s" % [get_current_version(), _pending_version],
			"Running from Godot Editor (non-standalone). Skipping overwrite of godot.exe.",
			false
		)
		return

	var current_exe := OS.get_executable_path()
	var exe_dir := current_exe.get_base_dir()
	_pending_new_exe_path = exe_dir.path_join(NEW_EXE_FILENAME)

	_ensure_http_request()
	_http_request.download_file = _pending_new_exe_path
	_http_request.timeout = 0.0
	_http_request.download_chunk_size = 262144
	_request_mode = RequestMode.DOWNLOAD_EXE

	if _update_button != null:
		_update_button.disabled = true
	if _later_button != null:
		_later_button.text = "CANCEL"
	if _progress_bar != null:
		_progress_bar.visible = true
		_progress_bar.value = 0.0
	if _status_label != null:
		_status_label.text = "Starting download..."

	var headers := PackedStringArray([
		"User-Agent: " + USER_AGENT,
		"Accept: application/octet-stream",
	])
	var err := _http_request.request(_pending_download_url, headers)
	if err != OK:
		_request_mode = RequestMode.NONE
		_http_request.download_file = ""
		if _update_button != null:
			_update_button.disabled = false
		if _later_button != null:
			_later_button.text = "LATER"
		if _status_label != null:
			_status_label.text = "Failed to start download (error %d)." % err


func _on_later_pressed() -> void:
	if _request_mode == RequestMode.DOWNLOAD_EXE and _http_request != null:
		_http_request.cancel_request()
		_request_mode = RequestMode.NONE
		_http_request.download_file = ""
		_cleanup_partial_download()

	if _dialog_layer != null:
		_dialog_layer.visible = false


func _cleanup_partial_download() -> void:
	if _pending_new_exe_path.is_empty():
		return
	if FileAccess.file_exists(_pending_new_exe_path):
		DirAccess.remove_absolute(_pending_new_exe_path)


func _handle_download_response(result: int, response_code: int) -> void:
	_http_request.download_file = ""

	if result != HTTPRequest.RESULT_SUCCESS or response_code < 200 or response_code >= 300:
		_cleanup_partial_download()
		if _update_button != null:
			_update_button.disabled = false
		if _later_button != null:
			_later_button.text = "LATER"
		if _status_label != null:
			_status_label.text = "Download failed (result %d, HTTP %d)." % [result, response_code]
		return

	if not FileAccess.file_exists(_pending_new_exe_path):
		if _update_button != null:
			_update_button.disabled = false
		if _later_button != null:
			_later_button.text = "LATER"
		if _status_label != null:
			_status_label.text = "Downloaded file is missing on disk."
		return

	var check_file := FileAccess.open(_pending_new_exe_path, FileAccess.READ)
	var file_len: int = check_file.get_length() if check_file != null else 0
	if check_file != null:
		check_file.close()
	if file_len <= 0:
		_cleanup_partial_download()
		if _update_button != null:
			_update_button.disabled = false
		if _later_button != null:
			_later_button.text = "LATER"
		if _status_label != null:
			_status_label.text = "Downloaded file is empty."
		return

	if is_editor_or_non_standalone():
		_cleanup_partial_download()
		_show_status_dialog(
			"EDITOR MODE",
			"Current: v%s" % get_current_version(),
			"Update aborted safely: cannot replace Godot Editor executable.",
			false
		)
		return

	if _progress_bar != null:
		_progress_bar.value = 100.0
	if _status_label != null:
		_status_label.text = "Download complete! Restarting..."

	if has_node("/root/SaveData"):
		get_node("/root/SaveData").save_data()
	if has_node("/root/Settings"):
		get_node("/root/Settings").save_settings()
	SafeConfigStorage.create_versioned_backup("user://settings.cfg", get_current_version())

	var current_exe := OS.get_executable_path()
	var bat_content := build_update_bat_script(current_exe, _pending_new_exe_path, OS.get_process_id())
	var bat_path := OS.get_user_data_dir().path_join(UPDATE_BAT_FILENAME)
	var bat_file := FileAccess.open(bat_path, FileAccess.WRITE)
	if bat_file == null:
		if _update_button != null:
			_update_button.disabled = false
		if _later_button != null:
			_later_button.text = "LATER"
		if _status_label != null:
			_status_label.text = "Failed to write update script."
		return

	bat_file.store_string(bat_content.replace("\n", "\r\n"))
	bat_file.close()

	var bat_os_path := bat_path.replace("/", "\\")
	var proc_pid := OS.create_process("cmd.exe", ["/c", bat_os_path])
	if proc_pid <= 0:
		if _update_button != null:
			_update_button.disabled = false
		if _later_button != null:
			_later_button.text = "LATER"
		if _status_label != null:
			_status_label.text = "Failed to launch updater process."
		return

	get_tree().quit()


static func get_current_version() -> String:
	return str(ProjectSettings.get_setting("application/config/version", "1.0.0"))


static func is_editor_or_non_standalone() -> bool:
	if OS.has_feature("editor") or not OS.has_feature("template"):
		return true
	var exe_name := OS.get_executable_path().get_file().to_lower()
	return exe_name.contains("godot")


static func _parse_version_parts(ver: String) -> PackedInt32Array:
	var s := ver.strip_edges()
	if s.begins_with("v") or s.begins_with("V"):
		s = s.substr(1)

	var plus_idx := s.find("+")
	if plus_idx != -1:
		s = s.substr(0, plus_idx)

	var dash_idx := s.find("-")
	if dash_idx != -1:
		s = s.substr(0, dash_idx)

	var tokens := s.split(".", false)
	var parts := PackedInt32Array()
	for tok in tokens:
		var num_str := ""
		for i in range(tok.length()):
			var ch := tok.substr(i, 1)
			if ch >= "0" and ch <= "9":
				num_str += ch
			else:
				break
		if num_str.is_empty():
			parts.append(0)
		else:
			parts.append(num_str.to_int())

	while parts.size() < 3:
		parts.append(0)
	return parts


static func compare_versions(remote_ver: String, local_ver: String) -> int:
	var a := _parse_version_parts(remote_ver)
	var b := _parse_version_parts(local_ver)
	var count := maxi(a.size(), b.size())

	for i in range(count):
		var av: int = a[i] if i < a.size() else 0
		var bv: int = b[i] if i < b.size() else 0
		if av > bv:
			return 1
		if av < bv:
			return -1
	return 0


static func find_exe_asset(assets: Array) -> Dictionary:
	var first_exe: Dictionary = {}
	for item in assets:
		if not (item is Dictionary):
			continue
		var asset: Dictionary = item
		var asset_name := str(asset.get("name", ""))
		var download_url := str(asset.get("browser_download_url", ""))
		if download_url.is_empty():
			continue
		var lower_name := asset_name.to_lower()
		if not lower_name.ends_with(".exe"):
			continue
		if lower_name.contains("boxhead"):
			return asset
		if first_exe.is_empty():
			first_exe = asset
	return first_exe


static func build_update_bat_script(current_exe_path: String, new_exe_path: String, pid: int) -> String:
	var cur_win := current_exe_path.replace("/", "\\")
	var new_win := new_exe_path.replace("/", "\\")
	var lines: Array[String] = [
		"@echo off",
		"setlocal",
		"set \"TARGET_PID=%d\"" % pid,
		"set \"CUR_EXE=%s\"" % cur_win,
		"set \"NEW_EXE=%s\"" % new_win,
		"set \"RETRIES=0\"",
		"",
	]
	if pid > 0:
		lines.append_array([
			":wait_loop",
			"tasklist /NH /FI \"PID eq %TARGET_PID%\" 2>NUL | find \"%TARGET_PID%\" >NUL",
			"if not errorlevel 1 (",
			"    set /a RETRIES+=1",
			"    if %RETRIES% GEQ 30 goto do_replace",
			"    ping -n 2 127.0.0.1 >NUL",
			"    goto wait_loop",
			")",
			"",
			":do_replace",
		])
	lines.append_array([
		"ping -n 2 127.0.0.1 >NUL",
		"move /Y \"%NEW_EXE%\" \"%CUR_EXE%\"",
		"if errorlevel 1 (",
		"    ping -n 3 127.0.0.1 >NUL",
		"    move /Y \"%NEW_EXE%\" \"%CUR_EXE%\"",
		")",
		"start \"\" \"%CUR_EXE%\"",
		"(goto) 2>NUL & del \"%~f0\"",
	])
	return "\n".join(lines)


func _ensure_dialog() -> void:
	if _dialog_layer != null and is_instance_valid(_dialog_layer):
		return

	if _ui_font == null and ResourceLoader.exists(FONT_PATH):
		_ui_font = load(FONT_PATH) as Font

	_dialog_layer = CanvasLayer.new()
	_dialog_layer.name = "UpdaterDialogLayer"
	_dialog_layer.layer = 100
	_dialog_layer.process_mode = Node.PROCESS_MODE_ALWAYS
	_dialog_layer.visible = false
	add_child(_dialog_layer)

	var backdrop := ColorRect.new()
	backdrop.name = "Backdrop"
	backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	backdrop.color = Color(0.0, 0.0, 0.0, 0.55)
	backdrop.mouse_filter = Control.MOUSE_FILTER_STOP
	_dialog_layer.add_child(backdrop)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	backdrop.add_child(center)

	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(520, 0)
	var card_style := StyleBoxFlat.new()
	card_style.bg_color = Color(0.97, 0.97, 0.97, 0.98)
	card_style.border_width_left = 2
	card_style.border_width_top = 2
	card_style.border_width_right = 2
	card_style.border_width_bottom = 2
	card_style.border_color = Color(0.76, 0.76, 0.78, 1.0)
	card_style.set_corner_radius_all(12)
	card_style.content_margin_left = 24
	card_style.content_margin_top = 20
	card_style.content_margin_right = 24
	card_style.content_margin_bottom = 20
	card_style.shadow_color = Color(0, 0, 0, 0.25)
	card_style.shadow_size = 10
	card_style.shadow_offset = Vector2(0, 4)
	card.add_theme_stylebox_override("panel", card_style)
	center.add_child(card)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 12)
	card.add_child(vbox)

	_title_label = Label.new()
	_title_label.text = "UPDATE AVAILABLE"
	_title_label.add_theme_font_size_override("font_size", 24)
	_title_label.add_theme_color_override("font_color", Color(0.82, 0.14, 0.14, 1.0))
	if _ui_font != null:
		_title_label.add_theme_font_override("font", _ui_font)
	vbox.add_child(_title_label)

	_version_label = Label.new()
	_version_label.text = ""
	_version_label.add_theme_font_size_override("font_size", 15)
	_version_label.add_theme_color_override("font_color", Color(0.28, 0.28, 0.30, 1.0))
	if _ui_font != null:
		_version_label.add_theme_font_override("font", _ui_font)
	vbox.add_child(_version_label)

	_notes_panel = PanelContainer.new()
	_notes_panel.custom_minimum_size = Vector2(0, 150)
	var notes_style := StyleBoxFlat.new()
	notes_style.bg_color = Color(0.92, 0.92, 0.93, 1.0)
	notes_style.border_width_left = 1
	notes_style.border_width_top = 1
	notes_style.border_width_right = 1
	notes_style.border_width_bottom = 1
	notes_style.border_color = Color(0.8, 0.8, 0.82, 1.0)
	notes_style.set_corner_radius_all(8)
	notes_style.content_margin_left = 12
	notes_style.content_margin_top = 10
	notes_style.content_margin_right = 12
	notes_style.content_margin_bottom = 10
	_notes_panel.add_theme_stylebox_override("panel", notes_style)
	vbox.add_child(_notes_panel)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_notes_panel.add_child(scroll)

	_notes_label = Label.new()
	_notes_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_notes_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_notes_label.add_theme_font_size_override("font_size", 14)
	_notes_label.add_theme_color_override("font_color", Color(0.15, 0.15, 0.17, 1.0))
	if _ui_font != null:
		_notes_label.add_theme_font_override("font", _ui_font)
	scroll.add_child(_notes_label)

	_status_label = Label.new()
	_status_label.text = ""
	_status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status_label.add_theme_font_size_override("font_size", 14)
	_status_label.add_theme_color_override("font_color", Color(0.22, 0.22, 0.25, 1.0))
	if _ui_font != null:
		_status_label.add_theme_font_override("font", _ui_font)
	vbox.add_child(_status_label)

	_progress_bar = ProgressBar.new()
	_progress_bar.custom_minimum_size = Vector2(0, 20)
	_progress_bar.min_value = 0.0
	_progress_bar.max_value = 100.0
	_progress_bar.value = 0.0
	_progress_bar.visible = false
	var pb_bg := StyleBoxFlat.new()
	pb_bg.bg_color = Color(0.86, 0.86, 0.88, 1.0)
	pb_bg.set_corner_radius_all(6)
	var pb_fill := StyleBoxFlat.new()
	pb_fill.bg_color = Color(0.82, 0.14, 0.14, 1.0)
	pb_fill.set_corner_radius_all(6)
	_progress_bar.add_theme_stylebox_override("background", pb_bg)
	_progress_bar.add_theme_stylebox_override("fill", pb_fill)
	if _ui_font != null:
		_progress_bar.add_theme_font_override("font", _ui_font)
	vbox.add_child(_progress_bar)

	var btn_row := HBoxContainer.new()
	btn_row.alignment = BoxContainer.ALIGNMENT_END
	btn_row.add_theme_constant_override("separation", 12)
	vbox.add_child(btn_row)

	_later_button = Button.new()
	_later_button.text = "LATER"
	_later_button.custom_minimum_size = Vector2(120, 38)
	_later_button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_style_light_button(_later_button)
	_later_button.pressed.connect(_on_later_pressed)
	btn_row.add_child(_later_button)

	_update_button = Button.new()
	_update_button.text = "UPDATE"
	_update_button.custom_minimum_size = Vector2(140, 38)
	_update_button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_style_red_button(_update_button)
	_update_button.pressed.connect(_on_update_pressed)
	btn_row.add_child(_update_button)


func _style_red_button(btn: Button) -> void:
	var normal := StyleBoxFlat.new()
	normal.bg_color = Color(0.82, 0.14, 0.14, 1.0)
	normal.set_corner_radius_all(8)
	var hover := StyleBoxFlat.new()
	hover.bg_color = Color(0.92, 0.20, 0.20, 1.0)
	hover.set_corner_radius_all(8)
	var pressed := StyleBoxFlat.new()
	pressed.bg_color = Color(0.65, 0.08, 0.08, 1.0)
	pressed.set_corner_radius_all(8)
	var disabled := StyleBoxFlat.new()
	disabled.bg_color = Color(0.80, 0.80, 0.82, 1.0)
	disabled.set_corner_radius_all(8)

	btn.add_theme_stylebox_override("normal", normal)
	btn.add_theme_stylebox_override("hover", hover)
	btn.add_theme_stylebox_override("pressed", pressed)
	btn.add_theme_stylebox_override("disabled", disabled)
	btn.add_theme_color_override("font_color", Color.WHITE)
	btn.add_theme_color_override("font_hover_color", Color.WHITE)
	btn.add_theme_color_override("font_pressed_color", Color.WHITE)
	btn.add_theme_font_size_override("font_size", 16)
	if _ui_font != null:
		btn.add_theme_font_override("font", _ui_font)


func _style_light_button(btn: Button) -> void:
	var normal := StyleBoxFlat.new()
	normal.bg_color = Color(0.90, 0.90, 0.92, 1.0)
	normal.border_width_left = 1
	normal.border_width_top = 1
	normal.border_width_right = 1
	normal.border_width_bottom = 1
	normal.border_color = Color(0.74, 0.74, 0.76, 1.0)
	normal.set_corner_radius_all(8)
	var hover := StyleBoxFlat.new()
	hover.bg_color = Color(0.84, 0.84, 0.87, 1.0)
	hover.border_width_left = 1
	hover.border_width_top = 1
	hover.border_width_right = 1
	hover.border_width_bottom = 1
	hover.border_color = Color(0.65, 0.65, 0.68, 1.0)
	hover.set_corner_radius_all(8)

	btn.add_theme_stylebox_override("normal", normal)
	btn.add_theme_stylebox_override("hover", hover)
	btn.add_theme_stylebox_override("pressed", hover)
	btn.add_theme_color_override("font_color", Color(0.18, 0.18, 0.20, 1.0))
	btn.add_theme_color_override("font_hover_color", Color(0.10, 0.10, 0.12, 1.0))
	btn.add_theme_font_size_override("font_size", 16)
	if _ui_font != null:
		btn.add_theme_font_override("font", _ui_font)


func _show_update_available_dialog() -> void:
	_ensure_dialog()
	_title_label.text = "UPDATE AVAILABLE"
	_version_label.text = "Current: v%s   ->   New: %s" % [get_current_version(), _pending_version]
	_notes_panel.visible = true
	_notes_label.text = _pending_notes
	_status_label.text = "Package: %s (%.1f MB)" % [_pending_asset_name, float(_pending_asset_size) / 1048576.0]
	_progress_bar.visible = true
	_progress_bar.value = 0.0
	_update_button.visible = true
	_update_button.disabled = false
	_later_button.text = "LATER"
	_dialog_layer.visible = true


func _show_status_dialog(title: String, version_text: String, status_text: String, show_update: bool) -> void:
	_ensure_dialog()
	_title_label.text = title
	_version_label.text = version_text
	_notes_panel.visible = false
	_status_label.text = status_text
	_progress_bar.visible = false
	_update_button.visible = show_update
	_update_button.disabled = not show_update
	_later_button.text = "CLOSE"
	_dialog_layer.visible = true
