class_name ScreenMain
extends Control

## ScreenMain matches the clean Boxhead 2Play main menu (ad-free):
## - Single Play -> State_SelectWorld_Single
## - Cooperative -> State_SelectWorld_Coop
## - Death Match -> State_SelectWorld_DeathMatch
## - LAN Multiplayer -> screen_lan_lobby.tscn (Radmin VPN / Hamachi)
## - Instructions -> Instructions modal

@onready var single_player_button: TextureButton = $MenuContainer/SinglePlayerButton
@onready var coop_button: TextureButton = $MenuContainer/CoopButton
@onready var deathmatch_button: TextureButton = $MenuContainer/DeathMatchButton
@onready var lan_multiplayer_button: Button = $MenuContainer/LanMultiplayerButton
@onready var instructions_button: TextureButton = $MenuContainer/InstructionsButton
@onready var settings_button: Button = $MenuContainer/SettingsButton
@onready var check_updates_button: Button = $CheckUpdatesButton

@onready var instructions_overlay: ColorRect = $InstructionsOverlay
@onready var close_instructions_button: Button = $InstructionsOverlay/Panel/Margin/VBox/CloseInstructionsButton


func _ready() -> void:
	if has_node("/root/GameManager"):
		get_node("/root/GameManager").change_state(GameManager.State.MAIN)

	if single_player_button:
		single_player_button.pressed.connect(_on_single_player_pressed)
	if coop_button:
		coop_button.pressed.connect(_on_coop_pressed)
	if deathmatch_button:
		deathmatch_button.pressed.connect(_on_deathmatch_pressed)
	if lan_multiplayer_button:
		lan_multiplayer_button.pressed.connect(_on_lan_multiplayer_pressed)
	if instructions_button:
		instructions_button.pressed.connect(_on_instructions_pressed)
	if settings_button:
		settings_button.pressed.connect(_on_settings_pressed)
	if check_updates_button:
		check_updates_button.pressed.connect(_on_check_updates_pressed)

	if close_instructions_button:
		close_instructions_button.pressed.connect(_on_close_instructions)


func _play_click() -> void:
	if has_node("/root/SoundManager"):
		get_node("/root/SoundManager").play_sound(SoundManager.SOUND_CLICK)


func _go_to_select(mode: GameManager.GameMode) -> void:
	if has_node("/root/SoundManager"):
		# AS2 CScreen_Main.as:64 -> CSound.mSamples.Click (World.End.wav)
		get_node("/root/SoundManager").play_sound(SoundManager.SOUND_WORLD_END)
	if has_node("/root/GameManager"):
		var gm = get_node("/root/GameManager")
		gm.set_game_mode(mode)
		match mode:
			GameManager.GameMode.SINGLE:
				gm.change_state(GameManager.State.SELECT_WORLD_SINGLE)
			GameManager.GameMode.COOP:
				gm.change_state(GameManager.State.SELECT_WORLD_COOP)
			GameManager.GameMode.DEATHMATCH:
				gm.change_state(GameManager.State.SELECT_WORLD_DEATHMATCH)
	get_tree().change_scene_to_file("res://screens/screen_select.tscn")


func _on_single_player_pressed() -> void:
	_go_to_select(GameManager.GameMode.SINGLE)


func _on_coop_pressed() -> void:
	_go_to_select(GameManager.GameMode.COOP)


func _on_deathmatch_pressed() -> void:
	_go_to_select(GameManager.GameMode.DEATHMATCH)


func _on_lan_multiplayer_pressed() -> void:
	if has_node("/root/SoundManager"):
		get_node("/root/SoundManager").play_sound(SoundManager.SOUND_WORLD_END)
	get_tree().change_scene_to_file("res://screens/screen_lan_lobby.tscn")


func _on_settings_pressed() -> void:
	_play_click()
	get_tree().change_scene_to_file("res://screens/screen_settings.tscn")


func _on_check_updates_pressed() -> void:
	_play_click()
	if has_node("/root/Updater"):
		get_node("/root/Updater").check_for_updates(true)


func _on_instructions_pressed() -> void:
	_play_click()
	if instructions_overlay:
		instructions_overlay.visible = true


func _on_close_instructions() -> void:
	_play_click()
	if instructions_overlay:
		instructions_overlay.visible = false


func _input(event: InputEvent) -> void:
	if instructions_overlay and instructions_overlay.visible and event.is_action_pressed("ui_cancel"):
		_on_close_instructions()
