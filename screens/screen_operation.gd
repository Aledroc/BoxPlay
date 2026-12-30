class_name ScreenOperation
extends Control

## Full screen menu of the operations system.
##
## Two phases share one screen:
##  * "operation" - the host picks one of the rolled operations right on the
##    painted island map: every operation is a pin standing on the land and
##    the rank selector sits inside the operation briefing.
##  * "loadout"   - every player picks one weapon per category from the
##    weapon icons and marks himself ready, the model of the local character
##    stands on the right.
##
## The whole interface is built in code and dressed with VietnamTheme.

signal mission_picked(index: int)
signal difficulty_picked(index: int)
signal front_picked(soviet: bool)
signal faction_picked(faction: String)
signal start_requested(index: int)
signal loadout_changed(loadout: Array)
signal ready_changed(ready: bool)
signal closed

const TEX_ISLAND: Texture2D = preload("res://assets/missions/op_island_map.jpg")
const TEX_COMMAND_BOARD:Texture2D=TEX_ISLAND
const TEX_NORTHERN_REGION:Texture2D=preload("res://assets/factions/soviet/region_map.svg")
const TEX_DELTA_REGION:Texture2D=preload("res://assets/factions/vietnam/region_map.jpg")
const DELTA_SECTOR_RECTS:Dictionary={1:Rect2(64,380,386,286),2:Rect2(52,54,402,310),3:Rect2(550,360,422,310),4:Rect2(548,54,430,310)}
# Crops use original region map pixels, not old Vietnam sector photography.
const NORTHERN_SECTOR_RECTS:Dictionary={
	1:Rect2(64,360,382,256), 2:Rect2(34,54,390,250),
	3:Rect2(630,352,374,260), 4:Rect2(540,45,398,278)
}
const NATIVE_SECTORS:Dictionary={
	"vietnam_sector_01_mekong":preload("res://assets/missions/maps/vietnam_sector_01.jpg"),
	"vietnam_sector_02_highland":preload("res://assets/missions/maps/vietnam_sector_02.jpg"),
	"vietnam_sector_03_swamp":preload("res://assets/missions/maps/vietnam_sector_03.jpg"),
	"vietnam_sector_04_bamboo":preload("res://assets/missions/maps/vietnam_sector_04.jpg")
}

## Skin used when the player has none.
const DEFAULT_SKIN: String = "gijoe"
## Animation of the character model, the first available one is used instead.
const CHARACTER_ANIM: String = "handgun_stand_1"
## The model has to be big and readable.
const CHARACTER_SCALE: float = 2.6
## Places the feet of the character on the origin of the sprite.
const CHARACTER_OFFSET: Vector2 = Vector2(-7.0, -45.0)

## Size of one operation pin on the map.
const PIN_WIDTH: float = 140.0
const PIN_HEIGHT: float = 82.0

## Where the operation pins stand on the painted island, fractions of the map.
## The spots are picked so that they always hit the land of the island.
const PIN_SPOTS: Array[Vector2] = [
	Vector2(.43,.64),Vector2(.65,.63),Vector2(.20,.29),Vector2(.81,.23),Vector2(.46,.22)
]
# Four geographic quarters of the hand-painted northern board. Indexed by MapNoise.Biome.
const NORTHERN_PIN_SPOTS:Array[Vector2]=[
	Vector2(.50,.50),Vector2(.25,.68),Vector2(.27,.25),Vector2(.76,.68),Vector2(.75,.25)
]
class OperationMapMarker extends Panel:
	var active:=false
	func _draw()->void:
		var center:=size*.5
		var r:=minf(size.x,size.y)*.45
		var shape:=PackedVector2Array([center+Vector2(0,-r),center+Vector2(r,0),center+Vector2(0,r),center+Vector2(-r,0)])
		draw_colored_polygon(shape,Color("#d4bb73") if active else Color("#32412a"))
		draw_polyline(PackedVector2Array([shape[0],shape[1],shape[2],shape[3],shape[0]]),Color("#121a12"),5.0,true)
		draw_polyline(PackedVector2Array([shape[0],shape[1],shape[2]]),Color("#e4c988") if active else Color("#c8ba82"),2.0,true)


## id, title and the weapons of every loadout row.
const LOADOUT_CATEGORIES: Array[Dictionary] = [
	{"id": "primary", "title": "ОСНОВНОЕ", "weapons": ["pistol", "shotgun", "uzi"]},
	{"id": "secondary", "title": "ДОПОЛНИТЕЛЬНОЕ", "weapons": ["railgun", "mine"]},
	{"id": "heavy", "title": "ТЯЖЁЛОЕ", "weapons": ["barrel", "rocket"]},
	{"id": "grenade", "title": "ГРАНАТА", "weapons": ["grenade"]}
]

const WEAPON_NAMES: Dictionary = {
	"pistol": "ПИСТОЛЕТ",
	"shotgun": "ДРОБОВИК",
	"uzi": "ПП",
	"railgun": "РЕЛЬСОГОН",
	"mine": "МИНА",
	"barrel": "БОЧКА",
	"rocket": "РАКЕТА",
	"grenade": "ГРАНАТА"
}

## Short Russian description of every weapon, shown under its icon.
const WEAPON_DESCS: Dictionary = {
	"pistol": "26 урона, 3 выстрела в секунду, боезапас бесконечный",
	"shotgun": "3-5 дробин по 51 урона, перезарядка 0,48 с",
	"uzi": "Автомат: 6 выстрелов в секунду, 35 урона, магазин на 100",
	"railgun": "Луч на 100 урона, пробивает стены, 15 зарядов",
	"mine": "Мина на 100 урона, ставится на землю, 10 штук",
	"barrel": "Бочка на 150 урона, сносит заряд и врагов рядом",
	"rocket": "250 урона, тяжёлый выстрел, перезарядка 0,48 с",
	"grenade": "150 урона, бросок, разрыв по площади, 20 штук"
}

## Normalized stats (0..100) and display texts for the HD1 weapon preview panel.
const WEAPON_STATS: Dictionary = {
	"pistol": {
		"damage": 18, "damage_text": "26",
		"fire_rate": 50, "fire_rate_text": "3.0/с",
		"ammo": 100, "ammo_text": "∞",
		"reload": 85, "reload_text": "0.33 с"
	},
	"shotgun": {
		"damage": 75, "damage_text": "3-5×51",
		"fire_rate": 35, "fire_rate_text": "2.1/с",
		"ammo": 40, "ammo_text": "20",
		"reload": 62, "reload_text": "0.48 с"
	},
	"uzi": {
		"damage": 24, "damage_text": "35",
		"fire_rate": 95, "fire_rate_text": "6.0/с",
		"ammo": 85, "ammo_text": "100",
		"reload": 88, "reload_text": "0.17 с"
	},
	"railgun": {
		"damage": 68, "damage_text": "100",
		"fire_rate": 40, "fire_rate_text": "2.0/с",
		"ammo": 30, "ammo_text": "15",
		"reload": 58, "reload_text": "0.50 с"
	},
	"mine": {
		"damage": 65, "damage_text": "100",
		"fire_rate": 25, "fire_rate_text": "1.0/с",
		"ammo": 20, "ammo_text": "10",
		"reload": 70, "reload_text": "0.40 с"
	},
	"barrel": {
		"damage": 82, "damage_text": "150",
		"fire_rate": 20, "fire_rate_text": "1.0/с",
		"ammo": 20, "ammo_text": "10",
		"reload": 65, "reload_text": "0.45 с"
	},
	"rocket": {
		"damage": 100, "damage_text": "250",
		"fire_rate": 35, "fire_rate_text": "2.1/с",
		"ammo": 25, "ammo_text": "10",
		"reload": 62, "reload_text": "0.48 с"
	},
	"grenade": {
		"damage": 80, "damage_text": "150",
		"fire_rate": 30, "fire_rate_text": "1.5/с",
		"ammo": 40, "ammo_text": "20",
		"reload": 55, "reload_text": "0.60 с"
	}
}

## Index of the picked operation.
var selected_index: int = -1
## True while the local player hosts the session.
var is_host: bool = false
## One weapon id per category: [primary, secondary, heavy, grenade].
var current_loadout: Array = []
## True when the local player marked himself ready.
var is_ready: bool = false
## True when everybody of the roster is ready.
var all_ready: bool = false
## The picked level of the difficulty ladder.
var difficulty_index: int = 0
## The skin of the character model.
var character_skin: String = DEFAULT_SKIN

