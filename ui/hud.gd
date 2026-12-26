class_name InGameHUD
extends CanvasLayer

signal weapon_slot_clicked(slot_index: int)
signal pause_toggled(is_paused: bool)
signal quit_requested
signal game_over_menu_pressed

const FONT_FIELD_BODY: FontFile = preload("res://assets/fonts/field/IBMPlexSans-Regular.ttf")
const FONT_FIELD_BOLD: FontFile = preload("res://assets/fonts/field/IBMPlexSans-Bold.ttf")
const SETTINGS_SCENE: PackedScene = preload("res://screens/screen_settings.tscn")

# Overhead player HUD (DefineSprite_45_HUD.Player)
@onready var overhead_layer: Control = $RootControl/PlayerOverheadLayer
@onready var p1_health_container: VBoxContainer = $RootControl/PlayerOverheadLayer/P1Overhead
@onready var p1_health_bar: ProgressBar = $RootControl/PlayerOverheadLayer/P1Overhead/P1BarCenter/P1HealthBar
@onready var p1_health_label: Label = $RootControl/PlayerOverheadLayer/P1Overhead/P1HealthLabel
@onready var p2_health_container: VBoxContainer = $RootControl/PlayerOverheadLayer/P2Overhead
@onready var p2_health_bar: ProgressBar = $RootControl/PlayerOverheadLayer/P2Overhead/P2BarCenter/P2HealthBar
@onready var p2_health_label: Label = $RootControl/PlayerOverheadLayer/P2Overhead/P2HealthLabel

# Top-center Score & Multiplier (DefineSprite_54_Hud.ScoreTotal)
@onready var score_total_container: Control = $RootControl/ScoreTotalContainer
@onready var score_label: Label = $RootControl/ScoreTotalContainer/ScoreLabel
@onready var multiplier_timer_control: Control = $RootControl/ScoreTotalContainer/MultiplierTimer
@onready var multiplier_label: Label = $RootControl/ScoreTotalContainer/MultiplierLabel

# DeathMatch Frags (DefineSprite_64_Hud_PlayerFrags)
@onready var player_frags_container: Control = $RootControl/PlayerFragsContainer
@onready var p1_frags_label: Label = $RootControl/PlayerFragsContainer/P1FragsLabel
@onready var p2_frags_label: Label = $RootControl/PlayerFragsContainer/P2FragsLabel
@onready var dm_limit_label: Label = $RootControl/PlayerFragsContainer/LimitLabel
@onready var switch_sides_button: TextureButton = $RootControl/PlayerFragsContainer/SwitchSidesButton

# Available weapons bar (Slots 1-9, only unlocked slots shown)
@onready var inventory_container: HBoxContainer = $RootControl/BottomBar/InventoryBar

# Hidden compatibility nodes for existing API callers
@onready var wave_label: Label = $RootControl/CompatHidden/WaveLabel
@onready var weapon_name_label: Label = $RootControl/CompatHidden/WeaponNameLabel
@onready var ammo_label: Label = $RootControl/CompatHidden/AmmoLabel

# Floating messages (36_Hud.Message) & score popups (47_Hud.Score)
@onready var floating_layer: Control = $RootControl/FloatingLayer

# Pause overlay (DefineSprite_34_HUD.Paused)
@onready var pause_overlay: Control = $RootControl/PauseOverlay
@onready var resume_button: Button = $RootControl/PauseOverlay/PauseButtons/ResumeButton
@onready var settings_button: Button = $RootControl/PauseOverlay/PauseButtons/SettingsButton
@onready var quit_button: Button = $RootControl/PauseOverlay/PauseButtons/QuitButton
@onready var upgrade_col_1: VBoxContainer = $RootControl/PauseOverlay/UpgradeColumns/Col1
@onready var upgrade_col_2: VBoxContainer = $RootControl/PauseOverlay/UpgradeColumns/Col2
@onready var upgrade_col_3: VBoxContainer = $RootControl/PauseOverlay/UpgradeColumns/Col3

# Spectator & Game Over overlays
@onready var spectator_banner: PanelContainer = $RootControl/SpectatorBanner
@onready var spectator_label: Label = $RootControl/SpectatorBanner/VBox/SpectatorLabel
@onready var spectator_hint_label: Label = $RootControl/SpectatorBanner/VBox/SpectatorHintLabel
@onready var game_over_overlay: Control = $RootControl/GameOverOverlay
@onready var game_over_title_label: Label = $RootControl/GameOverOverlay/Card/VBox/HeaderPanel/GameOverTitle
@onready var game_over_score_label: Label = $RootControl/GameOverOverlay/Card/VBox/StatsBox/ScoreLabel
@onready var game_over_kills_label: Label = $RootControl/GameOverOverlay/Card/VBox/StatsBox/KillsLabel
@onready var game_over_wave_label: Label = $RootControl/GameOverOverlay/Card/VBox/StatsBox/WaveLabel
@onready var game_over_menu_button: Button = $RootControl/GameOverOverlay/Card/VBox/ButtonsMargin/ButtonsRow/MenuButton

const WEAPON_NAMES: Array[String] = [
	"Pistol", "Shotgun", "UZI", "Grenade", "Barrel",
	"Mine", "Rocket", "Railgun", "Wall"
]

# Original CHud short names per weapon_id
const WEAPON_SHORT_NAMES: Dictionary = {
	"pistol": "Pistol",
	"shotgun": "Shotgun",
	"uzi": "UZI",
	"grenade": "Grenades",
	"barrel": "Barrels",
	"mine": "Mines",
	"rocket": "Rockets",
	"railgun": "Railgun",
	"fake_wall": "Walls",
	"chargepack": "Charges"
}

# Original CUpgrades milestone list for PAUSED! Upgrade List
const UPGRADE_LIST_ENTRIES: Array[Dictionary] = [
	{"mult": 2,  "slot": 2, "text": "New Weapon: Shotgun (Key 2)"},
	{"mult": 3,  "slot": 3, "text": "New Weapon: UZI (Key 3)"},
	{"mult": 4,  "slot": 4, "text": "New Weapon: Grenade (Key 4)"},
	{"mult": 5,  "slot": 5, "text": "New Weapon: Barrel (Key 5)"},
	{"mult": 6,  "slot": 6, "text": "New Weapon: Claymore (Key 6)"},
	{"mult": 8,  "slot": 7, "text": "New Weapon: Rocket (Key 7)"},
	{"mult": 10, "slot": 8, "text": "New Weapon: Railgun (Key 8)"},
	{"mult": 12, "slot": 9, "text": "New Weapon: Fake Wall (Key 9)"},
	{"mult": 13, "slot": 3, "text": "UZI+: Rapid Fire"},
	{"mult": 17, "slot": 3, "text": "UZI+: Double Ammo"},
	{"mult": 18, "slot": 2, "text": "Shotgun+: Fast Fire"},
	{"mult": 21, "slot": 2, "text": "Shotgun+: Double Ammo"},
	{"mult": 23, "slot": 3, "text": "UZI+: Long Shot"},
	{"mult": 26, "slot": 5, "text": "Barrel+: Double Ammo"},
	{"mult": 31, "slot": 2, "text": "Shotgun+: Wide Shot"},
	{"mult": 32, "slot": 5, "text": "Barrel+: Big Bang"},
	{"mult": 33, "slot": 4, "text": "Grenade+: Cluster Explode"},
	{"mult": 36, "slot": 5, "text": "Barrel+: Quad Ammo"},
	{"mult": 39, "slot": 3, "text": "UZI+: Quad Ammo"},
	{"mult": 41, "slot": 2, "text": "Shotgun+: Quad Ammo"},
	{"mult": 44, "slot": 5, "text": "Barrel+: Bigger Bang"},
	{"mult": 48, "slot": 3, "text": "UZI+: Double Damage"},
	{"mult": 52, "slot": 4, "text": "Grenade+: Quad Ammo"},
	{"mult": 58, "slot": 6, "text": "Claymore+: Big Bang"},
	{"mult": 66, "slot": 7, "text": "Rocket+: Double Ammo"},
	{"mult": 72, "slot": 7, "text": "Rocket+: Big Bang"},
	{"mult": 80, "slot": 8, "text": "Railgun+: Double Ammo"},
	{"mult": 90, "slot": 3, "text": "UZI+: Quad Damage"},
	{"mult": 100,"slot": 8, "text": "Railgun+: Rapid Fire"},
	{"mult": 120,"slot": 7, "text": "Rocket+: Rapid Fire"}
]

