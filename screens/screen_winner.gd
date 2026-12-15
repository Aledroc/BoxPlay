class_name ScreenWinner
extends Control

signal play_again_pressed
signal main_menu_pressed

@onready var title_label: Label = $TitleLabel
@onready var status_label: Label = $StatusLabel
@onready var winner_portrait: TextureRect = $WinnerPortrait
@onready var winner_name_label: Label = $StatsContainer/WinnerNameLabel
@onready var score_p1_label: Label = $StatsContainer/ScoreP1Label
@onready var score_p2_label: Label = $StatsContainer/ScoreP2Label
@onready var play_again_button: BaseButton = $ButtonsContainer/PlayAgainButton
@onready var main_menu_button: BaseButton = $ButtonsContainer/MainMenuButton
@onready var back_button: BaseButton = $BackButton

const END_TEXTS: Array[String] = [
	"YOU WERE EATEN!",
	"DEATH!",
	"WIMPISH!",
	"YOUR HEAD WAS RIPPED OFF!",
	"GAME OVER!",
	"LOSER!",
	"BLED TO DEATH",
	"DRAINED OF BLOOD"
]

const CHARACTER_NAMES: Array[String] = [
	"BON",
	"BIND",
	"BERT",
	"BAMBO"
]

var winner_index: int = -1 # 0 for Player 1, 1 for Player 2, -1 for Draw
var p1_score: int = 0
var p2_score: int = 0


func _ready() -> void:
	if play_again_button:
		play_again_button.pressed.connect(_on_play_again_pressed)
	if main_menu_button:
		main_menu_button.pressed.connect(_on_main_menu_pressed)
	if back_button:
		back_button.pressed.connect(_on_back_pressed)

	if has_node("/root/NetworkManager"):
		var nm = get_node("/root/NetworkManager")
		if nm.is_client() and play_again_button:
			play_again_button.text = "LOBBY"
		if nm.is_network_active() and main_menu_button:
			main_menu_button.text = "LAN LOBBY"

	_load_from_game_manager()
	_update_display()
	_play_end_sound()


func _load_from_game_manager() -> void:
	if has_node("/root/GameManager"):
		var gm = get_node("/root/GameManager")
		winner_index = gm.winner_index
		p1_score = gm.player1_score
		p2_score = gm.player2_score


func setup_winner(w_index: int, score1: int = 0, score2: int = 0) -> void:
	winner_index = w_index
	p1_score = score1
	p2_score = score2
	if is_inside_tree():
		_update_display()


func _update_display() -> void:
	if status_label:
		status_label.text = END_TEXTS[randi() % END_TEXTS.size()]

	var char_name := ""
	var char_idx := 0
	if winner_index == 0:
		if title_label:
			title_label.text = "PLAYER 1 WINS"
		char_idx = _get_character_index(1)
		char_name = _get_character_name(1)
		if winner_name_label:
			winner_name_label.text = "PLAYER 1 WINS! (" + char_name + ")"
	elif winner_index == 1:
		if title_label:
			title_label.text = "PLAYER 2 WINS"
		char_idx = _get_character_index(2)
		char_name = _get_character_name(2)
		if winner_name_label:
			winner_name_label.text = "PLAYER 2 WINS! (" + char_name + ")"
	else:
		if title_label:
			title_label.text = "DRAW!"
		if winner_name_label:
			winner_name_label.text = "MUTUAL DESTRUCTION!"

	if winner_portrait:
		var p_path := "res://assets/screens/winner_char_%d.png" % clampi(char_idx, 0, 3)
		if ResourceLoader.exists(p_path):
			winner_portrait.texture = load(p_path)
		winner_portrait.visible = (winner_index == 0 or winner_index == 1)

	if score_p1_label:
		score_p1_label.text = "Player 1 Score: %d" % p1_score
	if score_p2_label:
		score_p2_label.text = "Player 2 Score: %d" % p2_score


func _get_character_index(player_num: int) -> int:
	var char_idx: int = 0
	if has_node("/root/SaveData"):
		var sd = get_node("/root/SaveData")
		char_idx = sd.player1_character_index if player_num == 1 else sd.player2_character_index
	return clampi(char_idx, 0, CHARACTER_NAMES.size() - 1)


func _get_character_name(player_num: int) -> String:
	var char_idx := _get_character_index(player_num)
	return CHARACTER_NAMES[char_idx]


func _play_end_sound() -> void:
	if has_node("/root/SoundManager"):
		get_node("/root/SoundManager").play_sound(SoundManager.SOUND_WORLD_END)


func _on_play_again_pressed() -> void:
	if has_node("/root/SoundManager"):
		get_node("/root/SoundManager").play_sound(SoundManager.SOUND_WORLD_END)

	play_again_pressed.emit()

	if has_node("/root/NetworkManager"):
		var nm = get_node("/root/NetworkManager")
		if nm.is_host() and nm.get_connected_peer_count() > 0:
			nm.start_lan_match(nm.synced_mode, nm.synced_world_index, nm.synced_difficulty)
			return
		elif nm.is_network_active():
			if get_tree().current_scene == self:
				get_tree().change_scene_to_file("res://screens/screen_lan_lobby.tscn")
			return

	if has_node("/root/GameManager"):
		get_node("/root/GameManager").change_state(GameManager.State.LOADING_WORLD)

	if get_tree().current_scene == self:
		var room_path := "res://world/world.tscn"
		if ResourceLoader.exists(room_path):
			get_tree().change_scene_to_file(room_path)


func _on_main_menu_pressed() -> void:
	if has_node("/root/SoundManager"):
		get_node("/root/SoundManager").play_sound(SoundManager.SOUND_WORLD_END)

	main_menu_pressed.emit()

	if has_node("/root/NetworkManager"):
		var nm = get_node("/root/NetworkManager")
		if nm.is_network_active():
			if get_tree().current_scene == self:
				get_tree().change_scene_to_file("res://screens/screen_lan_lobby.tscn")
			return

	if has_node("/root/GameManager"):
		get_node("/root/GameManager").change_state(GameManager.State.MAIN)

	var select_scene_path := "res://screens/screen_select.tscn"
	if ResourceLoader.exists(select_scene_path) and get_tree().current_scene == self:
		get_tree().change_scene_to_file(select_scene_path)


func _on_back_pressed() -> void:
	if has_node("/root/SoundManager"):
		get_node("/root/SoundManager").play_sound(SoundManager.SOUND_WORLD_END)

	main_menu_pressed.emit()

	if has_node("/root/NetworkManager"):
		var nm = get_node("/root/NetworkManager")
		if nm.is_network_active():
			nm.disconnect_network()

	if has_node("/root/GameManager"):
		get_node("/root/GameManager").change_state(GameManager.State.MAIN)

	if get_tree().current_scene == self:
		get_tree().change_scene_to_file("res://screens/screen_main.tscn")
