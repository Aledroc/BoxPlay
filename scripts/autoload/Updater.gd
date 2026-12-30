extends Node

## Auto-updater (OTA) via GitHub Releases.
## Configure GITHUB_OWNER and GITHUB_REPO below before shipping a release.

const GITHUB_OWNER: String = "Aledroc"
const GITHUB_REPO: String = "BoxPlay"

var github_owner: String = GITHUB_OWNER
var github_repo: String = GITHUB_REPO

const GITHUB_API_URL_TEMPLATE: String = "https://api.github.com/repos/%s/%s/releases/latest"
const USER_AGENT: String = "BlackLotus-Updater"
const NEW_EXE_FILENAME: String = "BlackLotus_new.exe"
const UPDATE_BAT_FILENAME: String = "blacklotus_update.bat"
const AUTO_CHECK_DELAY_SEC: float = 1.5
# An experimental export must never be replaced by the stable release channel.
const BETA_UPDATES_DISABLED: bool = true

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


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	if BETA_UPDATES_DISABLED:
		return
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
				_status_label.text = "Загрузка %s... %.0f%% (%.1f / %.1f МБ)" % [
					_pending_asset_name,
					pct,
					float(downloaded) / 1048576.0,
					float(total) / 1048576.0,
				]
		else:
			_progress_bar.value = 0.0
			if _status_label != null:
				_status_label.text = "Загрузка %s... %.1f МБ" % [
					_pending_asset_name,
					float(downloaded) / 1048576.0,
				]


