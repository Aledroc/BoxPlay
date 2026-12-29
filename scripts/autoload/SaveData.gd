extends Node

signal settings_changed
signal sound_setting_changed(is_active: bool)
signal music_setting_changed(is_active: bool)
signal bestiary_updated(monster_id: String, kill_count: int, is_new_unlock: bool)
signal trophies_updated(samples: Dictionary)
signal rank_updated(new_rank: int, total_xp: int, newly_unlocked: Array)
signal upgrades_updated(item_id: String, new_level: int)
signal modification_acquired(item_name:String, modification_name:String, level:int)

const PROFILE_STORAGE=preload("res://scripts/util/PlayerProfileStorage.gd")
const CONTROL_PROFILE=preload("res://scripts/util/ControlProfile.gd")
var SAVE_PATH: String = PROFILE_STORAGE.get_profile_path()
const SAVE_SCHEMA_VERSION: int = 2
const CONTROLS_VERSION: int = 2
const PROGRESS_VERSION: int = 2

# Audio
var sound_active: bool = true:
	set(val):
		sound_active = val
		sound_setting_changed.emit(val)
		if has_node("/root/SoundManager"):
			get_node("/root/SoundManager").sound_active = val

var music_active: bool = true:
	set(val):
		music_active = val
		music_setting_changed.emit(val)
		if has_node("/root/SoundManager"):
			get_node("/root/SoundManager").music_active = val

# Display / Detail
var detail: bool = true
var quality_active: bool = false
var default_quality: String = "HIGH"

# Game Rules
var difficulty: int = 0
## Difficulty level of the operations system. The mission has ten levels,
## the lobby board switches between them.
var mission_difficulty: int = 0
var game_speed: float = 1.0
var devils_active: int = 1
var collisions_active: int = 1
var damage_active: int = 1
var game_amount: int = 1
var play_count: int = 0
var username: String = ""

# Local Leaderboard / High Scores: Array of Dictionaries
# e.g. [{"name": "Player", "score": 15000, "wave": 3, "kills": 45}]
var high_scores: Array = []

# Bestiary kill counts by monster_id (unlocked when count > 0)
var bestiary_kills: Dictionary = {}
# First discovery is durable immediately; common repeat kills share a
# short bounded save window instead of rewriting the full profile per kill.
const BESTIARY_FLUSH_SECONDS:=1.0
var _bestiary_save_pending:=false
var _bestiary_save_timer:Timer

# Campaign / operations progress (rank, xp, trophies/samples, unlocks, upgrades)
var progress: Dictionary = _default_progress()
# Personal, local favorites. Never overwrite another operative's preset.
var loadout_presets:Array=[]
var selected_loadout_preset:=0

# Level selections
var level_index_single: int = 8
var level_index_coop: int = 0
var level_index_deathmatch: int = 0

# Characters
var player1_character_index: int = 3
var player2_character_index: int = 0
var view_side_deathmatch: int = 1

# Controls - Player 1 (WASD default)
# Up='W', Down='S', Left='A', Right='D', Shoot=Space, Next='E', Prev='Q'
var controls_version: int = CONTROLS_VERSION
# New personal aliases coexist with the original v2 legacy fields so
# existing profiles migrate without a destructive controls version bump.
var control_overrides:Dictionary={}
var p1_key_move_up: int = KEY_W
var p1_key_move_down: int = KEY_S
var p1_key_move_left: int = KEY_A
var p1_key_move_right: int = KEY_D
var p1_key_shoot: int = KEY_SPACE
var p1_key_next_weapon:int=0
var p1_key_prev_weapon:int=0

# Controls - Player 2 (Arrow keys default)
# Up=Up, Down=Down, Left=Left, Right=Right, Shoot='/', Next='.', Prev=','
var p2_key_move_up: int = KEY_UP
var p2_key_move_down: int = KEY_DOWN
var p2_key_move_left: int = KEY_LEFT
var p2_key_move_right: int = KEY_RIGHT
var p2_key_shoot: int = KEY_SLASH
var p2_key_next_weapon: int = KEY_PERIOD
var p2_key_prev_weapon: int = KEY_COMMA


