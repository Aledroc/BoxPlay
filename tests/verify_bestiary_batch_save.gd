extends Node
var sd:Node
var failures:=0
var notifications:=0
var path:="user://bestiary_batch_qa.cfg"
func check(ok:bool,label:String)->void:
	print("BESTIARY_BATCH ",label," ok=",ok)
	if not ok:failures+=1
func disk_count()->int:
	var cfg:=ConfigFile.new()
	if cfg.load(path)!=OK:return -1
	return int(cfg.get_value("bestiary","kills",{}).get("zombie",0))
func _ready()->void:run.call_deferred()
func run()->void:
	sd=get_node("/root/SaveData")
	var backup_path:String=sd.SAVE_PATH
	var backup:Dictionary=sd.bestiary_kills.duplicate()
	for p in [path,path+".bak"]:
		if FileAccess.file_exists(p):DirAccess.remove_absolute(ProjectSettings.globalize_path(p))
	sd.SAVE_PATH=path
	sd.reset_bestiary(false)
	sd.save_data()
	sd.settings_changed.connect(func():notifications+=1)
	var before:=Time.get_ticks_usec()
	for i in 200:sd.record_monster_kill("zombie")
	var duration:=float(Time.get_ticks_usec()-before)/1000.
	var baseline:=OS.get_cmdline_user_args().has("--baseline")
	print("BESTIARY_BATCH_PROFILE baseline=",baseline," ms=",duration," settings_signals=",notifications," on_disk=",disk_count()," in_memory=",sd.get_monster_kills("zombie"))
	if baseline:
		check(notifications==200 and disk_count()==200,"baseline rewrites profile and remaps input on every kill")
	else:
		check(sd.get_monster_kills("zombie")==200 and disk_count()==1 and notifications==0,"first unlock durable, 199 counts buffered, no control resets")
		await get_tree().create_timer(1.3,true).timeout
		check(disk_count()==200 and notifications==0,"single timed flush persists all kills")
		for i in 5:sd.record_monster_kill("zombie")
		get_node("/root/GameManager")._cleanup_world_for_transition(false)
		check(disk_count()==205 and notifications==0,"scene transition immediately persists pending kills")
		for i in 3:sd.record_monster_kill("zombie")
		check(sd.load_data() and disk_count()==208 and sd.get_monster_kills("zombie")==208,"reload safely flushes before reading")
		for i in 2:sd.record_monster_kill("zombie")
		sd.save_data()
		check(disk_count()==210 and notifications==2,"explicit settings save includes progression and retains settings notification")
		var blocked:=path+".blocked"
		var f:=FileAccess.open(blocked,FileAccess.WRITE);f.store_string("not a directory");f.close()
		sd.SAVE_PATH=blocked+"/settings.cfg"
		sd.record_monster_kill("zombie")
		check(not sd.load_data() and sd.get_monster_kills("zombie")==211,"failed flush preserves in-memory counters")
		sd.SAVE_PATH=path
		check(sd.flush_bestiary_updates() and disk_count()==211,"retry recovers all pending progress")
		DirAccess.remove_absolute(ProjectSettings.globalize_path(blocked))
	sd.SAVE_PATH=backup_path;sd.bestiary_kills=backup
	for p in [path,path+".bak"]:
		if FileAccess.file_exists(p):DirAccess.remove_absolute(ProjectSettings.globalize_path(p))
	print("BESTIARY_BATCH_RESULT failures=",failures)
	get_tree().quit(1 if failures else 0)