## The pins of the operation phase, one per offered operation. The name is
## kept from the old list, the rows are pins on the island map now.
var operation_rows: Array = []
## category id -> the row button of the loadout phase.
var loadout_rows: Dictionary = {}
## category id -> the icon of the weapon picked in that row.
var loadout_icons: Dictionary = {}
## The model of the local character.
var character_sprite: AnimatedSprite2D = null
## Right side list of the players.
var roster_box: VBoxContainer = null

var _map_layer: Control = null
var _board_art:TextureRect
var _board_backdrop:ColorRect
var _op_tasks_label:Label
var _summary_cache:Dictionary={}
var _phase_title: Label = null
var _op_info_panel: PanelContainer = null
var _op_name_label: Label = null
var _op_stations_label: Label = null
var _op_modifiers_label: Label = null
var _op_briefing_divider: ColorRect = null
var _op_briefing_label: Label = null
var _diff_panel: PanelContainer = null
var _diff_label: Label = null
var _diff_previous:Button
var _diff_next:Button
var _diff_meter:HBoxContainer
var _diff_stats:Label
var _diff_desc:Label
var _sector_preview:TextureRect
var _sector_caption:Label
var _board_header:Label
var _front_strip:HBoxContainer
var _front_buttons:Array[Button]=[]
var _board_legend:Label
var _regional_catalog:VBoxContainer
var _regional_catalog_heading:Label
var _regional_catalog_entries:Array[Label]=[]
var _regional_catalog_front:=""
var _start_button: Button = null
var _waiting_label: Label = null
var _loadout_root: Control = null
var _loadout_box: VBoxContainer = null
var _slots_bar: HBoxContainer = null
var _slot_weapon_labels: Dictionary = {}
var _weapon_list_title: Label = null
var _weapon_list_box: VBoxContainer = null
var _weapon_list_buttons: Dictionary = {}
var _preview_name: Label = null
var _preview_icon: TextureRect = null
var _preview_desc: Label = null
var _stat_bars: Dictionary = {}
var _stat_values: Dictionary = {}
var _active_slot_id: String = "primary"
var _roster_panel: PanelContainer = null
var _ready_button: Button = null
var _all_ready_label: Label = null
var _options: Array = []
var _pin_labels: Dictionary = {}
## category id -> the label with the description of the picked weapon.
var _row_desc_labels: Dictionary = {}
var _selected_weapon: Dictionary = {}
var _icon_cache: Dictionary = {}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_selected_weapon = {"primary": "shotgun", "secondary": "railgun", "heavy": "barrel", "grenade": "grenade"}
	current_loadout = ["shotgun", "railgun", "barrel", "grenade"]
	_build_background()
	_build_operation_phase()
	_build_loadout_phase()
	_set_phase("operation")
	visible = false
	resized.connect(_layout_map)
	_layout_map.call_deferred()


# ==============================================================================
# PUBLIC API
# ==============================================================================

## Phase one: the operations as pins on the island map. Every option is
## {"name": String, "difficulty": int, "difficulty_title": String,
##  "stations": int, "modifiers": Array[String], "seed": int}.
## Only the host may pick and start the run, the others just look at the map.
func open_operation(options: Array, host: bool) -> void:
	_options = options
	_summary_cache.clear()
	is_host = host
	selected_index = -1
	_refresh_front()
	_rebuild_pins(options)
	_refresh_difficulty()
	_set_phase("operation")
	visible = true


## Phase two: weapon pick and readiness. The roster is
## {"slot": {"name": String, "ready": bool}}.
func open_loadout(roster: Dictionary) -> void:
	_set_phase("loadout")
	set_roster(roster)
	select_loadout_slot("primary")
	_refresh_loadout_rows()
	visible = true


## Highlights the given operation pin.
func set_selected_mission(index: int) -> void:
	if index < 0 or index >= _options.size():
		return
	selected_index = index
	_refresh_pins()
	_refresh_operation_info()


## The lobby tells the screen which level of the ladder is picked, the screen
## only moves the highlight and never answers with a signal.
func set_difficulty(index: int) -> void:
	var count := MissionTypes.difficulty_count()
	if count <= 0:
		return
	difficulty_index = clampi(index, 0, count - 1)
	_refresh_difficulty()


## The skin of the local player, the model of the character follows it.
func set_character(skin_id: String) -> void:
	var skin := skin_id.strip_edges().to_lower()
	if skin.is_empty():
		skin = DEFAULT_SKIN
	character_skin = skin
	_apply_character()


## Everybody is ready: show the start banner and let the host start the run.
func set_all_ready(is_ready: bool) -> void:
	all_ready = is_ready
	if _all_ready_label:
		_all_ready_label.visible = is_ready
	if _ready_button:
		_ready_button.disabled = is_ready
	if is_ready and is_host:
		start_requested.emit(selected_index)


## Rebuilds the player list on the right.
func set_roster(roster: Dictionary) -> void:
	if roster_box == null:
		return
	for child in roster_box.get_children():
		roster_box.remove_child(child)
		child.queue_free()
	if roster.is_empty():
		return
	var slots: Array = roster.keys()
	slots.sort()
	for slot in slots:
		var entry: Dictionary = roster[slot]
		var player_name := str(entry.get("name", "ИГРОК %s" % str(slot)))
		var ready_flag := bool(entry.get("ready", false))
		var row := HBoxContainer.new()
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_theme_constant_override("separation", 6)
		var name_lbl := _mk_label(player_name, 13, VietnamTheme.COL_CREAM)
		name_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		name_lbl.clip_text = true
		row.add_child(name_lbl)
		var state_lbl := _mk_label("ГОТОВ" if ready_flag else "ЖДЁТ", 13,
				Color(0.55, 0.85, 0.45) if ready_flag else VietnamTheme.COL_KHAKI)
		row.add_child(state_lbl)
		roster_box.add_child(row)


## Leaves the screen, the owner decides what happens next.
func close() -> void:
	closed.emit()


# ==============================================================================
# BUILDING
# ==============================================================================

func _build_background() -> void:
	# The theme background becomes the painted island map of the operation.
	VietnamTheme.set_background(self, false, 0.12)
	var bg := get_node_or_null("Background") as TextureRect
	if bg:
		bg.texture = TEX_ISLAND
		bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		bg.mouse_filter = Control.MOUSE_FILTER_IGNORE

	var backdrop := ColorRect.new()
	backdrop.name = "Backdrop"
	backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	VietnamTheme.apply_backdrop(backdrop)
	# The theme colour is very dense, the map has to stay readable under it.
	backdrop.color = Color(VietnamTheme.COL_BACKDROP.r, VietnamTheme.COL_BACKDROP.g,
			VietnamTheme.COL_BACKDROP.b, 0.42)
	add_child(backdrop)