func _ready() -> void:
	_bestiary_save_timer=Timer.new()
	_bestiary_save_timer.name="BestiarySaveTimer"
	_bestiary_save_timer.one_shot=true
	_bestiary_save_timer.ignore_time_scale=true
	_bestiary_save_timer.process_mode=Node.PROCESS_MODE_ALWAYS
	_bestiary_save_timer.timeout.connect(flush_bestiary_updates)
	add_child(_bestiary_save_timer)
	load_data()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		save_data(false)
	elif what == NOTIFICATION_APPLICATION_PAUSED:
		flush_bestiary_updates()

func _exit_tree()->void:
	flush_bestiary_updates()

func _schedule_bestiary_flush()->void:
	if is_instance_valid(_bestiary_save_timer) and _bestiary_save_timer.is_inside_tree() and _bestiary_save_timer.is_stopped():
		_bestiary_save_timer.start(BESTIARY_FLUSH_SECONDS)

func flush_bestiary_updates()->bool:
	if not _bestiary_save_pending:return true
	if save_data(false):return true
	# Keep the new counters in memory and retry if a transient write fails.
	_schedule_bestiary_flush()
	return false

func save_data(notify_settings:bool=true) -> bool:
	var config := SafeConfigStorage.load_config(SAVE_PATH)
	if config == null:
		config = ConfigFile.new()

	# Meta
	config.set_value("meta", "schema_version", SAVE_SCHEMA_VERSION)
	config.set_value("meta", "app_version", str(ProjectSettings.get_setting("application/config/version", "1.0.0")))
	config.set_value("meta", "last_saved_unix", int(Time.get_unix_time_from_system()))
	
	# Audio
	config.set_value("audio", "sound_active", sound_active)
	config.set_value("audio", "music_active", music_active)
	
	# Display
	config.set_value("display", "detail", detail)
	config.set_value("display", "quality_active", quality_active)
	
	# Gameplay
	config.set_value("gameplay", "difficulty", difficulty)
	config.set_value("gameplay", "mission_difficulty", mission_difficulty)
	config.set_value("gameplay", "game_speed", game_speed)
	config.set_value("gameplay", "devils_active", devils_active)
	config.set_value("gameplay", "collisions_active", collisions_active)
	config.set_value("gameplay", "damage_active", damage_active)
	config.set_value("gameplay", "game_amount", game_amount)
	config.set_value("gameplay", "play_count", play_count)
	config.set_value("gameplay", "username", username)
	config.set_value("leaderboard", "high_scores", high_scores)
	config.set_value("bestiary", "kills", bestiary_kills)

	# Progress / Trophies
	config.set_value("progress", "version", int(progress.get("version", PROGRESS_VERSION)))
	config.set_value("progress", "rank", int(progress.get("rank", 1)))
	config.set_value("progress", "xp", int(progress.get("xp", 0)))
	config.set_value("progress", "samples", progress.get("samples", {"dogtag": 0, "intel": 0, "blackbox": 0}))
	config.set_value("progress", "unlocked", progress.get("unlocked", []))
	config.set_value("progress", "upgrades", progress.get("upgrades", {}))
	config.set_value("progress", "upgrade_branches", progress.get("upgrade_branches", {}))
	config.set_value("progress", "gear_finishes", progress.get("gear_finishes", {}))
	config.set_value("progress","oyster_bar",get_oyster_bar_state().duplicate(true))
	config.set_value("loadout","presets",loadout_presets)
	config.set_value("loadout","selected",selected_loadout_preset)
	
	# Levels & Selection
	config.set_value("selection", "level_index_single", level_index_single)
	config.set_value("selection", "level_index_coop", level_index_coop)
	config.set_value("selection", "level_index_deathmatch", level_index_deathmatch)
	config.set_value("selection", "player1_character_index", player1_character_index)
	config.set_value("selection", "player2_character_index", player2_character_index)
	config.set_value("selection", "view_side_deathmatch", view_side_deathmatch)
	
	# Controls Version & Bindings
	config.set_value("controls", "controls_version", controls_version)
	config.set_value("controls","overrides",control_overrides)

	# Controls P1
	config.set_value("controls_p1", "move_up", p1_key_move_up)
	config.set_value("controls_p1", "move_down", p1_key_move_down)
	config.set_value("controls_p1", "move_left", p1_key_move_left)
	config.set_value("controls_p1", "move_right", p1_key_move_right)
	config.set_value("controls_p1", "shoot", p1_key_shoot)
	config.set_value("controls_p1", "next_weapon", p1_key_next_weapon)
	config.set_value("controls_p1", "prev_weapon", p1_key_prev_weapon)
	
	# Controls P2
	config.set_value("controls_p2", "move_up", p2_key_move_up)
	config.set_value("controls_p2", "move_down", p2_key_move_down)
	config.set_value("controls_p2", "move_left", p2_key_move_left)
	config.set_value("controls_p2", "move_right", p2_key_move_right)
	config.set_value("controls_p2", "shoot", p2_key_shoot)
	config.set_value("controls_p2", "next_weapon", p2_key_next_weapon)
	config.set_value("controls_p2", "prev_weapon", p2_key_prev_weapon)
	
	var err := SafeConfigStorage.save_config(config, SAVE_PATH)
	if err == OK:
		_bestiary_save_pending=false
		if is_instance_valid(_bestiary_save_timer):_bestiary_save_timer.stop()
		if notify_settings:settings_changed.emit()
		return true
	return false