# Public state
var current_player1_hp: float = 100.0
var max_player1_hp: float = 100.0
var current_player2_hp: float = 100.0
var max_player2_hp: float = 100.0
var current_score: int = 0
var current_multiplier: int = 1
var current_wave: int = 1
var selected_weapon_slot: int = 1
var is_2player_mode: bool = false
var is_deathmatch: bool = false
var p1_kills: int = 0
var p2_kills: int = 0
var kill_limit: int = 10
var is_paused: bool = false
var dm_swap_sides: bool = false
var silent_messages: bool = false

var slot_panels: Array[PanelContainer] = []
var unlocked_slots: Dictionary = {1: true}

var slot_style_normal: StyleBoxFlat
var slot_style_selected: StyleBoxFlat
var p1_hp_fill_style: StyleBoxFlat
var p2_hp_fill_style: StyleBoxFlat

var _multiplier_ratio: float = 0.0
var _active_messages: Array[Dictionary] = []
var _active_score_popups: Array[Dictionary] = []
var _ready_finished: bool = false
var _last_p1_weapon_text: String = "Pistol"
var _settings_overlay: Control = null
var _extra_overheads: Dictionary = {}
var _player_healths: Dictionary = {1: 100.0, 2: 100.0, 3: 100.0, 4: 100.0}

# Tactical F3 HUD (magazines, stamina, posture)
var tactical_status_panel: PanelContainer = null
var operation_health_bar:ProgressBar
var operation_health_label:Label
var mag_status_label: Label = null
var stamina_bar: ProgressBar = null
var posture_label: Label = null
var medkit_label: Label = null
var operation_slot_panel:PanelContainer
var _operation_slot_cards:Array[Dictionary]=[]
var use_command_surface:=false
var _operation_slot_signature:=""
var _operation_selection_signature:=""
var _operation_slot_ttl:=0.0
var _operation_hud_alpha:=1.
var _active_item_label:Label
var _active_item_art:TextureRect
var _utility_status:HBoxContainer
var _grenade_label:Label
var _operation_slot_art:Dictionary={}
var _operation_slot_normal:StyleBoxFlat
var _operation_slot_selected:StyleBoxFlat
var _operation_slot_empty:StyleBoxFlat


func _ready() -> void:
	_init_styles()
	_init_inventory_slots()
	_init_overhead_bars()
	_init_signals()
	_init_tactical_status_panel()
	_init_operation_slot_panel()
	_apply_vietnam_pause_style()

	set_player_health(1, 100.0, 100.0)
	set_player_health(2, 100.0, 100.0)
	set_score(0, 1)
	set_wave(1)
	set_weapon("Pistol", 999999, 999999, true)
	select_weapon_slot(1)
	set_slot_ammo(1, "INF")
	for slot_idx in range(2, 10):
		set_slot_unlocked(slot_idx, false)
	_update_mode_visibility()

	_ready_finished = true


func _exit_tree() -> void:
	if is_paused and get_tree():
		get_tree().paused = false


func _init_styles() -> void:
	slot_style_normal = StyleBoxFlat.new()
	slot_style_normal.bg_color = Color(0.0, 0.0, 0.0, 0.48)
	slot_style_normal.border_width_left = 1
	slot_style_normal.border_width_top = 1
	slot_style_normal.border_width_right = 1
	slot_style_normal.border_width_bottom = 1
	slot_style_normal.border_color = Color(1.0, 1.0, 1.0, 0.4)
	slot_style_normal.set_corner_radius_all(2)

	slot_style_selected = StyleBoxFlat.new()
	slot_style_selected.bg_color = Color(0.55, 0.12, 0.05, 0.8)
	slot_style_selected.border_width_left = 2
	slot_style_selected.border_width_top = 2
	slot_style_selected.border_width_right = 2
	slot_style_selected.border_width_bottom = 2
	slot_style_selected.border_color = Color(1.0, 0.88, 0.25, 1.0)
	slot_style_selected.set_corner_radius_all(2)


var _controls_panel: PanelContainer = null
var _pause_control_labels:Dictionary={}

func _apply_vietnam_pause_style() -> void:
	if pause_overlay == null:
		return
	var header_bg := pause_overlay.get_node_or_null("HeaderBg") as ColorRect
	if header_bg:
		header_bg.color = Color(0.16, 0.20, 0.12, 0.96)
	var body_bg := pause_overlay.get_node_or_null("BodyBg") as ColorRect
	if body_bg:
		VietnamTheme.apply_backdrop(body_bg)
	var paused_title := pause_overlay.get_node_or_null("PausedTitle") as Label
	if paused_title:
		paused_title.text = "ПАУЗА"
		VietnamTheme.apply_label(paused_title, true)
	var upgrade_title := pause_overlay.get_node_or_null("UpgradeListTitle") as Label
	if upgrade_title:
		upgrade_title.visible = false
	var upgrade_cols := pause_overlay.get_node_or_null("UpgradeColumns") as Control
	if upgrade_cols:
		upgrade_cols.visible = false
	if resume_button:
		resume_button.text = "ПРОДОЛЖИТЬ"
		VietnamTheme.apply_button(resume_button, 18)
	if settings_button:
		settings_button.text = "НАСТРОЙКИ"
		VietnamTheme.apply_button(settings_button, 18)
	if quit_button:
		quit_button.text = "В ГЛАВНОЕ МЕНЮ"
		VietnamTheme.apply_button(quit_button, 18)
	_build_pause_controls_panel()


func _build_pause_controls_panel() -> void:
	if pause_overlay == null or _controls_panel != null:
		return
	var panel := PanelContainer.new()
	panel.name = "ControlsPanel"
	panel.set_anchors_preset(Control.PRESET_CENTER)
	panel.offset_left = -350.0
	panel.offset_top = -150.0
	panel.offset_right = 350.0
	panel.offset_bottom = 220.0
	panel.add_theme_stylebox_override("panel", VietnamTheme.flat_style(
		Color(0.10, 0.13, 0.08, 0.92), VietnamTheme.COL_KHAKI, 2, 4, 22, 18
	))

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 14)
	panel.add_child(vbox)

	var title := Label.new()
	title.text = "УПРАВЛЕНИЕ"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	VietnamTheme.apply_label(title, true)
	title.add_theme_font_size_override("font_size", 22)
	title.add_theme_color_override("font_color", VietnamTheme.COL_GOLD)
	vbox.add_child(title)

	var sep := ColorRect.new()
	sep.custom_minimum_size = Vector2(0.0, 2.0)
	sep.color = Color(0.76, 0.66, 0.36, 0.45)
	vbox.add_child(sep)

	var grid := GridContainer.new()
	grid.columns = 2
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 28)
	grid.add_theme_constant_override("v_separation", 10)
	vbox.add_child(grid)

	var entries: Array[Array] = [
		["Движение", "move"],
		["Мышь", "ЛКМ / ПКМ"],
		["Перезарядка", "p1_reload"],
		["Слоты", "1–4 / колесо"],
		["Спринт", "p1_sprint"],
		["Присесть", "p1_crouch"],
		["Нырок", "p1_dive"],
		["Аптечка", "p1_medkit"],
		["Радио", "Ctrl + WASD / стрелки"],
		["Пинг", "СКМ"],
		["Карта", "Tab / M"],
		["Пауза", "game_pause"]
	]
	for entry in entries:
		var row := HBoxContainer.new()
		row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_theme_constant_override("separation", 12)
		var action_lbl := Label.new()
		action_lbl.text = str(entry[0])
		action_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		action_lbl.add_theme_font_override("font", FONT_FIELD_BODY)
		action_lbl.add_theme_font_size_override("font_size", 15)
		action_lbl.add_theme_color_override("font_color", VietnamTheme.COL_CREAM)
		row.add_child(action_lbl)

		var key_lbl := Label.new()
		key_lbl.text = _pause_key_text(str(entry[1]))
		_pause_control_labels[str(entry[1])]=key_lbl
		key_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		key_lbl.add_theme_font_override("font", FONT_FIELD_BOLD)
		key_lbl.add_theme_font_size_override("font_size", 14)
		key_lbl.add_theme_color_override("font_color", VietnamTheme.COL_GOLD)
		row.add_child(key_lbl)
		grid.add_child(row)

	var footer:=Label.new();footer.text="Назначения меняются в Настройки → Управление"
	footer.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	footer.add_theme_font_override("font",FONT_FIELD_BODY);footer.add_theme_font_size_override("font_size",12)
	footer.add_theme_color_override("font_color",VietnamTheme.COL_CREAM);vbox.add_child(footer)
	pause_overlay.add_child(panel)
	_controls_panel = panel
	var im:=get_node_or_null("/root/InputManager")
	if is_instance_valid(im):im.input_remapped.connect(_refresh_pause_control_labels)