func _build_operation_phase() -> void:
	_board_backdrop=ColorRect.new()
	_board_backdrop.set_anchors_preset(Control.PRESET_FULL_RECT);_board_backdrop.color=Color("#131b12")
	_board_backdrop.mouse_filter=Control.MOUSE_FILTER_IGNORE
	add_child(_board_backdrop)
	_board_art=TextureRect.new()
	_board_art.texture=TEX_COMMAND_BOARD;_board_art.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	_board_art.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_board_art.anchor_right=.62;_board_art.anchor_bottom=1.0;_board_art.offset_left=10;_board_art.offset_top=68;_board_art.offset_right=-8;_board_art.offset_bottom=-58
	_board_art.mouse_filter=Control.MOUSE_FILTER_IGNORE
	add_child(_board_art)
	_board_header=_mk_label("ФРОНТ",12,Color("#cbbd91"))
	_board_header.offset_left=14;_board_header.offset_top=47;_board_header.offset_right=88;_board_header.offset_bottom=66
	add_child(_board_header)
	_front_strip=HBoxContainer.new();_front_strip.name="FrontSelector"
	_front_strip.anchor_right=.62;_front_strip.offset_left=90;_front_strip.offset_top=43;_front_strip.offset_right=-8;_front_strip.offset_bottom=68
	_front_strip.add_theme_constant_override("separation",5);add_child(_front_strip)
	for i in 3:
		var btn:=Button.new();btn.name=["InfectedFront","SovietFront","DeltaFront"][i]
		btn.text=["ЗАРАЖЁННЫЕ","С-7 · СОВЕТЫ","Р-3 · ДЕЛЬТА"][i]
		_apply_small_button(btn,11);btn.custom_minimum_size=Vector2(92,24);btn.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		btn.toggle_mode=true;btn.focus_mode=Control.FOCUS_NONE
		btn.pressed.connect(_on_front_pressed.bind([SovietFaction.INFECTED,SovietFaction.SOVIET,VietnamFaction.ID][i]));_front_strip.add_child(btn);_front_buttons.append(btn)
	_board_legend=_mk_label("◆  Выбранный район   ·   ◇  Доступный район",11,VietnamTheme.COL_CREAM)
	_board_legend.anchor_top=1;_board_legend.anchor_bottom=1;_board_legend.offset_left=14;_board_legend.offset_right=480;_board_legend.offset_top=-40;_board_legend.offset_bottom=-12
	add_child(_board_legend)
	_map_layer = Control.new()
	_map_layer.name = "MapLayer"
	_map_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	_map_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_map_layer)

	_phase_title = _mk_label("ОПЕРАЦИИ", 26, VietnamTheme.COL_GOLD)
	_phase_title.name = "PhaseTitle"
	_phase_title.offset_left = 10.0
	_phase_title.offset_top = 6.0
	_phase_title.offset_right = 310.0
	_phase_title.offset_bottom = 40.0
	add_child(_phase_title)

	# The card of the picked operation: name, stations, modifiers and HQ dispatch.
	_op_info_panel = PanelContainer.new()
	_op_info_panel.name = "OperationInfo"
	_op_info_panel.anchor_left=.62
	_op_info_panel.anchor_right=1.0
	_op_info_panel.anchor_bottom=1.0
	_op_info_panel.offset_left=4.0
	_op_info_panel.offset_top=60.0
	_op_info_panel.offset_right=-10.0
	_op_info_panel.offset_bottom=-10.0
	# The map is busy behind the card, a dark plate keeps the text readable.
	_op_info_panel.add_theme_stylebox_override("panel", VietnamTheme.flat_style(
			Color(0.05, 0.07, 0.04, 0.90), VietnamTheme.COL_KHAKI, 2, 4, 12, 10))
	add_child(_op_info_panel)

	var info_vb := VBoxContainer.new()
	info_vb.add_theme_constant_override("separation", 3)
	_op_info_panel.add_child(info_vb)

	_op_name_label = _mk_label("ОПЕРАЦИЯ НЕ ВЫБРАНА", 17, VietnamTheme.COL_GOLD)
	_op_name_label.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	info_vb.add_child(_op_name_label)

	_op_stations_label = _mk_label("", 12, VietnamTheme.COL_CREAM)
	_op_stations_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	info_vb.add_child(_op_stations_label)

	_op_modifiers_label = _mk_label("", 12, VietnamTheme.COL_CREAM)
	_op_modifiers_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	info_vb.add_child(_op_modifiers_label)
	var preview_plate:=PanelContainer.new()
	preview_plate.clip_contents=true
	preview_plate.custom_minimum_size=Vector2(0,100)
	preview_plate.add_theme_stylebox_override("panel",VietnamTheme.flat_style(Color("#171f14"),Color("#8b7b4a"),1,0,0,0))
	info_vb.add_child(preview_plate)
	var preview_root:=Control.new();preview_root.custom_minimum_size=Vector2(0,100);preview_root.clip_contents=true
	preview_plate.add_child(preview_root)
	_sector_preview=TextureRect.new();_sector_preview.set_anchors_preset(Control.PRESET_FULL_RECT)
	_sector_preview.expand_mode=TextureRect.EXPAND_IGNORE_SIZE;_sector_preview.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_sector_preview.mouse_filter=Control.MOUSE_FILTER_IGNORE;preview_root.add_child(_sector_preview)
	var caption_strip:=ColorRect.new();caption_strip.color=Color("#151b12dc");caption_strip.set_anchors_preset(Control.PRESET_BOTTOM_WIDE);caption_strip.offset_top=-32;caption_strip.mouse_filter=Control.MOUSE_FILTER_IGNORE;preview_root.add_child(caption_strip)
	_sector_caption=_mk_label("РАЗВЕДКА РАЙОНА",11,VietnamTheme.COL_CREAM);_sector_caption.set_anchors_preset(Control.PRESET_FULL_RECT);_sector_caption.offset_left=7;_sector_caption.offset_right=-7;_sector_caption.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART;caption_strip.add_child(_sector_caption)
	var briefing_scroll:=ScrollContainer.new()
	briefing_scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	briefing_scroll.size_flags_vertical=Control.SIZE_EXPAND_FILL
	info_vb.add_child(briefing_scroll)
	var briefing_vb:=VBoxContainer.new()
	briefing_vb.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	briefing_vb.size_flags_vertical=Control.SIZE_EXPAND_FILL
	briefing_vb.add_theme_constant_override("separation",4)
	briefing_scroll.add_child(briefing_vb)
	_op_tasks_label=_mk_label("",14,VietnamTheme.COL_CREAM)
	_op_tasks_label.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	briefing_vb.add_child(_op_tasks_label)

	_op_briefing_divider = ColorRect.new()
	_op_briefing_divider.custom_minimum_size = Vector2(0.0, 1.0)
	_op_briefing_divider.color = Color(0.45, 0.39, 0.24, 0.65)
	_op_briefing_divider.visible = false
	briefing_vb.add_child(_op_briefing_divider)

	_op_briefing_label = _mk_label("", 11, Color(0.84, 0.78, 0.56, 0.96))
	_op_briefing_label.name = "OperationBriefing"
	_op_briefing_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_op_briefing_label.visible = false
	briefing_vb.add_child(_op_briefing_label)

	# One compact regional guide for every front. Mission goals above remain
	# selected-operation facts; the guide never reveals optional locations.
	_regional_catalog=VBoxContainer.new()
	_regional_catalog.name="RegionalObjectiveCatalog"
	_regional_catalog.add_theme_constant_override("separation",2)
	_regional_catalog.visible=false
	briefing_vb.add_child(_regional_catalog)
	_regional_catalog_heading=_mk_label("ОСОБЕННОСТИ ФРОНТА",10,VietnamTheme.COL_GOLD)
	_regional_catalog_heading.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	_regional_catalog_heading.visible=false
	_regional_catalog.add_child(_regional_catalog_heading)
	var catalog_grid:=GridContainer.new()
	catalog_grid.columns=2
	catalog_grid.add_theme_constant_override("h_separation",8)
	catalog_grid.add_theme_constant_override("v_separation",2)
	_regional_catalog.add_child(catalog_grid)
	for i in 4:
		var entry:=_mk_label("",10,VietnamTheme.COL_CREAM)
		entry.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		entry.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
		entry.custom_minimum_size.y=15.0
		entry.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
		catalog_grid.add_child(entry)
		_regional_catalog_entries.append(entry)

	_start_button = Button.new()
	_start_button.name = "StartButton"
	_start_button.text = "К ВЫКЛАДКЕ  →"
	_start_button.custom_minimum_size = Vector2(206.0, 42.0)
	_start_button.focus_mode = Control.FOCUS_NONE
	VietnamTheme.apply_button(_start_button, 18)
	_start_button.pressed.connect(_on_start_pressed)
	_start_button.anchor_left = 1.0
	_start_button.anchor_right = 1.0
	_start_button.offset_left = -214.0
	_start_button.offset_right = -8.0
	_start_button.offset_top = 8.0
	_start_button.offset_bottom = 50.0
	add_child(_start_button)

	_waiting_label = _mk_label("ЖДЁМ ХОСТА", 18, VietnamTheme.COL_CREAM)
	_waiting_label.name = "WaitingLabel"
	_waiting_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_waiting_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_waiting_label.anchor_left = 1.0
	_waiting_label.anchor_right = 1.0
	_waiting_label.offset_left = -214.0
	_waiting_label.offset_right = -8.0
	_waiting_label.offset_top = 8.0
	_waiting_label.offset_bottom = 50.0
	add_child(_waiting_label)

	# A single rank plate in the briefing, with clear previous/next controls.
	_diff_panel=PanelContainer.new();_diff_panel.name="DifficultyPanel"
	_diff_panel.add_theme_stylebox_override("panel",VietnamTheme.flat_style(Color("#242b1d"),Color("#756b48"),1,3,8,7))
	info_vb.add_child(_diff_panel)
	var diff_vb:=VBoxContainer.new();diff_vb.add_theme_constant_override("separation",4);_diff_panel.add_child(diff_vb)
	var heading:=_mk_label("УРОВЕНЬ УГРОЗЫ",11,Color("#cbbd91"));diff_vb.add_child(heading)
	var chooser:=HBoxContainer.new();chooser.add_theme_constant_override("separation",6);diff_vb.add_child(chooser)
	_diff_previous=Button.new();_diff_previous.name="PreviousDifficulty";_diff_previous.text="‹";_apply_small_button(_diff_previous,22);_diff_previous.custom_minimum_size=Vector2(36,30);_diff_previous.focus_mode=Control.FOCUS_NONE;chooser.add_child(_diff_previous)
	_diff_previous.pressed.connect(func():_on_difficulty_pressed(difficulty_index-1))
	_diff_label=_mk_label("",16,VietnamTheme.COL_GOLD);_diff_label.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER;_diff_label.vertical_alignment=VERTICAL_ALIGNMENT_CENTER;_diff_label.size_flags_horizontal=Control.SIZE_EXPAND_FILL;chooser.add_child(_diff_label)
	_diff_next=Button.new();_diff_next.name="NextDifficulty";_diff_next.text="›";_apply_small_button(_diff_next,22);_diff_next.custom_minimum_size=Vector2(36,30);_diff_next.focus_mode=Control.FOCUS_NONE;chooser.add_child(_diff_next)
	_diff_next.pressed.connect(func():_on_difficulty_pressed(difficulty_index+1))
	_diff_meter=HBoxContainer.new();_diff_meter.add_theme_constant_override("separation",3);diff_vb.add_child(_diff_meter)
	for i in MissionTypes.difficulty_count():
		var segment:=ColorRect.new();segment.size_flags_horizontal=Control.SIZE_EXPAND_FILL;segment.custom_minimum_size=Vector2(0,5);segment.mouse_filter=Control.MOUSE_FILTER_IGNORE;_diff_meter.add_child(segment)
	_diff_stats=_mk_label("",12,VietnamTheme.COL_CREAM);_diff_stats.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER;diff_vb.add_child(_diff_stats)
	_diff_desc=_mk_label("",11,Color("#cbbd91"));_diff_desc.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART;diff_vb.add_child(_diff_desc)
	_refresh_difficulty()


