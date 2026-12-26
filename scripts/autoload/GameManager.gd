extends Node

signal state_changed(old_state: State, new_state: State)
signal world_started(world_node: Node)
signal world_ended(complete_state: String)

enum State {
	INIT,
	INTRO,
	MAIN,
	SELECT_WORLD,
	SELECT_WORLD_SINGLE,
	SELECT_WORLD_COOP,
	SELECT_WORLD_DEATHMATCH,
	LOADING_WORLD,
	INIT_WORLD,
	RUN_WORLD,
	DEBRIEF,
	DEBRIEF_WINNER
}

enum GameMode {
	SINGLE,
	COOP,
	DEATHMATCH
}

const DEFAULT_FPS: int = 25

# Current state
var current_state: State = State.INIT
var previous_state: State = State.INIT
var return_select_world_state: State = State.SELECT_WORLD_SINGLE

# Game configuration & selection
var game_mode: GameMode = GameMode.SINGLE
var selected_world_index: int = 0
var world_lib_link: String = ""
var player_count: int = 1

# Runtime scores & stats
var player1_score: int = 0
var player2_score: int = 0
var winner_index: int = -1
var total_kills: int = 0
var friendly_fire_kills: int = 0
var current_wave: int = 1
var last_operation_biome := -1
var last_mission_summary: Dictionary = {}

# Compatibility aliases for tests
var score_p1: int:
	get:
		return player1_score
	set(val):
		player1_score = val

var score_p2: int:
	get:
		return player2_score
	set(val):
		player2_score = val


# Reference to currently active world instance
var current_world: Node = null

# Target framerate / speed multiplier
var game_speed_multiplier: float = 1.0


func _ready() -> void:
	# Initialize default state
	change_state(State.INTRO)


func set_game_mode(mode: GameMode) -> void:
	game_mode = mode
	match mode:
		GameMode.SINGLE:
			player_count = 1
			return_select_world_state = State.SELECT_WORLD_SINGLE
		GameMode.COOP:
			player_count = 2
			return_select_world_state = State.SELECT_WORLD_COOP
		GameMode.DEATHMATCH:
			player_count = 2
			return_select_world_state = State.SELECT_WORLD_DEATHMATCH


func change_state(new_state: State) -> void:
	if current_state == new_state and new_state != State.INIT:
		return
	
	var old_state: State = current_state
	previous_state = old_state
	current_state = new_state
	
	_on_enter_state(new_state)
	state_changed.emit(old_state, new_state)


func _on_enter_state(state: State) -> void:
	match state:
		State.INIT:
			pass
		State.INTRO:
			pass
		State.MAIN:
			delete_world()
		State.SELECT_WORLD, State.SELECT_WORLD_SINGLE:
			delete_world()
			set_game_mode(GameMode.SINGLE)
		State.SELECT_WORLD_COOP:
			delete_world()
			set_game_mode(GameMode.COOP)
		State.SELECT_WORLD_DEATHMATCH:
			delete_world()
			set_game_mode(GameMode.DEATHMATCH)
		State.LOADING_WORLD:
			pass
		State.INIT_WORLD:
			if SaveData:
				game_speed_multiplier = SaveData.game_speed if SaveData.game_speed > 0.0 else 0.5
			else:
				game_speed_multiplier = 1.0
			change_state(State.RUN_WORLD)
		State.RUN_WORLD:
			pass
		State.DEBRIEF:
			var should_change_debrief := _is_world_current_scene()
			_cleanup_world_for_transition(should_change_debrief)
			if should_change_debrief:
				_transition_to_scene("res://screens/screen_debrief.tscn")
		State.DEBRIEF_WINNER:
			var should_change_winner := _is_world_current_scene()
			_cleanup_world_for_transition(should_change_winner)
			if should_change_winner:
				_transition_to_scene("res://screens/screen_winner.tscn")


func start_game(selected_level: int, mode: GameMode = GameMode.SINGLE) -> void:
	friendly_fire_kills = 0
	set_game_mode(mode)
	selected_world_index = selected_level
	change_state(State.LOADING_WORLD)


func on_world_complete(complete_state: String) -> void:
	world_ended.emit(complete_state)

	var lan_active: bool = has_node("/root/NetworkManager") and get_node("/root/NetworkManager").is_network_active()

	match complete_state:
		"quit":
			if lan_active:
				var should_change_lobby := _is_world_current_scene()
				delete_world()
				if should_change_lobby:
					_transition_to_scene("res://world/lobby_world.tscn")
			elif game_mode == GameMode.DEATHMATCH:
				change_state(return_select_world_state)
			else:
				change_state(State.DEBRIEF)
		"player dead":
			change_state(State.DEBRIEF)
		"player1 wins":
			winner_index = 0
			change_state(State.DEBRIEF_WINNER)
		"player2 wins":
			winner_index = 1
			change_state(State.DEBRIEF_WINNER)
		"draw":
			winner_index = -1
			change_state(State.DEBRIEF_WINNER)
		"error", _:
			change_state(return_select_world_state)


func set_scores(p1: int, p2: int = 0) -> void:
	player1_score = p1
	player2_score = p2


func set_debrief_pending(reason: String = "player dead") -> void:
	world_ended.emit(reason)
	var old_state := current_state
	previous_state = old_state
	current_state = State.DEBRIEF
	if old_state != State.DEBRIEF:
		state_changed.emit(old_state, State.DEBRIEF)


func go_to_debrief() -> void:
	var tree := get_tree()
	if tree:
		tree.paused = false
	_cleanup_world_for_transition(true)
	var old_state := current_state
	previous_state = old_state
	current_state = State.DEBRIEF
	if old_state != State.DEBRIEF:
		state_changed.emit(old_state, State.DEBRIEF)
	_transition_to_scene("res://screens/screen_debrief.tscn")


func delete_world() -> void:
	if current_world != null and is_instance_valid(current_world):
		if current_world.has_method("dispose"):
			current_world.dispose()
		current_world.queue_free()
		current_world = null


func _cleanup_world_for_transition(will_change_scene: bool) -> void:
	var tree := get_tree()
	if tree:
		tree.paused = false
	if current_world != null and is_instance_valid(current_world):
		if current_world.has_method("dispose"):
			current_world.dispose()
		var cs := tree.current_scene if tree else null
		if not will_change_scene or current_world != cs:
			current_world.queue_free()
		current_world = null


func _is_world_current_scene() -> bool:
	var tree := get_tree()
	if not tree:
		return false
	var cs := tree.current_scene
	return cs == null or cs == current_world or cs is WorldScene


func _transition_to_scene(scene_path: String) -> void:
	var tree := get_tree()
	if tree and ResourceLoader.exists(scene_path):
		tree.paused = false
		tree.call_deferred("change_scene_to_file", scene_path)