func _pause_key_text(id:String)->String:
	var im:=get_node_or_null("/root/InputManager")
	if not is_instance_valid(im):return id
	if id=="move":
		var keys:PackedStringArray=[]
		for action in ["p1_move_up","p1_move_left","p1_move_down","p1_move_right"]:keys.append(im.get_control_key_label(action))
		return " ".join(keys)+" / стрелки"
	if id=="game_pause":return im.get_control_key_label(id)+" / Esc"
	return im.get_control_key_label(id) if not preload("res://scripts/util/ControlProfile.gd").spec(id).is_empty() else id

func _refresh_pause_control_labels()->void:
	for id in _pause_control_labels:
		var label:Label=_pause_control_labels[id]
		if is_instance_valid(label):label.text=_pause_key_text(str(id))


func _init_overhead_bars() -> void:
	p1_hp_fill_style = StyleBoxFlat.new()
	p1_hp_fill_style.bg_color = Color(0.0, 1.0, 0.0, 1.0)
	p1_hp_fill_style.set_border_width_all(1)
	p1_hp_fill_style.border_color = Color(0.0, 0.0, 0.0, 1.0)
	if p1_health_bar:
		p1_health_bar.add_theme_stylebox_override("fill", p1_hp_fill_style)

	p2_hp_fill_style = StyleBoxFlat.new()
	p2_hp_fill_style.bg_color = Color(0.0, 1.0, 0.0, 1.0)
	p2_hp_fill_style.set_border_width_all(1)
	p2_hp_fill_style.border_color = Color(0.0, 0.0, 0.0, 1.0)
	if p2_health_bar:
		p2_health_bar.add_theme_stylebox_override("fill", p2_hp_fill_style)


func _init_signals() -> void:
	if multiplier_timer_control:
		multiplier_timer_control.draw.connect(_on_draw_multiplier_timer)
	if switch_sides_button:
		switch_sides_button.pressed.connect(_on_switch_sides_pressed)
	if resume_button:
		resume_button.pressed.connect(_on_resume_pressed)
	if settings_button:
		settings_button.pressed.connect(_on_settings_pressed)
	if quit_button:
		quit_button.pressed.connect(_on_quit_pressed)
	if game_over_menu_button:
		game_over_menu_button.pressed.connect(_on_game_over_menu_pressed)


func _init_inventory_slots() -> void:
	slot_panels.clear()
	if not inventory_container:
		return

	for child in inventory_container.get_children():
		if child is PanelContainer:
			slot_panels.append(child)

	for i in range(slot_panels.size()):
		var slot = slot_panels[i]
		var idx = i + 1
		slot.gui_input.connect(func(event: InputEvent):
			if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
				weapon_slot_clicked.emit(idx)
		)


func _unhandled_input(event: InputEvent) -> void:
	if _settings_overlay != null and is_instance_valid(_settings_overlay):
		return
	if game_over_overlay and game_over_overlay.visible:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		if event.is_action_pressed("game_pause"):
			toggle_pause()
			get_viewport().set_input_as_handled()


var _cinematic_fade:=preload("res://ui/cinematic_hud_fade.gd").new()

func set_insertion_hud_alpha(alpha:float)->void:
	_operation_hud_alpha=alpha
	_cinematic_fade.apply(get_node_or_null("RootControl") as Control,alpha,[floating_layer,pause_overlay,game_over_overlay,spectator_banner])

func _process(delta: float) -> void:
	_update_overhead_players()
	_operation_slot_ttl=maxf(0.,_operation_slot_ttl-delta)
	_sync_p1_tactical_hud()
	if is_instance_valid(operation_slot_panel):
		operation_slot_panel.visible=not use_command_surface and _operation_slot_ttl>0. and _operation_hud_alpha>=.99
		if _operation_hud_alpha>=.99:operation_slot_panel.modulate.a=smoothstep(0.,.28,_operation_slot_ttl)
	if is_paused:
		return
	_update_multiplier_timer(delta)
	_update_floating_messages(delta)
	_update_score_popups(delta)


func _field_label(value:String,font_size:int=12,muted:bool=false)->Label:
	var label:=Label.new()
	label.text=value
	label.mouse_filter=Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_override("font",FONT_FIELD_BOLD)
	label.add_theme_font_size_override("font_size",font_size)
	label.add_theme_color_override("font_color",Color("#cfcebd") if muted else Color("#f1ecd9"))
	label.add_theme_color_override("font_outline_color",Color("#181d14"))
	label.add_theme_constant_override("outline_size",3)
	return label

func _init_tactical_status_panel() -> void:
	var root := get_node_or_null("RootControl") as Control
	if root == null or tactical_status_panel != null:return
	var panel := PanelContainer.new()
	panel.name = "TacticalStatusPanel"
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	panel.offset_left=12.;panel.offset_top=-69.;panel.offset_right=186.;panel.offset_bottom=-12.
	# A field-instrument readout, no opaque frame around the scenery.
	panel.add_theme_stylebox_override("panel",StyleBoxEmpty.new())
	var stack:=VBoxContainer.new()
	stack.mouse_filter=Control.MOUSE_FILTER_IGNORE
	stack.add_theme_constant_override("separation",1)
	panel.add_child(stack)
	var weapon_row:=HBoxContainer.new()
	weapon_row.mouse_filter=Control.MOUSE_FILTER_IGNORE
	weapon_row.add_theme_constant_override("separation",6)
	stack.add_child(weapon_row)
	_active_item_art=TextureRect.new()
	_active_item_art.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	_active_item_art.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_active_item_art.custom_minimum_size=Vector2(45,28)
	_active_item_art.mouse_filter=Control.MOUSE_FILTER_IGNORE
	weapon_row.add_child(_active_item_art)
	var weapon_text:=VBoxContainer.new()
	weapon_text.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	weapon_text.add_theme_constant_override("separation",-3)
	weapon_text.mouse_filter=Control.MOUSE_FILTER_IGNORE
	weapon_row.add_child(weapon_text)
	_active_item_label=_field_label("",10,true)
	_active_item_label.clip_text=true
	weapon_text.add_child(_active_item_label)
	mag_status_label=_field_label("—",17)
	weapon_text.add_child(mag_status_label)
	var hp_row:=HBoxContainer.new()
	hp_row.mouse_filter=Control.MOUSE_FILTER_IGNORE
	hp_row.add_theme_constant_override("separation",5)
	stack.add_child(hp_row)
	operation_health_label=_field_label("HP 100",11)
	operation_health_label.custom_minimum_size.x=43.
	hp_row.add_child(operation_health_label)
	operation_health_bar=ProgressBar.new()
	operation_health_bar.show_percentage=false
	operation_health_bar.custom_minimum_size=Vector2(0,4)
	operation_health_bar.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	operation_health_bar.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	operation_health_bar.mouse_filter=Control.MOUSE_FILTER_IGNORE
	operation_health_bar.add_theme_stylebox_override("fill",VietnamTheme.flat_style(Color("#9cb66c"),Color.TRANSPARENT,0,1,0,0))
	operation_health_bar.add_theme_stylebox_override("background",VietnamTheme.flat_style(Color(.05,.07,.04,.68),Color.TRANSPARENT,0,1,0,0))
	hp_row.add_child(operation_health_bar)
	_utility_status=HBoxContainer.new()
	_utility_status.mouse_filter=Control.MOUSE_FILTER_IGNORE
	_utility_status.add_theme_constant_override("separation",8)
	stack.add_child(_utility_status)
	medkit_label=_field_label("MED 4",10,true)
	_utility_status.add_child(medkit_label)
	_grenade_label=_field_label("G —",10,true)
	_utility_status.add_child(_grenade_label)
	posture_label=_field_label("",10)
	posture_label.hide()
	_utility_status.add_child(posture_label)
	stamina_bar=ProgressBar.new()
	stamina_bar.mouse_filter=Control.MOUSE_FILTER_IGNORE
	stamina_bar.show_percentage=false
	stamina_bar.max_value=100.
	stamina_bar.value=100.
	stamina_bar.custom_minimum_size=Vector2(0,3)
	stamina_bar.add_theme_stylebox_override("fill",VietnamTheme.flat_style(Color("#d8c077"),Color.TRANSPARENT,0,1,0,0))
	stamina_bar.add_theme_stylebox_override("background",VietnamTheme.flat_style(Color(.05,.07,.04,.55),Color.TRANSPARENT,0,1,0,0))
	stamina_bar.hide()
	stack.add_child(stamina_bar)
	root.add_child(panel)
	tactical_status_panel=panel

