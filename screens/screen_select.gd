class_name ScreenSelect
extends Control

## ScreenSelect matches DefineSprite_359_Screen_SelectWorld & CScreen_SelectWorld.as:
## - Characters (index 0..3): BON, BIND, BERT, BAMBO
## - 18 Rooms (room_0001..room_0018): BOXY .. BIG ONE
## - Options & Controls modals synced with SaveData
## - Single-spawn WorldScene launch coordinated with world.gd

const CHARACTERS: Array[Dictionary] = [
	{"name": "BON", "texture": "res://assets/screens/char_card_0.png"},
	{"name": "BIND", "texture": "res://assets/screens/char_card_1.png"},
	{"name": "BERT", "texture": "res://assets/screens/char_card_2.png"},
	{"name": "BAMBO", "texture": "res://assets/screens/char_card_3.png"}
]

const ROOM_NAMES: Array[String] = [
	"BOXY", "BUTTONS", "MAZEY", "GLADIATOR", "STRIP", "TIGHT",
	"COLUMNS", "CASTLE", "BIG BOXY", "RECTY", "PATCHY", "FOREST BOX",
	"TIGHT 2", "MASSIVE", "THIN LINE", "4 CASTLES", "THE STRIPS", "BIG ONE"
]

var AVAILABLE_ROOMS: Array[Dictionary] = []

var current_mode: GameManager.GameMode = GameManager.GameMode.SINGLE
var p1_char_idx: int = 3 # BAMBO default matching SaveData.gd
var p2_char_idx: int = 0 # BON default matching SaveData.gd
var selected_room_idx: int = 0

# Node references
@onready var back_button: TextureButton = $BackButton
@onready var mode_single_btn: Button = $ModeBar/ModeSingle
@onready var mode_coop_btn: Button = $ModeBar/ModeCoop
@onready var mode_deathmatch_btn: Button = $ModeBar/ModeDeathmatch

@onready var objective_title: Label = $ObjectiveBox/ObjectiveTitle
@onready var objective_subtitle: Label = $ObjectiveBox/ObjectiveSubtitle

@onready var p1_container: Control = $CharactersColumn/P1Container
@onready var p1_prev_btn: TextureButton = $CharactersColumn/P1Container/P1PrevBtn
@onready var p1_next_btn: TextureButton = $CharactersColumn/P1Container/P1NextBtn
@onready var p1_avatar: TextureRect = $CharactersColumn/P1Container/P1Card/P1Avatar
@onready var p1_name_label: Label = $CharactersColumn/P1Container/P1Card/P1NameLabel

@onready var p2_container: Control = $CharactersColumn/P2Container
@onready var p2_prev_btn: TextureButton = $CharactersColumn/P2Container/P2PrevBtn
@onready var p2_next_btn: TextureButton = $CharactersColumn/P2Container/P2NextBtn
@onready var p2_avatar: TextureRect = $CharactersColumn/P2Container/P2Card/P2Avatar
@onready var p2_name_label: Label = $CharactersColumn/P2Container/P2Card/P2NameLabel

@onready var map_prev_btn: TextureButton = $LevelSelection/MapPrevBtn
@onready var map_next_btn: TextureButton = $LevelSelection/MapNextBtn
@onready var map_preview: TextureRect = $LevelSelection/LevelCardFrame/MapPreview
@onready var room_counter_label: Label = $LevelSelection/LevelCardFrame/CounterBadge/RoomCounterLabel
@onready var room_name_label: Label = $LevelSelection/LevelCardFrame/NameBanner/RoomNameLabel
@onready var start_button: TextureButton = $LevelSelection/LevelCardFrame/StartButton
@onready var click_to_play_btn: Button = $LevelSelection/ClickToPlayButton
@onready var map_list: ItemList = $MapList

