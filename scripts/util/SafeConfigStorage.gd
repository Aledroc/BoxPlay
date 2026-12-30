class_name SafeConfigStorage
extends RefCounted

## Atomic ConfigFile storage with `.bak` fallback and versioned pre-update backups.

const DEFAULT_SAVE_PATH: String = "user://settings.cfg"
const BACKUP_DIR: String = "user://backups"
const MAX_VERSIONED_BACKUPS: int = 5


static func load_config(path: String) -> ConfigFile:
	var cfg := _try_load(path)
	if cfg != null:
		return cfg

	var bak_path := path + ".bak"
	cfg = _try_load(bak_path)
	if cfg != null:
		push_warning("SafeConfigStorage: recovered '%s' from backup '%s'." % [path, bak_path])
		save_config(cfg, path)
		return cfg

	if _is_profile_path(path):
		cfg = _try_load_latest_versioned_backup(path)
		if cfg != null:
			save_config(cfg, path)
			return cfg

	return null


static func save_config(config: ConfigFile, path: String) -> int:
	if config == null:
		return ERR_INVALID_PARAMETER

	var abs_path := ProjectSettings.globalize_path(path)
	var base_dir := abs_path.get_base_dir()
	if not base_dir.is_empty() and not DirAccess.dir_exists_absolute(base_dir):
		var mk_err := DirAccess.make_dir_recursive_absolute(base_dir)
		if mk_err != OK:
			return mk_err

	var tmp_path := path + ".%d.%d.tmp" % [OS.get_process_id(), Time.get_ticks_usec()]
	var abs_tmp := ProjectSettings.globalize_path(tmp_path)
	var err := config.save(tmp_path)
	if err != OK:
		return err

	if not FileAccess.file_exists(tmp_path):
		return ERR_FILE_CANT_WRITE
	var check := FileAccess.open(tmp_path, FileAccess.READ)
	var size: int = check.get_length() if check != null else 0
	if check != null:
		check.close()
	if size <= 0:
		DirAccess.remove_absolute(abs_tmp)
		return ERR_FILE_CORRUPT

	if _try_load(path) != null:
		var abs_bak := ProjectSettings.globalize_path(path + ".bak")
		var bak_err := DirAccess.copy_absolute(abs_path, abs_bak)
		if bak_err != OK:
			push_warning("SafeConfigStorage: failed to update backup '%s' (err %d)." % [abs_bak, bak_err])

	var ren_err := DirAccess.rename_absolute(abs_tmp, abs_path)
	if ren_err != OK:
		# On Windows rename_absolute can fail when destination already exists.
		var copy_err := DirAccess.copy_absolute(abs_tmp, abs_path)
		if copy_err != OK:
			return copy_err
		DirAccess.remove_absolute(abs_tmp)

	return OK


static func create_versioned_backup(source_path: String, version_tag: String) -> String:
	if not FileAccess.file_exists(source_path):
		return ""

	var backup_dir:=_backup_dir_for(source_path)
	var abs_backup_dir := ProjectSettings.globalize_path(backup_dir)
	if not DirAccess.dir_exists_absolute(abs_backup_dir):
		var mk_err := DirAccess.make_dir_recursive_absolute(abs_backup_dir)
		if mk_err != OK:
			return ""

	var safe_tag := _sanitize_tag(version_tag)
	var dest_path := backup_dir.path_join("pre_update_%s.cfg" % safe_tag)
	var abs_src := ProjectSettings.globalize_path(source_path)
	var abs_dest := ProjectSettings.globalize_path(dest_path)

	var copy_err := DirAccess.copy_absolute(abs_src, abs_dest)
	if copy_err != OK:
		return ""

	_prune_versioned_backups(backup_dir)
	return dest_path


static func _is_profile_path(path:String)->bool:
	return path==DEFAULT_SAVE_PATH or (path.is_absolute_path() and path.get_file()=="settings.cfg" and path.get_base_dir().get_file()=="Black Lotus Soviet Beta")


static func _backup_dir_for(path:String)->String:
	return BACKUP_DIR if path.begins_with("user://") else path.get_base_dir().path_join("backups")


static func _try_load(path: String) -> ConfigFile:
	if not FileAccess.file_exists(path):
		return null
	var cfg := ConfigFile.new()
	if cfg.load(path) == OK and not cfg.get_sections().is_empty():
		return cfg
	return null


static func _try_load_latest_versioned_backup(target_path: String) -> ConfigFile:
	var backup_dir:=_backup_dir_for(target_path)
	var dir := DirAccess.open(backup_dir)
	if dir == null:
		return null

	var candidates: Array[Dictionary] = []
	dir.list_dir_begin()
	var fname := dir.get_next()
	while not fname.is_empty():
		if not dir.current_is_dir() and fname.begins_with("pre_update_") and fname.ends_with(".cfg"):
			var full_path := backup_dir.path_join(fname)
			var mtime := FileAccess.get_modified_time(full_path)
			candidates.append({"path": full_path, "mtime": mtime})
		fname = dir.get_next()
	dir.list_dir_end()

	candidates.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return int(a["mtime"]) > int(b["mtime"])
	)

	for item in candidates:
		var cand_path := str(item["path"])
		var cfg := _try_load(cand_path)
		if cfg != null:
			push_warning("SafeConfigStorage: recovered '%s' from versioned backup '%s'." % [target_path, cand_path])
			return cfg
	return null


static func _prune_versioned_backups(backup_dir:String) -> void:
	var dir := DirAccess.open(backup_dir)
	if dir == null:
		return

	var files: Array[Dictionary] = []
	dir.list_dir_begin()
	var fname := dir.get_next()
	while not fname.is_empty():
		if not dir.current_is_dir() and fname.begins_with("pre_update_") and fname.ends_with(".cfg"):
			var full_path := backup_dir.path_join(fname)
			files.append({"path": full_path, "mtime": FileAccess.get_modified_time(full_path)})
		fname = dir.get_next()
	dir.list_dir_end()

	if files.size() <= MAX_VERSIONED_BACKUPS:
		return

	files.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return int(a["mtime"]) > int(b["mtime"])
	)

	for i in range(MAX_VERSIONED_BACKUPS, files.size()):
		var abs_old := ProjectSettings.globalize_path(str(files[i]["path"]))
		DirAccess.remove_absolute(abs_old)


static func _sanitize_tag(raw_tag: String) -> String:
	var cleaned := raw_tag.strip_edges()
	if cleaned.is_empty():
		return "unknown"
	var out := ""
	for i in range(cleaned.length()):
		var ch := cleaned.substr(i, 1)
		var code := ch.unicode_at(0)
		var is_alnum := (code >= 48 and code <= 57) or (code >= 65 and code <= 90) or (code >= 97 and code <= 122)
		if is_alnum or ch == "." or ch == "_" or ch == "-":
			out += ch
		else:
			out += "_"
	return out if not out.is_empty() else "unknown"