func load_data() -> bool:
	# A reload must not discard unsaved kill counters on a write failure.
	if not flush_bestiary_updates():return false
	var config := SafeConfigStorage.load_config(SAVE_PATH)
	if config == null:
		return false

	# Create a versioned backup before migrating data from a previous app version.
	var current_app_ver := str(ProjectSettings.get_setting("application/config/version", "1.0.0"))
	var saved_app_ver := str(config.get_value("meta", "app_version", "")).strip_edges()
	var has_existing_progress := config.has_section("progress") or config.has_section("bestiary")
	if (not saved_app_ver.is_empty() and saved_app_ver != current_app_ver) or (saved_app_ver.is_empty() and has_existing_progress):
		SafeConfigStorage.create_versioned_backup(SAVE_PATH, saved_app_ver if not saved_app_ver.is_empty() else "legacy")
	
	# Audio
	sound_active = config.get_value("audio", "sound_active", sound_active)
	music_active = config.get_value("audio", "music_active", music_active)
	
	# Display
	detail = config.get_value("display", "detail", detail)
	quality_active = config.get_value("display", "quality_active", quality_active)
	
	# Gameplay
	difficulty = config.get_value("gameplay", "difficulty", difficulty)
	mission_difficulty = config.get_value("gameplay", "mission_difficulty", mission_difficulty)
	game_speed = config.get_value("gameplay", "game_speed", game_speed)
	devils_active = config.get_value("gameplay", "devils_active", devils_active)
	collisions_active = config.get_value("gameplay", "collisions_active", collisions_active)
	damage_active = config.get_value("gameplay", "damage_active", damage_active)
	game_amount = config.get_value("gameplay", "game_amount", game_amount)
	play_count = config.get_value("gameplay", "play_count", play_count)
	username = config.get_value("gameplay", "username", username)
	var raw_scores: Variant = config.get_value("leaderboard", "high_scores", [])
	high_scores = (raw_scores as Array).duplicate(true) if raw_scores is Array else []
	bestiary_kills = {}
	var raw_bestiary: Variant = config.get_value("bestiary", "kills", {})
	if raw_bestiary is Dictionary:
		for key in (raw_bestiary as Dictionary).keys():
			bestiary_kills[String(key)] = int((raw_bestiary as Dictionary)[key])

	# Progress / Trophies with safe migration for older saves
	progress = _default_progress()
	if config.has_section("progress"):
		progress["version"] = int(config.get_value("progress", "version", 1))
		progress["rank"] = int(config.get_value("progress", "rank", 1))
		progress["xp"] = int(config.get_value("progress", "xp", 0))
		var raw_samples: Variant = config.get_value("progress", "samples", {})
		if raw_samples is Dictionary:
			var s_dict: Dictionary = progress["samples"]
			for k in (raw_samples as Dictionary).keys():
				s_dict[String(k)] = maxi(0, int((raw_samples as Dictionary)[k]))
			for k in ["dogtag", "intel", "blackbox"]:
				if not s_dict.has(k):
					s_dict[k] = 0
		var raw_unlocked: Variant = config.get_value("progress", "unlocked", [])
		if raw_unlocked is Array:
			progress["unlocked"] = (raw_unlocked as Array).duplicate()
		var raw_upgrades: Variant = config.get_value("progress", "upgrades", {})
		if raw_upgrades is Dictionary:
			progress["upgrades"] = (raw_upgrades as Dictionary).duplicate()
		var raw_branches: Variant = config.get_value("progress", "upgrade_branches", {})
		if raw_branches is Dictionary:
			progress["upgrade_branches"] = (raw_branches as Dictionary).duplicate()
		var raw_finishes:Variant=config.get_value("progress","gear_finishes",{})
		if raw_finishes is Dictionary:progress["gear_finishes"]=(raw_finishes as Dictionary).duplicate()
	
	_migrate_progression_unlocks()
	progress["oyster_bar"]=_sanitize_oyster_state(config.get_value("progress","oyster_bar",{}))
	var raw_presets:Variant=config.get_value("loadout","presets",[])
	loadout_presets=(raw_presets as Array).duplicate(true) if raw_presets is Array else []
	selected_loadout_preset=clampi(int(config.get_value("loadout","selected",0)),0,2)
	# Levels & Selection
	level_index_single = config.get_value("selection", "level_index_single", level_index_single)
	level_index_coop = config.get_value("selection", "level_index_coop", level_index_coop)
	level_index_deathmatch = config.get_value("selection", "level_index_deathmatch", level_index_deathmatch)
	player1_character_index = config.get_value("selection", "player1_character_index", player1_character_index)
	player2_character_index = config.get_value("selection", "player2_character_index", player2_character_index)
	view_side_deathmatch = config.get_value("selection", "view_side_deathmatch", view_side_deathmatch)
	
	# Migrate legacy arrow-key P1 defaults (v1 / missing version) to WASD P1 / Arrows P2 (v2)
	var saved_controls_version: int = config.get_value("controls", "controls_version", 1)
	if saved_controls_version < CONTROLS_VERSION:
		reset_controls_to_defaults()
		save_data()
		return true

	controls_version = saved_controls_version
	control_overrides=CONTROL_PROFILE.sanitize(config.get_value("controls","overrides",{}))

	# Controls P1
	p1_key_move_up = config.get_value("controls_p1", "move_up", p1_key_move_up)
	p1_key_move_down = config.get_value("controls_p1", "move_down", p1_key_move_down)
	p1_key_move_left = config.get_value("controls_p1", "move_left", p1_key_move_left)
	p1_key_move_right = config.get_value("controls_p1", "move_right", p1_key_move_right)
	p1_key_shoot = config.get_value("controls_p1", "shoot", p1_key_shoot)
	p1_key_next_weapon = config.get_value("controls_p1", "next_weapon", p1_key_next_weapon)
	p1_key_prev_weapon = config.get_value("controls_p1", "prev_weapon", p1_key_prev_weapon)
	# E remains interaction, Q is no longer an inventory cycle shortcut.
	if p1_key_next_weapon in [KEY_Q,KEY_E]:p1_key_next_weapon=0
	if p1_key_prev_weapon in [KEY_Q,KEY_E]:p1_key_prev_weapon=0
	
	# Controls P2
	p2_key_move_up = config.get_value("controls_p2", "move_up", p2_key_move_up)
	p2_key_move_down = config.get_value("controls_p2", "move_down", p2_key_move_down)
	p2_key_move_left = config.get_value("controls_p2", "move_left", p2_key_move_left)
	p2_key_move_right = config.get_value("controls_p2", "move_right", p2_key_move_right)
	p2_key_shoot = config.get_value("controls_p2", "shoot", p2_key_shoot)
	p2_key_next_weapon = config.get_value("controls_p2", "next_weapon", p2_key_next_weapon)
	p2_key_prev_weapon = config.get_value("controls_p2", "prev_weapon", p2_key_prev_weapon)
	
	settings_changed.emit()
	return true