@onready var options_button: TextureButton = $OptionsButton
@onready var controls_button: TextureButton = $ControlsButton
@onready var options_overlay: ColorRect = $OptionsOverlay
@onready var controls_overlay: ColorRect = $ControlsOverlay
@onready var p1_controls_label: Label = $ControlsOverlay/Panel/Margin/VBox/Columns/P1Controls
@onready var p2_controls_label: Label = $ControlsOverlay/Panel/Margin/VBox/Columns/P2Controls

@onready var more_games_button: TextureButton = $MoreGamesButton
@onready var seancooper_button: TextureButton = $SeanCooperButton
@onready var halloween_button: TextureButton = $HalloweenButton
@onready var therooms_button: TextureButton = $TheRoomsButton
@onready var morerooms_button: TextureButton = $MoreRoomsButton
@onready var series_button: TextureButton = $SeriesButton


func _init() -> void:
	AVAILABLE_ROOMS.clear()
	for i in range(ROOM_NAMES.size()):
		var num_str := "%04d" % (i + 1)
		AVAILABLE_ROOMS.append({
			"name": ROOM_NAMES[i],
			"code": "room_%s" % num_str,
			"scene": "res://world/rooms/room_%s.tscn" % num_str,
			"preview": "res://assets/screens/thumbs/room_%s.png" % num_str
		})


func _ready() -> void:
	if has_node("/root/GameManager"):
		var gm = get_node("/root/GameManager")
		current_mode = gm.game_mode
		if gm.selected_world_index >= 0 and gm.selected_world_index < AVAILABLE_ROOMS.size():
			selected_room_idx = gm.selected_world_index

	if has_node("/root/SaveData"):
		var sd = get_node("/root/SaveData")
		p1_char_idx = clampi(sd.player1_character_index, 0, CHARACTERS.size() - 1)
		p2_char_idx = clampi(sd.player2_character_index, 0, CHARACTERS.size() - 1)

	if mode_single_btn:
		mode_single_btn.pressed.connect(func(): _set_mode(GameManager.GameMode.SINGLE))
	if mode_coop_btn:
		mode_coop_btn.pressed.connect(func(): _set_mode(GameManager.GameMode.COOP))
	if mode_deathmatch_btn:
		mode_deathmatch_btn.pressed.connect(func(): _set_mode(GameManager.GameMode.DEATHMATCH))

	if p1_prev_btn:
		p1_prev_btn.pressed.connect(func(): _cycle_character(1, -1))
	if p1_next_btn:
		p1_next_btn.pressed.connect(func(): _cycle_character(1, 1))
	if p2_prev_btn:
		p2_prev_btn.pressed.connect(func(): _cycle_character(2, -1))
	if p2_next_btn:
		p2_next_btn.pressed.connect(func(): _cycle_character(2, 1))

	if map_prev_btn:
		map_prev_btn.pressed.connect(func(): _cycle_room(-1))
	if map_next_btn:
		map_next_btn.pressed.connect(func(): _cycle_room(1))

	if back_button:
		back_button.pressed.connect(_on_back_pressed)
	if start_button:
		start_button.pressed.connect(_on_start_pressed)
	if click_to_play_btn:
		click_to_play_btn.pressed.connect(_on_start_pressed)

	if options_button:
		options_button.pressed.connect(_on_options_open)
	if controls_button:
		controls_button.pressed.connect(_on_controls_open)

	_setup_map_list()
	_setup_options_modal()
	_setup_controls_modal()

	_bind_external(more_games_button, "http://www.crazymonkeygames.com")
	_bind_external(seancooper_button, "http://www.games.seantcooper.com")
	_bind_external(halloween_button, "http://www.crazymonkeygames.com/Boxhead-A-Halloween-Special.html")
	_bind_external(therooms_button, "http://www.crazymonkeygames.com/Boxhead-The-Rooms.html")
	_bind_external(morerooms_button, "http://www.crazymonkeygames.com/Boxhead-More-Rooms.html")
	_bind_external(series_button, "http://www.crazymonkeygames.com")

	_update_ui()