# Compact in-operation equipment belt beside the existing lower-left status
# block. It is not the predeployment menu and does not expand the Ctrl panel.
func _init_operation_slot_panel()->void:
	var root:=get_node_or_null("RootControl") as Control
	if not root:return
	operation_slot_panel=PanelContainer.new()
	operation_slot_panel.name="OperationSlots"
	operation_slot_panel.mouse_filter=Control.MOUSE_FILTER_IGNORE
	operation_slot_panel.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	operation_slot_panel.offset_left=198.
	operation_slot_panel.offset_top=-53.
	operation_slot_panel.offset_bottom=-12.
	operation_slot_panel.offset_right=422.
	operation_slot_panel.add_theme_stylebox_override("panel",VietnamTheme.flat_style(Color(.055,.075,.045,.58),Color.TRANSPARENT,0,2,3,2))
	_operation_slot_normal=VietnamTheme.flat_style(Color(.10,.12,.08,.28),Color.TRANSPARENT,0,1,2,1)
	_operation_slot_selected=VietnamTheme.flat_style(Color(.28,.32,.18,.72),Color("#cab780"),1,1,2,1)
	_operation_slot_empty=VietnamTheme.flat_style(Color(.06,.08,.05,.22),Color.TRANSPARENT,0,1,2,1)
	var row:=HBoxContainer.new()
	row.mouse_filter=Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation",4)
	operation_slot_panel.add_child(row)
	for i in 5:
		var chip:=PanelContainer.new()
		chip.mouse_filter=Control.MOUSE_FILTER_IGNORE
		chip.custom_minimum_size=Vector2(42,34)
		chip.add_theme_stylebox_override("panel",_operation_slot_normal)
		row.add_child(chip)
		var stack:=VBoxContainer.new()
		stack.mouse_filter=Control.MOUSE_FILTER_IGNORE
		stack.add_theme_constant_override("separation",0)
		chip.add_child(stack)
		var key:=Label.new();key.text=str(i+1) if i<4 else "G"
		key.add_theme_font_override("font",FONT_FIELD_BOLD)
		key.add_theme_font_size_override("font_size",9)
		key.add_theme_color_override("font_color",Color("#e1c98e"))
		key.mouse_filter=Control.MOUSE_FILTER_IGNORE
		stack.add_child(key)
		var icon:=TextureRect.new()
		icon.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.custom_minimum_size=Vector2(32,16)
		icon.size_flags_vertical=Control.SIZE_EXPAND_FILL
		icon.mouse_filter=Control.MOUSE_FILTER_IGNORE
		stack.add_child(icon)
		var name:=Label.new();name.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER;name.clip_text=true
		name.add_theme_font_override("font",FONT_FIELD_BOLD);name.add_theme_font_size_override("font_size",10)
		name.mouse_filter=Control.MOUSE_FILTER_IGNORE
		stack.add_child(name);name.hide()
		var count:=Label.new();count.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
		count.add_theme_font_override("font",FONT_FIELD_BODY);count.add_theme_font_size_override("font_size",9)
		count.mouse_filter=Control.MOUSE_FILTER_IGNORE
		stack.add_child(count)
		_operation_slot_cards.append({"chip":chip,"icon":icon,"name":name,"count":count})
	root.add_child(operation_slot_panel)
	operation_slot_panel.hide()


func _operation_item_art(id:String)->Texture2D:
	if id.is_empty():return null
	if _operation_slot_art.has(id):return _operation_slot_art[id]
	var id_resolved:=WeaponData.resolve_id(id)
	for path in ["res://assets/utility/machete.svg" if id=="machete" else "","res://assets/weapons/held_hd/"+id+".png","res://assets/weapons/held_hd/"+id_resolved+".png",WeaponData.get_icon_path(id)]:
		if not path.is_empty() and ResourceLoader.exists(path):
			_operation_slot_art[id]=load(path) as Texture2D
			return _operation_slot_art[id]
	return null


func _sync_operation_slot_hud(player:PlayerEntity)->void:
	if not is_instance_valid(operation_slot_panel):return
	if not player.operation_slots_enabled:
		_operation_slot_ttl=0.;return
	if is_instance_valid(inventory_container):inventory_container.hide()
	var ids:=player.operation_loadout_ids()
	var ammo:=player.operation_loadout_ammo()
	var selection:=str(ids)+str(player.operation_selected_slot)
	if not _operation_selection_signature.is_empty() and _operation_selection_signature!=selection and _operation_hud_alpha>=.99:
		_operation_slot_ttl=1.35
	_operation_selection_signature=selection
	var signature:=selection+str(ammo)
	if signature==_operation_slot_signature:return
	_operation_slot_signature=signature
	var labels:=["ОСН.","ВТОР.","ТЯЖ.","МАЧЕТЕ","ГРАНАТА"]
	for i in 5:
		var card:Dictionary=_operation_slot_cards[i]
		var id:String=str(ids[i]) if i<3 else ("machete" if i==3 else str(ids[3]))
		card.icon.texture=_operation_item_art(id)
		card.name.text="ПУСТО" if id.is_empty() else labels[i]
		var number:=int(ammo[i]) if i<3 else (-1 if i==3 else int(ammo[3]))
		card.count.text="—" if id.is_empty() else ("ЛКМ" if i==3 else ("∞" if number>=WeaponBase.INFINITE_AMMO else str(maxi(number,0))))
		var selected:bool=i<4 and player.operation_selected_slot==i+1
		card.chip.add_theme_stylebox_override("panel",_operation_slot_selected if selected else (_operation_slot_empty if id.is_empty() else _operation_slot_normal))
		card.chip.tooltip_text=id if not id.is_empty() else "Подберите доставленное снаряжение"


func set_magazine_status(mag_ammo: int, mag_size: int, magazines_left: int, is_reloading: bool = false) -> void:
	if mag_status_label == null:
		return
	if is_reloading:
		mag_status_label.text = "ПЕРЕЗАРЯДКА"
		return
	var mags_str: String = "∞" if magazines_left < 0 else str(magazines_left)
	mag_status_label.text = "%d/%d  ·  %s" % [mag_ammo, mag_size, mags_str]


func set_stamina(current: float, max_val: float = 100.0) -> void:
	if stamina_bar == null:
		return
	stamina_bar.max_value = maxf(1.0, max_val)
	stamina_bar.value = clampf(current, 0.0, stamina_bar.max_value)
	stamina_bar.visible=current<max_val-1.