func reset_controls_to_defaults() -> void:
	control_overrides.clear()
	controls_version = CONTROLS_VERSION
	p1_key_move_up = KEY_W
	p1_key_move_down = KEY_S
	p1_key_move_left = KEY_A
	p1_key_move_right = KEY_D
	p1_key_shoot = KEY_SPACE
	p1_key_next_weapon=0
	p1_key_prev_weapon=0

	p2_key_move_up = KEY_UP
	p2_key_move_down = KEY_DOWN
	p2_key_move_left = KEY_LEFT
	p2_key_move_right = KEY_RIGHT
	p2_key_shoot = KEY_SLASH
	p2_key_next_weapon = KEY_PERIOD
	p2_key_prev_weapon = KEY_COMMA


func reset_data() -> void:
	# Reset defaults
	sound_active = true
	music_active = true
	detail = true
	quality_active = false
	difficulty = 0
	mission_difficulty = 0
	game_speed = 1.0
	devils_active = 1
	collisions_active = 1
	damage_active = 1
	game_amount = 1
	play_count = 0
	username = ""
	high_scores = []
	level_index_single = 8
	level_index_coop = 0
	level_index_deathmatch = 0
	player1_character_index = 3
	player2_character_index = 0
	view_side_deathmatch = 1
	
	reset_controls_to_defaults()
	
	save_data()