func _bind_external(btn: TextureButton, url: String) -> void:
	if btn == null:
		return
	btn.pressed.connect(func():
		_play_click()
		OS.shell_open(url)
	)


func _setup_map_list() -> void:
	if not map_list:
		return
	map_list.clear()
	for room in AVAILABLE_ROOMS:
		map_list.add_item("%s (%s)" % [room["name"], room["code"]])
	selected_room_idx = clampi(selected_room_idx, 0, AVAILABLE_ROOMS.size() - 1)
	map_list.select(selected_room_idx)
	if not map_list.item_selected.is_connected(_on_map_selected):
		map_list.item_selected.connect(_on_map_selected)


func _cycle_room(delta: int) -> void:
	var count := AVAILABLE_ROOMS.size()
	if count == 0:
		return
	_on_map_selected((selected_room_idx + delta + count) % count)


func _on_map_selected(idx: int) -> void:
	_play_click()
	selected_room_idx = clampi(idx, 0, AVAILABLE_ROOMS.size() - 1)
	if map_list and map_list.item_count > selected_room_idx:
		map_list.select(selected_room_idx)
	if has_node("/root/GameManager"):
		get_node("/root/GameManager").selected_world_index = selected_room_idx
	_update_room_ui()


func _play_click() -> void:
	if has_node("/root/SoundManager"):
		get_node("/root/SoundManager").play_sound(SoundManager.SOUND_CLICK)


func _set_mode(new_mode: GameManager.GameMode) -> void:
	_play_click()
	current_mode = new_mode
	if has_node("/root/GameManager"):
		get_node("/root/GameManager").set_game_mode(new_mode)
	_update_ui()


func _cycle_character(player_num: int, delta: int) -> void:
	_play_click()
	var count := CHARACTERS.size()
	if player_num == 1:
		p1_char_idx = (p1_char_idx + delta + count) % count
	else:
		p2_char_idx = (p2_char_idx + delta + count) % count

	if has_node("/root/SaveData"):
		var sd = get_node("/root/SaveData")
		sd.player1_character_index = p1_char_idx
		sd.player2_character_index = p2_char_idx

	_update_character_ui()


func _update_character_ui() -> void:
	var p1_info := CHARACTERS[p1_char_idx]
	if p1_name_label:
		p1_name_label.text = p1_info["name"]
	if p1_avatar and ResourceLoader.exists(p1_info["texture"]):
		p1_avatar.texture = load(p1_info["texture"])

	var p2_info := CHARACTERS[p2_char_idx]
	if p2_name_label:
		p2_name_label.text = p2_info["name"]
	if p2_avatar and ResourceLoader.exists(p2_info["texture"]):
		p2_avatar.texture = load(p2_info["texture"])


func _update_ui() -> void:
	if mode_single_btn:
		mode_single_btn.modulate = Color(1.0, 0.85, 0.85) if current_mode == GameManager.GameMode.SINGLE else Color(0.7, 0.7, 0.7)
	if mode_coop_btn:
		mode_coop_btn.modulate = Color(1.0, 0.85, 0.85) if current_mode == GameManager.GameMode.COOP else Color(0.7, 0.7, 0.7)
	if mode_deathmatch_btn:
		mode_deathmatch_btn.modulate = Color(1.0, 0.85, 0.85) if current_mode == GameManager.GameMode.DEATHMATCH else Color(0.7, 0.7, 0.7)

	match current_mode:
		GameManager.GameMode.SINGLE:
			if objective_title:
				objective_title.text = "OBJECTIVE KILL ZOMBIES"
			if objective_subtitle:
				objective_subtitle.text = "REWARDS: Earn up to 10 new weapons and 90+ upgrades via multiple Zombie kills!"
			if p1_container:
				p1_container.position.y = 68.0
			if p2_container:
				p2_container.visible = false
		GameManager.GameMode.COOP:
			if objective_title:
				objective_title.text = "OBJECTIVE KILL ZOMBIES"
			if objective_subtitle:
				objective_subtitle.text = "REWARDS: Earn up to 10 new weapons and 90+ upgrades via multiple Zombie kills!"
			if p1_container:
				p1_container.position.y = 4.0
			if p2_container:
				p2_container.visible = true
		GameManager.GameMode.DEATHMATCH:
			if objective_title:
				objective_title.text = "OBJECTIVE KILL EACH OTHER"
			if objective_subtitle:
				objective_subtitle.text = "Access to all weapons at the start and pickup boxes to activate the weapon!"
			if p1_container:
				p1_container.position.y = 4.0
			if p2_container:
				p2_container.visible = true

	_update_character_ui()
	_update_room_ui()


