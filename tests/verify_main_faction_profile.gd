extends Node
const STORAGE=preload("res://scripts/util/PlayerProfileStorage.gd")
var failed:=false
func ck(ok:bool,msg:String)->void:
 print("MAIN_PROFILE ",msg," = ",ok)
 if not ok:failed=true
func _ready()->void:run.call_deferred()
func run()->void:
 var root:=OS.get_environment("BLACK_LOTUS_QA_PROFILE_ROOT").simplify_path().trim_suffix("/")
 var path:=ProjectSettings.globalize_path(STORAGE.get_profile_path()).simplify_path()
 if not root.is_absolute_path() or root.length()<12 or not path.begins_with(root+"/"):
  push_error("Disposable QA profile required");get_tree().quit(64);return
 var sd:=get_node("/root/SaveData");var settings:=get_node("/root/Settings");var im:=get_node("/root/InputManager")
 var expected:=STORAGE.get_documents_dir().path_join("Black Lotus/settings.cfg")
 ck(ProjectSettings.get_setting("application/config/name")=="Black Lotus" and ProjectSettings.get_setting("application/config/version")=="1.4.18" and OS.get_user_data_dir().ends_with("Godot/app_userdata/Boxhead 2Play"),"stable application identity and historical directory")
 ck(sd.SAVE_PATH==expected and settings.SAVE_PATH==expected and not STORAGE.is_fallback(),"stable Documents shared path")
 ck(settings.player_name=="QA-STABLE" and sd.progress.xp==1234 and int(sd.progress.samples.dogtag)==7 and is_equal_approx(settings.master_volume,.31),"old stable name, XP, samples and settings loaded")
 ck(im.get_control_key("p1_move_up")==KEY_I,"existing control binding")
 var config:=ConfigFile.new();ck(config.load(expected)==OK and config.get_value("future_section","unknown","")=="keep-me","custom section preserved")
 ck(sd.save_data() and settings.save_settings(),"stable profile remains writable")
 config=ConfigFile.new();ck(config.load(expected)==OK and config.get_value("future_section","unknown","")=="keep-me" and int(config.get_value("progress","xp",0))==1234,"save roundtrip does not reset progression")
 var backup:=SafeConfigStorage.create_versioned_backup(expected,"main_merge_qa")
 ck(backup==expected.get_base_dir().path_join("backups/pre_update_main_merge_qa.cfg") and FileAccess.file_exists(backup),"versioned stable backup works")
 print("MAIN_PROFILE_RESULT failed=",failed)
 get_tree().quit(1 if failed else 0)