## Add a new high score entry and persist it
func add_high_score(player_name: String, score_val: int, wave_num: int = 1, kills_count: int = 0) -> void:
	var entry: Dictionary = {
		"name": player_name if not player_name.is_empty() else "Player",
		"score": score_val,
		"wave": wave_num,
		"kills": kills_count
	}
	high_scores.append(entry)
	# Sort descending by score
	high_scores.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return a.get("score", 0) > b.get("score", 0)
	)
	# Keep top 10
	if high_scores.size() > 10:
		high_scores = high_scores.slice(0, 10)
	save_data()


## Retrieve current local high score table
func get_high_scores() -> Array:
	return high_scores


## Record a monster kill in the bestiary. Returns true if newly unlocked.
func record_monster_kill(monster_id: String, auto_save: bool = true) -> bool:
	if monster_id == "" or not Bestiary.has_entry(monster_id):
		return false
	var prev_kills := int(bestiary_kills.get(monster_id, 0))
	var next_kills := prev_kills + 1
	bestiary_kills[monster_id] = next_kills
	var is_new_unlock := prev_kills == 0
	if auto_save:
		_bestiary_save_pending=true
		if is_new_unlock:flush_bestiary_updates()
		else:_schedule_bestiary_flush()
	bestiary_updated.emit(monster_id, next_kills, is_new_unlock)
	return is_new_unlock


func is_monster_unlocked(monster_id: String) -> bool:
	return int(bestiary_kills.get(monster_id, 0)) > 0


func get_monster_kills(monster_id: String) -> int:
	return int(bestiary_kills.get(monster_id, 0))


func get_unlocked_bestiary_count() -> int:
	var count := 0
	for entry in Bestiary.all_entries():
		if is_monster_unlocked(String(entry.get("id", ""))):
			count += 1
	return count


func reset_bestiary(auto_save: bool = false) -> void:
	bestiary_kills.clear()
	_bestiary_save_pending=auto_save
	if is_instance_valid(_bestiary_save_timer):_bestiary_save_timer.stop()
	if auto_save:flush_bestiary_updates()


static func _default_progress() -> Dictionary:
	return {
		"version": PROGRESS_VERSION,
		"rank": 1,
		"xp": 0,
		"samples": {"dogtag": 0, "intel": 0, "blackbox": 0},
		"unlocked": [],
		"upgrades": {},
		"upgrade_branches": {},
		"gear_finishes": {}
	}


func add_trophies(counts: Dictionary, persist: bool = true) -> void:
	if not progress.has("samples") or not (progress["samples"] is Dictionary):
		progress["samples"] = {"dogtag": 0, "intel": 0, "blackbox": 0}
	var samples: Dictionary = progress["samples"]
	for k in ["dogtag", "intel", "blackbox"]:
		var add_val := maxi(0, int(counts.get(k, 0)))
		samples[k] = int(samples.get(k, 0)) + add_val
	trophies_updated.emit(samples.duplicate())
	if persist:
		save_data()


func get_trophy_count(trophy_type: String) -> int:
	if not progress.has("samples") or not (progress["samples"] is Dictionary):
		return 0
	return int((progress["samples"] as Dictionary).get(trophy_type, 0))


func get_rank() -> int:
	return ProgressionData.get_rank_for_xp(get_xp())


func get_xp() -> int:
	return maxi(0, int(progress.get("xp", 0)))


func get_rank_progress() -> Dictionary:
	return ProgressionData.get_rank_progress(get_xp())


# Preserve every previously accessible rank-gated gear item on migration,
# including rank-only calls that were never written into the old save.
func _migrate_progression_unlocks()->void:
	if int(progress.get("version",1))>=PROGRESS_VERSION:return
	var rank:=get_rank()
	var owned:Array=progress.get("unlocked",[])
	for id in StratagemData.selectable_ids():
		if int(StratagemData.LEGACY_REQUIRED_RANKS.get(id,99))<=rank and not id in owned:owned.append(id)
	for id in WeaponData.get_all_ids():
		var old_rank:=int({"flare_gun":20,"m72_law":21,"m67_recoilless":23}.get(id,WeaponData.get_weapon(id).get("rank",99)))
		if old_rank<=rank and not id in owned:owned.append(id)
	progress["unlocked"]=owned
	progress["version"]=PROGRESS_VERSION

