class_name PlayerProfileStorage
extends RefCounted

## One location for the complete personal game profile. The OS chooses
## Documents (including a redirected/localized Windows Documents folder).
## The beta-only user:// directory is the sole fallback and migration source.
## Never load or copy stable Documents or stable app-data implicitly.
const LEGACY_PATH:="user://settings.cfg"
const FOLDER:="Black Lotus Soviet Beta"
const FILE_NAME:="settings.cfg"
static var _active:Dictionary={}

static func get_profile_path()->String:
	if _active.is_empty():_active=resolve_paths(get_documents_dir(),LEGACY_PATH)
	return str(_active.path)

# System API first (known-folder redirection on Windows). Minimal Unix
# installations may omit xdg-user-dir; respect the standard per-user XDG
# setting without invoking a shell or interpreting commands.
static func get_documents_dir()->String:
	var native:=OS.get_system_dir(OS.SYSTEM_DIR_DOCUMENTS)
	if not native.is_empty() and native.is_absolute_path():return native
	if OS.get_name() not in ["Linux","FreeBSD","NetBSD","OpenBSD","BSD"]:return ""
	var home:=OS.get_environment("HOME")
	if home.is_empty() or not home.is_absolute_path():return ""
	var cfg_dir:=OS.get_environment("XDG_CONFIG_HOME")
	if cfg_dir.is_empty() or not cfg_dir.is_absolute_path():cfg_dir=home.path_join(".config")
	var cfg_file:=cfg_dir.path_join("user-dirs.dirs")
	if FileAccess.file_exists(cfg_file):
		for line in FileAccess.get_file_as_string(cfg_file).split("\n"):
			var entry:=line.strip_edges()
			if not entry.begins_with("XDG_DOCUMENTS_DIR="):continue
			var value:=entry.trim_prefix("XDG_DOCUMENTS_DIR=").strip_edges()
			if not (value.begins_with("\"") and value.ends_with("\"")):return ""
			value=value.substr(1,value.length()-2)
			if value=="$HOME":return home
			if value.begins_with("$HOME/"):value=home.path_join(value.trim_prefix("$HOME/"))
			return value if value.is_absolute_path() and not "$" in value and not "`" in value else ""
	return home.path_join("Documents")

static func get_status()->String:
	get_profile_path()
	return str(_active.status)

static func is_fallback()->bool:
	get_profile_path()
	return bool(_active.fallback)

static func _fallback(legacy_path:String,reason:String)->Dictionary:
	push_warning("Black Lotus Soviet Beta profile: "+reason+"; using previous local profile path.")
	return {"path":legacy_path,"fallback":true,"migrated":false,"status":"Документы недоступны: "+reason+". Сохранения остаются в прежней локальной папке."}

static func _valid_config(path:String)->bool:
	if not FileAccess.file_exists(path):return false
	var cfg:=ConfigFile.new()
	return cfg.load(path)==OK and not cfg.get_sections().is_empty()

static func _backups_dir(path:String)->String:
	return "user://backups" if path==LEGACY_PATH else path.get_base_dir().path_join("backups")

static func _valid_versioned_backups(path:String)->Array[String]:
	var out:Array[String]=[]
	var folder:=ProjectSettings.globalize_path(_backups_dir(path)).simplify_path()
	var dir:=DirAccess.open(folder)
	if dir==null:return out
	for name in dir.get_files():
		if name.begins_with("pre_update_") and name.ends_with(".cfg"):
			var file:=folder.path_join(name)
			if _valid_config(file):out.append(file)
	out.sort_custom(func(a,b):return FileAccess.get_modified_time(a)>FileAccess.get_modified_time(b))
	return out

static func _find_valid_source(path:String)->String:
	if _valid_config(path):return path
	if _valid_config(path+".bak"):return path+".bak"
	var backups:=_valid_versioned_backups(path)
	return backups[0] if not backups.is_empty() else ""

