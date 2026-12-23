@tool
extends VBoxContainer

const USER_AGENT: String = "Godot-GitHubCodeCopier/1.0"

var _url_input: LineEdit
var _fetch_btn: Button
var _copy_btn: Button
var _save_path_input: LineEdit
var _save_btn: Button
var _code_view: CodeEdit
var _status_label: Label
var _http: HTTPRequest


func _init() -> void:
	custom_minimum_size = Vector2(260, 320)
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	_build_ui()


func _ready() -> void:
	if _http == null:
		_http = HTTPRequest.new()
		_http.name = "GitHubHTTPRequest"
		_http.timeout = 20.0
		add_child(_http)
		_http.request_completed.connect(_on_request_completed)


func _build_ui() -> void:
	var header := Label.new()
	header.text = "GitHub Code Copier"
	header.add_theme_font_size_override("font_size", 14)
	add_child(header)

	var url_row := HBoxContainer.new()
	url_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	add_child(url_row)

	_url_input = LineEdit.new()
	_url_input.placeholder_text = "https://github.com/user/repo/blob/main/file.gd"
	_url_input.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_url_input.text_submitted.connect(_on_url_submitted)
	url_row.add_child(_url_input)

	_fetch_btn = Button.new()
	_fetch_btn.text = "Загрузить"
	_fetch_btn.pressed.connect(_on_fetch_pressed)
	url_row.add_child(_fetch_btn)

	var actions_row := HBoxContainer.new()
	actions_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	add_child(actions_row)

	_copy_btn = Button.new()
	_copy_btn.text = "Копировать код"
	_copy_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_copy_btn.pressed.connect(_on_copy_pressed)
	actions_row.add_child(_copy_btn)

	var save_row := HBoxContainer.new()
	save_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	add_child(save_row)

	_save_path_input = LineEdit.new()
	_save_path_input.placeholder_text = "res://scripts/imported.gd"
	_save_path_input.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	save_row.add_child(_save_path_input)

	_save_btn = Button.new()
	_save_btn.text = "Сохранить в проект"
	_save_btn.pressed.connect(_on_save_pressed)
	save_row.add_child(_save_btn)

	_code_view = CodeEdit.new()
	_code_view.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_code_view.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_code_view.gutters_draw_line_numbers = true
	_code_view.placeholder_text = "Здесь появится загруженный код с GitHub..."
	add_child(_code_view)

	_status_label = Label.new()
	_status_label.text = "Вставьте ссылку на файл GitHub (blob / raw / gist)."
	_status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_child(_status_label)


static func to_raw_github_url(url: String) -> String:
	var trimmed := url.strip_edges()
	if trimmed.is_empty():
		return ""
	if trimmed.begins_with("https://raw.githubusercontent.com/") or trimmed.begins_with("https://gist.githubusercontent.com/"):
		return trimmed
	if trimmed.begins_with("https://github.com/"):
		var rest := trimmed.substr("https://github.com/".length())
		var parts := rest.split("/", false)
		# <owner>/<repo>/blob/<ref>/<path...>
		if parts.size() >= 5 and parts[2] == "blob":
			var owner := parts[0]
			var repo := parts[1]
			var tail: PackedStringArray = PackedStringArray()
			for i in range(3, parts.size()):
				tail.append(parts[i])
			return "https://raw.githubusercontent.com/%s/%s/%s" % [owner, repo, "/".join(tail)]
	return trimmed


func _on_url_submitted(_text: String) -> void:
	_on_fetch_pressed()


func _on_fetch_pressed() -> void:
	var raw_url := to_raw_github_url(_url_input.text)
	if raw_url.is_empty():
		_set_status("Ошибка: введите URL файла GitHub.")
		return
	if _http == null:
		_set_status("Ошибка: HTTPRequest не инициализирован.")
		return

	_http.cancel_request()
	var filename := raw_url.get_file().split("?")[0]
	if not filename.is_empty() and (_save_path_input.text.strip_edges().is_empty() or _save_path_input.text.begins_with("res://")):
		_save_path_input.text = "res://" + filename

	var headers := PackedStringArray(["User-Agent: " + USER_AGENT])
	var err := _http.request(raw_url, headers)
	if err != OK:
		_set_status("Ошибка запуска запроса: %d" % err)
		return
	_fetch_btn.disabled = true
	_set_status("Загрузка: %s ..." % raw_url)


func _on_request_completed(result: int, response_code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	_fetch_btn.disabled = false
	if result != HTTPRequest.RESULT_SUCCESS:
		_set_status("Ошибка сети (result=%d)." % result)
		return
	if response_code < 200 or response_code >= 300:
		_set_status("Ошибка HTTP: %d" % response_code)
		return

	var content := body.get_string_from_utf8()
	_code_view.text = content
	_set_status("Загружено %d байт (%d строк)." % [body.size(), _code_view.get_line_count()])


func _on_copy_pressed() -> void:
	if _code_view.text.is_empty():
		_set_status("Нечего копировать — сначала загрузите код.")
		return
	DisplayServer.clipboard_set(_code_view.text)
	_set_status("Код скопирован в буфер обмена (%d символов)." % _code_view.text.length())


func _on_save_pressed() -> void:
	var target_path := _save_path_input.text.strip_edges()
	if target_path.is_empty() or not target_path.begins_with("res://"):
		_set_status("Ошибка: путь должен начинаться с res://")
		return
	if _code_view.text.is_empty():
		_set_status("Нечего сохранять — сначала загрузите код.")
		return

	var abs_path := ProjectSettings.globalize_path(target_path)
	var dir_path := abs_path.get_base_dir()
	var dir_err := DirAccess.make_dir_recursive_absolute(dir_path)
	if dir_err != OK and dir_err != ERR_ALREADY_EXISTS:
		_set_status("Не удалось создать папку (err=%d)." % dir_err)
		return

	var f := FileAccess.open(abs_path, FileAccess.WRITE)
	if f == null:
		_set_status("Ошибка записи файла: %s" % target_path)
		return
	f.store_string(_code_view.text)
	f.close()

	if Engine.is_editor_hint():
		EditorInterface.get_resource_filesystem().scan()
	_set_status("Сохранено: %s" % target_path)


func _set_status(msg: String) -> void:
	if _status_label != null:
		_status_label.text = msg