func _build_loadout_phase() -> void:
	_loadout_root = Control.new()
	_loadout_root.name = "LoadoutRoot"
	_loadout_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_loadout_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_loadout_root)

	# Adaptive vertical layout between the header title and the bottom action row.
	var main_vb := VBoxContainer.new()
	main_vb.name = "LoadoutMain"
	main_vb.anchor_right = 1.0
	main_vb.anchor_bottom = 1.0
	main_vb.offset_left = 10.0
	main_vb.offset_right = -10.0
	main_vb.offset_top = 46.0
	main_vb.offset_bottom = -74.0
	main_vb.add_theme_constant_override("separation", 10)
	_loadout_root.add_child(main_vb)

	# 1. Top slots bar: 4 loadout categories in HD1 style.
	_slots_bar = HBoxContainer.new()
	_slots_bar.name = "SlotsBar"
	_slots_bar.add_theme_constant_override("separation", 8)
	_slots_bar.custom_minimum_size = Vector2(0.0, 96.0)
	main_vb.add_child(_slots_bar)

	_slot_weapon_labels.clear()
	loadout_rows.clear()
	loadout_icons.clear()
	_row_desc_labels.clear()

	for cat in LOADOUT_CATEGORIES:
		var cat_id := str(cat["id"])
		var slot_btn := Button.new()
		slot_btn.name = "LoadoutSlot_" + cat_id
		slot_btn.focus_mode = Control.FOCUS_NONE
		slot_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		slot_btn.custom_minimum_size = Vector2(0.0, 92.0)
		slot_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		slot_btn.pressed.connect(select_loadout_slot.bind(cat_id))
		_slots_bar.add_child(slot_btn)

		var slot_vb := VBoxContainer.new()
		slot_vb.set_anchors_preset(Control.PRESET_FULL_RECT)
		slot_vb.offset_left = 6.0
		slot_vb.offset_right = -6.0
		slot_vb.offset_top = 4.0
		slot_vb.offset_bottom = -4.0
		slot_vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		slot_vb.add_theme_constant_override("separation", 2)
		slot_btn.add_child(slot_vb)

		var cat_lbl := _mk_label(str(cat["title"]), 11, VietnamTheme.COL_KHAKI)
		cat_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		slot_vb.add_child(cat_lbl)

		var icon := TextureRect.new()
		icon.name = "Icon"
		icon.custom_minimum_size = Vector2(48.0, 42.0)
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.size_flags_vertical = Control.SIZE_EXPAND_FILL
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		slot_vb.add_child(icon)

		var w_lbl := _mk_label("", 12, VietnamTheme.COL_CREAM)
		w_lbl.name = "WeaponName"
		w_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		w_lbl.clip_text = true
		slot_vb.add_child(w_lbl)

		loadout_rows[cat_id] = slot_btn
		loadout_icons[cat_id] = icon
		_slot_weapon_labels[cat_id] = w_lbl

	# 2. Middle 3-column area: weapon list | big preview & stats | roster + character.
	var body_hb := HBoxContainer.new()
	body_hb.name = "LoadoutBody"
	body_hb.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body_hb.add_theme_constant_override("separation", 10)
	main_vb.add_child(body_hb)

	# Left: weapon list for the active slot.
	var list_panel := PanelContainer.new()
	list_panel.name = "WeaponListPanel"
	list_panel.custom_minimum_size = Vector2(260.0, 0.0)
	list_panel.add_theme_stylebox_override("panel", VietnamTheme.flat_style(
			Color(0.05, 0.07, 0.04, 0.90), VietnamTheme.COL_KHAKI, 2, 4, 10, 10))
	body_hb.add_child(list_panel)

	var list_vb := VBoxContainer.new()
	list_vb.add_theme_constant_override("separation", 6)
	list_panel.add_child(list_vb)

	_weapon_list_title = _mk_label("ОСНОВНОЕ", 15, VietnamTheme.COL_GOLD)
	list_vb.add_child(_weapon_list_title)

	var list_scroll := ScrollContainer.new()
	list_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	list_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	list_vb.add_child(list_scroll)

	_weapon_list_box = VBoxContainer.new()
	_weapon_list_box.name = "WeaponListBox"
	_weapon_list_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_weapon_list_box.add_theme_constant_override("separation", 6)
	list_scroll.add_child(_weapon_list_box)
	_loadout_box = _weapon_list_box

	# Center: big weapon image, stat bars, and description.
	var preview_panel := PanelContainer.new()
	preview_panel.name = "WeaponPreviewPanel"
	preview_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	preview_panel.add_theme_stylebox_override("panel", VietnamTheme.flat_style(
			Color(0.05, 0.07, 0.04, 0.92), VietnamTheme.COL_KHAKI, 2, 4, 14, 12))
	body_hb.add_child(preview_panel)

	var prev_vb := VBoxContainer.new()
	prev_vb.add_theme_constant_override("separation", 8)
	preview_panel.add_child(prev_vb)

	_preview_name = _mk_label("", 22, VietnamTheme.COL_GOLD)
	_preview_name.name = "PreviewName"
	_preview_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	prev_vb.add_child(_preview_name)

	var img_frame := PanelContainer.new()
	img_frame.custom_minimum_size = Vector2(240.0, 128.0)
	img_frame.add_theme_stylebox_override("panel", VietnamTheme.flat_style(
			Color(0.03, 0.04, 0.02, 0.85), Color(0.36, 0.34, 0.24, 0.9), 1, 4, 10, 10))
	prev_vb.add_child(img_frame)

	_preview_icon = TextureRect.new()
	_preview_icon.name = "PreviewIcon"
	_preview_icon.custom_minimum_size = Vector2(220.0, 108.0)
	_preview_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_preview_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_preview_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	img_frame.add_child(_preview_icon)

	var stats_box := VBoxContainer.new()
	stats_box.name = "StatsBox"
	stats_box.add_theme_constant_override("separation", 5)
	prev_vb.add_child(stats_box)

	_stat_bars.clear()
	_stat_values.clear()
	var stat_defs: Array[Dictionary] = [
		{"id": "damage", "label": "УРОН"},
		{"id": "fire_rate", "label": "СКОРОСТР."},
		{"id": "ammo", "label": "БОЕЗАПАС"},
		{"id": "reload", "label": "ПЕРЕЗАРЯД."}
	]
	for sdef in stat_defs:
		var sid := str(sdef["id"])
		var srow := HBoxContainer.new()
		srow.add_theme_constant_override("separation", 8)
		stats_box.add_child(srow)

		var slbl := _mk_label(str(sdef["label"]), 12, VietnamTheme.COL_KHAKI)
		slbl.custom_minimum_size = Vector2(88.0, 0.0)
		slbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		srow.add_child(slbl)

		var bar := ProgressBar.new()
		bar.name = "StatBar_" + sid
		bar.min_value = 0.0
		bar.max_value = 100.0
		bar.show_percentage = false
		bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		bar.custom_minimum_size = Vector2(80.0, 14.0)
		bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		bar.add_theme_stylebox_override("background", VietnamTheme.flat_style(
				Color(0.11, 0.14, 0.09, 0.96), Color(0.32, 0.30, 0.20, 0.9), 1, 2, 0, 0))
		bar.add_theme_stylebox_override("fill", VietnamTheme.flat_style(
				VietnamTheme.COL_GOLD, VietnamTheme.COL_GOLD, 0, 2, 0, 0))
		srow.add_child(bar)

		var val_lbl := _mk_label("", 12, VietnamTheme.COL_CREAM)
		val_lbl.name = "StatValue_" + sid
		val_lbl.custom_minimum_size = Vector2(62.0, 0.0)
		val_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		val_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		srow.add_child(val_lbl)

		_stat_bars[sid] = bar
		_stat_values[sid] = val_lbl

	_preview_desc = _mk_label("", 12, VietnamTheme.COL_CREAM)
	_preview_desc.name = "PreviewDesc"
	_preview_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_preview_desc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	prev_vb.add_child(_preview_desc)

	# Right: roster on top, compact character preview below.
	var right_col := VBoxContainer.new()
	right_col.name = "RightColumn"
	right_col.custom_minimum_size = Vector2(210.0, 0.0)
	right_col.add_theme_constant_override("separation", 8)
	body_hb.add_child(right_col)

	_build_roster_panel(right_col)
	_build_character_model(right_col)
	_build_action_row()
	_rebuild_weapon_list()
	_refresh_loadout_rows()