func _update_room_ui() -> void:
	if selected_room_idx >= 0 and selected_room_idx < AVAILABLE_ROOMS.size():
		var room := AVAILABLE_ROOMS[selected_room_idx]
		if room_name_label:
			room_name_label.text = room["name"]
		if room_counter_label:
			room_counter_label.text = " %d/%d " % [selected_room_idx + 1, AVAILABLE_ROOMS.size()]
		if map_preview and ResourceLoader.exists(room["preview"]):
			map_preview.texture = load(room["preview"])


func _setup_options_modal() -> void:
	var vbox := options_overlay.get_node_or_null("Panel/Margin/VBox")
	if vbox == null:
		return
	var close_btn := vbox.get_node_or_null("FooterBtns/CloseOptionsBtn") as Button
	var reset_btn := vbox.get_node_or_null("FooterBtns/ResetOptionsBtn") as Button
	if close_btn:
		close_btn.pressed.connect(func():
			_play_click()
			options_overlay.visible = false
		)
	if reset_btn:
		reset_btn.pressed.connect(func():
			_play_click()
			if has_node("/root/SaveData"):
				var sd = get_node("/root/SaveData")
				sd.difficulty = 0
				sd.collisions_active = 1
				sd.devils_active = 1
				sd.damage_active = 1
				sd.game_speed = 1.0
				sd.game_amount = 1
			_refresh_options_buttons()
		)

	_bind_opt_group(vbox, "DiffRow", ["Diff0", "Diff1", "Diff2", "Diff3"], "difficulty", [0, 1, 2, 3])
	_bind_opt_group(vbox, "CollRow", ["Coll0", "Coll1"], "collisions_active", [0, 1])
	_bind_opt_group(vbox, "DevilRow", ["Devil0", "Devil1"], "devils_active", [0, 1])
	_bind_opt_group(vbox, "FireRow", ["Fire0", "Fire1"], "damage_active", [0, 1])
	_bind_opt_group(vbox, "SpeedRow", ["Speed0", "Speed1", "Speed2"], "game_speed", [0.5, 1.0, 2.0])
	_bind_opt_group(vbox, "FragsRow", ["Frag0", "Frag1", "Frag2", "Frag3"], "game_amount", [0, 1, 2, 3])
	_refresh_options_buttons()


func _bind_opt_group(vbox: Node, row_name: String, btn_names: Array, sd_field: String, values: Array) -> void:
	var row := vbox.get_node_or_null(row_name)
	if row == null:
		return
	for i in range(btn_names.size()):
		var btn := row.get_node_or_null(btn_names[i]) as Button
		if btn:
			var val = values[i]
			btn.pressed.connect(func():
				_play_click()
				if has_node("/root/SaveData"):
					get_node("/root/SaveData").set(sd_field, val)
				_refresh_options_buttons()
			)