func check_for_updates(manual: bool = false) -> void:
	if BETA_UPDATES_DISABLED:
		if manual:
			_show_status_dialog("ЭКСПЕРИМЕНТАЛЬНАЯ СБОРКА", "Версия %s" % get_current_version(), "Автообновление отключено, чтобы сохранить отдельную бета-версию.", false)
		update_check_finished.emit(false, "")
		return
	if OS.has_feature("linux"):
		# The built-in installer replaces a Windows executable using cmd.exe.
		if manual:
			OS.shell_open("https://github.com/%s/%s/releases/latest" % [github_owner, github_repo])
		return
	var owner := github_owner.strip_edges()
	var repo := github_repo.strip_edges()

	if owner.is_empty() or repo.is_empty():
		if manual:
			_show_status_dialog(
				"ОБНОВЛЕНИЯ НЕ НАСТРОЕНЫ",
				"Установлена версия v%s" % get_current_version(),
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
				"ПОИСК ОБНОВЛЕНИЙ",
				"Установлена версия v%s" % get_current_version(),
				"Проверяем новые версии на GitHub…",
				false
			)
		return

	_is_manual_check = manual
	_request_mode = RequestMode.CHECK_LATEST
	_http_request.download_file = ""
	_http_request.timeout = 20.0

	if manual:
		_show_status_dialog(
			"ПОИСК ОБНОВЛЕНИЙ",
			"Установлена версия v%s" % get_current_version(),
			"Проверяем новые версии на GitHub…",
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
				"ОШИБКА ПРОВЕРКИ",
				"Установлена версия v%s" % get_current_version(),
				"Ошибка запроса (%d)." % err,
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
			var msg := "Нет связи с GitHub (код %d, HTTP %d)." % [result, response_code]
			if response_code == 404:
				msg = "На GitHub нет опубликованных версий (HTTP 404)."
			elif response_code == 403 or response_code == 429:
				msg = "Лимит запросов GitHub исчерпан (HTTP %d). Повторите позже." % response_code
			_show_status_dialog(
				"ОШИБКА ПРОВЕРКИ",
				"Установлена версия v%s" % local_ver,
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
				"ОШИБКА ПРОВЕРКИ",
				"Установлена версия v%s" % local_ver,
				"Некорректный ответ GitHub.",
				false
			)
		update_check_finished.emit(false, "")
		return

	var release: Dictionary = json.data
	var remote_tag := str(release.get("tag_name", "")).strip_edges()
	if remote_tag.is_empty():
		if _is_manual_check:
			_show_status_dialog(
				"ИГРА ОБНОВЛЕНА",
				"Установлена версия v%s" % local_ver,
				"Версия релиза не указана.",
				false
			)
		update_check_finished.emit(false, "")
		return

	var cmp := compare_versions(remote_tag, local_ver)
	if cmp <= 0:
		if _is_manual_check:
			_show_status_dialog(
				"ИГРА ОБНОВЛЕНА",
				"Установлена версия v%s (последняя: %s)" % [local_ver, remote_tag],
				"У вас установлена последняя версия игры.",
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
				"ДОСТУПНО ОБНОВЛЕНИЕ (%s)" % remote_tag,
				"Версия v%s   →   %s" % [local_ver, remote_tag],
				"В релизе %s нет сборки для Windows." % remote_tag,
				false
			)
		update_check_finished.emit(false, remote_tag)
		return

	_pending_version = remote_tag
	_pending_notes = str(release.get("body", "")).strip_edges()
	if _pending_notes.is_empty():
		_pending_notes = "Описание обновления отсутствует."
	_pending_download_url = str(exe_asset.get("browser_download_url", ""))
	_pending_asset_name = str(exe_asset.get("name", "BlackLotus.exe"))
	_pending_asset_size = int(exe_asset.get("size", 0))

	_show_update_available_dialog()
	update_check_finished.emit(true, remote_tag)


func _on_update_pressed() -> void:
	if BETA_UPDATES_DISABLED:
		return
	if _pending_download_url.is_empty():
		return

	if is_editor_or_non_standalone():
		_show_status_dialog(
			"РЕЖИМ РЕДАКТОРА",
			"Версия v%s   →   %s" % [get_current_version(), _pending_version],
			"Запустите игру вне редактора Godot для установки обновлений.",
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
		_later_button.text = "ОТМЕНА"
	if _progress_bar != null:
		_progress_bar.visible = true
		_progress_bar.value = 0.0
	if _status_label != null:
		_status_label.text = "Начинаем загрузку…"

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
			_later_button.text = "ПОЗЖЕ"
		if _status_label != null:
			_status_label.text = "Ошибка запуска загрузки (%d)." % err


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
			_later_button.text = "ПОЗЖЕ"
		if _status_label != null:
			_status_label.text = "Ошибка загрузки (код %d, HTTP %d)." % [result, response_code]
		return

	if not FileAccess.file_exists(_pending_new_exe_path):
		if _update_button != null:
			_update_button.disabled = false
		if _later_button != null:
			_later_button.text = "ПОЗЖЕ"
		if _status_label != null:
			_status_label.text = "Файл не найден."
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
			_later_button.text = "ПОЗЖЕ"
		if _status_label != null:
			_status_label.text = "Загружен пустой файл."
		return

	if is_editor_or_non_standalone():
		_cleanup_partial_download()
		_show_status_dialog(
			"РЕЖИМ РЕДАКТОРА",
			"Версия %s" % get_current_version(),
			"Обновление в редакторе Godot недоступно.",
			false
		)
		return

	if _progress_bar != null:
		_progress_bar.value = 100.0
	if _status_label != null:
		_status_label.text = "Загрузка завершена. Перезапускаем игру…"

	if has_node("/root/SaveData"):
		get_node("/root/SaveData").save_data()
	if has_node("/root/Settings"):
		get_node("/root/Settings").save_settings()
	SafeConfigStorage.create_versioned_backup(preload("res://scripts/util/PlayerProfileStorage.gd").get_profile_path(), get_current_version())

	var current_exe := OS.get_executable_path()
	var bat_content := build_update_bat_script(current_exe, _pending_new_exe_path, OS.get_process_id())
	var bat_path := OS.get_user_data_dir().path_join(UPDATE_BAT_FILENAME)
	var bat_file := FileAccess.open(bat_path, FileAccess.WRITE)
	if bat_file == null:
		if _update_button != null:
			_update_button.disabled = false
		if _later_button != null:
			_later_button.text = "ПОЗЖЕ"
		if _status_label != null:
			_status_label.text = "Не удалось записать сценарий обновления."
		return

	bat_file.store_string(bat_content.replace("\n", "\r\n"))
	bat_file.close()

	var bat_os_path := bat_path.replace("/", "\\")
	var proc_pid := OS.create_process("cmd.exe", ["/c", bat_os_path])
	if proc_pid <= 0:
		if _update_button != null:
			_update_button.disabled = false
		if _later_button != null:
			_later_button.text = "ПОЗЖЕ"
		if _status_label != null:
			_status_label.text = "Не удалось запустить обновление."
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
		if lower_name == "blacklotus.exe":
			return asset
		if lower_name.contains("boxhead"):
			first_exe = asset
			continue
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

	_dialog_layer = CanvasLayer.new()
	_dialog_layer.name = "UpdaterDialogLayer"
	_dialog_layer.layer = 100
	_dialog_layer.process_mode = Node.PROCESS_MODE_ALWAYS
	_dialog_layer.visible = false
	add_child(_dialog_layer)

	var backdrop := ColorRect.new()
	backdrop.name = "Backdrop"
	backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	VietnamTheme.apply_backdrop(backdrop)
	backdrop.mouse_filter = Control.MOUSE_FILTER_STOP
	_dialog_layer.add_child(backdrop)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	backdrop.add_child(center)
	var card := PanelContainer.new()
	card.custom_minimum_size.x = 540
	VietnamTheme.apply_panel(card)
	center.add_child(card)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 14)
	card.add_child(column)

	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 16)
	column.add_child(header)
	var portrait := TextureRect.new()
	portrait.texture = preload("res://assets/black_lotus.png")
	portrait.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	portrait.custom_minimum_size = Vector2(88, 88)
	header.add_child(portrait)
	var titles := VBoxContainer.new()
	titles.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	titles.alignment = BoxContainer.ALIGNMENT_CENTER
	header.add_child(titles)
	var brand := _dialog_label(titles, 16, true)
	brand.text = "BLACK LOTUS"
	_title_label = _dialog_label(titles, 26)
	_version_label = _dialog_label(titles, 16, true)

	_notes_panel = PanelContainer.new()
	_notes_panel.custom_minimum_size.y = 164
	_notes_panel.add_theme_stylebox_override("panel", VietnamTheme.flat_style(
		VietnamTheme.COL_FIELD_BG, VietnamTheme.COL_KHAKI, 1, 3, 14, 10))
	column.add_child(_notes_panel)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_notes_panel.add_child(scroll)
	_notes_label = _dialog_label(scroll, 17)
	_status_label = _dialog_label(column, 16)

	_progress_bar = ProgressBar.new()
	_progress_bar.custom_minimum_size.y = 8
	_progress_bar.show_percentage = false
	_progress_bar.add_theme_stylebox_override("background", VietnamTheme.flat_style(
		VietnamTheme.COL_DARK, VietnamTheme.COL_KHAKI, 1, 2, 0, 0))
	_progress_bar.add_theme_stylebox_override("fill", VietnamTheme.flat_style(
		VietnamTheme.COL_GOLD, VietnamTheme.COL_GOLD, 0, 2, 0, 0))
	column.add_child(_progress_bar)

	var actions := HBoxContainer.new()
	actions.alignment = BoxContainer.ALIGNMENT_END
	actions.add_theme_constant_override("separation", 12)
	column.add_child(actions)
	_later_button = Button.new()
	VietnamTheme.apply_button(_later_button, 16)
	_later_button.custom_minimum_size.x = 126
	_later_button.pressed.connect(_on_later_pressed)
	actions.add_child(_later_button)
	_update_button = Button.new()
	VietnamTheme.apply_button(_update_button, 18)
	_update_button.text = "ОБНОВИТЬ"
	_update_button.custom_minimum_size.x = 180
	_update_button.add_theme_color_override("font_color", VietnamTheme.COL_GOLD)
	_update_button.pressed.connect(_on_update_pressed)
	actions.add_child(_update_button)