func get_unlocked_ids() -> Array:
	if not progress.has("unlocked") or not (progress["unlocked"] is Array):
		progress["unlocked"] = []
	return (progress["unlocked"] as Array).duplicate()


func is_unlocked(item_id: String) -> bool:
	if item_id.is_empty():
		return false
	var resolved := WeaponData.resolve_id(item_id) if WeaponData.has_weapon(item_id) else item_id
	var unlocked: Array = progress.get("unlocked", []) as Array
	if unlocked.has(item_id) or unlocked.has(resolved):
		return true
	var required_rank := ProgressionData.get_required_rank_for_item(resolved)
	return get_rank() >= required_rank


# Explicit progression rewards share the same persisted ownership and the same
# local notification as rank rewards. Unrecognized or duplicate IDs are ignored.
func grant_unlocks(ids:Array,persist:bool=true)->Array:
	var owned:Array=progress.get("unlocked",[])
	var fresh:Array=[]
	for raw in ids:
		var id:=str(raw).strip_edges()
		if id.is_empty() or id in owned or ProgressionData.get_required_rank_for_item(id)>25:continue
		if is_unlocked(id):continue
		owned.append(id)
		fresh.append({"id":id,"rank":get_rank(),"name":ProgressionData.get_unlock_name(id),"kind":ProgressionData.get_unlock_kind(id)})
	progress["unlocked"]=owned
	if not fresh.is_empty():
		if persist:save_data()
		rank_updated.emit(get_rank(),get_xp(),fresh)
	return fresh

func add_xp(amount: int, persist: bool = true) -> Dictionary:
	var old_xp := get_xp()
	var old_rank := ProgressionData.get_rank_for_xp(old_xp)
	var gained := maxi(0, amount)
	var new_xp := old_xp + gained
	var new_rank := ProgressionData.get_rank_for_xp(new_xp)

	progress["xp"] = new_xp
	progress["rank"] = new_rank

	if not progress.has("unlocked") or not (progress["unlocked"] is Array):
		progress["unlocked"] = []
	var unlocked: Array = progress["unlocked"]
	var newly_unlocked: Array = []

	if new_rank > old_rank:
		for r in range(old_rank + 1, new_rank + 1):
			var rank_unlocks := ProgressionData.get_unlocks_for_rank(r)
			for uid in rank_unlocks:
				if not uid.is_empty() and not unlocked.has(uid):
					unlocked.append(uid)
					newly_unlocked.append({
						"rank": r,
						"id": uid,
						"name": ProgressionData.get_unlock_name(uid),
						"kind": ProgressionData.get_unlock_kind(uid)
					})

	rank_updated.emit(new_rank, new_xp, newly_unlocked.duplicate())
	if persist:
		save_data()

	return {
		"old_rank": old_rank,
		"new_rank": new_rank,
		"old_xp": old_xp,
		"new_xp": new_xp,
		"xp_gained": gained,
		"ranked_up": new_rank > old_rank,
		"newly_unlocked": newly_unlocked
	}


func get_upgrade_level(item_id: String) -> int:
	if not progress.has("upgrades") or not (progress["upgrades"] is Dictionary):
		progress["upgrades"] = {}
	return maxi(0, int((progress["upgrades"] as Dictionary).get(item_id, 0)))


func set_upgrade_level(item_id: String, level: int, persist: bool = true) -> void:
	if not progress.has("upgrades") or not (progress["upgrades"] is Dictionary):
		progress["upgrades"] = {}
	var clamped_level := maxi(0, level)
	(progress["upgrades"] as Dictionary)[item_id] = clamped_level
	if clamped_level==0 and progress.get("gear_finishes",{}) is Dictionary:(progress.get("gear_finishes",{}) as Dictionary).erase(item_id)
	upgrades_updated.emit(item_id, clamped_level)
	if persist:
		save_data()


func get_upgrade_branch(item_id: String) -> String:
	if not progress.has("upgrade_branches") or not (progress["upgrade_branches"] is Dictionary):
		progress["upgrade_branches"] = {}
	return String((progress["upgrade_branches"] as Dictionary).get(item_id, ""))