func set_posture(crouching: bool, diving: bool, sprinting: bool = false) -> void:
	if posture_label == null:
		return
	if diving:
		posture_label.text = "РЫВОК"
	elif crouching:
		posture_label.text = "НИЗКО"
	elif sprinting:
		posture_label.text = "БЕГ"
	else:
		posture_label.text = ""
	posture_label.visible=not posture_label.text.is_empty()


func set_medkits(current: int, max_val: int = 4, healing: bool = false) -> void:
	if medkit_label == null:
		return
	if healing:
		medkit_label.text = "ЛЕЧЕНИЕ"
	else:
		medkit_label.text = "+ %d/%d" % [current, max_val]


func _sync_p1_tactical_hud() -> void:
	if tactical_status_panel == null or not is_inside_tree():
		return
	var nm:=get_node_or_null("/root/NetworkManager")
	var slot:int=nm.get_local_player_index() if nm and nm.is_network_active() else 1
	for node in get_tree().get_nodes_in_group("players"):
		if node is PlayerEntity and node.player_index==slot:
			set_stamina(node.stamina, node.max_stamina)
			if operation_health_bar:
				operation_health_bar.max_value=maxf(1.,node.max_health)
				operation_health_bar.value=clampf(node.health,0.,node.max_health)
				operation_health_label.text="HP %d"%roundi(node.health)
			set_posture(node.is_crouching, node.is_diving, node.is_sprinting)
			set_medkits(node.medkits, PlayerEntity.MAX_MEDKITS, node.is_healing)
			_sync_operation_slot_hud(node)
			_grenade_label.visible=node.operation_slots_enabled
			if node.operation_slots_enabled:
				_grenade_label.text="G · %d"%node.operation_grenade.ammo if node.operation_grenade else "G · —"
			if node.operation_slots_enabled and node.operation_selected_slot==4:
				_active_item_label.text="4 · МАЧЕТЕ"
				_active_item_art.texture=_operation_item_art("machete")
				mag_status_label.text="ЛКМ"
			elif node.active_weapon!=null:
				var w:WeaponBase=node.active_weapon
				_active_item_label.text=("%d · "%node.operation_selected_slot if node.operation_slots_enabled else "")+w.weapon_name.to_upper()
				_active_item_art.texture=_operation_item_art(w.weapon_id)
				if w.uses_magazines():set_magazine_status(w.mag_ammo,w.mag_size,w.magazines_left,w.is_reloading)
				else:mag_status_label.text="∞" if w.ammo>=WeaponBase.INFINITE_AMMO else str(w.ammo)
			return


func _get_or_create_overhead_widgets(p_idx: int) -> Dictionary:
	if p_idx == 1:
		return {
			"box": p1_health_container,
			"label": p1_health_label,
			"bar": p1_health_bar,
			"fill": p1_hp_fill_style
		}
	if p_idx == 2:
		return {
			"box": p2_health_container,
			"label": p2_health_label,
			"bar": p2_health_bar,
			"fill": p2_hp_fill_style
		}
	if _extra_overheads.has(p_idx):
		return _extra_overheads[p_idx]
	if not overhead_layer:
		return {}

	var box := VBoxContainer.new()
	box.name = "P%dOverhead" % p_idx
	box.custom_minimum_size = Vector2(96.0, 0.0)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_theme_constant_override("separation", 1)

	var lbl := Label.new()
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.text = "Pistol"
	lbl.add_theme_font_override("font", FONT_FIELD_BOLD)
	lbl.add_theme_font_size_override("font_size", 15)
	lbl.add_theme_color_override("font_color", Color.WHITE)
	lbl.add_theme_color_override("font_shadow_color", Color.BLACK)
	lbl.add_theme_color_override("font_outline_color", Color.BLACK)
	lbl.add_theme_constant_override("shadow_offset_x", 1)
	lbl.add_theme_constant_override("shadow_offset_y", 2)
	lbl.add_theme_constant_override("outline_size", 3)
	box.add_child(lbl)

	var center := CenterContainer.new()
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(center)

	var bar := ProgressBar.new()
	bar.custom_minimum_size = Vector2(42.0, 8.0)
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.show_percentage = false
	bar.max_value = 100.0
	bar.value = 100.0

	var bg_style := StyleBoxFlat.new()
	bg_style.bg_color = Color(0.0, 0.0, 0.0, 0.35)
	bg_style.set_border_width_all(1)
	bg_style.border_color = Color.BLACK
	bg_style.set_corner_radius_all(1)
	bar.add_theme_stylebox_override("background", bg_style)

	var fill_style := StyleBoxFlat.new()
	fill_style.bg_color = Color(0.0, 1.0, 0.0, 1.0)
	fill_style.set_border_width_all(1)
	fill_style.border_color = Color.BLACK
	bar.add_theme_stylebox_override("fill", fill_style)

	center.add_child(bar)
	overhead_layer.add_child(box)

	var entry := {
		"box": box,
		"label": lbl,
		"bar": bar,
		"fill": fill_style
	}
	_extra_overheads[p_idx] = entry
	return entry


func _update_overhead_players() -> void:
	if use_command_surface:
		for box in [p1_health_container,p2_health_container]:
			if is_instance_valid(box):box.hide()
		for extra in _extra_overheads.values():
			if is_instance_valid(extra.get("box")):extra.box.hide()
		return
	var tree := get_tree()
	if not tree:
		return
	var players := tree.get_nodes_in_group("players")
	if players.is_empty():
		return

	var vp := get_viewport()
	if not vp:
		return
	var viewport_size := vp.get_visible_rect().size
	var found_slots := {}
	var nm:=get_node_or_null("/root/NetworkManager")
	var local_slot:int=nm.get_local_player_index() if is_instance_valid(nm) and nm.is_network_active() else 1

	for node in players:
		if not is_instance_valid(node) or not (node is Node2D):
			continue
		var p_idx: int = clampi(int(node.player_index) if "player_index" in node else 1, 1, 4)
		var is_dead_flag: bool = node.is_dead if "is_dead" in node else false
		var is_vis: bool = node.visible and not is_dead_flag and not (node is PlayerEntity and node.airlift_active)

		var widgets := _get_or_create_overhead_widgets(p_idx)
		var target_box: VBoxContainer = widgets.get("box", null)
		var target_lbl: Label = widgets.get("label", null)
		found_slots[p_idx] = true

		if not target_box:
			continue
		if p_idx == 2 and not is_2player_mode:
			target_box.visible = false
			continue

		# Keep numeric status/HUD data updated even when the viewer's
		# own above-avatar label and health bar are hidden.
		var local_view:bool=node.is_local_view_avatar() if node is PlayerEntity else p_idx==local_slot
		target_box.visible = is_vis and not local_view
		if "health" in node and "max_health" in node:
			set_player_health(p_idx, float(node.health), float(node.max_health))
		if not target_box.visible:
			continue

		var prepared:bool=node is PlayerEntity and node.operation_slots_enabled
		if target_lbl:
			# Ammo already lives in the operation belt. Repeating the long
			# captions above adjacent teammates obscures both characters.
			target_lbl.visible=not prepared
			if not prepared and "active_weapon" in node and node.active_weapon!=null:
				target_lbl.text=_format_overhead_weapon(node.active_weapon)
		if prepared:target_box.size=target_box.get_combined_minimum_size()
		var screen_pos: Vector2 = node.get_global_transform_with_canvas().origin
		var box_w: float = maxf(target_box.size.x, target_box.custom_minimum_size.x)
		var pos_x := clampf(screen_pos.x - box_w * 0.5, 4.0, viewport_size.x - box_w - 4.0)
		var pos_y := clampf(screen_pos.y - (42.0 if prepared else 62.0), 4.0, viewport_size.y - 40.0)
		target_box.position = Vector2(pos_x, pos_y)

	if not found_slots.has(1) and p1_health_container:
		p1_health_container.visible = local_slot!=1
	if not found_slots.has(2) and p2_health_container:
		p2_health_container.visible = is_2player_mode and local_slot!=2
	for extra_idx in _extra_overheads.keys():
		if not found_slots.has(extra_idx):
			var ex_box: VBoxContainer = _extra_overheads[extra_idx].get("box", null)
			if is_instance_valid(ex_box):
				ex_box.visible = false


