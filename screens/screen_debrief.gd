class_name ScreenDebrief
extends Control

## ScreenDebrief displays final game stats (Single & Coop modes),
## records high scores in SaveData, and provides options to retry or exit to menu.

@onready var title_label: Label = $TitleLabel
@onready var score_label: Label = $StatsContainer/ScoreLabel
@onready var zombies_killed_label: Label = $StatsContainer/ZombiesKilledLabel
@onready var wave_reached_label: Label = $StatsContainer/WaveReachedLabel
@onready var time_survived_label: Label = $StatsContainer/TimeSurvivedLabel
@onready var retry_button: BaseButton = $ButtonsContainer/RetryButton
@onready var menu_button: BaseButton = $ButtonsContainer/MenuButton
@onready var back_button: BaseButton = $BackButton

signal play_again_pressed
signal main_menu_pressed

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

var score: int = 0
var kills: int = 0
var wave: int = 1


func _ready() -> void:
	if retry_button:
		retry_button.pressed.connect(_on_retry_pressed)
	if menu_button:
		menu_button.pressed.connect(_on_menu_pressed)
	if back_button:
		back_button.pressed.connect(_on_back_pressed)

	if has_node("/root/NetworkManager"):
		var nm = get_node("/root/NetworkManager")
		if nm.is_client() and retry_button:
			retry_button.text = "LOBBY"
		if nm.is_network_active() and menu_button:
			menu_button.text = "LAN LOBBY"

	if has_node("/root/SoundManager"):
		get_node("/root/SoundManager").play_sound(SoundManager.SOUND_WORLD_END)

	if title_label:
		title_label.text = END_TEXTS[randi() % END_TEXTS.size()]

	_load_stats()
	_update_display()


func setup_debrief(p_score: int, p_kills: int = 0, p_wave: int = 1) -> void:
	score = p_score
	kills = p_kills
	wave = p_wave
	if is_inside_tree():
		_update_display()
		_record_high_score()


func _load_stats() -> void:
	if has_node("/root/GameManager"):
		var gm = get_node("/root/GameManager")
		score = gm.player1_score + gm.player2_score
		if "total_kills" in gm:
			kills = gm.total_kills
		if "current_wave" in gm:
			wave = gm.current_wave
	_record_high_score()


func _update_display() -> void:
	if score_label:
		score_label.text = "Final Score: %d" % score
	if zombies_killed_label:
		zombies_killed_label.text = "Zombies Eliminated: %d" % kills
	if wave_reached_label:
		wave_reached_label.text = "Wave Reached: %d" % wave


func _record_high_score() -> void:
	if has_node("/root/SaveData"):
		var sd = get_node("/root/SaveData")
		var p_name: String = "Player 1"
		if not sd.username.is_empty():
			p_name = sd.username
		sd.add_high_score(p_name, score, wave, kills)


func _on_retry_pressed() -> void:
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
		var world_path := "res://world/world.tscn"
		if ResourceLoader.exists(world_path):
			get_tree().change_scene_to_file(world_path)


func _on_menu_pressed() -> void:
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
	if get_tree().current_scene == self:
		var select_scene_path := "res://screens/screen_select.tscn"
		if ResourceLoader.exists(select_scene_path):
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
