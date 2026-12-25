@tool
extends VBoxContainer

const USER_AGENT: String = "Godot-GitHubCodeCopier/1.0"

enum RequestKind {
	NONE,
	FILE_CONTENT,
	DIR_LISTING,
}

var _url_input: LineEdit
var _fetch_btn: Button
var _pull_btn: Button
var _copy_btn: Button
var _save_path_input: LineEdit
var _save_btn: Button
var _file_list: ItemList
var _code_view: CodeEdit
var _status_label: Label
var _http: HTTPRequest

var _request_kind: RequestKind = RequestKind.NONE
var _repo_owner: String = ""
var _repo_name: String = ""
var _repo_ref: String = ""
var _current_dir: String = ""
var _entries: Array[Dictionary] = []


func _init() -> void:
	custom_minimum_size = Vector2(260, 320)
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	size_flags_vertical = Control.SIZE_EXPAND_FILL


func _ready() -> void:
	_ensure_ui()
	if _http == null:
		_http = HTTPRequest.new()
		_http.name = "GitHubHTTPRequest"
		_http.timeout = 20.0
		add_child(_http)
		_http.request_completed.connect(_on_request_completed)


func _ensure_ui() -> void:
	if _file_list != null and is_instance_valid(_file_list) and _code_view != null and is_instance_valid(_code_view):
		return
	for child in get_children():
		if child == _http:
			continue
		remove_child(child)
		child.queue_free()
	_build_ui()


func _build_ui() -> void:
	var header := Label.new()
	header.text = "GitHub Code Copier"
	header.add_theme_font_size_override("font_size", 14)
	add_child(header)

	var url_row := HBoxContainer.new()
	url_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	add_child(url_row)

	_url_input = LineEdit.new()
	_url_input.placeholder_text = "https://github.com/user/repo  или  .../blob/main/file.gd"
	_url_input.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_url_input.text_submitted.connect(_on_url_submitted)
	url_row.add_child(_url_input)

	_fetch_btn = Button.new()
	_fetch_btn.text = "Загрузить"
	_fetch_btn.pressed.connect(_on_fetch_pressed)
	url_row.add_child(_fetch_btn)

	_pull_btn = Button.new()
	_pull_btn.text = "Обновить проект (git pull)"
	_pull_btn.pressed.connect(_on_pull_pressed)
	url_row.add_child(_pull_btn)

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

	var split := HSplitContainer.new()
	split.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	split.size_flags_vertical = Control.SIZE_EXPAND_FILL
	split.split_offset = 240
	add_child(split)

	_file_list = ItemList.new()
	_file_list.custom_minimum_size = Vector2(200, 120)
	_file_list.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_file_list.item_activated.connect(_on_file_item_activated)
	split.add_child(_file_list)

	_code_view = CodeEdit.new()
	_code_view.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_code_view.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_code_view.gutters_draw_line_numbers = true
	_code_view.placeholder_text = "Выберите файл слева или вставьте ссылку на файл (blob/raw/gist)..."
	split.add_child(_code_view)

	_status_label = Label.new()
	_status_label.text = "Вставьте ссылку на репозиторий GitHub (чтобы выбрать файл) или на конкретный файл (blob/raw/gist)."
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
		if parts.size() >= 5 and parts[2] == "blob":
			var owner := parts[0]
			var repo := parts[1]
			var tail: PackedStringArray = PackedStringArray()
			for i in range(3, parts.size()):
				tail.append(parts[i])
			return "https://raw.githubusercontent.com/%s/%s/%s" % [owner, repo, "/".join(tail)]
	return trimmed


static func parse_repo_or_tree_url(url: String) -> Dictionary:
	var trimmed := url.strip_edges().trim_suffix("/")
	if not trimmed.begins_with("https://github.com/"):
		return {}
	var rest := trimmed.substr("https://github.com/".length())
	var parts := rest.split("/", false)
	if parts.size() < 2:
		return {}
	var owner := parts[0]
	var repo := parts[1]
	if repo.ends_with(".git"):
		repo = repo.substr(0, repo.length() - 4)
	if parts.size() == 2:
		return {"owner": owner, "repo": repo, "ref": "", "path": ""}
	if parts.size() >= 4 and parts[2] == "tree":
		var ref := parts[3]
		var tail: PackedStringArray = PackedStringArray()
		for i in range(4, parts.size()):
			tail.append(parts[i])
		return {"owner": owner, "repo": repo, "ref": ref, "path": "/".join(tail)}
	return {}


func _on_url_submitted(_text: String) -> void:
	_on_fetch_pressed()


func _on_fetch_pressed() -> void:
	var url := _url_input.text.strip_edges()
	if url.is_empty():
		_set_status("Ошибка: введите URL репозитория или файла GitHub.")
		return
	if _http == null:
		_set_status("Ошибка: HTTPRequest не инициализирован.")
		return

	var repo_info := parse_repo_or_tree_url(url)
	if not repo_info.is_empty():
		_repo_owner = repo_info["owner"]
		_repo_name = repo_info["repo"]
		_repo_ref = repo_info["ref"]
		_request_directory(repo_info["path"])
		return

	var raw_url := to_raw_github_url(url)
	var filename := raw_url.get_file().split("?")[0]
	if not filename.is_empty():
		_save_path_input.text = "res://" + filename
	_request_file(raw_url)