func _dialog_label(parent: Control, size_px: int, gold := false) -> Label:
	var label := Label.new()
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	VietnamTheme.apply_label(label, gold)
	label.add_theme_font_size_override("font_size", size_px)
	parent.add_child(label)
	return label


func _release_text(body: String) -> String:
	# Strip GitHub image embeds and keep readable link captions.
	var links := RegEx.new()
	links.compile(r"!?\[([^\]]*)\]\([^)]+\)")
	var lines := PackedStringArray()
	for raw in body.split("\n"):
		var line := raw.strip_edges()
		if line.begins_with("![") or line.contains("/releases/download/"):
			continue
		line = links.sub(line, "$1", true).replace("**", "").trim_prefix("## ").trim_prefix("# ")
		if not line.is_empty():
			lines.append(line)
	return "\n".join(lines) if not lines.is_empty() else "Описание обновления отсутствует."

func _show_update_available_dialog() -> void:
	_ensure_dialog()
	_title_label.text = "ДОСТУПНО ОБНОВЛЕНИЕ"
	_version_label.text = "Версия v%s   →   %s" % [get_current_version(), _pending_version]
	_notes_panel.visible = true
	_notes_label.text = _release_text(_pending_notes)
	_status_label.text = "%s    •    %.1f МБ" % [_pending_asset_name, float(_pending_asset_size) / 1048576.0]
	_progress_bar.visible = false
	_progress_bar.value = 0.0
	_update_button.visible = true
	_update_button.disabled = false
	_later_button.text = "ПОЗЖЕ"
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
	_later_button.text = "ЗАКРЫТЬ"
	_dialog_layer.visible = true