func _build_character_model(parent: Control = null) -> void:
	var target: Control = parent if parent != null else _loadout_root
	var char_panel := PanelContainer.new()
	char_panel.name = "CharacterPanel"
	char_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	char_panel.custom_minimum_size = Vector2(180.0, 170.0)
	char_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	char_panel.add_theme_stylebox_override("panel", VietnamTheme.flat_style(
			Color(0.05, 0.07, 0.04, 0.88), VietnamTheme.COL_KHAKI, 2, 4, 8, 8))
	target.add_child(char_panel)

	var char_holder := Control.new()
	char_holder.name = "CharacterRoot"
	char_holder.clip_contents = true
	char_holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	char_panel.add_child(char_holder)

	character_sprite = AnimatedSprite2D.new()
	character_sprite.name = "CharacterSprite"
	character_sprite.centered = true
	character_sprite.offset = CHARACTER_OFFSET
	character_sprite.scale = Vector2(1.9, 1.9)
	character_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	character_sprite.position = Vector2(96.0, 138.0)
	char_holder.add_child(character_sprite)

	_apply_character()


func _build_roster_panel(parent: Control = null) -> void:
	var target: Control = parent if parent != null else _loadout_root
	_roster_panel = PanelContainer.new()
	_roster_panel.name = "RosterPanel"
	_roster_panel.custom_minimum_size = Vector2(180.0, 120.0)
	_roster_panel.add_theme_stylebox_override("panel", VietnamTheme.flat_style(
			Color(0.05, 0.07, 0.04, 0.90), VietnamTheme.COL_KHAKI, 2, 4, 10, 8))
	target.add_child(_roster_panel)

	var roster_vb := VBoxContainer.new()
	roster_vb.add_theme_constant_override("separation", 5)
	_roster_panel.add_child(roster_vb)

	var roster_title := _mk_label("ОТРЯД", 14, VietnamTheme.COL_GOLD)
	roster_vb.add_child(roster_title)

	roster_box = VBoxContainer.new()
	roster_box.add_theme_constant_override("separation", 3)
	roster_vb.add_child(roster_box)


func _build_action_row() -> void:
	var row := HBoxContainer.new()
	row.name = "ActionRow"
	row.anchor_right = 1.0
	row.anchor_top = 1.0
	row.anchor_bottom = 1.0
	row.offset_left = 8.0
	row.offset_right = -8.0
	row.offset_top = -66.0
	row.offset_bottom = -12.0
	row.add_theme_constant_override("separation", 12)
	_loadout_root.add_child(row)

	_ready_button = Button.new()
	_ready_button.name = "ReadyButton"
	_ready_button.text = "ГОТОВ"
	_ready_button.custom_minimum_size = Vector2(200.0, 46.0)
	_ready_button.toggle_mode = true
	_ready_button.focus_mode = Control.FOCUS_NONE
	VietnamTheme.apply_button(_ready_button, 18)
	_ready_button.toggled.connect(_on_ready_toggled)
	row.add_child(_ready_button)

	_all_ready_label = _mk_label("ВСЕ ГОТОВЫ — СТАРТ", 22, VietnamTheme.COL_GOLD)
	_all_ready_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_all_ready_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_all_ready_label.visible = false
	row.add_child(_all_ready_label)


# ==============================================================================
# OPERATION PINS
# ==============================================================================

func _rebuild_pins(options: Array) -> void:
	for child in _map_layer.get_children():
		_map_layer.remove_child(child)
		child.queue_free()
	operation_rows.clear()
	_pin_labels.clear()

	for i in range(options.size()):
		var opt: Dictionary = options[i]
		var pin := _make_pin(i, opt)
		_map_layer.add_child(pin)
		operation_rows.append(pin)

	if not options.is_empty():
		selected_index = 0
	_refresh_pins()
	_refresh_operation_info()
	_layout_map()


func _make_pin(index: int, data: Dictionary) -> Button:
	var pin := Button.new()
	pin.name = "MissionPin%d" % index
	pin.flat = true
	pin.focus_mode = Control.FOCUS_NONE
	pin.custom_minimum_size = Vector2(PIN_WIDTH, PIN_HEIGHT)
	pin.size = Vector2(PIN_WIDTH, PIN_HEIGHT)
	pin.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	pin.pressed.connect(_on_pin_pressed.bind(index))
	pin.tooltip_text=str(data.get("name","ОПЕРАЦИЯ"))+"\n"+MapNoise.TITLES[MapNoise.dominant_for(int(data.get("seed",0)))]+" · "+"главные цели: "+str(data.get("stations",0))

	var vb := VBoxContainer.new()
	vb.set_anchors_preset(Control.PRESET_FULL_RECT)
	vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_theme_constant_override("separation", 1)
	pin.add_child(vb)

	var marker := OperationMapMarker.new()
	marker.name = "Marker"
	marker.custom_minimum_size = Vector2(40.0, 40.0)
	marker.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	marker.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_child(marker)

	marker.add_theme_stylebox_override("panel",StyleBoxEmpty.new())
	var mark_label := _mk_label("%02d"%(index+1), 15, VietnamTheme.COL_DARK)
	mark_label.set_anchors_preset(Control.PRESET_FULL_RECT)
	mark_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	mark_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	marker.add_child(mark_label)

	var caption:=PanelContainer.new()
	caption.mouse_filter=Control.MOUSE_FILTER_IGNORE
	caption.add_theme_stylebox_override("panel",VietnamTheme.flat_style(Color("#20291def"),Color("#625d42"),1,2,4,2))
	vb.add_child(caption)
	var labels_box:=VBoxContainer.new()
	labels_box.mouse_filter=Control.MOUSE_FILTER_IGNORE
	labels_box.add_theme_constant_override("separation",1)
	caption.add_child(labels_box)
	var title := _mk_label(MapNoise.TITLES[MapNoise.dominant_for(int(data.get("seed",0)))].to_upper(), 14, VietnamTheme.COL_CREAM)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.clip_text = true
	title.custom_minimum_size = Vector2(PIN_WIDTH-10, 0.0)
	labels_box.add_child(title)

	var stations := _mk_label("ГЛАВНЫЕ: %d"%int(data.get("stations",0)), 11, VietnamTheme.COL_KHAKI)
	stations.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	stations.custom_minimum_size = Vector2(PIN_WIDTH-10, 0.0)
	labels_box.add_child(stations)

	_pin_labels[index] = {"marker": marker, "mark": mark_label, "title": title, "stations": stations}
	return pin