func set_upgrade_branch(item_id: String, branch_id: String, persist: bool = true) -> void:
	if not progress.has("upgrade_branches") or not (progress["upgrade_branches"] is Dictionary):
		progress["upgrade_branches"] = {}
	var branches: Dictionary = progress["upgrade_branches"]
	if branch_id.is_empty():
		branches.erase(item_id)
	else:
		branches[item_id] = branch_id
	if persist:
		save_data()


# Presentation preference only. Availability is validated by GearFinishArt.
func get_gear_finish(key:String)->String:
	var stored:Variant=progress.get("gear_finishes",{})
	return str(stored.get(key,"base")) if stored is Dictionary else "base"


func set_gear_finish(key:String,finish:String,persist:bool=true)->bool:
	if not progress.get("gear_finishes",{}) is Dictionary:progress["gear_finishes"]={}
	if not progress.has("gear_finishes"):progress["gear_finishes"]={}
	var stored:Dictionary=progress["gear_finishes"]
	var had:=stored.has(key)
	var before:Variant=stored.get(key)
	if finish=="base":stored.erase(key)
	else:stored[key]=finish
	if persist and not save_data():
		if had:stored[key]=before
		else:stored.erase(key)
		return false
	return true


func has_trophies(cost: Dictionary) -> bool:
	for k in ["dogtag", "intel", "blackbox"]:
		var need := maxi(0, int(cost.get(k, 0)))
		if need > 0 and get_trophy_count(k) < need:
			return false
	return true


func spend_trophies(cost: Dictionary, persist: bool = true) -> bool:
	if not has_trophies(cost):
		return false
	if not progress.has("samples") or not (progress["samples"] is Dictionary):
		progress["samples"] = {"dogtag": 0, "intel": 0, "blackbox": 0}
	var samples: Dictionary = progress["samples"]
	for k in ["dogtag", "intel", "blackbox"]:
		var need := maxi(0, int(cost.get(k, 0)))
		if need > 0:
			samples[k] = maxi(0, int(samples.get(k, 0)) - need)
	trophies_updated.emit(samples.duplicate())
	if persist:
		save_data()
	return true


static func _oyster_counter(raw:Variant)->int:
	if raw is int or raw is float:
		if is_finite(float(raw)):return maxi(0,int(raw))
	return 0

static func _sanitize_oyster_state(raw:Variant)->Dictionary:
	var source:Dictionary=raw if raw is Dictionary else {}
	var wins:=_oyster_counter(source.get("wins",0))
	var used:=mini(OysterLoreData.MAX_MUGS_PER_LOBBY,_oyster_counter(source.get("mugs_used",0)))
	var intoxication:=mini(used,_oyster_counter(source.get("intoxication_mugs",used)))
	# Profiles saved after the old sober drink kept an unusable allowance.
	if intoxication==0:used=0
	var buff_id:=str(source.get("active_buff",""))
	if used==0 or OysterLoreData.get_buff(buff_id).is_empty():buff_id=""
	var read_map:Dictionary={}
	var raw_map:Variant=source.get("read_chapters",{})
	if raw_map is Dictionary:
		for npc in OysterLoreData.NPCS:
			var id:String=npc.id
			var chapters:Array=npc.chapters
			var old:Variant=raw_map.get(id,[])
			var valid:Array=[]
			if old is Array:
				for index in old:
					if index is int and index>=0 and index<chapters.size() and index<=wins and not valid.has(index):valid.append(index)
			if not valid.is_empty():read_map[id]=valid
	return {"wins":wins,"mugs_used":used,"intoxication_mugs":intoxication,"mugs_reset_at_win":mini(wins,_oyster_counter(source.get("mugs_reset_at_win",wins))),"active_buff":buff_id,"read_chapters":read_map}

func get_oyster_bar_state() -> Dictionary:
	var current:Variant=progress.get("oyster_bar",{})
	if not current is Dictionary or not current.has_all(["wins","mugs_used","intoxication_mugs","mugs_reset_at_win","active_buff","read_chapters"]):
		progress["oyster_bar"]=_sanitize_oyster_state(current)
	return progress["oyster_bar"]


