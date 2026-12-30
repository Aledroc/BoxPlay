extends Node
const STORAGE=preload("res://scripts/util/PlayerProfileStorage.gd")
var n:=0
var failed:=0
func ck(ok:bool,msg:String)->void:
	n+=1;print("PROFILE ",msg," = ",ok)
	if not ok:failed+=1
func write_profile(file:String,name:String)->void:
	DirAccess.make_dir_recursive_absolute(file.get_base_dir())
	var c:=ConfigFile.new();c.set_value("profile","player_name",name);c.save(file)
func profile_name(file:String)->String:
	var c:=ConfigFile.new()
	return str(c.get_value("profile","player_name","")) if c.load(file)==OK else ""
func _ready()->void:call_deferred("run")
# Require a disposable profile root supplied by the test launcher. These
# fixtures intentionally change the profile; never run against real saves.
func fixture_is_isolated()->bool:
	var root:=OS.get_environment("BLACK_LOTUS_QA_PROFILE_ROOT").simplify_path().trim_suffix("/")
	if not root.is_absolute_path() or root.length()<12:return false
	for path in [STORAGE.get_profile_path(),STORAGE.LEGACY_PATH]:
		if not ProjectSettings.globalize_path(path).simplify_path().begins_with(root+"/"):return false
	return true
func run()->void:
	if not fixture_is_isolated():
		push_error("Use an explicit disposable BLACK_LOTUS_QA_PROFILE_ROOT and isolated OS profile paths.")
		get_tree().quit(64);return
	var args:=OS.get_cmdline_user_args()
	var phase:=str(args[0]) if not args.is_empty() else "migrate"
	var expected:=STORAGE.get_documents_dir().path_join(STORAGE.FOLDER.path_join(STORAGE.FILE_NAME))
	var sd:=get_node("/root/SaveData");var s:=get_node("/root/Settings");var im:=get_node("/root/InputManager")
	print("PROFILE_PATHS ",expected," OLD=",ProjectSettings.globalize_path(STORAGE.LEGACY_PATH)," ACTUAL=",STORAGE.get_profile_path()," RES=",ProjectSettings.globalize_path("res://"))
	ck(not STORAGE.is_fallback() and sd.SAVE_PATH==expected and s.SAVE_PATH==expected,"Both autoloads share OS Documents file")
	ck(FileAccess.file_exists(expected),"Document config exists")
	ck(s.player_skin=="mando" and sd.progress.samples.dogtag==7 and sd.progress.upgrades.pistol==2 and sd.progress.upgrade_branches.pistol=={"qa":1},"Skin, sample counts, distinct progression/upgrade metadata loaded")
	ck(sd.bestiary_kills.zombie==42 and sd.loadout_presets.size()==1 and sd.loadout_presets[0].name=="QA-PRESET","Bestiary and custom preset loaded")
	var raw:=ConfigFile.new();ck(raw.load(expected)==OK and raw.get_value("future_section","unknown","!")=="keep-me","Unknown section survives migration")
	if phase=="migrate":
		ck(s.player_name=="QA-PROFILE" and sd.progress.xp==1234 and is_equal_approx(s.master_volume,.31),"Existing name, XP and volume transferred")
		ck(im.get_control_key("p1_move_up")==KEY_I,"Existing version-2 movement alias migrated")
		ck(FileAccess.file_exists(expected+".bak") and FileAccess.file_exists(expected.get_base_dir().path_join("backups/pre_update_legacy_fixture.cfg")),"Legacy rollback/version backup copied")
		s.player_name="AFTER-INSTALL";s.master_volume=.43;sd.progress.xp=1777
		ck(sd.save_data() and s.save_settings(),"Updated profile and progress saved")
		var outcome:Dictionary=im.apply_control_binding("p1_move_up",KEY_T)
		ck(bool(outcome.get("ok",false)) and im.get_control_key("p1_move_up")==KEY_T,"Movement alias saved in shared profile")
		var backup:=SafeConfigStorage.create_versioned_backup(expected,"qa_reinstall")
		ck(backup==expected.get_base_dir().path_join("backups/pre_update_qa_reinstall.cfg") and FileAccess.file_exists(backup),"Versioned backup lives in Documents")
		# Fixture-only path edge cases; don't touch other profile folders.
		var root:=expected.get_base_dir().get_base_dir().path_join("ResolverQA")
		var old:=root.path_join("legacy/settings.cfg")
		var docs:=root.path_join("Newer")
		write_profile(old,"OLD");write_profile(docs.path_join(STORAGE.FOLDER.path_join(STORAGE.FILE_NAME)),"NEWER")
		var pick:=STORAGE.resolve_paths(docs,old)
		ck(not bool(pick.fallback) and profile_name(str(pick.path))=="NEWER" and profile_name(old)=="OLD","Never overwrite existing Documents or legacy")
		var broken:=root.path_join("Broken".path_join(STORAGE.FOLDER).path_join(STORAGE.FILE_NAME))
		DirAccess.make_dir_recursive_absolute(broken.get_base_dir())
		var bad:=FileAccess.open(broken,FileAccess.WRITE);bad.store_string("malformed???");bad.close()
		pick=STORAGE.resolve_paths(root.path_join("Broken"),old)
		ck(bool(pick.fallback) and str(pick.path)==old and FileAccess.get_file_as_string(broken)=="malformed???","Unrecoverable target remains untouched with fallback")
		var blocked:=root.path_join("FileNotFolder")
		bad=FileAccess.open(blocked,FileAccess.WRITE);bad.store_string("no folder");bad.close()
		pick=STORAGE.resolve_paths(blocked,old)
		ck(bool(pick.fallback) and FileAccess.get_file_as_string(blocked)=="no folder","Unavailable Documents safely falls back")
		var recovery_old:=root.path_join("SourceBackup/settings.cfg")
		write_profile(recovery_old+".bak","RECOVERED")
		pick=STORAGE.resolve_paths(root.path_join("Recovered"),recovery_old)
		ck(bool(pick.migrated) and profile_name(str(pick.path))=="RECOVERED" and profile_name(recovery_old+".bak")=="RECOVERED","Legacy .bak used without changing original")
		var recovery:=root.path_join("DocBackup".path_join(STORAGE.FOLDER).path_join(STORAGE.FILE_NAME))
		write_profile(recovery+".bak","DOC-BACKUP")
		pick=STORAGE.resolve_paths(root.path_join("DocBackup"),old)
		ck(not bool(pick.migrated) and str(pick.path)==recovery and SafeConfigStorage.load_config(recovery).get_value("profile","player_name")=="DOC-BACKUP","Document backup wins over stale legacy")
	else:
		ck(s.player_name=="AFTER-INSTALL" and sd.progress.xp==1777 and is_equal_approx(s.master_volume,.43),"Updated identity/XP/volume survive independent installation")
		ck(im.get_control_key("p1_move_up")==KEY_T,"Updated movement alias survives reinstall")
		ck(not FileAccess.file_exists(STORAGE.LEGACY_PATH),"Fresh appdata empty; Documents supplied profile")
	print("PROFILE_RESULT ",n-failed,"/",n);get_tree().quit(failed)