func _refresh_pins() -> void:
	for i in range(operation_rows.size()):
		var pin: Button = operation_rows[i]
		var selected := (i == selected_index)
		var labels: Dictionary = _pin_labels.get(i, {})
		if labels.is_empty():
			continue
		# A client only looks at the map, its pins swallow no clicks at all.
		pin.mouse_filter = Control.MOUSE_FILTER_STOP if is_host else Control.MOUSE_FILTER_IGNORE
		pin.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if is_host else Control.CURSOR_ARROW
		var marker:OperationMapMarker = labels["marker"]
		marker.active=selected;marker.queue_redraw()
		var mark: Label = labels["mark"]
		var title: Label = labels["title"]
		var stations: Label = labels["stations"]
		if selected:
			mark.add_theme_color_override("font_color", VietnamTheme.COL_DARK)
			title.add_theme_color_override("font_color", VietnamTheme.COL_GOLD)
			stations.add_theme_color_override("font_color", VietnamTheme.COL_CREAM)
			pin.modulate = Color.WHITE
		else:
			mark.add_theme_color_override("font_color", Color("#eee0b2"))
			title.add_theme_color_override("font_color", Color(0.86, 0.84, 0.76, 1.0))
			stations.add_theme_color_override("font_color", Color(0.85, 0.82, 0.70, 1.0))
			pin.modulate = Color(0.98, 0.98, 0.94, 1.0)


func _refresh_operation_info() -> void:
	if _op_name_label == null:
		return
	if selected_index < 0 or selected_index >= _options.size():
		_op_name_label.text = "ОПЕРАЦИЯ НЕ ВЫБРАНА"
		_op_stations_label.text = ""
		_op_modifiers_label.text = ""
		_op_tasks_label.text="Выберите один из разведанных районов."
		if _op_briefing_divider:
			_op_briefing_divider.visible = false
		if _op_briefing_label:
			_op_briefing_label.text = ""
			_op_briefing_label.visible = false
		return
	var opt: Dictionary = _options[selected_index]
	_op_name_label.text = str(opt.get("name", "ОПЕРАЦИЯ")).to_upper()
	var diff_title := str(opt.get("difficulty_title", "")).to_upper()
	var seed_value:int=int(opt.get("seed",0))
	var level:int=int(opt.get("difficulty",difficulty_index))
	var key:="%d:%d"%[seed_value,level]
	if not _summary_cache.has(key):_summary_cache[key]=MissionGenerator.generate_summary(seed_value,level)
	var briefing:Dictionary=_summary_cache[key]
	var selected_front:=FactionRegistry.from_seed(seed_value)
	var selected_biome:=MapNoise.dominant_for(seed_value)
	if selected_front==VietnamFaction.ID and DELTA_SECTOR_RECTS.has(selected_biome):
		var crop:=AtlasTexture.new();crop.atlas=TEX_DELTA_REGION;crop.region=DELTA_SECTOR_RECTS[selected_biome];crop.filter_clip=true
		_sector_preview.texture=crop
	elif selected_front==SovietFaction.SOVIET and NORTHERN_SECTOR_RECTS.has(selected_biome):
		var crop:=AtlasTexture.new()
		crop.atlas=TEX_NORTHERN_REGION
		crop.region=NORTHERN_SECTOR_RECTS[selected_biome]
		crop.filter_clip=true
		_sector_preview.texture=crop
	else:
		_sector_preview.texture=NATIVE_SECTORS.get(str(briefing.sector_id),TEX_ISLAND)
	_sector_caption.text=FactionRegistry.region_name(selected_front)+" / "+MapNoise.TITLES[selected_biome].to_upper()
	_op_stations_label.text="ГЛАВНЫЕ: %d  /  ПОБОЧНЫЕ: %d"%[int(briefing.station_count),int(briefing.side_objective_count)]
	var biome_id:=MapNoise.dominant_for(seed_value)
	_op_modifiers_label.text="%s  ·  %s  ·  %s"%[FactionRegistry.title(FactionRegistry.from_seed(seed_value)), "НОЧЬ" if bool(briefing.is_night) else "ДЕНЬ",diff_title]
	var rows:Array[String]=["ГЛАВНЫЕ ЦЕЛИ"]
	for st in briefing.stations:
		rows.append("◆ %s   /   %s"%[str(st.codename),str(st.objective.title)])
	rows.append("◇ Побочки — по желанию.")
	_op_tasks_label.text="\n".join(rows)
	if _op_briefing_label:
		var dispatch:=""
		if not briefing.stations.is_empty():
			var guide:=_front_guide(selected_front)
			dispatch=str(guide.headquarters)+"\n"+str(guide.brief)
		_op_briefing_divider.visible=not dispatch.is_empty()
		_op_briefing_label.visible=not dispatch.is_empty()
		_op_briefing_label.text=dispatch
	_refresh_regional_guide(selected_front)


func _on_pin_pressed(index: int) -> void:
	# A client only looks at the map, it never picks anything.
	if not is_host:
		return
	if index < 0 or index >= _options.size():
		return
	set_selected_mission(index)
	mission_picked.emit(index)


## Places every pin on its spot of the painted island.
func _layout_map() -> void:
	if _map_layer == null:
		return
	if _regional_catalog:
		_regional_catalog.visible=_show_regional_guide()
	if _op_briefing_label:
		_op_briefing_label.custom_minimum_size.y=0.0
	# The two upper marks are only 26% of the drawn map apart. Adjust
	# real hitboxes and caption widths on compact windows, not the map.
	var map_width:=_map_point(1.,0.).x-_map_point(0.,0.).x
	var width:=clampf(map_width*.25-5.,98.,PIN_WIDTH)
	for i in range(operation_rows.size()):
		var pin: Button = operation_rows[i]
		var labels:Dictionary=_pin_labels.get(i,{})
		for key in ["title","stations"]:
			if labels.has(key):
				var label:Label=labels[key]
				label.custom_minimum_size.x=width-10.
				if key=="title":label.add_theme_font_size_override("font_size",12 if width<124. else 14)
		pin.custom_minimum_size=Vector2(width,PIN_HEIGHT)
		pin.size=Vector2(width,PIN_HEIGHT)
		var spot := _pin_spot(i)
		pin.position = spot - Vector2(width * 0.5, 22.0)


func _pin_spot(index: int) -> Vector2:
	var biome:=MapNoise.dominant_for(int(_options[index].get("seed",0))) if index<_options.size() else 0
	var spot:Vector2=NORTHERN_PIN_SPOTS[biome] if _is_northern_front() or _selected_front()==VietnamFaction.ID else PIN_SPOTS[biome]
	return _map_point(spot.x,spot.y)


## The point of the island (fractions of the picture) on the screen.
func _map_point(u: float, v: float) -> Vector2:
	var tex_size:Vector2=_board_art.texture.get_size() if is_instance_valid(_board_art) and _board_art.texture!=null else TEX_COMMAND_BOARD.get_size()
	var view:=_board_art.size if is_instance_valid(_board_art) else size
	var origin:=_board_art.position if is_instance_valid(_board_art) else Vector2.ZERO
	if tex_size.x<=0 or tex_size.y<=0 or view.x<=0 or view.y<=0:return origin+Vector2(u*view.x,v*view.y)
	var drawn:=tex_size*minf(view.x/tex_size.x,view.y/tex_size.y)
	return origin+(view-drawn)*.5+Vector2(u*drawn.x,v*drawn.y)