func get_oyster_available_chapter(npc_id: String) -> int:
	if str(OysterLoreData.get_npc(npc_id).get("id",""))!=npc_id:return -1
	var st := get_oyster_bar_state()
	var wins := maxi(0, int(st.get("wins", 0)))
	var read_map: Dictionary = st.get("read_chapters", {})
	var read_list: Array = read_map.get(npc_id, []) if read_map.get(npc_id) is Array else []
	var npc := OysterLoreData.get_npc(npc_id)
	var chapters: Array = npc.get("chapters", [])
	var max_unlocked := mini(chapters.size() - 1, wins)
	for i in range(max_unlocked + 1):
		if not read_list.has(i):
			return i
	return -1


func mark_oyster_chapter_read(npc_id: String, chapter_idx: int, persist: bool = true) -> void:
	if chapter_idx<0 or chapter_idx!=get_oyster_available_chapter(npc_id):return
	var st := get_oyster_bar_state()
	var read_map: Dictionary = st["read_chapters"]
	var read_list: Array = read_map.get(npc_id, []) if read_map.get(npc_id) is Array else []
	if not read_list.has(chapter_idx):
		read_list.append(chapter_idx)
	read_map[npc_id] = read_list
	st["read_chapters"] = read_map
	if persist:
		save_data()


func get_oyster_mugs_used() -> int:
	var st := get_oyster_bar_state()
	return maxi(0, int(st.get("mugs_used", 0)))


func get_oyster_intoxication()->int:
	return clampi(int(get_oyster_bar_state().get("intoxication_mugs",0)),0,OysterLoreData.MAX_MUGS_PER_LOBBY)

func consume_oyster_beer(drink_id:String,persist:bool=true,shared_order:bool=false)->int:
	var drink:=OysterLoreData.get_drink(drink_id)
	if str(drink.id)!=drink_id:return -1
	if not shared_order and not OysterLoreData.unlocked_at_rank(drink_id,get_rank()):return -1
	if not OysterLoreData.is_sober_drink(drink_id):return consume_oyster_drink(str(drink.buff_id),persist)
	var st:=get_oyster_bar_state()
	var previous:=st.duplicate(true)
	st["intoxication_mugs"]=0
	st["mugs_used"]=0
	st["active_buff"]=""
	if persist and not save_data():
		progress["oyster_bar"]=previous
		return -1
	return 0

func consume_oyster_mug(persist: bool = true) -> int:
	var st := get_oyster_bar_state()
	var used := get_oyster_mugs_used()
	if used < OysterLoreData.MAX_MUGS_PER_LOBBY:
		used += 1
		st["mugs_used"] = used
		st["intoxication_mugs"]=mini(used,get_oyster_intoxication()+1)
		if persist:
			save_data()
	return used


# Claim a mug and its visual effect as one profile transaction.
func consume_oyster_drink(buff_id:String,persist:bool=true)->int:
	if OysterLoreData.get_buff(buff_id).is_empty():return -1
	var st:=get_oyster_bar_state()
	var used:=get_oyster_mugs_used()
	if used>=OysterLoreData.MAX_MUGS_PER_LOBBY:return -1
	var previous:=st.duplicate(true)
	st["mugs_used"]=used+1
	st["intoxication_mugs"]=mini(used+1,get_oyster_intoxication()+1)
	st["active_buff"]=buff_id
	if persist and not save_data():
		progress["oyster_bar"]=previous
		return -1
	return used+1

func get_oyster_active_buff() -> String:
	return String(get_oyster_bar_state().get("active_buff", ""))


func set_oyster_active_buff(buff_id: String, persist: bool = true) -> void:
	var st := get_oyster_bar_state()
	st["active_buff"] = buff_id
	if persist:
		save_data()


func record_oyster_operation_win(persist: bool = true) -> void:
	var st := get_oyster_bar_state()
	var wins := maxi(0, int(st.get("wins", 0))) + 1
	st["wins"] = wins
	st["mugs_used"] = 0
	st["intoxication_mugs"]=0
	st["mugs_reset_at_win"] = wins
	st["active_buff"]=""
	if persist:
		save_data()


# Only a confirmed extraction of this local operative opens a new chapter.
# Live callers invoke this once under the mission's existing completion guard.
func record_oyster_operation_result(success:bool,evacuated_slots:Variant,local_slot:int,persist:bool=true)->bool:
	if not success or local_slot<1 or local_slot>4 or not evacuated_slots is Array:return false
	if not evacuated_slots.has(local_slot):return false
	record_oyster_operation_win(persist)
	return true
