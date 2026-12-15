extends Node

signal settings_changed
signal sound_setting_changed(is_active: bool)
signal music_setting_changed(is_active: bool)

const SAVE_PATH: String = "user://settings.cfg"
const CONTROLS_VERSION: int = 2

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
var p1_key_move_up: int = KEY_W
var p1_key_move_down: int = KEY_S
var p1_key_move_left: int = KEY_A
var p1_key_move_right: int = KEY_D
var p1_key_shoot: int = KEY_SPACE
var p1_key_next_weapon: int = KEY_E
var p1_key_prev_weapon: int = KEY_Q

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
	load_data()


func save_data() -> bool:
	var config := ConfigFile.new()
	# Preserve sections/keys managed by other autoloads (e.g. Settings)
	config.load(SAVE_PATH)
	
	# Audio
	config.set_value("audio", "sound_active", sound_active)
	config.set_value("audio", "music_active", music_active)
	
	# Display
	config.set_value("display", "detail", detail)
	config.set_value("display", "quality_active", quality_active)
	
	# Gameplay
	config.set_value("gameplay", "difficulty", difficulty)
	config.set_value("gameplay", "game_speed", game_speed)
	config.set_value("gameplay", "devils_active", devils_active)
	config.set_value("gameplay", "collisions_active", collisions_active)
	config.set_value("gameplay", "damage_active", damage_active)
	config.set_value("gameplay", "game_amount", game_amount)
	config.set_value("gameplay", "play_count", play_count)
	config.set_value("gameplay", "username", username)
	config.set_value("leaderboard", "high_scores", high_scores)
	
	# Levels & Selection
	config.set_value("selection", "level_index_single", level_index_single)
	config.set_value("selection", "level_index_coop", level_index_coop)
	config.set_value("selection", "level_index_deathmatch", level_index_deathmatch)
	config.set_value("selection", "player1_character_index", player1_character_index)
	config.set_value("selection", "player2_character_index", player2_character_index)
	config.set_value("selection", "view_side_deathmatch", view_side_deathmatch)
	
	# Controls Version & Bindings
	config.set_value("controls", "controls_version", controls_version)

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
	
	var err := config.save(SAVE_PATH)
	if err == OK:
		settings_changed.emit()
		return true
	return false


func load_data() -> bool:
	var config := ConfigFile.new()
	var err := config.load(SAVE_PATH)
	if err != OK:
		return false
	
	# Audio
	sound_active = config.get_value("audio", "sound_active", sound_active)
	music_active = config.get_value("audio", "music_active", music_active)
	
	# Display
	detail = config.get_value("display", "detail", detail)
	quality_active = config.get_value("display", "quality_active", quality_active)
	
	# Gameplay
	difficulty = config.get_value("gameplay", "difficulty", difficulty)
	game_speed = config.get_value("gameplay", "game_speed", game_speed)
	devils_active = config.get_value("gameplay", "devils_active", devils_active)
	collisions_active = config.get_value("gameplay", "collisions_active", collisions_active)
	damage_active = config.get_value("gameplay", "damage_active", damage_active)
	game_amount = config.get_value("gameplay", "game_amount", game_amount)
	play_count = config.get_value("gameplay", "play_count", play_count)
	username = config.get_value("gameplay", "username", username)
	high_scores = config.get_value("leaderboard", "high_scores", [])
	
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

	# Controls P1
	p1_key_move_up = config.get_value("controls_p1", "move_up", p1_key_move_up)
	p1_key_move_down = config.get_value("controls_p1", "move_down", p1_key_move_down)
	p1_key_move_left = config.get_value("controls_p1", "move_left", p1_key_move_left)
	p1_key_move_right = config.get_value("controls_p1", "move_right", p1_key_move_right)
	p1_key_shoot = config.get_value("controls_p1", "shoot", p1_key_shoot)
	p1_key_next_weapon = config.get_value("controls_p1", "next_weapon", p1_key_next_weapon)
	p1_key_prev_weapon = config.get_value("controls_p1", "prev_weapon", p1_key_prev_weapon)
	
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
	controls_version = CONTROLS_VERSION
	p1_key_move_up = KEY_W
	p1_key_move_down = KEY_S
	p1_key_move_left = KEY_A
	p1_key_move_right = KEY_D
	p1_key_shoot = KEY_SPACE
	p1_key_next_weapon = KEY_E
	p1_key_prev_weapon = KEY_Q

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