static func _can_write_folder(folder:String)->bool:
	# Only our uniquely named probe is ever removed; never edit a profile
	# just to check the destination's permissions.
	var probe:=folder.path_join(".profile_write_%d_%d.tmp"%[OS.get_process_id(),Time.get_ticks_usec()])
	var file:=FileAccess.open(probe,FileAccess.WRITE)
	if file==null:return false
	file.store_8(1);file.close()
	return DirAccess.remove_absolute(ProjectSettings.globalize_path(probe))==OK

static func _copy_missing_valid(source:String,dest:String)->bool:
	if FileAccess.file_exists(dest):return true
	if not _valid_config(source):return false
	var absolute_dir:=ProjectSettings.globalize_path(dest.get_base_dir())
	if not DirAccess.dir_exists_absolute(absolute_dir) and DirAccess.make_dir_recursive_absolute(absolute_dir)!=OK:return false
	return DirAccess.copy_absolute(ProjectSettings.globalize_path(source),ProjectSettings.globalize_path(dest))==OK and _valid_config(dest)

static func resolve_paths(documents:String,legacy_path:String)->Dictionary:
	# Explicit path arguments allow disposable-profile tests. Production
	# calls only the OS-selected Documents and the exact former profile.
	if documents.strip_edges().is_empty() or not documents.is_absolute_path():
		return _fallback(legacy_path,"папка не найдена")
	var folder:=documents.path_join(FOLDER)
	var target:=folder.path_join(FILE_NAME)
	if not DirAccess.dir_exists_absolute(folder) and DirAccess.make_dir_recursive_absolute(folder)!=OK:
		return _fallback(legacy_path,"не удалось создать "+FOLDER)
	if not _can_write_folder(folder):return _fallback(legacy_path,"нет доступа к папке")
	var status:="Сохранения: Документы / "+FOLDER
	if FileAccess.file_exists(target):
		# Documents is authoritative once it exists: never replace it with a
		# legacy file, even if an old build wrote to its previous location.
		# A corrupt one can be recovered by ordinary backup handling; without
		# a valid backup, stay on the old path rather than destroying it.
		if _find_valid_source(target).is_empty():return _fallback(legacy_path,"существующий профиль не читается")
		return {"path":target,"fallback":false,"migrated":false,"status":status}
	# Ordinary Documents .bak/versioned recovery takes priority over an old
	# user:// copy if the main file is absent after an interrupted save.
	if not _find_valid_source(target).is_empty():
		return {"path":target,"fallback":false,"migrated":false,"status":status+" · восстановление из резервной копии"}
	var source:=_find_valid_source(legacy_path)
	if source.is_empty():return {"path":target,"fallback":false,"migrated":false,"status":status}
	# Serialize just the one-time transfer between two game launches. This
	# way they cannot overwrite each other's newly created Documents file.
	var lock:=folder.path_join(".profile_migration_lock")
	if DirAccess.make_dir_absolute(lock)!=OK:
		if _valid_config(target):return {"path":target,"fallback":false,"migrated":false,"status":status}
		return _fallback(legacy_path,"перенос профиля уже выполняется")
	var migrated:=false
	var failed:=false
	if not FileAccess.file_exists(target):
		var temp:=folder.path_join(".settings_migration_%d.tmp"%OS.get_process_id())
		var err:=DirAccess.copy_absolute(ProjectSettings.globalize_path(source),temp)
		if err==OK and _valid_config(temp):
			# Check again while we own the migration lock. Leave an existing
			# target untouched, including a newer save from another session.
			if not FileAccess.file_exists(target):
				migrated=DirAccess.rename_absolute(temp,target)==OK and _valid_config(target)
				failed=not migrated
			elif not _valid_config(target):failed=true
		else:failed=true
		if FileAccess.file_exists(temp):DirAccess.remove_absolute(temp)
		if migrated:
			_copy_missing_valid(legacy_path+".bak",target+".bak")
			for backup in _valid_versioned_backups(legacy_path):
				_copy_missing_valid(backup,_backups_dir(target).path_join(backup.get_file()))
	DirAccess.remove_absolute(lock)
	if failed:return _fallback(legacy_path,"перенос не завершён; исходный профиль сохранён")
	return {"path":target,"fallback":false,"migrated":migrated,"status":status+(" · прежняя копия сохранена" if migrated else "")}