func _refresh_options_buttons() -> void:
	if not has_node("/root/SaveData") or options_overlay == null:
		return
	var sd = get_node("/root/SaveData")
	var vbox := options_overlay.get_node_or_null("Panel/Margin/VBox")
	if vbox == null:
		return
	_highlight_opt_group(vbox, "DiffRow", ["Diff0", "Diff1", "Diff2", "Diff3"], sd.difficulty, [0, 1, 2, 3])
	_highlight_opt_group(vbox, "CollRow", ["Coll0", "Coll1"], sd.collisions_active, [0, 1])
	_highlight_opt_group(vbox, "DevilRow", ["Devil0", "Devil1"], sd.devils_active, [0, 1])
	_highlight_opt_group(vbox, "FireRow", ["Fire0", "Fire1"], sd.damage_active, [0, 1])
	_highlight_opt_group(vbox, "SpeedRow", ["Speed0", "Speed1", "Speed2"], sd.game_speed, [0.5, 1.0, 2.0])
	_highlight_opt_group(vbox, "FragsRow", ["Frag0", "Frag1", "Frag2", "Frag3"], sd.game_amount, [0, 1, 2, 3])


func _highlight_opt_group(vbox: Node, row_name: String, btn_names: Array, current_val, values: Array) -> void:
	var row := vbox.get_node_or_null(row_name)
	if row == null:
		return
	for i in range(btn_names.size()):
		var btn := row.get_node_or_null(btn_names[i]) as Button
		if btn:
			var active: bool = (current_val == values[i])
			btn.modulate = Color(1.0, 0.25, 0.25, 1.0) if active else Color(0.95, 0.72, 0.72, 1.0)


func _setup_controls_modal() -> void:
	var close_btn := controls_overlay.get_node_or_null("Panel/Margin/VBox/CloseControlsBtn") as Button
	if close_btn:
		close_btn.pressed.connect(func():
			_play_click()
			controls_overlay.visible = false
		)
	_refresh_controls_labels()


func _format_key_label(key_code: int) -> String:
	match key_code:
		KEY_UP: return "CURSOR UP"
		KEY_DOWN: return "CURSOR DOWN"
		KEY_LEFT: return "CURSOR LEFT"
		KEY_RIGHT: return "CURSOR RIGHT"
		KEY_SPACE: return "SPACE"
		KEY_SLASH: return "'/'"
		KEY_PERIOD: return "'.'"
		KEY_COMMA: return "','"
		_: return "'%s'" % OS.get_keycode_string(key_code as Key)


func _refresh_controls_labels() -> void:
	var p1_up: int = KEY_W
	var p1_down: int = KEY_S
	var p1_left: int = KEY_A
	var p1_right: int = KEY_D
	var p1_fire: int = KEY_SPACE
	var p1_next: int = KEY_E
	var p1_prev: int = KEY_Q

	var p2_up: int = KEY_UP
	var p2_down: int = KEY_DOWN
	var p2_left: int = KEY_LEFT
	var p2_right: int = KEY_RIGHT
	var p2_fire: int = KEY_SLASH
	var p2_next: int = KEY_PERIOD
	var p2_prev: int = KEY_COMMA

	if has_node("/root/SaveData"):
		var sd = get_node("/root/SaveData")
		p1_up = sd.p1_key_move_up
		p1_down = sd.p1_key_move_down
		p1_left = sd.p1_key_move_left
		p1_right = sd.p1_key_move_right
		p1_fire = sd.p1_key_shoot
		p1_next = sd.p1_key_next_weapon
		p1_prev = sd.p1_key_prev_weapon

		p2_up = sd.p2_key_move_up
		p2_down = sd.p2_key_move_down
		p2_left = sd.p2_key_move_left
		p2_right = sd.p2_key_move_right
		p2_fire = sd.p2_key_shoot
		p2_next = sd.p2_key_next_weapon
		p2_prev = sd.p2_key_prev_weapon

	if p1_controls_label:
		p1_controls_label.text = (
			"PLAYER 1 CONTROLS:\n"
			+ "MOVE UP: %s\n" % _format_key_label(p1_up)
			+ "MOVE DOWN: %s\n" % _format_key_label(p1_down)
			+ "MOVE LEFT: %s\n" % _format_key_label(p1_left)
			+ "MOVE RIGHT: %s\n" % _format_key_label(p1_right)
			+ "SHOOT/USE: %s / LMB\n" % _format_key_label(p1_fire)
			+ "NEXT WEAPON: %s\n" % _format_key_label(p1_next)
			+ "PREV WEAPON: %s" % _format_key_label(p1_prev)
		)

	if p2_controls_label:
		p2_controls_label.text = (
			"PLAYER 2 CONTROLS:\n"
			+ "MOVE UP: %s\n" % _format_key_label(p2_up)
			+ "MOVE DOWN: %s\n" % _format_key_label(p2_down)
			+ "MOVE LEFT: %s\n" % _format_key_label(p2_left)
			+ "MOVE RIGHT: %s\n" % _format_key_label(p2_right)
			+ "SHOOT/USE: %s\n" % _format_key_label(p2_fire)
			+ "NEXT WEAPON: %s\n" % _format_key_label(p2_next)
			+ "PREV WEAPON: %s" % _format_key_label(p2_prev)
		)