func _request_directory(dir_path: String) -> void:
	_current_dir = dir_path
	var api_url := "https://api.github.com/repos/%s/%s/contents" % [_repo_owner, _repo_name]
	if not dir_path.is_empty():
		api_url += "/" + dir_path
	if not _repo_ref.is_empty():
		api_url += "?ref=" + _repo_ref

	_http.cancel_request()
	_request_kind = RequestKind.DIR_LISTING
	var headers := PackedStringArray([
		"User-Agent: " + USER_AGENT,
		"Accept: application/vnd.github+json",
	])
	var err := _http.request(api_url, headers)
	if err != OK:
		_set_status("Ошибка запроса списка файлов: %d" % err)
		return
	_fetch_btn.disabled = true
	_set_status("Загрузка списка файлов: %s/%s/%s ..." % [_repo_owner, _repo_name, dir_path])


func _request_file(raw_url: String) -> void:
	_http.cancel_request()
	_request_kind = RequestKind.FILE_CONTENT
	var headers := PackedStringArray(["User-Agent: " + USER_AGENT])
	var err := _http.request(raw_url, headers)
	if err != OK:
		_set_status("Ошибка запроса файла: %d" % err)
		return
	_fetch_btn.disabled = true
	_set_status("Загрузка файла: %s ..." % raw_url)


func _on_file_item_activated(index: int) -> void:
	if index < 0 or index >= _entries.size():
		return
	var entry: Dictionary = _entries[index]
	var kind: String = str(entry.get("type", ""))
	if kind == "up":
		var parent := _current_dir.get_base_dir()
		if parent == ".":
			parent = ""
		_request_directory(parent)
	elif kind == "dir":
		_request_directory(str(entry.get("path", "")))
	elif kind == "file":
		var download_url: String = str(entry.get("download_url", ""))
		var rel_path: String = str(entry.get("path", ""))
		if not rel_path.is_empty():
			_save_path_input.text = "res://" + rel_path
		if not download_url.is_empty():
			_request_file(download_url)


func _on_request_completed(result: int, response_code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	_fetch_btn.disabled = false
	if result != HTTPRequest.RESULT_SUCCESS:
		_set_status("Ошибка сети (result=%d)." % result)
		return
	if response_code < 200 or response_code >= 300:
		_set_status("Ошибка HTTP: %d" % response_code)
		return

	var text := body.get_string_from_utf8()
	if _request_kind == RequestKind.DIR_LISTING:
		_handle_dir_listing(text)
	elif _request_kind == RequestKind.FILE_CONTENT:
		_code_view.text = text
		_set_status("Загружено %d байт (%d строк)." % [body.size(), _code_view.get_line_count()])
	_request_kind = RequestKind.NONE


func _handle_dir_listing(json_text: String) -> void:
	_ensure_ui()
	var parsed: Variant = JSON.parse_string(json_text)
	if not (parsed is Array):
		_set_status("Не удалось разобрать список файлов GitHub API.")
		return

	_file_list.clear()
	_entries.clear()

	if not _current_dir.is_empty():
		_entries.append({"type": "up", "name": ".. (назад)"})
		_file_list.add_item(".. (назад)")

	var dirs: Array[Dictionary] = []
	var files: Array[Dictionary] = []
	for item in (parsed as Array):
		if not (item is Dictionary):
			continue
		var d: Dictionary = item
		if str(d.get("type", "")) == "dir":
			dirs.append(d)
		else:
			files.append(d)

	for d in dirs:
		_entries.append(d)
		_file_list.add_item("[DIR] " + str(d.get("name", "")))
	for f in files:
		_entries.append(f)
		_file_list.add_item(str(f.get("name", "")))

	_set_status("Папка: %s/%s/%s — элементов: %d (двойной клик для открытия)." % [
		_repo_owner, _repo_name, _current_dir, _entries.size()
	])


func _on_pull_pressed() -> void:
	var branch_out: Array = []
	var branch := "main"
	if OS.execute("git", ["rev-parse", "--abbrev-ref", "HEAD"], branch_out, true) == 0 and not branch_out.is_empty():
		var b := str(branch_out[0]).strip_edges()
		if not b.is_empty() and b != "HEAD":
			branch = b

	var output: Array = []
	var exit_code := OS.execute("git", ["pull", "--no-rebase", "--no-edit", "origin", branch], output, true)
	var msg := ""
	if not output.is_empty():
		msg = str(output[0]).strip_edges()
	if exit_code == 0:
		if Engine.is_editor_hint():
			EditorInterface.get_resource_filesystem().scan()
		_set_status("git pull OK: %s" % (msg if not msg.is_empty() else "уже актуально"))
	else:
		_set_status("git pull ошибка (%d): %s" % [exit_code, msg])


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