func _format_overhead_weapon(wep: Node) -> String:
	var wep_id: String = wep.weapon_id if "weapon_id" in wep else ""
	var w_name: String = wep.weapon_name if "weapon_name" in wep else "Pistol"
	var short_name: String = WEAPON_SHORT_NAMES.get(wep_id, w_name)
	var cur_ammo: int = wep.ammo if "ammo" in wep else 999999
	var max_a: int = wep.max_ammo if "max_ammo" in wep else 999999
	if max_a >= 999999 or cur_ammo >= 999999:
		return short_name
	return "%s:%d" % [short_name, cur_ammo]


func _update_multiplier_timer(delta: float) -> void:
	if is_deathmatch or current_multiplier <= 1:
		_multiplier_ratio = 0.0
		if multiplier_timer_control and multiplier_timer_control.visible:
			multiplier_timer_control.visible = false
		return

	var ratio := _multiplier_ratio
	var parent := get_parent()
	if parent and "upgrade_manager" in parent and parent.upgrade_manager != null and is_instance_valid(parent.upgrade_manager):
		var um = parent.upgrade_manager
		if "combo_timer" in um and "COMBO_DECAY_TIME" in um and um.COMBO_DECAY_TIME > 0.0:
			ratio = clampf(um.combo_timer / um.COMBO_DECAY_TIME, 0.0, 1.0)
	else:
		ratio = maxf(0.0, ratio - delta / 2.5)

	_multiplier_ratio = ratio
	if multiplier_timer_control:
		multiplier_timer_control.visible = true
		multiplier_timer_control.queue_redraw()


func _on_draw_multiplier_timer() -> void:
	if not multiplier_timer_control or current_multiplier <= 1:
		return
	var center := multiplier_timer_control.size * 0.5
	var radius := 24.0
	var start_angle := PI
	var max_sweep := 7.0 * PI / 6.0 # 9 o'clock counter-clockwise through bottom to 2 o'clock
	var end_angle := start_angle - _multiplier_ratio * max_sweep

	if _multiplier_ratio > 0.01:
		# Black outline behind white arc
		multiplier_timer_control.draw_arc(center, radius, start_angle, end_angle, 32, Color.BLACK, 7.0, true)
		multiplier_timer_control.draw_arc(center, radius, start_angle, end_angle, 32, Color.WHITE, 4.0, true)

	var tip := center + Vector2(cos(end_angle), sin(end_angle)) * radius
	var knob_color := Color.WHITE.lerp(Color(1.0, 0.2, 0.2), 1.0 - _multiplier_ratio)
	multiplier_timer_control.draw_circle(tip, 6.0, Color.BLACK)
	multiplier_timer_control.draw_circle(tip, 4.5, knob_color)


# ==============================================================================
# PUBLIC API (compatible with world.gd, upgrade_manager.gd & original CHud.as)
# ==============================================================================

func set_2player_mode(enabled: bool) -> void:
	is_2player_mode = enabled
	_update_mode_visibility()


func setup_deathmatch(enabled: bool, target_kills: int = 10) -> void:
	is_deathmatch = enabled
	kill_limit = target_kills
	if enabled:
		set_2player_mode(true)
		if multiplier_label:
			multiplier_label.visible = false
		if multiplier_timer_control:
			multiplier_timer_control.visible = false
		if dm_limit_label:
			dm_limit_label.text = "LIMIT: %d" % kill_limit
		if wave_label:
			wave_label.text = "LIMIT: %d" % kill_limit
		update_deathmatch_frags(0, 0)
	_update_mode_visibility()


func update_deathmatch_frags(p1_k: int, p2_k: int) -> void:
	p1_kills = p1_k
	p2_kills = p2_k
	var left_name := "Player 1" if not dm_swap_sides else "Player 2"
	var right_name := "Player 2" if not dm_swap_sides else "Player 1"
	var left_frags := p1_kills if not dm_swap_sides else p2_kills
	var right_frags := p2_kills if not dm_swap_sides else p1_kills

	if p1_frags_label:
		p1_frags_label.text = "%s: %02d" % [left_name, left_frags]
	if p2_frags_label:
		p2_frags_label.text = "%s: %02d" % [right_name, right_frags]
	if dm_limit_label:
		dm_limit_label.text = "LIMIT: %d" % kill_limit
	if score_label and is_deathmatch:
		score_label.text = "P1: %02d  |  P2: %02d" % [p1_kills, p2_kills]
	if wave_label:
		wave_label.text = "LIMIT: %d" % kill_limit


func _on_switch_sides_pressed() -> void:
	dm_swap_sides = not dm_swap_sides
	update_deathmatch_frags(p1_kills, p2_kills)


func _update_mode_visibility() -> void:
	if score_total_container:
		score_total_container.visible = not is_deathmatch
	if player_frags_container:
		player_frags_container.visible = is_deathmatch
	if p2_health_container:
		p2_health_container.visible = is_2player_mode


func set_player_health(player_index: int, current_hp: float, max_hp: float) -> void:
	max_hp = maxf(max_hp, 1.0)
	current_hp = clampf(current_hp, 0.0, max_hp)
	var ratio := current_hp / max_hp
	var bar_color := _hp_color_for_ratio(ratio)
	_player_healths[player_index] = current_hp

	if player_index == 1:
		current_player1_hp = current_hp
		max_player1_hp = max_hp
		if p1_health_bar:
			p1_health_bar.max_value = max_hp
			p1_health_bar.value = current_hp
		if p1_hp_fill_style:
			p1_hp_fill_style.bg_color = bar_color
		if p1_health_label:
			p1_health_label.text = _last_p1_weapon_text
	elif player_index == 2:
		current_player2_hp = current_hp
		max_player2_hp = max_hp
		if p2_health_bar:
			p2_health_bar.max_value = max_hp
			p2_health_bar.value = current_hp
		if p2_hp_fill_style:
			p2_hp_fill_style.bg_color = bar_color
	elif player_index >= 3 and player_index <= 4:
		var widgets := _get_or_create_overhead_widgets(player_index)
		var bar: ProgressBar = widgets.get("bar", null)
		var fill: StyleBoxFlat = widgets.get("fill", null)
		if bar:
			bar.max_value = max_hp
			bar.value = current_hp
		if fill:
			fill.bg_color = bar_color


func _hp_color_for_ratio(ratio: float) -> Color:
	# DefineSprite_41: full green -> orange at 50% -> red at 0%
	if ratio >= 0.5:
		var t := (1.0 - ratio) * 2.0
		return Color(0.0, 1.0, 0.0).lerp(Color(1.0, 0.4, 0.0), t)
	var t2 := (0.5 - ratio) * 2.0
	return Color(1.0, 0.4, 0.0).lerp(Color(1.0, 0.0, 0.0), t2)


func set_score(score: int, multiplier: int = 1) -> void:
	var delta_score := score - current_score
	current_score = score
	current_multiplier = multiplier

	if delta_score > 0 and _ready_finished and not is_deathmatch:
		var popup_pos := Vector2(400.0, 280.0)
		if p1_health_container and p1_health_container.visible:
			popup_pos = p1_health_container.position + Vector2(48.0, 20.0)
		add_score_popup(popup_pos, delta_score)

	if score_label and not is_deathmatch:
		score_label.text = "%012d" % maxi(score, 0)

	if multiplier_label:
		if multiplier > 1 and not is_deathmatch:
			multiplier_label.text = "x%d" % multiplier
			multiplier_label.visible = true
			_multiplier_ratio = 1.0
			if multiplier_timer_control:
				multiplier_timer_control.visible = true
				multiplier_timer_control.queue_redraw()
		else:
			multiplier_label.text = "x1"
			multiplier_label.visible = false
			_multiplier_ratio = 0.0
			if multiplier_timer_control:
				multiplier_timer_control.visible = false