func _on_options_open() -> void:
	_play_click()
	_refresh_options_buttons()
	if options_overlay:
		options_overlay.visible = true


func _on_controls_open() -> void:
	_play_click()
	_refresh_controls_labels()
	if p2_controls_label:
		p2_controls_label.modulate.a = 0.35 if current_mode == GameManager.GameMode.SINGLE else 1.0
	if controls_overlay:
		controls_overlay.visible = true


func _on_back_pressed() -> void:
	if has_node("/root/SoundManager"):
		# AS2 CScreen.as:16 -> CSound.mSamples.Click (World.End.wav)
		get_node("/root/SoundManager").play_sound(SoundManager.SOUND_WORLD_END)
	get_tree().change_scene_to_file("res://screens/screen_main.tscn")


func _on_start_pressed() -> void:
	if has_node("/root/SoundManager"):
		# AS2 CScreen_SelectWorld.as:161 -> CSound.mSamples.Click (World.End.wav)
		get_node("/root/SoundManager").play_sound(SoundManager.SOUND_WORLD_END)

	if has_node("/root/GameManager"):
		var gm = get_node("/root/GameManager")
		gm.set_game_mode(current_mode)
		gm.selected_world_index = selected_room_idx
		gm.change_state(GameManager.State.INIT_WORLD)

	if has_node("/root/SaveData"):
		var sd = get_node("/root/SaveData")
		sd.player1_character_index = p1_char_idx
		sd.player2_character_index = p2_char_idx
		match current_mode:
			GameManager.GameMode.SINGLE:
				sd.level_index_single = selected_room_idx
			GameManager.GameMode.COOP:
				sd.level_index_coop = selected_room_idx
			GameManager.GameMode.DEATHMATCH:
				sd.level_index_deathmatch = selected_room_idx

	var world_packed := preload("res://world/world.tscn")
	var world_inst := world_packed.instantiate() as WorldScene

	var room_res_path: String = AVAILABLE_ROOMS[selected_room_idx]["scene"]
	var room_packed: PackedScene = null
	if ResourceLoader.exists(room_res_path):
		room_packed = load(room_res_path) as PackedScene
	if not room_packed:
		room_packed = load("res://world/rooms/room_0001.tscn") as PackedScene

	# Pre-attach current_room BEFORE adding world_inst to root so world._ready()
	# sees current_room != null and does NOT trigger a fallback setup_world() spawn.
	if room_packed:
		world_inst.current_room = room_packed.instantiate() as RoomBase
		world_inst.add_child(world_inst.current_room)
		world_inst.move_child(world_inst.current_room, 0)

	get_tree().root.add_child(world_inst)
	get_tree().current_scene = world_inst

	var p_count := 1
	if current_mode == GameManager.GameMode.COOP or current_mode == GameManager.GameMode.DEATHMATCH:
		p_count = 2

	world_inst.setup_world(null, p_count)
	queue_free()
