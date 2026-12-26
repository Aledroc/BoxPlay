extends RefCounted
## Audio is selected by a safe filename, never a remote URL or path.
const PUBLIC_DIR := "res://assets/sounds/radio_music"
const FORMATS := ["ogg","mp3","wav"]
const PROFILE = preload("res://scripts/util/PlayerProfileStorage.gd")

static func personal_dir() -> String:
	var documents := PROFILE.get_documents_dir()
	return documents.path_join("Black Lotus").path_join("Music") if not documents.is_empty() else "user://Music"

static func tracks() -> Dictionary:
	var out:Dictionary={}
	for filename in ResourceLoader.list_directory(PUBLIC_DIR):
		if filename.get_extension().to_lower() in FORMATS and not filename.contains("/") and not filename.contains("\\"):
			out[filename]=PUBLIC_DIR.path_join(filename)
	var path:=personal_dir()
	var local_files:=DirAccess.get_files_at(path) if DirAccess.dir_exists_absolute(ProjectSettings.globalize_path(path)) else PackedStringArray()
	for filename in local_files:
		if filename.get_extension().to_lower() in FORMATS and not out.has(filename):
			out[filename]=path.path_join(filename)
	return out

static func ids() -> Array:
	var result:=tracks().keys()
	result.sort_custom(func(a,b):return str(a).naturalnocasecmp_to(str(b))<0)
	return result

static func title(id:String) -> String:
	return id.get_basename() if not id.is_empty() else "ВЫКЛЮЧЕНО"

static func next(current:String) -> String:
	var all:=ids()
	if all.is_empty():return ""
	return str(all[posmod(all.find(current)+1,all.size())])

static func load_track(id:String) -> AudioStream:
	var path:String=tracks().get(id,"")
	if path.is_empty():return null
	if path.begins_with("res://"):return ResourceLoader.load(path) as AudioStream
	match path.get_extension().to_lower():
		"ogg":return AudioStreamOggVorbis.load_from_file(path)
		"mp3":return AudioStreamMP3.load_from_file(path)
		"wav":return AudioStreamWAV.load_from_file(path)
	return null