func set_wave(wave_num: int) -> void:
	var changed := (wave_num != current_wave)
	current_wave = wave_num
	if wave_label:
		wave_label.text = "WAVE %d" % wave_num
	if (_ready_finished or changed) and not is_deathmatch:
		var lvl_str := str(wave_num) if wave_num <= 100 else "%d (FOREVER)" % wave_num
		add_message_level("-+-+-+- LEVEL %s -+-+-+-" % lvl_str)


func set_weapon(w_name: String, current_ammo: int, max_ammo: int = -1, is_infinite: bool = false) -> void:
	if weapon_name_label:
		weapon_name_label.text = w_name.to_upper()

	var short_label := w_name
	for k in WEAPON_SHORT_NAMES.keys():
		if w_name.to_lower().begins_with(k) or WEAPON_SHORT_NAMES[k].to_lower() == w_name.to_lower():
			short_label = WEAPON_SHORT_NAMES[k]
			break

	if is_infinite or current_ammo >= 999999 or max_ammo >= 999999:
		_last_p1_weapon_text = short_label
		if ammo_label:
			ammo_label.text = "AMMO: INF"
	else:
		_last_p1_weapon_text = "%s:%d" % [short_label, current_ammo]
		if ammo_label:
			if max_ammo > 0 and max_ammo != current_ammo:
				ammo_label.text = "AMMO: %d / %d" % [current_ammo, max_ammo]
			else:
				ammo_label.text = "AMMO: %d" % current_ammo

	if p1_health_label:
		p1_health_label.text = _last_p1_weapon_text


func select_weapon_slot(slot_index: int) -> void:
	var prev_slot := selected_weapon_slot
	selected_weapon_slot = clampi(slot_index, 1, 9)
	for i in range(slot_panels.size()):
		var slot = slot_panels[i]
		var is_selected = (i + 1 == selected_weapon_slot)
		_highlight_slot(slot, is_selected)

	if _ready_finished and prev_slot != selected_weapon_slot and not is_2player_mode:
		var w_idx := selected_weapon_slot - 1
		if w_idx >= 0 and w_idx < WEAPON_NAMES.size():
			add_message_info("%s selected!" % WEAPON_NAMES[w_idx])


func _highlight_slot(slot: PanelContainer, is_selected: bool) -> void:
	slot.add_theme_stylebox_override("panel", slot_style_selected if is_selected else slot_style_normal)

	var slot_num = slot.get_node_or_null("VBox/SlotNum") as Label
	if slot_num:
		slot_num.add_theme_color_override("font_color", Color(1.0, 0.92, 0.35, 1.0) if is_selected else Color(0.8, 0.8, 0.8, 0.9))


func set_slot_unlocked(slot_index: int, unlocked: bool) -> void:
	if slot_index < 1 or slot_index > slot_panels.size():
		return
	var was_unlocked: bool = unlocked_slots.get(slot_index, false)
	unlocked_slots[slot_index] = unlocked
	var slot = slot_panels[slot_index - 1]
	# Only show available weapons so locked slots do not clutter the playfield
	slot.visible = unlocked
	slot.modulate = Color.WHITE

	if _ready_finished and unlocked and not was_unlocked and not is_deathmatch and slot_index > 1:
		var w_name := WEAPON_NAMES[slot_index - 1]
		add_message_upgrade("New Weapon: %s (Key %d)" % [w_name, slot_index])


func set_slot_ammo(slot_index: int, ammo_text: String) -> void:
	if slot_index < 1 or slot_index > slot_panels.size():
		return
	if ammo_text == "\u221E" or ammo_text == "∞":
		ammo_text = "INF"
	var slot = slot_panels[slot_index - 1]
	var count_label: Label = slot.get_node_or_null("VBox/AmmoCount")
	if count_label:
		count_label.text = ammo_text


# ==============================================================================
# FLOATING MESSAGES (DefineSprite_36_Hud.Message) & SCORE POPUPS (47_Hud.Score)
# ==============================================================================

func add_message_info(text: String) -> void:
	add_message(text, Color.WHITE)


func add_message_level(text: String) -> void:
	add_message(text, Color.WHITE)


func add_message_upgrade(text: String) -> void:
	add_message(text, Color(0.0, 1.0, 0.0, 1.0))


func add_message_critical(text: String) -> void:
	add_message(text, Color(1.0, 0.0, 0.0, 1.0))


func add_message(text: String, color: Color = Color.WHITE) -> void:
	if silent_messages or not floating_layer:
		return

	# Push older messages up by 24px (CHud.as: mMoveCount += 19 at 640x480)
	for msg in _active_messages:
		msg["move_count"] += 24.0

	var lbl := Label.new()
	lbl.text = text
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.custom_minimum_size = Vector2(600.0, 28.0)
	lbl.add_theme_font_override("font", FONT_FIELD_BOLD)
	lbl.add_theme_font_size_override("font_size", 21)
	lbl.add_theme_color_override("font_color", color)
	lbl.add_theme_color_override("font_outline_color", Color.BLACK)
	lbl.add_theme_color_override("font_shadow_color", Color.BLACK)
	lbl.add_theme_constant_override("outline_size", 4)
	lbl.add_theme_constant_override("shadow_offset_x", 2)
	lbl.add_theme_constant_override("shadow_offset_y", 2)
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE

	var vp := get_viewport()
	if not vp:
		return
	var viewport_size := vp.get_visible_rect().size
	var pos := Vector2(viewport_size.x * 0.5 - 300.0, viewport_size.y - 14.0)
	lbl.position = pos
	floating_layer.add_child(lbl)

	_active_messages.append({
		"label": lbl,
		"pos": pos,
		"move_count": 110.0,
		"elapsed": 0.0
	})


func _update_floating_messages(delta: float) -> void:
	var step_scale := delta * 25.0 # Original runs at 25Hz
	for i in range(_active_messages.size() - 1, -1, -1):
		var msg := _active_messages[i]
		var lbl: Label = msg["label"]
		if not is_instance_valid(lbl):
			_active_messages.remove_at(i)
			continue

		msg["elapsed"] += delta
		var elapsed: float = msg["elapsed"]
		if elapsed >= 3.0:
			lbl.queue_free()
			_active_messages.remove_at(i)
			continue

		if msg["move_count"] > 0.2:
			var move_step: float = msg["move_count"] * minf(0.25 * step_scale, 0.9)
			msg["pos"].y -= move_step
			msg["move_count"] -= move_step

		lbl.position = msg["pos"]
		var alpha := 1.0 if elapsed < 2.5 else clampf(1.0 - (elapsed - 2.5) / 0.5, 0.0, 1.0)
		lbl.modulate.a = alpha


func add_score_popup(screen_pos: Vector2, points: int) -> void:
	if not floating_layer or points <= 0:
		return

	var lbl := Label.new()
	lbl.text = "+%d" % points
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.custom_minimum_size = Vector2(90.0, 24.0)
	lbl.add_theme_font_override("font", FONT_FIELD_BOLD)
	lbl.add_theme_font_size_override("font_size", 18)
	lbl.add_theme_color_override("font_color", Color.WHITE)
	lbl.add_theme_color_override("font_outline_color", Color.BLACK)
	lbl.add_theme_color_override("font_shadow_color", Color.BLACK)
	lbl.add_theme_constant_override("outline_size", 3)
	lbl.add_theme_constant_override("shadow_offset_x", 1)
	lbl.add_theme_constant_override("shadow_offset_y", 2)
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE

	var start_pos := screen_pos - Vector2(45.0, 12.0)
	lbl.position = start_pos
	floating_layer.add_child(lbl)

	var vp := get_viewport()
	if not vp:
		return
	var viewport_size := vp.get_visible_rect().size
	var target := Vector2(viewport_size.x * 0.5 - 45.0, 16.0)
	var vel := (target - start_pos).normalized() * 6.0

	_active_score_popups.append({
		"label": lbl,
		"pos": start_pos,
		"vel": vel
	})


