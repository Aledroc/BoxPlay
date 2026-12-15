class_name ScreenIntro
extends Control

## ScreenIntro plays the Sean Cooper and CrazyMonkeyGames intro sequence
## matching CScreen_Intro.as, with any-key/click skip to ScreenMain.

@onready var logo_seancooper: TextureRect = $LogoSeanCooper
@onready var logo_crazymonkeys: TextureRect = $LogoCrazyMonkeys

var _finished: bool = false
var _tween: Tween = null


func _ready() -> void:
	_play_intro_sequence()


func _play_intro_sequence() -> void:
	if logo_seancooper == null or logo_crazymonkeys == null:
		_on_intro_finished()
		return

	logo_seancooper.visible = true
	logo_seancooper.modulate.a = 0.0
	logo_crazymonkeys.visible = false
	logo_crazymonkeys.modulate.a = 0.0

	_tween = create_tween()
	# Sequence 1: _Logo_SeanCooper (AS2 DefineSprite_194 plays 192.wav)
	_tween.tween_callback(func(): _play_intro_sfx(SoundManager.SOUND_INTRO_SEAN_1))
	_tween.tween_property(logo_seancooper, "modulate:a", 1.0, 0.25)
	_tween.tween_interval(1.2)
	_tween.tween_property(logo_seancooper, "modulate:a", 0.0, 0.25)
	_tween.tween_callback(func():
		logo_seancooper.visible = false
		logo_crazymonkeys.visible = true
		logo_crazymonkeys.scale = Vector2(0.2, 0.2)
		# Sequence 2: _Logo_CrazyMonkeys (AS2 DefineSprite_186 plays 174.wav)
		_play_intro_sfx(SoundManager.SOUND_INTRO_CMG_1)
	)
	# Sequence 2: _Logo_CrazyMonkeys
	_tween.tween_property(logo_crazymonkeys, "modulate:a", 1.0, 0.25)
	_tween.parallel().tween_property(logo_crazymonkeys, "scale", Vector2.ONE, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_tween.tween_interval(1.2)
	_tween.tween_property(logo_crazymonkeys, "modulate:a", 0.0, 0.25)
	_tween.tween_callback(_on_intro_finished)


func _play_intro_sfx(sound_id: String) -> void:
	if has_node("/root/SoundManager"):
		get_node("/root/SoundManager").play_sound(sound_id, 1.0)


func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.is_pressed() and not event.is_echo():
		_on_intro_finished()
	elif event is InputEventMouseButton and event.is_pressed():
		_on_intro_finished()


func _on_intro_finished() -> void:
	if _finished or not is_inside_tree():
		return
	_finished = true
	if _tween and _tween.is_valid():
		_tween.kill()
	if has_node("/root/SoundManager"):
		get_node("/root/SoundManager").stop_all_sfx()
	if has_node("/root/GameManager"):
		get_node("/root/GameManager").change_state(GameManager.State.MAIN)
	get_tree().change_scene_to_file("res://screens/screen_main.tscn")