# ==============================================================================
# DIFFICULTY
# ==============================================================================

# Presentation-only dossier. Describe real game states, not hypothetical
# activities. Every front has the same amount of briefing space.
static func _front_guide(id:String)->Dictionary:
	match id:
		SovietFaction.SOVIET:
			return {"short_title":"СЕВЕРНЫЙ РУБЕЖ / С-7","headquarters":"ШТАБ «ЛОТОС-СЕВЕР»","brief":"Отряды, собаки и техника. Шумовая приманка отвлекает только заражённых.","features":["Поддержка отрядов","Собаки и техника","Подстанция С-7","Полевая почта"]}
		VietnamFaction.ID:
			return {"short_title":"ТРОПЫ ДЕЛЬТЫ / Р-3","headquarters":"ПОЛЕВОЙ ШТАБ · Р-3","brief":"Деревья и временные зоны замедления. Активную зону можно закрыть через E.","features":["Деревья и зоны","Закрытие зоны · E","Три метки Дельты","Сушильный двор"]}
		_:
			return {"short_title":"ДЕЛЬТА-9","headquarters":"ШТАБ · ДЕЛЬТА-9","brief":"Орды и мутации. Шумовая приманка отвлекает заражённых.","features":["Орды и мутации","Появление из земли","Заражённый привал","Шумовая приманка"]}

func _show_regional_guide()->bool:
	# The canvas uses scaled logical coordinates; window size reflects
	# the actual space on the player's display.
	var window:=get_window()
	return selected_index>=0 and is_instance_valid(window) and window.size.x>=1200 and window.size.y>=800

func _refresh_regional_guide(front:String)->void:
	if _regional_catalog:
		_regional_catalog.visible=selected_index>=0 and size.y>=680.0
	if _regional_catalog_entries.size()!=4 or _regional_catalog_front==front:return
	_regional_catalog_front=front
	var guide:=_front_guide(front)
	_regional_catalog_heading.text="ОСОБЕННОСТИ ФРОНТА"
	for i in 4:
		_regional_catalog_entries[i].text="◇ "+str(guide.features[i])

func _selected_front()->String:
	return FactionRegistry.from_seed(int(_options[0].get("seed",0))) if not _options.is_empty() else SovietFaction.INFECTED

func _is_northern_front()->bool:
	return _selected_front()==SovietFaction.SOVIET

func _refresh_front()->void:
	var current:=_selected_front();var soviet:=current==SovietFaction.SOVIET
	for i in _front_buttons.size():
		var btn:Button=_front_buttons[i]
		btn.set_pressed_no_signal([SovietFaction.INFECTED,SovietFaction.SOVIET,VietnamFaction.ID][i]==current)
		btn.disabled=not is_host
	if _board_art:
		_board_art.texture=TEX_DELTA_REGION if current==VietnamFaction.ID else (TEX_NORTHERN_REGION if soviet else TEX_COMMAND_BOARD)
		_board_art.modulate=Color.WHITE
	if _board_legend:
		_board_legend.text="%s · 4 РАЙОНА · %d ТИПОВ ЦЕЛЕЙ"%[str(_front_guide(current).short_title),FactionRegistry.operation_pool(current).size()]
	_refresh_regional_guide(current)
	if _board_header:_board_header.text="ФРОНТ"
	_layout_map()

func _on_front_pressed(value:Variant)->void:
	if not is_host:return
	var id:String=(SovietFaction.SOVIET if bool(value) else SovietFaction.INFECTED) if value is bool else str(value)
	_refresh_front()
	if id!=VietnamFaction.ID:front_picked.emit(id==SovietFaction.SOVIET)
	faction_picked.emit(id)

func _refresh_difficulty() -> void:
	if not is_instance_valid(_diff_label):return
	var level:Dictionary=MissionTypes.difficulty_by_index(difficulty_index)
	_diff_label.text="%02d  ·  %s"%[difficulty_index+1,str(level.get("title",""))]
	_diff_previous.disabled=not is_host or difficulty_index<=0
	_diff_next.disabled=not is_host or difficulty_index>=MissionTypes.difficulty_count()-1
	for i in _diff_meter.get_child_count():
		var segment:ColorRect=_diff_meter.get_child(i)
		segment.color=Color("#ba9b55").lerp(Color("#b35b37"),float(i)/9.) if i<=difficulty_index else Color("#424735")
	_diff_stats.text="ВРАГИ ×%.2f    ОПЫТ ×%.2f"%[float(level.get("enemy_mult",1.)),float(level.get("xp_mult",1.))]
	_diff_desc.text=str(level.get("desc",""))


func _on_difficulty_pressed(index: int) -> void:
	if not is_host:
		return
	if index < 0 or index >= MissionTypes.difficulty_count():
		return
	difficulty_index = index
	_refresh_difficulty()
	difficulty_picked.emit(index)


# ==============================================================================
# LOADOUT
# ==============================================================================

## Selects which loadout slot is currently being edited.
func select_loadout_slot(cat_id: String) -> void:
	var cat := _category_by_id(cat_id)
	if cat.is_empty():
		return
	_active_slot_id = cat_id
	_rebuild_weapon_list()
	_refresh_loadout_rows()


## Selects a weapon for the given loadout category and emits loadout_changed.
func select_weapon(cat_id: String, weapon_id: String) -> void:
	var cat := _category_by_id(cat_id)
	if cat.is_empty():
		return
	var weapons: Array = cat.get("weapons", [])
	if weapons.find(weapon_id) < 0:
		return
	for i in range(LOADOUT_CATEGORIES.size()):
		var c: Dictionary = LOADOUT_CATEGORIES[i]
		if str(c["id"]) != cat_id:
			continue
		_selected_weapon[cat_id] = weapon_id
		if current_loadout.size() != LOADOUT_CATEGORIES.size():
			current_loadout.resize(LOADOUT_CATEGORIES.size())
		current_loadout[i] = weapon_id
		break
	_refresh_loadout_rows()
	loadout_changed.emit(current_loadout)


## Rebuilds the weapon list buttons on the left for the active slot.
func _rebuild_weapon_list() -> void:
	if _weapon_list_box == null:
		return
	for child in _weapon_list_box.get_children():
		_weapon_list_box.remove_child(child)
		child.queue_free()
	_weapon_list_buttons.clear()

	var cat := _category_by_id(_active_slot_id)
	if cat.is_empty():
		return
	if _weapon_list_title:
		_weapon_list_title.text = str(cat.get("title", "")).to_upper()

	var weapons: Array = cat.get("weapons", [])
	for weapon_variant in weapons:
		var weapon_id := str(weapon_variant)
		var btn := Button.new()
		btn.name = "WeaponBtn_" + weapon_id
		btn.focus_mode = Control.FOCUS_NONE
		btn.custom_minimum_size = Vector2(0.0, 48.0)
		btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		btn.pressed.connect(select_weapon.bind(_active_slot_id, weapon_id))
		_weapon_list_box.add_child(btn)

		var hb := HBoxContainer.new()
		hb.set_anchors_preset(Control.PRESET_FULL_RECT)
		hb.offset_left = 8.0
		hb.offset_right = -8.0
		hb.offset_top = 4.0
		hb.offset_bottom = -4.0
		hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hb.add_theme_constant_override("separation", 8)
		btn.add_child(hb)

		var icon := TextureRect.new()
		icon.custom_minimum_size = Vector2(40.0, 36.0)
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		icon.texture = _weapon_icon(weapon_id)
		hb.add_child(icon)

		var lbl := _mk_label(str(WEAPON_NAMES.get(weapon_id, weapon_id.to_upper())), 14, VietnamTheme.COL_CREAM)
		lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		hb.add_child(lbl)

		_weapon_list_buttons[weapon_id] = {"button": btn, "label": lbl}