func _update_score_popups(delta: float) -> void:
	var step_scale := delta * 25.0
	for i in range(_active_score_popups.size() - 1, -1, -1):
		var pop := _active_score_popups[i]
		var lbl: Label = pop["label"]
		if not is_instance_valid(lbl):
			_active_score_popups.remove_at(i)
			continue

		pop["pos"] += pop["vel"] * step_scale
		pop["vel"] *= pow(1.05, step_scale)
		if pop["pos"].y <= 8.0:
			lbl.queue_free()
			_active_score_popups.remove_at(i)
			continue

		lbl.position = pop["pos"]
		var alpha := 1.0 if pop["pos"].y >= 160.0 else clampf((pop["pos"].y - 40.0) / 120.0, 0.0, 1.0)
		lbl.modulate.a = alpha


# ==============================================================================
# PAUSE SCREEN (DefineSprite_34_HUD.Paused)
# ==============================================================================

func toggle_pause() -> void:
	set_paused(not is_paused)


func set_paused(paused_state: bool) -> void:
	is_paused = paused_state
	if not is_paused and _settings_overlay != null and is_instance_valid(_settings_overlay):
		_settings_overlay.queue_free()
		_settings_overlay = null
	var lan_active: bool = has_node("/root/NetworkManager") and bool(get_node("/root/NetworkManager").is_network_active())
	if get_tree() and not lan_active:
		get_tree().paused = is_paused
	if pause_overlay:
		pause_overlay.visible = is_paused
		if is_paused:
			_build_pause_controls_panel()
			var upgrade_title := pause_overlay.get_node_or_null("UpgradeListTitle") as Label
			if upgrade_title:
				upgrade_title.visible = false
			var upgrade_cols := pause_overlay.get_node_or_null("UpgradeColumns") as Control
			if upgrade_cols:
				upgrade_cols.visible = false
			if _controls_panel != null:
				_controls_panel.visible = true
	pause_toggled.emit(is_paused)


func _populate_upgrade_list() -> void:
	var cols: Array[VBoxContainer] = [upgrade_col_1, upgrade_col_2, upgrade_col_3]
	for col in cols:
		if not col:
			continue
		for child in col.get_children():
			child.queue_free()

	var cur_max_mult := current_multiplier
	var parent := get_parent()
	if parent and "upgrade_manager" in parent and parent.upgrade_manager != null and is_instance_valid(parent.upgrade_manager):
		if "max_multiplier" in parent.upgrade_manager:
			cur_max_mult = maxi(cur_max_mult, int(parent.upgrade_manager.max_multiplier))

	var per_col := ceili(float(UPGRADE_LIST_ENTRIES.size()) / 3.0)
	for i in range(UPGRADE_LIST_ENTRIES.size()):
		var entry := UPGRADE_LIST_ENTRIES[i]
		var col_idx := mini(i / per_col, 2)
		var col := cols[col_idx]
		if not col:
			continue

		var is_unlocked := bool(unlocked_slots.get(entry["slot"], false)) and cur_max_mult >= int(entry["mult"])
		if entry["text"].begins_with("New"):
			is_unlocked = bool(unlocked_slots.get(entry["slot"], false))

		var row := _build_upgrade_row("x%d" % entry["mult"], entry["text"], is_unlocked)
		col.add_child(row)


func _build_upgrade_row(mult_text: String, desc_text: String, is_unlocked: bool) -> PanelContainer:
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(228.0, 21.0)
	panel.modulate.a = 1.0 if is_unlocked else 0.3

	var style := VietnamTheme.flat_style(Color(0.11, 0.14, 0.09, 0.55), VietnamTheme.COL_KHAKI, 1, 2, 4, 1)
	panel.add_theme_stylebox_override("panel", style)

	var hbox := HBoxContainer.new()
	hbox.add_theme_constant_override("separation", 0)
	panel.add_child(hbox)

	var mult_lbl := Label.new()
	mult_lbl.custom_minimum_size = Vector2(36.0, 19.0)
	mult_lbl.text = mult_text
	mult_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	mult_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	mult_lbl.add_theme_font_override("font", FONT_FIELD_BOLD)
	mult_lbl.add_theme_font_size_override("font_size", 11)
	mult_lbl.add_theme_color_override("font_color", VietnamTheme.COL_GOLD)
	hbox.add_child(mult_lbl)

	var sep := ColorRect.new()
	sep.custom_minimum_size = Vector2(1.0, 19.0)
	sep.color = VietnamTheme.COL_KHAKI
	hbox.add_child(sep)

	var desc_lbl := Label.new()
	desc_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	desc_lbl.text = " " + desc_text
	desc_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	desc_lbl.add_theme_font_override("font", FONT_FIELD_BODY)
	desc_lbl.add_theme_font_size_override("font_size", 11)
	desc_lbl.add_theme_color_override("font_color", Color(0.62, 0.88, 0.45, 1.0) if desc_text.begins_with("New") else VietnamTheme.COL_CREAM)
	hbox.add_child(desc_lbl)

	return panel


func _on_resume_pressed() -> void:
	if has_node("/root/SoundManager"):
		get_node("/root/SoundManager").play_sound(SoundManager.SOUND_CLICK)
	set_paused(false)


func _on_settings_pressed() -> void:
	if has_node("/root/SoundManager"):
		get_node("/root/SoundManager").play_sound(SoundManager.SOUND_CLICK)
	if _settings_overlay != null and is_instance_valid(_settings_overlay):
		return
	if SETTINGS_SCENE == null:
		return
	_settings_overlay = SETTINGS_SCENE.instantiate() as Control
	if _settings_overlay == null:
		return
	if "is_overlay" in _settings_overlay:
		_settings_overlay.is_overlay = true
	_settings_overlay.process_mode = Node.PROCESS_MODE_ALWAYS
	if _settings_overlay.has_signal("closed"):
		_settings_overlay.closed.connect(_on_settings_overlay_closed)
	if pause_overlay:
		pause_overlay.add_child(_settings_overlay)
	else:
		add_child(_settings_overlay)


func _on_settings_overlay_closed() -> void:
	_settings_overlay = null


func _on_quit_pressed() -> void:
	if has_node("/root/SoundManager"):
		get_node("/root/SoundManager").play_sound(SoundManager.SOUND_CLICK)
	set_paused(false)
	quit_requested.emit()


# ==============================================================================
# SPECTATOR BANNER & GAME OVER OVERLAY
# ==============================================================================

func set_spectating(active: bool, target_name: String = "", target_color: Color = Color(1.0, 0.92, 0.45, 1.0)) -> void:
	if not spectator_banner:
		return
	if not active or (game_over_overlay and game_over_overlay.visible):
		spectator_banner.visible = false
		return
	var clean := target_name.strip_edges()
	if clean.is_empty():
		clean = "Player"
	if spectator_label:
		spectator_label.text = "НАБЛЮДЕНИЕ: %s" % clean
		spectator_label.add_theme_color_override("font_color", target_color)
	if spectator_hint_label:
		spectator_hint_label.text = "Q / ←  ·  E / →  ·  ЛКМ — смена бойца"
	spectator_banner.visible = true


func is_spectating_visible() -> bool:
	return spectator_banner != null and spectator_banner.visible


func show_game_over(final_score: int, kills: int, wave: int, _is_lan_client: bool = false) -> void:
	if is_paused:
		set_paused(false)
	set_spectating(false)
	if game_over_title_label:
		game_over_title_label.text = "GAME  OVER"
	if game_over_score_label:
		game_over_score_label.text = "SCORE: %d" % maxi(final_score, 0)
	if game_over_kills_label:
		game_over_kills_label.text = "KILLS: %d" % maxi(kills, 0)
	if game_over_wave_label:
		game_over_wave_label.text = "WAVE: %d" % maxi(wave, 1)
	if game_over_menu_button:
		game_over_menu_button.text = "MAIN  MENU"
	if game_over_overlay:
		game_over_overlay.visible = true


func hide_game_over() -> void:
	if game_over_overlay:
		game_over_overlay.visible = false


func _on_game_over_menu_pressed() -> void:
	if has_node("/root/SoundManager"):
		get_node("/root/SoundManager").play_sound(SoundManager.SOUND_CLICK)
	game_over_menu_pressed.emit()