func _refresh_loadout_rows() -> void:
	for cat in LOADOUT_CATEGORIES:
		var cat_id := str(cat["id"])
		var picked := str(_selected_weapon.get(cat_id, ""))
		var is_active := (cat_id == _active_slot_id)
		if loadout_rows.has(cat_id):
			var slot_btn: Button = loadout_rows[cat_id]
			var border := VietnamTheme.COL_GOLD if is_active else VietnamTheme.COL_KHAKI
			var bg := Color(0.24, 0.21, 0.10, 0.96) if is_active else Color(0.08, 0.10, 0.06, 0.92)
			slot_btn.add_theme_stylebox_override("normal", VietnamTheme.flat_style(bg, border, 2, 4, 4, 4))
			slot_btn.add_theme_stylebox_override("hover", VietnamTheme.flat_style(
					Color(0.20, 0.24, 0.14, 0.96), VietnamTheme.COL_GOLD, 2, 4, 4, 4))
			slot_btn.add_theme_stylebox_override("pressed", VietnamTheme.flat_style(
					Color(0.28, 0.24, 0.10, 0.98), VietnamTheme.COL_GOLD, 2, 4, 4, 4))
		if loadout_icons.has(cat_id):
			var icon: TextureRect = loadout_icons[cat_id]
			icon.texture = _weapon_icon(picked)
		if _slot_weapon_labels.has(cat_id):
			var wlbl: Label = _slot_weapon_labels[cat_id]
			wlbl.text = str(WEAPON_NAMES.get(picked, picked.to_upper()))
			wlbl.add_theme_color_override("font_color", VietnamTheme.COL_GOLD if is_active else VietnamTheme.COL_CREAM)

	var active_weapon := str(_selected_weapon.get(_active_slot_id, ""))
	for wid in _weapon_list_buttons.keys():
		var entry: Dictionary = _weapon_list_buttons[wid]
		var btn: Button = entry["button"]
		var lbl: Label = entry["label"]
		var selected := (str(wid) == active_weapon)
		var border := VietnamTheme.COL_GOLD if selected else VietnamTheme.COL_KHAKI
		var bg := Color(0.28, 0.24, 0.10, 0.96) if selected else Color(0.10, 0.13, 0.08, 0.92)
		btn.add_theme_stylebox_override("normal", VietnamTheme.flat_style(bg, border, 2 if selected else 1, 3, 4, 4))
		btn.add_theme_stylebox_override("hover", VietnamTheme.flat_style(
				Color(0.20, 0.24, 0.14, 0.98), VietnamTheme.COL_GOLD, 2, 3, 4, 4))
		btn.add_theme_stylebox_override("pressed", VietnamTheme.flat_style(
				Color(0.30, 0.26, 0.12, 1.0), VietnamTheme.COL_GOLD, 2, 3, 4, 4))
		lbl.add_theme_color_override("font_color", VietnamTheme.COL_GOLD if selected else VietnamTheme.COL_CREAM)

	if _preview_name:
		_preview_name.text = str(WEAPON_NAMES.get(active_weapon, active_weapon.to_upper()))
	if _preview_icon:
		_preview_icon.texture = _weapon_icon(active_weapon)
	if _preview_desc:
		_preview_desc.text = str(WEAPON_DESCS.get(active_weapon, ""))

	var stats: Dictionary = WEAPON_STATS.get(active_weapon, {})
	for sid in ["damage", "fire_rate", "ammo", "reload"]:
		if _stat_bars.has(sid):
			var bar: ProgressBar = _stat_bars[sid]
			bar.value = float(stats.get(sid, 0))
		if _stat_values.has(sid):
			var vlbl: Label = _stat_values[sid]
			vlbl.text = str(stats.get(sid + "_text", ""))


func _category_by_id(cat_id: String) -> Dictionary:
	for cat in LOADOUT_CATEGORIES:
		if str(cat["id"]) == cat_id:
			return cat
	return {}


func _weapon_icon(weapon_id: String) -> Texture2D:
	if weapon_id.is_empty():
		return null
	if _icon_cache.has(weapon_id):
		return _icon_cache[weapon_id]
	var tex: Texture2D = null
	for path in [
		"res://assets/weapons/icons/%s.png" % weapon_id,
		"res://assets/ui/weapons/%s.png" % weapon_id,
		"res://assets/sprites/hud/icon_%s.png" % weapon_id
	]:
		if ResourceLoader.exists(path):
			var res := ResourceLoader.load(path)
			if res is Texture2D:
				tex = res
				break
	_icon_cache[weapon_id] = tex
	return tex


func _on_ready_toggled(pressed: bool) -> void:
	is_ready = pressed
	ready_changed.emit(pressed)


func _on_start_pressed() -> void:
	start_requested.emit(selected_index)


# ==============================================================================
# CHARACTER MODEL
# ==============================================================================

func _apply_character() -> void:
	if character_sprite == null:
		return
	var frames := _load_character_frames(character_skin)
	if frames == null:
		frames = _load_character_frames(DEFAULT_SKIN)
	if frames == null:
		return
	character_sprite.sprite_frames = frames
	if frames.has_animation(CHARACTER_ANIM):
		character_sprite.play(CHARACTER_ANIM)
		return
	var names := frames.get_animation_names()
	if not names.is_empty():
		character_sprite.play(names[0])


func _load_character_frames(skin: String) -> SpriteFrames:
	var path := "res://assets/characters/%s_frames.tres" % skin
	if not ResourceLoader.exists(path):
		return null
	return ResourceLoader.load(path) as SpriteFrames


# ==============================================================================
# PHASES
# ==============================================================================

func _set_phase(phase: String) -> void:
	match phase:
		"loadout":
			_phase_title.text = "ВЫКЛАДКА"
			_map_layer.visible = false
			_board_art.visible=false
			_board_header.visible=false;_board_legend.visible=false
			if _front_strip:_front_strip.visible=false
			_board_backdrop.visible=false
			_op_info_panel.visible = false
			_diff_panel.visible = false
			_start_button.visible = false
			_waiting_label.visible = false
			_loadout_root.visible = true
		_:
			_phase_title.text = "ПОЛЕВОЙ ШТАБ"
			_map_layer.visible = true
			_board_art.visible=true
			_board_header.visible=true;_board_legend.visible=true
			if _front_strip:_front_strip.visible=true
			_board_backdrop.visible=true
			_op_info_panel.visible = true
			_diff_panel.visible = true
			_refresh_difficulty()
			_start_button.visible = is_host
			_waiting_label.visible = not is_host
			_loadout_root.visible = false


func _apply_small_button(btn: Button, font_size: int) -> void:
	# Compact themed plates for the two rank navigation controls.
	VietnamTheme.apply_button(btn, font_size)
	btn.add_theme_stylebox_override("normal", VietnamTheme.flat_style(
			Color(0.11, 0.14, 0.09, 0.94), VietnamTheme.COL_KHAKI, 1, 3, 6, 2))
	btn.add_theme_stylebox_override("hover", VietnamTheme.flat_style(
			Color(0.22, 0.27, 0.16, 0.98), VietnamTheme.COL_GOLD, 1, 3, 6, 2))
	btn.add_theme_stylebox_override("pressed", VietnamTheme.flat_style(
			Color(0.30, 0.36, 0.20, 1.0), VietnamTheme.COL_GOLD, 2, 3, 6, 2))
	btn.add_theme_stylebox_override("hover_pressed", VietnamTheme.flat_style(
			Color(0.30, 0.36, 0.20, 1.0), VietnamTheme.COL_GOLD, 2, 3, 6, 2))
	btn.add_theme_stylebox_override("focus", VietnamTheme.flat_style(
			Color(0.22, 0.27, 0.16, 0.98), VietnamTheme.COL_GOLD, 1, 3, 6, 2))
	btn.add_theme_stylebox_override("disabled", VietnamTheme.flat_style(
			Color(0.09, 0.11, 0.07, 0.90), Color(0.30, 0.28, 0.20, 0.60), 1, 3, 6, 2))
	btn.custom_minimum_size = Vector2(140.0, 26.0)


func _mk_label(text: String, size: int, color: Color) -> Label:
	var lbl := Label.new()
	lbl.text = text
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	VietnamTheme.apply_label(lbl, color == VietnamTheme.COL_GOLD)
	lbl.add_theme_font_size_override("font_size", size)
	lbl.add_theme_color_override("font_color", color)
	return lbl
