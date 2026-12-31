class_name LobbyWorld
extends Node2D

const LoreVoice := preload("res://ui/lore_voice.gd")

## Playable Black Lotus Lobby / Hub scene.
## Launches immediately on game start, auto-hosts LAN on DEFAULT_PORT,
## lets 1-4 players walk around & shoot on the range, and provides interactive
## floor pads + hybrid UI for mode/map/skin selection and Join IP.

const LOBBY_VIETNAM_ROOM_SCENE: PackedScene = preload("res://world/rooms/lobby_vietnam_room.tscn")
const LoreDataScript = preload("res://scripts/lore_data.gd")
const PLAYER_SCENE: PackedScene = preload("res://entities/player.tscn")
const BARREL_SCENE: PackedScene = preload("res://objects/barrel.tscn")
const LOBBY_BARREL_ART:=preload("res://assets/sprites/objects/barrel.svg")
const ZOMBIE_SCENE: PackedScene = preload("res://entities/zombie.tscn")
const BULLET_SCENE: PackedScene = preload("res://weapons/bullet.tscn")
const EXPLOSION_FX_SCENE: PackedScene = preload("res://effects/explosion_fx.tscn")
const BLOOD_SPLAT_SCENE: PackedScene = preload("res://effects/blood_splat.tscn")
const SETTINGS_SCENE: PackedScene = preload("res://screens/screen_settings.tscn")
const FONT_BOLD: FontFile = preload("res://assets/fonts/field/IBMPlexSans-Bold.ttf")
const FONT_REGULAR: FontFile = preload("res://assets/fonts/field/IBMPlexSans-Regular.ttf")

const TEX_MENU_FRAME: Texture2D = preload("res://assets/lobby/vietnam_menu_frame.png")

## The island map with the rolled operations and the weapon pick of every
## player of the squad.
const OPERATION_SCENE: PackedScene = preload("res://screens/screen_operation.tscn")
const ARMORY_SCENE: PackedScene = preload("res://ui/armory_screen.tscn")
const LOADOUT_SCENE: PackedScene = preload("res://ui/loadout_screen.tscn")
## How many operations the host offers at the same time.
const OPERATION_OPTION_COUNT: int = 4

const SKIN_OPTIONS: Array[Dictionary] = [
	{"id": "boxhead", "label": "BOXHEAD"},
	{"id": "gijoe", "label": "HELLDIVER"},
	{"id": "bond", "label": "JOHN WICK"},
	{"id": "swat", "label": "DOOMSLAYER"},
	{"id": "bambo", "label": "T-800"},
	{"id": "chief", "label": "MASTER CHIEF"},
	{"id": "gordon", "label": "GORDON FREEMAN"},
	{"id": "mando", "label": "MANDALORIAN"},
	{"id": "deadpool", "label": "DEADPOOL"},
	{"id": "rambo", "label": "RAMBO"},
	{"id": "robocop", "label": "ROBOCOP"},
	{"id": "kratos", "label": "KRATOS"},
	{"id": "leon", "label": "LEON KENNEDY"},
	{"id": "boykisser", "label": "BOYKISSER"}
]

const NET_WEAPON_IDS: Array[String] = [
	"pistol", "shotgun", "uzi", "grenade", "barrel",
	"mine", "rocket", "railgun"
]

## The two red drums and the target block standing on the firing range
## platform of the painted camp.
const BARREL_POSITIONS: Array[Vector2] = [
	Vector2(479.0, 383.0),
	Vector2(563.0, 383.0)
]
const DUMMY_POSITION: Vector2 = Vector2(521.0, 386.0)
## How close the player has to be to an object for it to light up.
## The radius is measured from the object itself, so the station reacts the
## same from every side the player can walk up to.
const ZONE_RADIUS: float = 78.0
## Interactive props are highlighted along their own silhouette by a
## shader, so the glow hugs the object instead of boxing it in.
const SHADER_OUTLINE: Shader = preload("res://assets/lobby/prop_outline.gdshader")
const COL_PROP_OUTLINE := Color(1.0, 0.88, 0.38, 0.55)
const COL_PROP_OUTLINE_ACTIVE := Color(1.0, 0.86, 0.28, 1.0)
const SNAPSHOT_INTERVAL: float = 1.0 / 25.0

@onready var camera: Camera2D = $Camera2D
@onready var entities: Node2D = $Entities
@onready var projectiles: Node2D = $Projectiles
@onready var collectables: Node2D = $Collectables

var current_room: RoomBase = null
var players: Array[PlayerEntity] = []
var players_by_slot: Dictionary = {}
var is_game_over: bool = false

## The classic game modes are gone, a lobby always prepares an operation.
var selected_mode: int = GameManager.GameMode.COOP
var selected_world_index: int = 0
## Difficulty of the operation, ten levels.
var selected_difficulty: int = 0

## The operations the host offered, the picked one and the loadout of the
## local player.
var _operation_screen: ScreenOperation = null
var _difficulty_screen: ScreenDifficulty = null
var _bestiary_screen: ScreenBestiary = null
var _armory_screen: ArmoryScreen = null
var _loadout_screen: LoadoutScreen = null
var _operation_options: Array = []
var _soviet_front:=false
var _faction_choice:String=SovietFaction.INFECTED
var _selected_operation: int = -1
var _local_loadout: Array = []
var _local_stratagems: Array[String] = ["turret_m60", "napalm_f4", "m60", "artillery_105"]
var _local_ready: bool = false
var _all_ready_sent: bool = false
## True once the squad moved from the island map to the weapon pick.
var _loadout_phase_started: bool = false

var _bg_backdrop: CanvasLayer = null
var _ui_layer: CanvasLayer = null
var _zones_root: Node2D = null
var _zones: Array[Dictionary] = []
var _active_zone_id: String = ""
var _last_camera_target: Vector2 = Vector2(352.0, 272.0)
var _bar_room:BlueOysterRoom
var _local_bar_inside:=false
var _bar_pending_until:=0
var _bar_last_handoff:Dictionary={}
var _bar_fade_rect:ColorRect
var _bar_fade_tween:Tween
var _bar_backdrop_color:=Color(.149,.267,.125,1.)
var _bar_interact_panel:PanelContainer
var _bar_seat_button:Button
var _bar_exit_button:Button
var _bar_talk_button:Button
var _bar_interact_status:Label
var _bar_dialogue:Label
const BAR_SEATED_VISUAL:=preload("res://assets/characters/lobby_seated_visual.gd")


var _range_barrels: Array[Barrel] = [null, null]
var _range_barrel_respawn_pending: Array[bool] = [false, false]
var _range_dummy: ZombieEntity = null
var _range_dummy_respawn_pending: bool = false
var _puppet_barrels: Array[Barrel] = [null, null]
# Dynamic replicas are pictures only, never gameplay objects or bodies.
var _dynamic_barrel_visuals:Dictionary={}
var _puppet_dummy: ZombieEntity = null

var _net_hooks_connected: bool = false
var _snapshot_accum: float = 0.0
var _client_input_sequence:=0
var _last_remote_shot:Dictionary={}
var _offline_host_reason: String = ""
var _detected_ips: Array[Dictionary] = []

# HUD & Modals
var _copy_ip_btn: Button = null
var _ip_copied_feedback: bool = false
var _roster_label: Label = null
var _status_label: Label = null
var _prompt_label: Label = null
var _weapon_hint_label: Label = null

var _active_modal: String = "" # "", "join", "skin", "pause", "settings"
var _modal_backdrop: ColorRect = null

var _join_panel: PanelContainer = null
var _join_ip_input: LineEdit = null
var _join_port_input: LineEdit = null
var _join_status_label: Label = null

var _skin_panel: PanelContainer = null
var _skin_frame: NinePatchRect = null
var _skin_name_input: LineEdit = null
var _skin_buttons: Dictionary = {}
var _skin_scroll: ScrollContainer
var _skin_bio_scroll: ScrollContainer
var _skin_details_button: Button
var _skin_details_open:=false
var _skin_preview_sprite: AnimatedSprite2D = null
var _skin_preview_stage: Control
var _skin_preview_rig: Node2D
var _skin_preview_holder: Node2D
var _section_navigation: CanvasLayer
var _skin_preview_name: Label = null
var _skin_archive_index:Label
var _skin_dossier_callsign: Label = null
var _skin_dossier_profile: Label = null
var _skin_dossier_text: Label = null
var _skin_dossier_quote: Label = null
var _pending_skin_id: String = "gijoe"

var _pause_panel: PanelContainer = null
var _pause_frame: NinePatchRect = null
var _settings_overlay: Control = null


func _ready() -> void:
	_ensure_dark_backdrop()
	RenderingServer.set_default_clear_color(Color(0.149, 0.267, 0.125, 1.0))
	y_sort_enabled = true
	# The camp and its props live on the painted ground; players, barrels and
	# bullets have to draw on top of them.
	if entities:
		entities.z_index = 1
	if projectiles:
		projectiles.z_index = 2
	if collectables:
		collectables.z_index = 1

	if has_node("/root/GameManager"):
		var gm = get_node("/root/GameManager")
		gm.delete_world()
		# Only operations are left, the classic modes are gone.
		selected_mode = GameManager.GameMode.COOP
		selected_world_index = 0
		gm.set_game_mode(GameManager.GameMode.COOP)
		gm.selected_world_index = 0
		if gm.current_state != GameManager.State.MAIN:
			gm.change_state(GameManager.State.MAIN)

	if has_node("/root/SaveData"):
		selected_difficulty = clampi(
			int(get_node("/root/SaveData").mission_difficulty),
			0,
			MissionTypes.difficulty_count() - 1
		)

	if has_node("/root/SoundManager"):
		var sm = get_node("/root/SoundManager")
		sm.stop_zombie_ambience()
		sm.stop_music()

	_load_lobby_room()
	_install_blue_oyster()
	_create_lobby_zones()
	_build_lobby_ui()
	_build_operation_screen()
	_section_navigation = preload("res://ui/lobby_section_navigation.gd").new()
	_section_navigation.name = "LobbySectionNavigation"
	_section_navigation.configure(self)
	add_child(_section_navigation)
	_init_network_lobby()
	_sync_lobby_players()
	_setup_shooting_range()
	_update_zone_visuals()
	_update_prompt_banner()
	_update_hud_info()
	if has_node("/root/NetworkManager"):
		var nm:=get_node("/root/NetworkManager")
		if not nm.lobby_return_notice.is_empty():
			_flash_status(nm.lobby_return_notice)
			nm.lobby_return_notice=""
	_update_camera(1.0, true)
	if OS.get_environment("BLACK_LOTUS_RELEASE_SMOKE") == "1" and "--release-smoke" in OS.get_cmdline_user_args() and (DisplayServer.get_name() == "headless" or OS.get_environment("BLACK_LOTUS_RELEASE_SMOKE_GL") == "1"):
		_start_release_smoke.call_deferred()


func _start_release_smoke() -> void:
	var runner: Node = load("res://scripts/release_smoke.gd").new()
	get_tree().root.add_child(runner)
	runner.call_deferred("run", self)


func _exit_tree() -> void:
	if _local_bar_inside:RenderingServer.set_default_clear_color(_bar_backdrop_color)
	_disconnect_network_hooks()


func _ensure_dark_backdrop() -> void:
	if _bg_backdrop and is_instance_valid(_bg_backdrop):
		return
	_bg_backdrop = CanvasLayer.new()
	_bg_backdrop.name = "DarkBackdrop"
	_bg_backdrop.layer = -100
	var rect := ColorRect.new()
	rect.color = Color(0.149, 0.267, 0.125, 1.0)
	rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bg_backdrop.add_child(rect)
	add_child(_bg_backdrop)


func _load_lobby_room() -> void:
	if LOBBY_VIETNAM_ROOM_SCENE:
		current_room = LOBBY_VIETNAM_ROOM_SCENE.instantiate() as RoomBase
		if current_room:
			add_child(current_room)
			move_child(current_room, 0)


# ==============================================================================
# PRIVATE SOCIAL SPACE: validated personal portals, no team teleport.
# ==============================================================================
func _install_blue_oyster()->void:
	if is_instance_valid(_bar_room):return
	_bar_room=BlueOysterRoom.new();add_child(_bar_room)
	if current_room is LobbyVietnamRoom:current_room.add_blue_oyster_exterior()
	var layer:=CanvasLayer.new();layer.name="BlueOysterPortalFade";layer.layer=90;add_child(layer)
	_bar_fade_rect=ColorRect.new();_bar_fade_rect.color=Color(0,0,0,0)
	_bar_fade_rect.mouse_filter=Control.MOUSE_FILTER_IGNORE
	layer.add_child(_bar_fade_rect);_bar_fade_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build_bar_interaction_panel()

func _build_bar_interaction_panel()->void:
	_oyster.name="OysterSession"
	add_child(_oyster)
	var layer:=CanvasLayer.new();layer.name="BlueOysterInteractions";layer.layer=18;add_child(layer)
	_bar_interact_panel=PanelContainer.new();_bar_interact_panel.name="InteractionPanel";_bar_interact_panel.visible=false
	_bar_interact_panel.position=Vector2(12.,130.);_bar_interact_panel.custom_minimum_size=Vector2(220.,0.)
	_bar_interact_panel.add_theme_stylebox_override("panel",VietnamTheme.flat_style(Color("#18231c"),Color("#8c9168"),1,0,10,7));layer.add_child(_bar_interact_panel)
	var column:=VBoxContainer.new();column.add_theme_constant_override("separation",7);_bar_interact_panel.add_child(column)
	var title:=Label.new();title.text="ГОЛУБАЯ УСТРИЦА";title.add_theme_font_size_override("font_size",20);title.add_theme_color_override("font_color",VietnamTheme.COL_CREAM);column.add_child(title)
	_bar_interact_status=Label.new();_bar_interact_status.text="СВОБОДНЫЕ МЕСТА";_bar_interact_status.add_theme_font_size_override("font_size",13);column.add_child(_bar_interact_status)
	_bar_seat_button=_make_hud_button("СЕСТЬ [E]",Color("#344331"),VietnamTheme.COL_GOLD,VietnamTheme.COL_CREAM,14);column.add_child(_bar_seat_button);_bar_seat_button.pressed.connect(func():request_blue_oyster_seat())
	_bar_talk_button=_make_hud_button("СЧЁТЧИК · ПОГОВОРИТЬ",Color("#344331"),VietnamTheme.COL_GOLD,VietnamTheme.COL_CREAM,14);column.add_child(_bar_talk_button);_bar_talk_button.pressed.connect(_bar_talk)
	_delta_button=_make_hud_button("ДЕЛЬТА-9")
	column.add_child(_delta_button)
	_delta_button.pressed.connect(_open_delta_table)
	_duel_button=_make_hud_button("АРМРЕСТЛИНГ · ПРОБЕЛ")
	column.add_child(_duel_button)
	_duel_button.pressed.connect(_open_delta_table.bind(true))
	for kind in ["foam","fate"]:
		var game_button:=_make_hud_button(_oyster.TITLES[kind])
		column.add_child(game_button)
		_party_buttons.append(game_button)
		game_button.pressed.connect(_oyster.send.bind(kind))
	for btn in [_join_game,_decline_game]:
		column.add_child(btn)
		btn.hide()
	_join_game.pressed.connect(func():_oyster.send("watch" if _oyster.nearby else "accept"))
	_decline_game.pressed.connect(func():_oyster.send("leave"))
	_bar_dialogue=Label.new();_bar_dialogue.visible=false;_bar_dialogue.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART;_bar_dialogue.custom_minimum_size.x=200.;_bar_dialogue.add_theme_color_override("font_color",VietnamTheme.COL_CREAM);column.add_child(_bar_dialogue)
	_bar_exit_button=_make_hud_button("ВЫЙТИ В ЛАГЕРЬ [E]",Color("#343d2c"),VietnamTheme.COL_GOLD,VietnamTheme.COL_CREAM,14);column.add_child(_bar_exit_button);_bar_exit_button.pressed.connect(func():request_blue_oyster_exit())

func _near_bar_counter(p:PlayerEntity)->bool:
	if not is_in_blue_oyster(p):return false
	var logical:=BlueOysterRoom.logical_at(p.global_position-_bar_room.global_position)
	return logical.x>=25. and logical.x<=165. and logical.y>=77. and logical.y<=112.

func _bar_talk()->void:
	var p:=_get_local_player()
	if not _near_bar_counter(p):return
	if is_instance_valid(_oyster.hub):
		# The introductory conversation is optional lore, not a permanent order lock.
		if SaveData.get_oyster_available_chapter("counter")==0:
			_oyster.hub.open_npc_talk("counter")
		else:
			_oyster.hub.open_npc_drinks("counter")
		return
	_bar_dialogue.visible=not _bar_dialogue.visible
	_bar_dialogue.text="СЧЁТЧИК: «Четыре кружки. И одна полка для тех, кто не вернулся.»"
	if _bar_dialogue.visible:LoreVoice.say(_bar_dialogue,"bar_5")

func _update_bar_interaction_panel()->void:
	if not is_instance_valid(_bar_interact_panel):return
	var p:=_get_local_player();var inside:=is_in_blue_oyster(p)
	var watching := _oyster.nearby and _oyster.close_enough(_get_local_player_index())
	if is_instance_valid(_oyster.hub):_oyster.hub.set_watch_available(watching)
	var at_seat := inside and int(p.get_meta("lobby_bar_seat",-1))>=0
	_delta_button.visible=at_seat and _oyster.offer=="" and not _oyster.nearby
	_duel_button.visible=_delta_button.visible
	for b in _party_buttons:b.visible=_delta_button.visible
	_join_game.visible=watching or (_oyster.offer!="" and _oyster.offer!="ОЖИДАНИЕ")
	_join_game.text="НАБЛЮДАТЬ [E]" if watching else "ПРИНЯТЬ · "+_oyster.offer
	_decline_game.visible=_oyster.offer!=""
	_decline_game.text="ОЖИДАНИЕ · ОТМЕНИТЬ" if _oyster.offer=="ОЖИДАНИЕ" else "ОТКАЗАТЬСЯ"
	if is_instance_valid(_delta_table) and not at_seat and not _oyster.watching:_delta_table.queue_free()
	_bar_interact_panel.visible=inside and not is_any_menu_open()
	if not inside:
		_bar_dialogue.visible=false;return
	var seated:=int(p.get_meta("lobby_bar_seat",-1))>=0
	var free:=_bar_room.player_seats.size()
	for other in players:
		if is_instance_valid(other) and int(other.get_meta("lobby_bar_seat",-1))>=0:free-=1
	_bar_interact_status.text="СВОБОДНЫЕ МЕСТА: %d / %d"%[maxi(0,free),_bar_room.player_seats.size()]
	_bar_seat_button.text="ВСТАТЬ [E]" if seated else "СЕСТЬ [E]"
	_bar_seat_button.disabled=not seated and (_bar_room.nearest_open_seat(p,players)<0 or _opening_activity_blocks_portal())
	_bar_talk_button.disabled=not _near_bar_counter(p)
	if _bar_talk_button.disabled:_bar_dialogue.visible=false
	_bar_exit_button.disabled=seated or p.global_position.distance_to(_bar_room.global_position+BlueOysterRoom.DOOR)>BlueOysterRoom.DOOR_RADIUS

func request_blue_oyster_seat()->bool:
	var p:=_get_local_player()
	if not is_in_blue_oyster(p) or p.is_dead:return false
	var old:=int(p.get_meta("lobby_bar_seat",-1))
	var target:=-1 if old>=0 else _bar_room.nearest_open_seat(p,players)
	if old<0 and (target<0 or _opening_activity_blocks_portal()):return false
	if _is_lan_client():
		if Time.get_ticks_msec()<_bar_pending_until:return false
		_bar_pending_until=Time.get_ticks_msec()+1200
		get_node("/root/NetworkManager").send_client_weapon_action("lobby_bar_seat",target)
		return true
	return _handle_blue_oyster_seat(p,target)

func _set_bar_seat_state(p:PlayerEntity,index:int)->void:
	var old:=int(p.get_meta("lobby_bar_seat",-1))
	if old==index:return
	if index>=0:
		if old<0:
			p.set_meta("bar_saved_collision_layer",p.collision_layer);p.set_meta("bar_saved_collision_mask",p.collision_mask)
		p.collision_layer=0;p.collision_mask=0
		p.set_meta("lobby_bar_seat",index);p.set_meta("lobby_bar_seat_direction",_bar_room.seat_direction(index))
		p.set_meta("lobby_bar_seat_height",_bar_room.seat_height(index));p.set_meta("lobby_bar_footrest",_bar_room.seat_footrest(index))
		p.facing_direction=BAR_SEATED_VISUAL.facing_for(_bar_room.seat_direction(index));p.input_locked=true
		p.is_crouching=false;p.is_sprinting=false
	else:
		p.collision_layer=int(p.get_meta("bar_saved_collision_layer",p.collision_layer));p.collision_mask=int(p.get_meta("bar_saved_collision_mask",p.collision_mask))
		p.remove_meta("bar_saved_collision_layer");p.remove_meta("bar_saved_collision_mask")
		p.remove_meta("lobby_bar_seat");p.remove_meta("lobby_bar_seat_direction");p.remove_meta("lobby_bar_seat_height");p.remove_meta("lobby_bar_footrest");p.input_locked=false
	p.velocity=Vector2.ZERO;p.move_velocity=Vector2.ZERO
	if p==_get_local_player():_bar_pending_until=0

func _handle_blue_oyster_seat(p:PlayerEntity,index:int)->bool:
	if _is_lan_client() or not is_in_blue_oyster(p) or p.is_dead or players_by_slot.get(p.player_index)!=p:return false
	var old:=int(p.get_meta("lobby_bar_seat",-1))
	if old==index:return false
	var dest:=Vector2(INF,INF)
	if index==-1 and old>=0:
		dest=_bar_room.seat_release_point(p,players,old)
	elif old<0 and index>=0 and index<_bar_room.player_seats.size() and not _opening_activity_blocks_portal():
		if p.global_position.distance_to(_bar_room.seat_world(index))>32.:return false
		for other in players:
			if is_instance_valid(other) and other!=p and int(other.get_meta("lobby_bar_seat",-1))==index:return false
		var rig:Node2D=p.visual_root.get("_body_rig") if is_instance_valid(p.visual_root) else null
		if not is_instance_valid(rig) or not rig.is_configured() or not rig.uses_reference_pose():return false
		dest=_bar_room.seat_world(index)
	if not dest.is_finite():return false
	_set_bar_seat_state(p,index);p.accept_lobby_portal_position(dest)
	_bar_room.update_depth(players);_update_bar_interaction_panel();_update_active_zone();_update_prompt_banner()
	if _is_lan_host():_broadcast_lobby_snapshot()
	return true

func is_in_blue_oyster(p:PlayerEntity)->bool:
	return is_instance_valid(p) and is_instance_valid(_bar_room) and _bar_room.contains_world(p.global_position)

# Common entry point for the exterior E trigger and optional local station
# UI button. The button creates a self-request, never chooses a target slot.
func request_blue_oyster_entry(from_station:bool=false)->bool:
	var p:=_get_local_player()
	if not is_instance_valid(p) or p.is_dead or is_in_blue_oyster(p):return false
	if from_station and not is_any_menu_open():return false
	if not from_station and p.global_position.distance_to(BlueOysterRoom.CAMP_ENTRY)>BlueOysterRoom.DOOR_RADIUS:return false
	if _opening_activity_blocks_portal():return false
	if _is_lan_client():
		if Time.get_ticks_msec()<_bar_pending_until:return false
		_bar_pending_until=Time.get_ticks_msec()+1200
		get_node("/root/NetworkManager").send_client_weapon_action("lobby_bar_station_enter" if from_station else "lobby_bar_enter",0)
		return true
	return _handle_blue_oyster_request(p,true,from_station)

func request_blue_oyster_exit()->bool:
	var p:=_get_local_player()
	if is_instance_valid(p) and int(p.get_meta("lobby_bar_seat",-1))>=0:return false
	if not is_in_blue_oyster(p) or p.global_position.distance_to(_bar_room.global_position+BlueOysterRoom.DOOR)>BlueOysterRoom.DOOR_RADIUS or p.is_dead:return false
	if _is_lan_client():
		if Time.get_ticks_msec()<_bar_pending_until:return false
		_bar_pending_until=Time.get_ticks_msec()+1200
		get_node("/root/NetworkManager").send_client_weapon_action("lobby_bar_exit",0)
		return true
	return _handle_blue_oyster_request(p,false,false)

func _opening_activity_blocks_portal()->bool:
	var nm:=get_node_or_null("/root/NetworkManager")
	return _loadout_phase_started or (is_instance_valid(nm) and nm.operation_preparing)

func _handle_blue_oyster_request(p:PlayerEntity,enter:bool,from_station:bool=false)->bool:
	# Called on host or offline local hub only; remote caller's existing
	# authenticated peer-slot mapping is handled before this method.
	if _is_lan_client() or not is_instance_valid(p) or p.is_dead or not is_instance_valid(_bar_room) or not _bar_room.room_ready:return false
	if players_by_slot.get(p.player_index)!=p or is_in_blue_oyster(p)==enter or int(p.get_meta("lobby_bar_seat",-1))>=0:return false
	if Time.get_ticks_msec()-int(_bar_last_handoff.get(p.player_index,-10000))<230:return false
	var dest:=Vector2(INF,INF)
	if enter:
		if _opening_activity_blocks_portal():return false
		# Station shortcut is an intentional lobby-only navigation affordance.
		# Requests are limited to the caller's own actor, no target fields.
		if not current_room or not current_room.get_playable_bounds().has_point(p.global_position):return false
		if not from_station and p.global_position.distance_to(BlueOysterRoom.CAMP_ENTRY)>BlueOysterRoom.DOOR_RADIUS:return false
		dest=_bar_room.find_entry_slot(p,players)
	else:
		if p.global_position.distance_to(_bar_room.global_position+BlueOysterRoom.DOOR)>BlueOysterRoom.DOOR_RADIUS:return false
		for point in BlueOysterRoom.CAMP_EXIT_SPOTS:
			if _is_lobby_spot_clear(point,p,[]):dest=point;break
	if not dest.is_finite():return false
	p.set_meta("lobby_social_zone",enter)
	p.accept_lobby_portal_position(dest)
	if not enter:p.z_index=0
	# Depth must already be valid in the portal confirmation frame.
	# Waiting for the next physics tick briefly places a new guest under furniture.
	_bar_room.update_depth(players)
	_bar_last_handoff[p.player_index]=Time.get_ticks_msec()
	if p==_get_local_player():_refresh_blue_oyster_view()
	if _is_lan_host():_broadcast_lobby_snapshot()
	return true

func _refresh_blue_oyster_view()->void:
	var p:=_get_local_player()
	var inside:=is_in_blue_oyster(p)
	if inside==_local_bar_inside:return
	_local_bar_inside=inside;_bar_pending_until=0
	if inside and is_any_menu_open():_close_modals()
	if current_room is LobbyVietnamRoom:current_room.set_local_interior_lighting(inside)
	if _bg_backdrop and _bg_backdrop.get_child_count()>0:
		(_bg_backdrop.get_child(0) as ColorRect).color=BlueOysterRoom.INDOOR_COLOR if inside else _bar_backdrop_color
	RenderingServer.set_default_clear_color(BlueOysterRoom.INDOOR_COLOR if inside else _bar_backdrop_color)
	if is_instance_valid(_bar_fade_rect):
		if _bar_fade_tween and _bar_fade_tween.is_valid():_bar_fade_tween.kill()
		_bar_fade_rect.color=Color(0,0,0,1)
		_bar_fade_tween=create_tween()
		_bar_fade_tween.tween_property(_bar_fade_rect,"color:a",0.,.26).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	if is_instance_valid(p):_last_camera_target=p.global_position
	_update_camera(1.,true)
	_update_active_zone()
	_update_prompt_banner()

func _reset_blue_oyster_visitors()->void:
	# Joining another host / losing the host must not retain an orphaned
	# far-away actor. Existing avatar and chosen gear stay in place.
	_bar_last_handoff.clear();_bar_pending_until=0
	for p in players:
		if is_instance_valid(p) and int(p.get_meta("lobby_bar_seat",-1))>=0:_set_bar_seat_state(p,-1)
		if is_instance_valid(p) and is_in_blue_oyster(p):
			p.accept_lobby_portal_position(_find_safe_lobby_spawn(BlueOysterRoom.CAMP_ENTRY,p,[]))
		if is_instance_valid(p):
			p.set_meta("lobby_social_zone",false);p.z_index=0
	_refresh_blue_oyster_view()

# ==============================================================================
# INTERACTIVE FLOOR ZONES
# ==============================================================================

func _create_lobby_zones() -> void:
	_zones.clear()
	_zones_root = Node2D.new()
	_zones_root.name = "LobbyZones"
	_zones_root.z_index = -1
	add_child(_zones_root)
	if current_room:
		move_child(_zones_root, 1)

	# Every station is a real place of the painted camp: the radio console at
	# the command post, the order board, the map table and the weapons crate.
	# `pos` is where the player stands, `label` is where the sign hangs.
	var specs: Array[Dictionary] = [
		{"id": "start", "pos": Vector2(221.0, 229.0), "prop": "radio"},
		{"id": "operations", "pos": Vector2(559.0, 298.0), "prop": "map_table"},
		{"id": "skin", "pos": Vector2(225.0, 411.0), "prop": "weapon_crate"},
		{"id": "armory", "pos": Vector2(161.0, 390.0), "prop": "tent_green"}
	]

	for spec in specs:
		var z_node := Node2D.new()
		z_node.name = "Terminal_%s" % str(spec["id"]).capitalize()
		z_node.position = spec["pos"]
		# Stations live inside the camp so they sort with the rest of the props.
		var zone_parent: Node = entities
		if current_room and current_room.pieces:
			zone_parent = current_room.pieces
		elif not entities:
			zone_parent = _zones_root
		zone_parent.add_child(z_node)

		# The prop itself is what gets highlighted.
		var prop: Sprite2D = null
		if current_room:
			prop = current_room.get_node_or_null("Pieces/Prop_%s" % str(spec["prop"])) as Sprite2D
		# The glow is triggered around the object, not around one stand
		# point, so it lights up no matter from which side you come.
		var trigger_pos: Vector2 = prop.position if prop else (spec["pos"] as Vector2)
		var mat := ShaderMaterial.new()
		mat.shader = SHADER_OUTLINE
		mat.set_shader_parameter("outline_color", COL_PROP_OUTLINE)
		mat.set_shader_parameter("outline_px", 2.5)
		mat.set_shader_parameter("sprite_scale", prop.scale.x if prop else 0.06)
		mat.set_shader_parameter("enabled", 0.0)
		if prop:
			prop.material = mat

		_zones.append({
			"id": spec["id"],
			"pos": spec["pos"],
			"trigger": trigger_pos,
			"node": z_node,
			"material": mat
		})


func _get_zone_text(zone_id: String, is_active: bool = false) -> String:
	var is_client := _is_lan_client()
	var suffix := " [E]" if is_active else ""
	match zone_id:
		"start":
			return "ЖДЁМ ХОСТА" if is_client else ("СТАРТ ОПЕРАЦИИ" + suffix)
		"difficulty":
			var diff_txt := _get_difficulty_display_name(selected_difficulty)
			return diff_txt if is_client else (diff_txt + suffix)
		"operations":
			return "ОПЕРАЦИИ ХОСТА" if is_client else ("ОПЕРАЦИИ" + suffix)
		"skin":
			return "СКИН" + suffix
		"armory":
			return "ОРУЖЕЙНИК" + suffix
	return ""


## Name of a difficulty level with its number, e.g. "СЛОЖНОСТЬ: КАПИТАН (6/10)".
func _get_difficulty_display_name(index: int) -> String:
	var diff := MissionTypes.difficulty_by_index(index)
	return "СЛОЖНОСТЬ: %s (%d/%d)" % [
		str(diff.get("title", "-")).to_upper(),
		clampi(index, 0, MissionTypes.difficulty_count() - 1) + 1,
		MissionTypes.difficulty_count()
	]


func _get_mode_display_name(mode_val: int) -> String:
	match mode_val:
		GameManager.GameMode.COOP:
			return "CO-OP"
		GameManager.GameMode.DEATHMATCH:
			return "DEATHMATCH"
		_:
			return "SINGLE"


func _update_zone_visuals() -> void:
	for z in _zones:
		var zid: String = str(z["id"])
		var is_active := (zid == _active_zone_id)
		var mat: ShaderMaterial = z.get("material", null)
		if is_instance_valid(mat):
			mat.set_shader_parameter("enabled", 1.0 if is_active else 0.0)
			mat.set_shader_parameter("outline_color", COL_PROP_OUTLINE_ACTIVE if is_active else COL_PROP_OUTLINE)


func _update_active_zone() -> void:
	var local_p := _get_local_player()
	var prev_id := _active_zone_id
	_active_zone_id = ""
	if is_instance_valid(local_p) and not is_any_menu_open() and is_in_blue_oyster(local_p):
		if int(local_p.get_meta("lobby_bar_seat",-1))>=0:_active_zone_id="bar_stand"
		elif local_p.global_position.distance_to(_bar_room.global_position+BlueOysterRoom.DOOR)<=BlueOysterRoom.DOOR_RADIUS:_active_zone_id="bar_exit"
		else:
			var seat_idx:=_bar_room.nearest_open_seat(local_p,players)
			var story_id:=_bar_room.near_story_npc(local_p)
			if seat_idx>=0 and local_p.global_position.distance_to(_bar_room.seat_world(seat_idx))<=26.:
				_active_zone_id="bar_sit"
			elif _bar_room.near_jukebox(local_p):
				_active_zone_id="bar_radio"
			elif not story_id.is_empty() and (seat_idx<0 or local_p.global_position.distance_to(_bar_room.story_npc_world(story_id))<local_p.global_position.distance_to(_bar_room.seat_world(seat_idx))):
				_active_zone_id="bar_npc"
			elif seat_idx>=0:_active_zone_id="bar_sit"
			elif _near_bar_counter(local_p):_active_zone_id="bar_talk"
	elif is_instance_valid(local_p) and not is_any_menu_open() and local_p.global_position.distance_to(BlueOysterRoom.CAMP_ENTRY)<=BlueOysterRoom.DOOR_RADIUS:
		_active_zone_id="bar_entry"
	elif is_instance_valid(local_p) and not is_any_menu_open():
		var best_dist_sq := ZONE_RADIUS * ZONE_RADIUS
		for z in _zones:
			var d_sq := local_p.global_position.distance_squared_to(z["trigger"] as Vector2)
			if d_sq <= best_dist_sq:
				best_dist_sq = d_sq
				_active_zone_id = str(z["id"])
		if current_room is LobbyVietnamRoom:
			var talk_id:String=(current_room as LobbyVietnamRoom).near_camp_npc(local_p.global_position,minf(32.,sqrt(best_dist_sq)))
			if not talk_id.is_empty():_active_zone_id="camp_npc:"+talk_id

	if _active_zone_id != prev_id:
		_update_zone_visuals()
		_update_prompt_banner()


func _update_prompt_banner() -> void:
	if not _prompt_label or not is_instance_valid(_prompt_label):
		return
	if _active_zone_id.is_empty():
		_prompt_label.text = ""
		_prompt_label.visible = false
		return
	_prompt_label.visible = true
	if _active_zone_id.begins_with("camp_npc:"):
		var info:Dictionary=preload("res://scripts/camp_npc_data.gd").get_actor(_active_zone_id.trim_prefix("camp_npc:"))
		_prompt_label.text="[E] ПОГОВОРИТЬ · "+str(info.get("name","")).to_upper()
		return
	var is_client := _is_lan_client()
	match _active_zone_id:
		"bar_entry":
			_prompt_label.text="[E] ВОЙТИ В «ГОЛУБУЮ УСТРИЦУ»"
		"bar_exit":
			_prompt_label.text="[E] ВЫЙТИ В ЛАГЕРЬ"
		"bar_sit":
			_prompt_label.text="[E] СЕСТЬ"
		"bar_stand":
			_prompt_label.text="[E] ВСТАТЬ"
		"bar_radio":
			_prompt_label.text="[E] МУЗЫКАЛЬНЫЙ АВТОМАТ"
		"bar_talk":
			_prompt_label.text="[E] ПОГОВОРИТЬ СО СЧЁТЧИКОМ"
		"bar_npc":
			var npc_id:=_bar_room.near_story_npc(_get_local_player())
			_prompt_label.text="[E] ПОГОВОРИТЬ · "+str(OysterLoreData.get_npc(npc_id).name).to_upper()
		"start":
			_prompt_label.text = "ЖДЁМ ХОСТА..." if is_client else "[E] СТАРТ ОПЕРАЦИИ"
		"difficulty":
			_prompt_label.text = "[E] " + _get_difficulty_display_name(selected_difficulty)
		"operations":
			_prompt_label.text = "ОПЕРАЦИЮ ВЫБИРАЕТ ХОСТ" if is_client else "[E] ОПЕРАЦИИ — КАРТА ОСТРОВА"
		"skin":
			_prompt_label.text = "[E] SKIN & NAME"
		"armory":
			_prompt_label.text = "[E] ПАЛАТКА ОРУЖЕЙНИКА · [L] ВЫКЛАДКА"


func _activate_zone(zone_id: String) -> void:
	if _operation_screen and _operation_screen.visible:
		return
	if _difficulty_screen and _difficulty_screen.visible:
		return
	if _bestiary_screen and _bestiary_screen.visible:
		return
	if _armory_screen and _armory_screen.visible:
		return
	if _loadout_screen and _loadout_screen.visible:
		return
	if zone_id.begins_with("camp_npc:"):
		var p:=_get_local_player()
		if is_instance_valid(p) and current_room is LobbyVietnamRoom and not is_in_blue_oyster(p) and is_instance_valid(_oyster.hub):
			var id:String=(current_room as LobbyVietnamRoom).near_camp_npc(p.global_position)
			if id==zone_id.trim_prefix("camp_npc:"):_oyster.hub.open_camp_talk(id);_sync_local_player_input_lock()
		return
	match zone_id:
		"bar_entry":
			request_blue_oyster_entry()
		"bar_exit":
			request_blue_oyster_exit()
		"bar_sit","bar_stand":
			request_blue_oyster_seat()
		"bar_radio":
			if is_instance_valid(_oyster.hub):_oyster.hub.open_music()
		"bar_talk":
			_bar_talk()
		"bar_npc":
			var npc_id:=_bar_room.near_story_npc(_get_local_player())
			if not npc_id.is_empty() and is_instance_valid(_oyster.hub):_oyster.hub.open_npc_talk(npc_id)
		"start":
			_open_loadout_phase()
		"difficulty":
			_open_difficulty_screen()
		"operations":
			_open_operation_list()
		"skin":
			_open_skin_modal()
		"armory":
			_open_armory_screen()


func _open_difficulty_screen() -> void:
	if not _difficulty_screen:
		return
	_play_click_sfx()
	_active_modal = "difficulty"
	_difficulty_screen.open_screen(selected_difficulty, not _is_lan_client())
	_sync_lobby_players()


func _on_difficulty_screen_picked(index: int) -> void:
	if _is_lan_client():
		return
	selected_difficulty = clampi(index, 0, MissionTypes.difficulty_count() - 1)
	if has_node("/root/SaveData"):
		var sd = get_node("/root/SaveData")
		sd.mission_difficulty = selected_difficulty
		sd.save_data()
	if has_node("/root/NetworkManager"):
		get_node("/root/NetworkManager").sync_lobby_settings(
			selected_mode, selected_world_index, selected_difficulty)
	if _operation_screen:
		_operation_screen.set_difficulty(selected_difficulty)
	_play_click_sfx()
	_update_zone_visuals()
	_update_prompt_banner()
	_update_hud_info()


func _on_difficulty_screen_closed() -> void:
	if _active_modal == "difficulty":
		_active_modal = ""
	_sync_local_player_input_lock()


func _open_bestiary_screen() -> void:
	if not _bestiary_screen:
		return
	_close_modals()
	_play_click_sfx()
	_active_modal = "bestiary"
	_bestiary_screen.open_screen()
	_sync_lobby_players()


func _on_bestiary_screen_closed() -> void:
	if _active_modal == "bestiary":
		_active_modal = ""
	_sync_local_player_input_lock()


func _open_armory_screen() -> void:
	if not _armory_screen:
		return
	_close_modals()
	_play_click_sfx()
	_active_modal = "armory"
	_armory_screen.open_screen()
	_sync_lobby_players()


func _open_camp_loadout_screen()->void:
	if not is_instance_valid(_loadout_screen) or _loadout_phase_started:return
	var nm:=get_node_or_null("/root/NetworkManager")
	if nm and nm.operation_preparing:return
	_close_modals();_play_click_sfx()
	_active_modal="camp_loadout"
	_loadout_screen.open_camp_loadout(_build_operation_roster(),_get_local_player_index())
	_sync_local_player_input_lock()


func _on_armory_screen_closed() -> void:
	if _active_modal == "armory":
		_active_modal = ""
	_sync_local_player_input_lock()


## The board with the orders switches the difficulty of the operation.
func _cycle_difficulty() -> void:
	if _is_lan_client():
		return
	selected_difficulty = (selected_difficulty + 1) % MissionTypes.difficulty_count()
	if has_node("/root/SaveData"):
		var sd = get_node("/root/SaveData")
		sd.mission_difficulty = selected_difficulty
		sd.save_data()
	if has_node("/root/NetworkManager"):
		get_node("/root/NetworkManager").sync_lobby_settings(
			selected_mode, selected_world_index, selected_difficulty)
	if _operation_screen:
		_operation_screen.set_difficulty(selected_difficulty)
	if _difficulty_screen:
		_difficulty_screen.set_difficulty(selected_difficulty)
	_play_click_sfx()
	_update_zone_visuals()
	_update_prompt_banner()
	_update_hud_info()


# ==============================================================================
# OPERATIONS SCREEN
# ==============================================================================
#
# The flow of one run:
#   1. the host walks to the map table and rolls a few operations on the
#      island map,
#   2. the host picks one of them,
#   3. the host walks to the radio console and the squad picks a loadout,
#   4. as soon as everybody is ready the squad jumps into the mission.

## The island map with the rolled operations and the weapon pick.
func _build_operation_screen() -> void:
	if not OPERATION_SCENE or not _ui_layer:
		return
	_operation_screen = OPERATION_SCENE.instantiate() as ScreenOperation
	if not _operation_screen:
		return
	_operation_screen.name = "OperationScreen"
	_ui_layer.add_child(_operation_screen)
	_operation_screen.mission_picked.connect(_on_operation_picked)
	_operation_screen.difficulty_picked.connect(_on_operation_difficulty_picked)
	_operation_screen.faction_picked.connect(_on_operation_faction_picked)
	_operation_screen.start_requested.connect(_on_operation_start_requested)
	_operation_screen.loadout_changed.connect(_on_operation_loadout_changed)
	_operation_screen.ready_changed.connect(_on_operation_ready_changed)
	_operation_screen.closed.connect(_on_operation_closed)
	if has_node("/root/NetworkManager"):
		_operation_screen.set_character(str(get_node("/root/NetworkManager").local_player_skin))
	_difficulty_screen = ScreenDifficulty.new()
	_difficulty_screen.name = "DifficultyScreen"
	_ui_layer.add_child(_difficulty_screen)
	_difficulty_screen.difficulty_picked.connect(_on_difficulty_screen_picked)
	_difficulty_screen.closed.connect(_on_difficulty_screen_closed)
	_bestiary_screen = ScreenBestiary.new()
	_bestiary_screen.name = "BestiaryScreen"
	_ui_layer.add_child(_bestiary_screen)
	_bestiary_screen.closed.connect(_on_bestiary_screen_closed)
	_armory_screen = ARMORY_SCENE.instantiate() as ArmoryScreen
	_armory_screen.name = "ArmoryScreen"
	_ui_layer.add_child(_armory_screen)
	_armory_screen.closed.connect(_on_armory_screen_closed)
	_armory_screen.loadout_requested.connect(_open_camp_loadout_screen)
	_loadout_screen = LOADOUT_SCENE.instantiate() as LoadoutScreen
	_loadout_screen.name = "LoadoutScreen"
	_ui_layer.add_child(_loadout_screen)
	_loadout_screen.loadout_changed.connect(_on_loadout_screen_changed)
	_loadout_screen.ready_changed.connect(_on_operation_ready_changed)
	_loadout_screen.first_goal_changed.connect(_on_first_goal_changed)
	_loadout_screen.landing_site_changed.connect(_on_landing_site_changed)
	_loadout_screen.closed.connect(_on_operation_closed)
	_loadout_screen.start_requested.connect(func():_on_operation_start_requested(_selected_operation))
	_loadout_screen.random_requested.connect(func():
		var nm:=get_node("/root/NetworkManager")
		nm.local_operation_support=_loadout_screen.current_support
		nm.request_random_loadout(_get_local_player_index()))
	get_node("/root/NetworkManager").random_loadout_issued.connect(_loadout_screen.apply_random_loadout)


## The host rolls a few operations and offers them on the island map.
func _open_operation_list() -> void:
	if _is_lan_client():
		return
	_play_click_sfx()
	_operation_options = _roll_operation_options()
	_selected_operation = -1
	_loadout_phase_started = false
	_all_ready_sent = false
	if has_node("/root/NetworkManager"):
		get_node("/root/NetworkManager").sync_operation_options(_operation_options)
	else:
		_show_operation_options(_operation_options)


## Four freshly rolled operations of the chosen difficulty, one per biome.
## The region identity comes from the actual seed, never a cosmetic label.
func _roll_operation_options() -> Array:
	var out: Array = []
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	var diff := MissionTypes.difficulty_by_index(selected_difficulty)
	var choices := MapNoise.ROTATION.duplicate()
	# Keep all four regions available even after a mission. Each opening
	# chooses a new seed independently, with shuffled offer order.
	for i in range(mini(OPERATION_OPTION_COUNT,choices.size())):
		var selected: int = choices.pop_at(rng.randi_range(0, choices.size()-1))
		var seed_value := rng.randi_range(1,0x3ffffffc)
		seed_value += MapNoise.ROTATION.find(selected) - posmod(seed_value, MapNoise.ROTATION.size())
		if seed_value==0:seed_value=MapNoise.ROTATION.size()
		seed_value=FactionRegistry.mark_seed(seed_value,SovietFaction.SOVIET if _soviet_front else _faction_choice)
		var plan := MissionGenerator.generate_summary(seed_value, selected_difficulty)
		out.append({
			"name": str(plan.get("name", "ОПЕРАЦИЯ")),
			"difficulty": selected_difficulty,
			"difficulty_title": str(diff.get("title", "")),
			"stations": int(plan.get("station_count", MissionGenerator.MIN_STATIONS)),
			"modifiers": _collect_modifier_titles(plan),
			"seed": seed_value,
			"faction": FactionRegistry.from_seed(seed_value)
		})
	return out


## Every station rolls its own modifiers, the list shows all of them.
func _collect_modifier_titles(plan: Dictionary) -> Array:
	var seen: Array[String] = []
	for st in plan.get("stations", []):
		for m in st.get("modifiers", []):
			var title := str(m.get("title", ""))
			if not title.is_empty() and not seen.has(title):
				seen.append(title)
	return seen


func _show_operation_options(options: Array) -> void:
	if not _operation_screen:
		return
	_operation_screen.set_difficulty(selected_difficulty)
	_operation_screen.open_operation(options, not _is_lan_client())
	if _selected_operation >= 0:
		_operation_screen.set_selected_mission(_selected_operation)
	_sync_local_player_input_lock()


## The host changed the difficulty right on the map: the operations are
## rolled again with the new level.
func _on_operation_front_picked(soviet:bool)->void:
	_on_operation_faction_picked(SovietFaction.SOVIET if soviet else SovietFaction.INFECTED)

func _on_operation_faction_picked(id:String)->void:
	if _is_lan_client() or id==_faction_choice:return
	if id not in [SovietFaction.INFECTED,SovietFaction.SOVIET,VietnamFaction.ID]:return
	_faction_choice=id;_soviet_front=id==SovietFaction.SOVIET
	_open_operation_list()

func _on_operation_difficulty_picked(index: int) -> void:
	if _is_lan_client():
		return
	if index < 0 or index >= MissionTypes.difficulty_count():
		return
	selected_difficulty = index
	if has_node("/root/SaveData"):
		var sd = get_node("/root/SaveData")
		sd.mission_difficulty = selected_difficulty
		sd.save_data()
	if has_node("/root/NetworkManager"):
		get_node("/root/NetworkManager").sync_lobby_settings(
			selected_mode, selected_world_index, selected_difficulty)
	_operation_options = _roll_operation_options()
	_selected_operation = -1
	_loadout_phase_started = false
	if has_node("/root/NetworkManager"):
		get_node("/root/NetworkManager").sync_operation_options(_operation_options)
	else:
		_show_operation_options(_operation_options)
	_update_zone_visuals()
	_update_prompt_banner()
	_update_hud_info()


## The host picked one of the offered operations.
func _on_operation_picked(index: int) -> void:
	if _is_lan_client():
		return
	_selected_operation = index
	if has_node("/root/NetworkManager"):
		get_node("/root/NetworkManager").sync_operation_selection(index)


## The radio console starts the operation: the squad picks a loadout.
func _open_loadout_phase() -> void:
	if _is_lan_client():
		return
	if _selected_operation < 0 or _selected_operation >= _operation_options.size():
		_flash_status("СНАЧАЛА ВЫБЕРИ ОПЕРАЦИЮ У КАРТЫ")
		return
	_play_click_sfx()
	_local_ready = false
	_all_ready_sent = false
	_loadout_phase_started = true
	if has_node("/root/NetworkManager"):get_node("/root/NetworkManager").operation_ready.clear()
	var roster := _build_operation_roster()
	if has_node("/root/NetworkManager"):
		get_node("/root/NetworkManager").open_loadout_phase(roster)
	else:
		_show_loadout_phase(roster)


## The players of the squad with their readiness.
func _build_operation_roster() -> Dictionary:
	var roster: Dictionary = {}
	var nm: Node = get_node("/root/NetworkManager") if has_node("/root/NetworkManager") else null
	var local_slot := _get_local_player_index()
	var local_rank := 1
	if has_node("/root/SaveData"):
		var sd = get_node("/root/SaveData")
		if sd.has_method("get_rank"):
			local_rank = int(sd.get_rank())
	if nm:
		for entry in nm.get_sorted_roster():
			var slot := clampi(int(entry.get("slot", 1)), 1, 4)
			var strats: Array = nm.operation_stratagems.get(slot, [])
			if slot == local_slot and strats.is_empty():
				strats = _local_stratagems.duplicate()
			var profile:Dictionary=nm.operation_profiles.get(slot,nm.local_operation_profile() if slot==local_slot else {})
			roster[slot] = {
				"name": str(entry.get("name", "ИГРОК %d" % slot)),
				"ready": bool(nm.operation_ready.get(slot, false)),
				"rank": int(profile.get("rank",local_rank if slot==local_slot else 1)),
				"unlocks":profile.get("unlocks",[]),
				"preset":int(profile.get("preset",0)),
				"random":bool(profile.get("random",false)),
				"support":str(profile.get("support","")),
				"support_denied":bool(profile.get("support_denied",false)),
				"support_denied_id":str(profile.get("support_denied_id","")),
				"skin":str(entry.get("skin","")),
				"weapons":[] if bool(profile.get("random",false)) else nm.operation_loadouts.get(slot,[]),
				"stratagems":[] if bool(profile.get("random",false)) else strats
			}
	if roster.is_empty():
		var profile:Dictionary=nm.operation_profiles.get(1,{}) if is_instance_valid(nm) else {}
		roster[1] = {
			"name": "ИГРОК 1",
			"ready": bool(nm.operation_ready.get(1,_local_ready)) if is_instance_valid(nm) else bool(_local_ready),
			"support":str(profile.get("support","")),
			"support_denied":bool(profile.get("support_denied",false)),
			"support_denied_id":str(profile.get("support_denied_id","")),
			"rank": local_rank,
			"stratagems": _local_stratagems.duplicate()
		}
	return roster


func _show_loadout_phase(roster: Dictionary) -> void:
	# The existing island/briefing screen is not a second editable loadout.
	if _operation_screen:_operation_screen.hide()
	if _loadout_screen:
		_loadout_screen.set_mission_info(_operation_options[_selected_operation] if _selected_operation>=0 and _selected_operation<_operation_options.size() else {})
		_loadout_screen.open_loadout(roster,_get_local_player_index())
	_sync_local_player_input_lock()


## The player changed his weapon choice.
func _on_operation_loadout_changed(loadout: Array) -> void:
	_local_loadout = loadout.duplicate()


func _on_loadout_screen_changed(loadout: Array, stratagems: Array) -> void:
	_local_loadout = loadout.duplicate()
	_local_stratagems.clear()
	for sid in stratagems:
		_local_stratagems.append(str(sid))
	_local_ready=false
	var slot:=_get_local_player_index()
	if has_node("/root/NetworkManager"):
		get_node("/root/NetworkManager").report_loadout_ready(slot,false,_local_loadout,_local_stratagems,_loadout_screen.random_active,_loadout_screen.current_support)


# No client-authored launch preference, no change to squad readiness.
func _on_first_goal_changed(index:int)->void:
	if _is_lan_client() or not _loadout_phase_started or _selected_operation<0 or _selected_operation>=_operation_options.size():return
	var nm:=get_node_or_null("/root/NetworkManager")
	if not is_instance_valid(nm):return
	var option:Dictionary=_operation_options[_selected_operation]
	if nm.set_operation_first_goal(index,int(option.seed),selected_difficulty):
		nm.update_loadout_roster(_build_operation_roster())

func _on_landing_site_changed(index:int)->void:
	if _is_lan_client() or not _loadout_phase_started or _selected_operation<0 or _selected_operation>=_operation_options.size():return
	var nm:=get_node_or_null("/root/NetworkManager")
	if not is_instance_valid(nm):return
	var option:Dictionary=_operation_options[_selected_operation]
	if nm.set_operation_landing_site(index,int(option.seed),selected_difficulty):
		nm.update_loadout_roster(_build_operation_roster())

## The player marked himself ready (or took it back).
func _on_operation_ready_changed(ready: bool) -> void:
	_local_ready = ready
	var slot := _get_local_player_index()
	if has_node("/root/NetworkManager"):
		get_node("/root/NetworkManager").report_loadout_ready(slot, ready, _local_loadout, _local_stratagems, _loadout_screen.random_active,_loadout_screen.current_support)


## Everybody is ready, the host starts the run.
func _on_operation_start_requested(index: int) -> void:
	if _is_lan_client():
		return
	if index < 0 or index >= _operation_options.size():
		return
	# The host confirmed the operation: the squad picks a loadout first.
	if not _loadout_phase_started:
		_selected_operation = index
		_open_loadout_phase()
		return
	if not get_node("/root/NetworkManager").all_operation_ready():return
	var opt: Dictionary = _operation_options[index]
	var loadouts: Dictionary = {}
	if has_node("/root/NetworkManager"):
		loadouts = get_node("/root/NetworkManager").operation_loadouts.duplicate(true)
	if _local_loadout.is_empty():
		_local_loadout = ["shotgun","pistol","grenade"]
	loadouts[1] = _local_loadout.duplicate()
	if has_node("/root/NetworkManager"):
		get_node("/root/NetworkManager").start_operation(
			int(opt.get("seed", 0)), selected_difficulty, loadouts)


func _on_operation_closed() -> void:
	if _active_modal=="camp_loadout":_active_modal=""
	if _operation_screen:
		_operation_screen.visible = false
	if _difficulty_screen:
		_difficulty_screen.visible = false
	if _bestiary_screen:
		_bestiary_screen.visible = false
	if _armory_screen:
		_armory_screen.visible = false
	if _loadout_screen:
		_loadout_screen.visible = false
	_sync_local_player_input_lock()


## Somebody of the squad became ready: redraw the roster and look whether
## the whole squad is set.
func _on_loadout_ready_received(_slot: int, _ready: bool, _loadout: Array) -> void:
	if _is_lan_client():return
	var nm:=get_node_or_null("/root/NetworkManager")
	if nm and not nm.operation_preparing and not _loadout_phase_started:
		_apply_camp_loadout_preview(_slot,_loadout)
	var roster:=_build_operation_roster()
	if nm:nm.update_loadout_roster(roster)
	if nm and nm.operation_preparing:_check_all_ready(roster)


func _check_all_ready(roster: Dictionary) -> void:
	var all_ready:=not roster.is_empty()
	for slot in roster:
		if not bool(roster[slot].get("ready",false)):all_ready=false;break
	_all_ready_sent=all_ready
	get_node("/root/NetworkManager").set_operation_all_ready(all_ready)


## A short line in the corner of the lobby, it fades on its own.
func _flash_status(text: String) -> void:
	if not _status_label or not is_instance_valid(_status_label):
		return
	_status_label.text = text
	_status_label.visible = true
	var t := get_tree().create_timer(2.5)
	t.timeout.connect(func():
		if is_instance_valid(self) and is_inside_tree():
			_status_label.text = ""
			_status_label.visible = false
	)


# ==============================================================================
# SHOOTING RANGE (BARRELS + TARGET DUMMY)
# ==============================================================================

func _setup_shooting_range() -> void:
	_clear_shooting_range()
	if _is_lan_client():
		return
	for i in range(BARREL_POSITIONS.size()):
		_spawn_range_barrel(i)
	_spawn_range_dummy()


func _clear_shooting_range() -> void:
	_clear_dynamic_barrel_visuals()
	for i in range(_range_barrels.size()):
		if is_instance_valid(_range_barrels[i]):
			_range_barrels[i].queue_free()
		_range_barrels[i] = null
		_range_barrel_respawn_pending[i] = false
	if is_instance_valid(_range_dummy):
		_range_dummy.queue_free()
	_range_dummy = null
	_range_dummy_respawn_pending = false
	for i in range(_puppet_barrels.size()):
		if is_instance_valid(_puppet_barrels[i]):
			_puppet_barrels[i].queue_free()
		_puppet_barrels[i] = null
	if is_instance_valid(_puppet_dummy):
		_puppet_dummy.queue_free()
	_puppet_dummy = null


func _spawn_range_barrel(idx: int) -> void:
	if _is_lan_client() or not BARREL_SCENE or not is_inside_tree():
		return
	if idx < 0 or idx >= BARREL_POSITIONS.size():
		return
	_range_barrel_respawn_pending[idx] = false
	# A cyclic resource preload can leave an empty PackedScene at initial
	# lobby startup. Resolve the same existing local scene after loading.
	var packed:PackedScene=BARREL_SCENE
	if not packed.can_instantiate():
		packed=ResourceLoader.load("res://objects/barrel.tscn","PackedScene",ResourceLoader.CACHE_MODE_IGNORE) as PackedScene
	if packed==null or not packed.can_instantiate():return
	var barrel := packed.instantiate() as Barrel
	if not barrel:
		return
	barrel.global_position = BARREL_POSITIONS[idx]
	entities.add_child(barrel)
	barrel.exploded.connect(_on_range_barrel_exploded.bind(idx))
	_range_barrels[idx] = barrel


func _on_range_barrel_exploded(_barrel: Barrel, _pos: Vector2, idx: int) -> void:
	if _range_barrel_respawn_pending[idx] or not is_inside_tree():
		return
	_range_barrel_respawn_pending[idx] = true
	_range_barrels[idx] = null
	var t := get_tree().create_timer(3.5)
	t.timeout.connect(func():
		if is_instance_valid(self) and is_inside_tree():
			_spawn_range_barrel(idx)
	)


func _spawn_range_dummy() -> void:
	if _is_lan_client() or not ZOMBIE_SCENE or not is_inside_tree():
		return
	_range_dummy_respawn_pending = false
	var dummy := ZOMBIE_SCENE.instantiate() as ZombieEntity
	if not dummy:
		return
	dummy.global_position = DUMMY_POSITION
	dummy.facing_direction=Vector2(-1,1).normalized()
	entities.add_child(dummy)
	# Apply passive target overrides after _ready() runs _apply_variant_stats
	dummy.speed = 0.0
	dummy.attack_damage = 0.0
	dummy.max_health = 300.0
	dummy.health = 300.0
	dummy.score_value = 0
	dummy.ambience_interval_min = 9999.0
	dummy.ambience_interval_max = 9999.0
	dummy.target_refresh_interval = 9999.0
	dummy.path_refresh_timer = 9999.0
	if dummy.navigation_agent:
		dummy.navigation_agent.queue_free()
		dummy.navigation_agent = null
	dummy.set_physics_process(false)
	dummy.died.connect(_on_range_dummy_died)
	_range_dummy = dummy


func _on_range_dummy_died(_creature: CreatureBase) -> void:
	if _range_dummy_respawn_pending or not is_inside_tree():
		return
	_range_dummy_respawn_pending = true
	var t := get_tree().create_timer(3.5)
	t.timeout.connect(func():
		if is_instance_valid(self) and is_inside_tree():
			if is_instance_valid(_range_dummy):
				_range_dummy.queue_free()
				_range_dummy = null
			_spawn_range_dummy()
	)


# The lobby has its own disposable training inventory. Apply the existing
# infinite count sentinel *after* ordinary item initialization, without
# carrying it into the operation's separately created inventory.
func _set_training_inventory_count(item:WeaponBase)->void:
	if not is_instance_valid(item):return
	var changed:=item.max_ammo!=WeaponBase.INFINITE_AMMO or item.ammo!=WeaponBase.INFINITE_AMMO
	item.max_ammo=WeaponBase.INFINITE_AMMO;item.ammo=WeaponBase.INFINITE_AMMO
	if item.uses_magazines():
		var count_changed:=item.mag_count!=-1 or item.magazines_left!=-1
		item.mag_count=-1;item.magazines_left=-1
		if count_changed:item.mag_changed.emit(item.mag_ammo,item.mag_size,item.magazines_left)
	if changed:item.ammo_changed.emit(item.ammo,item.max_ammo)

func _apply_camp_loadout_preview(slot:int,loadout:Array)->void:
	var p:=players_by_slot.get(slot) as PlayerEntity
	var nm:=get_node_or_null("/root/NetworkManager")
	if not is_instance_valid(p) or p.is_network_puppet or not nm:return
	var strats:Array=nm.operation_stratagems.get(slot,[])
	var profile:Dictionary=nm.operation_profiles.get(slot,{})
	if not nm._valid_preparation(loadout,strats,profile):return
	var primary:WeaponBase
	for i in loadout.size():
		var id:=str(loadout[i])
		var item:WeaponBase
		for candidate in p.weapons:
			if candidate.weapon_id==id or WeaponData.resolve_id(candidate.weapon_id)==WeaponData.resolve_id(id):
				item=candidate;break
		if not is_instance_valid(item):
			item=MissionWorld._make_weapon(id)
			if not is_instance_valid(item):continue
			p.equip_weapon(item)
			if not p.weapons.has(item):
				for candidate in p.weapons:
					if candidate.weapon_id==item.weapon_id:item=candidate;break
		if not is_instance_valid(item) or not p.weapons.has(item):continue
		_set_training_inventory_count(item)
		if i==0:primary=item
	if is_instance_valid(primary):p.select_weapon_index(p.weapons.find(primary))


func _equip_lobby_arsenal(p: PlayerEntity) -> void:
	if not is_instance_valid(p) or p.is_network_puppet:
		return
	var arsenal: Array[WeaponBase] = [
		WeaponPistol.new(),
		WeaponShotgun.new(),
		WeaponUZI.new(),
		WeaponGrenade.new(),
		WeaponBarrelDeployer.new(),
		WeaponMine.new(),
		WeaponRocket.new(),
		WeaponRailgun.new()
	]
	for w in arsenal:p.equip_weapon(w)
	for item in p.weapons:_set_training_inventory_count(item)
	p.select_weapon_by_slot(1)


# ==============================================================================
# PLAYERS & NETWORKING
# ==============================================================================

# ENet's create_server can fail for several reasons. A generic create
# error does not establish that the UDP port is occupied.
static func _host_error_message(code:int,port:int)->String:
	if code==ERR_ALREADY_IN_USE:return "ОФЛАЙН: порт %d занят"%port
	if code==ERR_UNAUTHORIZED or code==ERR_FILE_NO_PERMISSION:return "ОФЛАЙН: нет разрешения (%d)"%code
	return "ОФЛАЙН: не удалось открыть порт %d (код %d)"%[port,code]

static func _join_error_message(code:int)->String:
	return "Не удалось подключиться (код %d). Проверьте адрес, порт и VPN."%code

func _init_network_lobby() -> void:
	if not has_node("/root/NetworkManager"):
		return
	var nm = get_node("/root/NetworkManager")
	_connect_network_hooks()

	if not nm.is_network_active():
		var err: int = nm.host_game(NetworkManager.DEFAULT_PORT)
		if err != OK:
			_offline_host_reason = _host_error_message(err,NetworkManager.DEFAULT_PORT)
		else:
			_offline_host_reason = ""
			nm.sync_lobby_settings(selected_mode, selected_world_index, selected_difficulty)
	else:
		_offline_host_reason = ""
		if nm.is_host():
			nm.sync_lobby_settings(selected_mode, selected_world_index, selected_difficulty)
		else:
			selected_mode = int(nm.synced_mode)
			selected_world_index = 0
			selected_difficulty = clampi(
				int(nm.synced_difficulty), 0, MissionTypes.difficulty_count() - 1)


func _connect_network_hooks() -> void:
	if _net_hooks_connected or not has_node("/root/NetworkManager"):
		return
	_net_hooks_connected = true
	var nm = get_node("/root/NetworkManager")

	if not nm.lobby_roster_updated.is_connected(_on_lobby_roster_updated):
		nm.lobby_roster_updated.connect(_on_lobby_roster_updated)
	if not nm.lobby_settings_updated.is_connected(_on_lobby_settings_updated):
		nm.lobby_settings_updated.connect(_on_lobby_settings_updated)
	if not nm.client_input_received.is_connected(_on_client_input_received):
		nm.client_input_received.connect(_on_client_input_received)
	if not nm.client_weapon_action_received.is_connected(_on_client_weapon_action_received):
		nm.client_weapon_action_received.connect(_on_client_weapon_action_received)
	if not nm.world_snapshot_received.is_connected(_on_lobby_snapshot_received):
		nm.world_snapshot_received.connect(_on_lobby_snapshot_received)
	if not nm.world_event_received.is_connected(_on_lobby_event_received):
		nm.world_event_received.connect(_on_lobby_event_received)
	if not nm.connected_to_server.is_connected(_on_connected_to_server):
		nm.connected_to_server.connect(_on_connected_to_server)
	if not nm.connection_failed.is_connected(_on_connection_failed):
		nm.connection_failed.connect(_on_connection_failed)
	if not nm.server_disconnected.is_connected(_on_server_disconnected):
		nm.server_disconnected.connect(_on_server_disconnected)
	if not nm.join_rejected.is_connected(_on_join_rejected):
		nm.join_rejected.connect(_on_join_rejected)
	if not nm.protocol_incompatible.is_connected(_on_join_rejected):
		nm.protocol_incompatible.connect(_on_join_rejected)
	if not nm.operation_options_received.is_connected(_on_network_operation_options):
		nm.operation_options_received.connect(_on_network_operation_options)
	if not nm.operation_selection_received.is_connected(_on_network_operation_selection):
		nm.operation_selection_received.connect(_on_network_operation_selection)
	if not nm.loadout_phase_received.is_connected(_show_loadout_phase):
		nm.loadout_phase_received.connect(_show_loadout_phase)
	if not nm.loadout_roster_updated.is_connected(_on_network_loadout_roster):
		nm.loadout_roster_updated.connect(_on_network_loadout_roster)
	if not nm.loadout_ready_received.is_connected(_on_loadout_ready_received):
		nm.loadout_ready_received.connect(_on_loadout_ready_received)
	if not nm.operation_all_ready.is_connected(_on_network_all_ready):
		nm.operation_all_ready.connect(_on_network_all_ready)
	if projectiles and not projectiles.child_entered_tree.is_connected(_on_host_projectile_added):
		projectiles.child_entered_tree.connect(_on_host_projectile_added)


func _disconnect_network_hooks() -> void:
	if not _net_hooks_connected or not has_node("/root/NetworkManager"):
		return
	_net_hooks_connected = false
	var nm = get_node("/root/NetworkManager")
	if nm.lobby_roster_updated.is_connected(_on_lobby_roster_updated):
		nm.lobby_roster_updated.disconnect(_on_lobby_roster_updated)
	if nm.lobby_settings_updated.is_connected(_on_lobby_settings_updated):
		nm.lobby_settings_updated.disconnect(_on_lobby_settings_updated)
	if nm.client_input_received.is_connected(_on_client_input_received):
		nm.client_input_received.disconnect(_on_client_input_received)
	if nm.client_weapon_action_received.is_connected(_on_client_weapon_action_received):
		nm.client_weapon_action_received.disconnect(_on_client_weapon_action_received)
	if nm.world_snapshot_received.is_connected(_on_lobby_snapshot_received):
		nm.world_snapshot_received.disconnect(_on_lobby_snapshot_received)
	if nm.world_event_received.is_connected(_on_lobby_event_received):
		nm.world_event_received.disconnect(_on_lobby_event_received)
	if nm.connected_to_server.is_connected(_on_connected_to_server):
		nm.connected_to_server.disconnect(_on_connected_to_server)
	if nm.connection_failed.is_connected(_on_connection_failed):
		nm.connection_failed.disconnect(_on_connection_failed)
	if nm.server_disconnected.is_connected(_on_server_disconnected):
		nm.server_disconnected.disconnect(_on_server_disconnected)
	if nm.join_rejected.is_connected(_on_join_rejected):
		nm.join_rejected.disconnect(_on_join_rejected)
	if nm.protocol_incompatible.is_connected(_on_join_rejected):
		nm.protocol_incompatible.disconnect(_on_join_rejected)
	if nm.operation_options_received.is_connected(_on_network_operation_options):
		nm.operation_options_received.disconnect(_on_network_operation_options)
	if nm.operation_selection_received.is_connected(_on_network_operation_selection):
		nm.operation_selection_received.disconnect(_on_network_operation_selection)
	if nm.loadout_phase_received.is_connected(_show_loadout_phase):
		nm.loadout_phase_received.disconnect(_show_loadout_phase)
	if nm.loadout_roster_updated.is_connected(_on_network_loadout_roster):
		nm.loadout_roster_updated.disconnect(_on_network_loadout_roster)
	if nm.loadout_ready_received.is_connected(_on_loadout_ready_received):
		nm.loadout_ready_received.disconnect(_on_loadout_ready_received)
	if nm.operation_all_ready.is_connected(_on_network_all_ready):
		nm.operation_all_ready.disconnect(_on_network_all_ready)
	if projectiles and is_instance_valid(projectiles) and projectiles.child_entered_tree.is_connected(_on_host_projectile_added):
		projectiles.child_entered_tree.disconnect(_on_host_projectile_added)


func _sync_lobby_players() -> void:
	var desired: Dictionary = {}
	var nm: Node = get_node("/root/NetworkManager") if has_node("/root/NetworkManager") else null
	if nm and nm.is_network_active():
		var roster: Array[Dictionary] = nm.get_sorted_roster()
		if roster.is_empty() and nm.is_host():
			desired[1] = {"slot": 1, "name": nm.local_player_name, "skin": nm.local_player_skin}
		else:
			for entry in roster:
				var s := clampi(int(entry.get("slot", 1)), 1, 4)
				desired[s] = entry
	else:
		var p_name: String = str(nm.local_player_name) if nm else "Player"
		var p_skin: String = str(nm.local_player_skin) if nm else "gijoe"
		desired[1] = {"slot": 1, "name": p_name, "skin": p_skin}

	for existing_slot in players_by_slot.keys():
		if not desired.has(existing_slot):
			var old_p: PlayerEntity = players_by_slot[existing_slot]
			players_by_slot.erase(existing_slot)
			_bar_last_handoff.erase(existing_slot)
			_last_remote_shot.erase(existing_slot)
			players.erase(old_p)
			if is_instance_valid(old_p):
				old_p.queue_free()

	var is_client := _is_lan_client()
	var is_host := _is_lan_host()
	var reserved_positions: Array[Vector2] = []
	for s_key in players_by_slot.keys():
		var ep: PlayerEntity = players_by_slot[s_key]
		if is_instance_valid(ep):
			reserved_positions.append(ep.global_position)

	for slot_num in desired.keys():
		var info: Dictionary = desired[slot_num]
		var slot: int = int(slot_num)
		var p: PlayerEntity = players_by_slot.get(slot, null)
		if not is_instance_valid(p):
			p = PLAYER_SCENE.instantiate() as PlayerEntity
			p.player_index = slot
			entities.add_child(p)
			var pref := current_room.get_player_spawn_position(slot) if current_room else Vector2(200.0 + slot * 64.0, 272.0)
			var safe_pos := _find_safe_lobby_spawn(pref, p, reserved_positions)
			p.global_position = safe_pos
			reserved_positions.append(safe_pos)
			p.health_changed.connect(_on_lobby_player_hp_changed.bind(p))
			p.active_weapon_changed.connect(_on_lobby_player_weapon_changed)
			p.confirmed_shot.connect(_on_confirmed_lobby_shot)
			players_by_slot[slot] = p
			players.append(p)
			if not is_client:
				_equip_lobby_arsenal(p)
				if nm and nm.operation_loadouts.has(slot):_apply_camp_loadout_preview(slot,nm.operation_loadouts[slot])

		p.player_name = str(info.get("name", "Player %d" % slot))
		p.skin_id = str(info.get("skin", ""))
		p.lobby_invulnerable = true
		p.is_network_puppet = is_client
		p.is_local_network_player = is_client and slot == _get_local_player_index()
		p.is_remote_controlled = (is_host and slot >= 2)
		p.input_locked = (slot == _get_local_player_index()) and is_any_menu_open()

	if is_host and selected_mode == GameManager.GameMode.SINGLE and _get_connected_peer_count() > 0:
		selected_mode = GameManager.GameMode.COOP
		if has_node("/root/GameManager"):
			get_node("/root/GameManager").set_game_mode(GameManager.GameMode.COOP)
		nm.sync_lobby_settings(selected_mode, selected_world_index, selected_difficulty)
		_update_zone_visuals()

	_update_hud_info()


func _find_safe_lobby_spawn(preferred_pos: Vector2, exclude_p: PlayerEntity, reserved: Array[Vector2]) -> Vector2:
	if _is_lobby_spot_clear(preferred_pos, exclude_p, reserved):
		return preferred_pos
	var radii: Array[float] = [36.0, 56.0, 80.0]
	for r in radii:
		for i in range(12):
			var angle := (TAU * float(i)) / 12.0
			var cand: Vector2 = preferred_pos + Vector2(cos(angle), sin(angle)) * r
			if _is_lobby_spot_clear(cand, exclude_p, reserved):
				return cand
	return preferred_pos


func _is_lobby_spot_clear(pos: Vector2, exclude_p: PlayerEntity, reserved: Array[Vector2]) -> bool:
	if current_room and not current_room.is_point_clear_of_walls(pos, 15.0):
		return false
	var min_sq := 34.0 * 34.0
	for p in players:
		if is_instance_valid(p) and p != exclude_p and not p.is_dead:
			if p.global_position.distance_squared_to(pos) < min_sq:
				return false
	for rp in reserved:
		if rp.distance_squared_to(pos) < min_sq:
			return false
	return true


func _on_lobby_player_hp_changed(cur_hp: float, max_hp: float, p: PlayerEntity) -> void:
	if is_instance_valid(p) and not p.is_network_puppet and (cur_hp < max_hp or p.is_dead):
		p.resurrect(max_hp, p.global_position)


func _on_lobby_player_weapon_changed(plr:PlayerEntity,wep:WeaponBase)->void:
	if not is_instance_valid(plr) or not wep:return
	_set_training_inventory_count(wep)
	if plr==_get_local_player():
		_update_weapon_hint(wep.weapon_name)


func _on_lobby_roster_updated(_roster: Dictionary) -> void:
	_sync_lobby_players()
	if _loadout_phase_started and not _is_lan_client():
		var roster:=_build_operation_roster()
		get_node("/root/NetworkManager").update_loadout_roster(roster)
		_check_all_ready(roster)


func _on_lobby_settings_updated(mode: int, world_idx: int, diff: int) -> void:
	selected_mode = mode
	selected_world_index = 0
	selected_difficulty = clampi(diff, 0, MissionTypes.difficulty_count() - 1)
	if _operation_screen:
		_operation_screen.set_difficulty(selected_difficulty)
	if _difficulty_screen:
		_difficulty_screen.set_difficulty(selected_difficulty)
	_update_zone_visuals()
	_update_prompt_banner()
	_update_hud_info()


# --- operations network ------------------------------------------------------

## The host offered his operations, everybody shows the island map.
func _on_network_operation_options(options: Array) -> void:
	if not options.is_empty():
		_faction_choice=FactionRegistry.from_seed(int(options[0].get("seed",0)));_soviet_front=_faction_choice==SovietFaction.SOVIET
	_operation_options = options
	_selected_operation=-1;_loadout_phase_started=false;_all_ready_sent=false;_local_ready=false
	if _loadout_screen:_loadout_screen.hide()
	_show_operation_options(options)


## The host picked one of the operations.
func _on_network_operation_selection(index: int) -> void:
	_selected_operation = index
	if _operation_screen:
		_operation_screen.set_selected_mission(index)


## Somebody became ready, the list on the right is redrawn.
func _on_network_loadout_roster(roster: Dictionary) -> void:
	if _operation_screen:
		_operation_screen.set_roster(roster)
	if _loadout_screen and _loadout_screen.visible:_loadout_screen.set_roster(roster)


## The whole squad is ready.
func _on_network_all_ready(ready: bool) -> void:
	if _loadout_screen:_loadout_screen.set_all_ready(ready)



func _on_connected_to_server() -> void:
	_reset_blue_oyster_visitors()
	_last_remote_shot.clear()
	_offline_host_reason = ""
	_clear_shooting_range()
	_close_modals()
	if _operation_screen:
		_operation_screen.visible = false
	if _difficulty_screen:
		_difficulty_screen.visible = false
	if _bestiary_screen:
		_bestiary_screen.visible = false
	if _armory_screen:
		_armory_screen.visible = false
	if _loadout_screen:
		_loadout_screen.visible = false
	_sync_lobby_players()
	_update_zone_visuals()
	_update_prompt_banner()
	_update_hud_info()


static func _display_disconnect_reason(reason:String)->String:
	match reason:
		"Connection failed. Check IP, port, and firewall/VPN.":return "Не удалось подключиться. Проверьте IP, порт и VPN или брандмауэр."
		"Host disconnected.":return "Хост отключился."
	return reason


func _on_connection_failed() -> void:
	var reason := "Не удалось подключиться."
	if has_node("/root/NetworkManager"):
		var nm = get_node("/root/NetworkManager")
		if not nm.disconnect_reason.is_empty():
			reason = _display_disconnect_reason(nm.disconnect_reason)
	if _join_status_label and is_instance_valid(_join_status_label):
		_join_status_label.text = reason
	_rehost_after_disconnect()


func _on_join_rejected(reason: String) -> void:
	if _join_status_label and is_instance_valid(_join_status_label):
		_join_status_label.text = reason
	if _status_label and is_instance_valid(_status_label):
		_status_label.text = reason
		_status_label.visible = not reason.is_empty()


func _on_server_disconnected() -> void:
	_oyster.host_lost()
	var reason := "Хост отключился."
	if has_node("/root/NetworkManager"):
		var nm = get_node("/root/NetworkManager")
		if not nm.disconnect_reason.is_empty():
			reason = _display_disconnect_reason(nm.disconnect_reason)
	_rehost_after_disconnect()
	if _join_status_label and is_instance_valid(_join_status_label):
		_join_status_label.text = reason
	if _status_label and is_instance_valid(_status_label):
		_status_label.text = reason
		_status_label.visible = not reason.is_empty()


func _rehost_after_disconnect() -> void:
	_reset_blue_oyster_visitors()
	_last_remote_shot.clear()
	if not is_inside_tree():
		return
	_clear_shooting_range()
	if has_node("/root/NetworkManager"):
		var nm = get_node("/root/NetworkManager")
		var err: int = nm.host_game(NetworkManager.DEFAULT_PORT)
		if err != OK:
			_offline_host_reason = _host_error_message(err,NetworkManager.DEFAULT_PORT)
		else:
			_offline_host_reason = ""
			nm.sync_lobby_settings(selected_mode, selected_world_index, selected_difficulty)
	_sync_lobby_players()
	_setup_shooting_range()
	_update_zone_visuals()
	_update_prompt_banner()
	_update_hud_info()


func _on_client_input_received(peer_id: int, input_data: Dictionary) -> void:
	if not has_node("/root/NetworkManager"):
		return
	var slot: int = int(get_node("/root/NetworkManager").get_peer_slot(peer_id))
	var p: PlayerEntity = players_by_slot.get(slot, null)
	if not is_instance_valid(p):
		return
	if slot < 2 or not p.is_remote_controlled:return
	var move_v:Variant=input_data.get("move",Vector2.ZERO)
	var aim_v:Variant=input_data.get("aim",Vector2.ZERO)
	if not move_v is Vector2 or not aim_v is Vector2:return
	if int(p.get_meta("lobby_bar_seat",-1))>=0:
		p.set_remote_input(Vector2.ZERO,BAR_SEATED_VISUAL.facing_for(int(p.get_meta("lobby_bar_seat_direction",1))),false,int(input_data.get("seq",0)),false)
	else:p.set_remote_input(move_v,aim_v,bool(input_data.get("fire",false)) and not is_in_blue_oyster(p),int(input_data.get("seq",0)),bool(input_data.get("run",false)))
	if bool(input_data.get("interact", false)):
		_try_remote_skin_hint(p)


func _try_remote_skin_hint(_p: PlayerEntity) -> void:
	pass


func _on_client_weapon_action_received(peer_id: int, action_type: String, value: int) -> void:
	if not has_node("/root/NetworkManager"):
		return
	var slot: int = int(get_node("/root/NetworkManager").get_peer_slot(peer_id))
	var p: PlayerEntity = players_by_slot.get(slot, null)
	if not is_instance_valid(p) or slot < 2 or not p.is_remote_controlled:
		return
	if action_type=="lobby_bar_seat":
		_handle_blue_oyster_seat(p,value)
		return
	if action_type in ["lobby_bar_enter","lobby_bar_station_enter","lobby_bar_exit"]:
		_handle_blue_oyster_request(p,action_type!="lobby_bar_exit",action_type=="lobby_bar_station_enter")
		return
	if is_in_blue_oyster(p):return
	match action_type:
		"next":
			p.next_weapon()
		"prev":
			p.prev_weapon()
		"slot":
			p.select_weapon_by_slot(value)
		"reload":
			if p.active_weapon:p.active_weapon.start_reload()
		"crouch":
			p.toggle_crouch()


func _on_confirmed_lobby_shot(player:PlayerEntity,payload:Dictionary)->void:
	if not _is_lan_host():return
	payload["slot"]=player.player_index
	payload["actor_pos"]=player.global_position
	get_node("/root/NetworkManager").send_world_event("player_shot",payload)


func _on_host_projectile_added(node: Node) -> void:
	if not _is_lan_host() or not has_node("/root/NetworkManager"):
		return
	var nm = get_node("/root/NetworkManager")
	if nm.get_connected_peer_count() == 0:
		return
	if node is BulletProjectile:
		nm.send_world_event("bullet_fx", {
			"pos": node.global_position,
			"dir": node.direction,
			"spd": node.speed,
			"rng": node.max_range,
			"visual_id":node.projectile_visual_id
		})
	elif node is Line2D:
		nm.send_world_event("railgun_fx", {
			"pts": node.points,
			"col": node.default_color,
			"w": node.width
		})
	elif node is ExplosionFX:
		nm.send_world_event("explosion_fx", {
			"pos": node.global_position,
			"rad": node.max_radius,
			"dur": node.duration,
			"pc": node.particle_count,
			"mid": node.is_mid_air,
			"scorch": node.spawn_scorch
		})


## The shared deployment/READY flow remains its existing separate screen.
## Ordinary camp navigation is local and never rolls choices on a client.
func _lobby_navigation_page() -> Dictionary:
	if is_instance_valid(_loadout_screen) and _loadout_screen.visible:
		if not _loadout_screen.camp_mode:return {}
		return {"id":"camp_loadout","control":_loadout_screen,"minimum":Vector2(800,510),"shield":true}
	var pages: Array = [
		["settings",_settings_overlay,Vector2(760,515)],
		["armory",_armory_screen,Vector2(945,605)],
		["bestiary",_bestiary_screen,Vector2(800,525)],
		["difficulty",_difficulty_screen,Vector2(790,500)],
		["operations",_operation_screen,Vector2(800,540)]]
	for row in pages:
		if is_instance_valid(row[1]) and row[1].visible:
			var minimum:Vector2=row[2]
			if row[0]=="armory" and is_instance_valid(_armory_screen._panel):
				# The catalogue's long localized description may make its
				# real card taller than the legacy fixed 565-unit minimum.
				minimum=minimum.max(_armory_screen._panel.get_combined_minimum_size()+Vector2(16.0,12.0))
			return {"id":row[0],"control":row[1],"minimum":minimum,"shield":true}
	for modal in [["skin",_skin_panel],["join",_join_panel]]:
		var card:PanelContainer=modal[1]
		if is_instance_valid(card) and card.visible:
			var min_size:=card.get_combined_minimum_size().max(card.size)+Vector2(20,14)
			return {"id":modal[0],"control":card.get_parent(),"minimum":min_size,"shield":false}
	if is_instance_valid(_pause_panel) and _pause_panel.visible:
		return {"id":"pause","control":_pause_panel.get_parent(),"minimum":Vector2(520,440),"shield":false}
	return {}

func _can_navigate_lobby_section(target:String)->bool:
	if _lobby_navigation_page().is_empty():return false
	var nm:=get_node_or_null("/root/NetworkManager")
	if (nm and nm.operation_preparing) or _loadout_phase_started:return false
	if target=="bar":
		return has_method("request_blue_oyster_entry")
	if target=="operations" and _is_lan_client():
		return not _operation_options.is_empty()
	return target in ["operations","camp_loadout","difficulty","skin","armory","bestiary","join","settings"]

func _navigate_lobby_section(target:String)->void:
	if not _can_navigate_lobby_section(target):return
	if str(_lobby_navigation_page().get("id",""))==target:return
	if target=="bar":
		# The room owns admission and closes this menu only after its
		# server-confirmed local entry. Never fabricate a peer or location.
		call("request_blue_oyster_entry",true)
		return
	_close_modals()
	match target:
		"operations":
			var suitable:=not _operation_options.is_empty() and int(_operation_options[0].get("difficulty",-1))==selected_difficulty
			if suitable or _is_lan_client():
				_show_operation_options(_operation_options)
			else:_open_operation_list()
		"camp_loadout":_open_camp_loadout_screen()
		"difficulty":_open_difficulty_screen()
		"skin":_open_skin_modal()
		"armory":_open_armory_screen()
		"bestiary":_open_bestiary_screen()
		"join":_open_join_modal()
		"settings":_open_settings_overlay()
	_sync_local_player_input_lock()
	if is_instance_valid(_section_navigation):_section_navigation.refresh()


func is_any_menu_open() -> bool:
	if is_instance_valid(_delta_table):return true
	if is_instance_valid(_oyster.hub) and (_oyster.hub.is_tavern_open() or _oyster.hub.is_seat_picker_open() or _oyster.hub.is_blackout_active()):return true
	if not _active_modal.is_empty():
		return true
	if is_instance_valid(_operation_screen) and _operation_screen.visible:
		return true
	if is_instance_valid(_difficulty_screen) and _difficulty_screen.visible:
		return true
	if is_instance_valid(_bestiary_screen) and _bestiary_screen.visible:
		return true
	if is_instance_valid(_armory_screen) and _armory_screen.visible:
		return true
	if is_instance_valid(_loadout_screen) and _loadout_screen.visible:
		return true
	if is_instance_valid(_settings_overlay) and _settings_overlay.visible:
		return true
	if is_instance_valid(_pause_panel) and _pause_panel.visible:
		return true
	if is_instance_valid(_join_panel) and _join_panel.visible:
		return true
	if is_instance_valid(_skin_panel) and _skin_panel.visible:
		return true
	return false


func _sync_local_player_input_lock() -> void:
	var local_p := _get_local_player()
	if is_instance_valid(local_p):
		local_p.input_locked = is_any_menu_open() or int(local_p.get_meta("lobby_bar_seat",-1))>=0 or (is_instance_valid(_oyster.hub) and _oyster.hub.is_world_gag_locked())


func _physics_process(delta: float) -> void:
	_refresh_blue_oyster_view()
	if is_instance_valid(_bar_room):_bar_room.update_depth(players)
	_update_bar_interaction_panel()
	_sync_local_player_input_lock()
	_update_active_zone()
	_update_camera(delta, false)
	if _is_lan_host():
		_snapshot_accum += delta
		if _snapshot_accum >= SNAPSHOT_INTERVAL - 0.001:
			_snapshot_accum = 0.0
			_broadcast_lobby_snapshot()
	elif _is_lan_client():
		_send_local_client_input()


func _send_local_client_input() -> void:
	var im:=get_node_or_null("/root/InputManager")
	var nm:=get_node_or_null("/root/NetworkManager")
	var local_p:=_get_local_player()
	if not im or not nm or not is_instance_valid(local_p) or nm.get_connected_peer_count()==0:return
	_client_input_sequence+=1
	var blocked:=is_any_menu_open() or local_p.is_dead or local_p.input_locked or local_p.is_stunned()
	var move_v:Vector2=Vector2.ZERO if blocked else im.get_p1_move_vector()
	var aim_v:=move_v
	if local_p.use_mouse_aim:
		var mouse_delta:=get_global_mouse_position()-local_p.global_position
		if mouse_delta.length_squared()>1.:aim_v=mouse_delta.normalized()
	var fire_b:bool=not blocked and not is_in_blue_oyster(local_p) and (im.is_p1_firing(true) or Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT))
	var run:bool=not blocked and im.is_p1_sprinting()
	local_p.set_prediction_input(move_v,aim_v,_client_input_sequence,run)
	# The practice range already replicates its own bullet/beam sprites.
	# Only the local recoil, light, and audio are predicted here.
	local_p.predict_shot_feedback(self,fire_b,_client_input_sequence,false)
	nm.send_client_input({"lobby":true,"move":move_v,"aim":aim_v,"fire":fire_b,"seq":_client_input_sequence,"run":run})
	if blocked or is_in_blue_oyster(local_p):return
	if im.is_p1_reload_just_pressed():nm.send_client_weapon_action("reload",0)
	if im.is_p1_crouch_just_pressed():nm.send_client_weapon_action("crouch",0)
	if im.is_p1_next_weapon():nm.send_client_weapon_action("next",0)
	elif im.is_p1_prev_weapon():nm.send_client_weapon_action("prev",0)
	var shortcut:=int(im.get_selected_weapon_shortcut())
	if shortcut!=-1:nm.send_client_weapon_action("slot",shortcut)

# The two fixed range slots keep their original wire representation.
# Other already-existing sprites in the same authored art group are sent
# by stable host instance ID, even when the local client owns the action.
func _collect_dynamic_barrel_visuals()->Array:
	var records:Array=[]
	for node in get_tree().get_nodes_in_group("barrels"):
		if not is_instance_valid(node) or not node is Node2D or not is_ancestor_of(node) or node.is_queued_for_deletion():continue
		if node is Barrel and (_range_barrels.has(node) or _puppet_barrels.has(node)):continue
		var art:=node.get_node_or_null("VisualRoot/Sprite2D") as Sprite2D
		if not is_instance_valid(art) or not art.is_visible_in_tree() or art.texture!=LOBBY_BARREL_ART:continue
		records.append([node.get_instance_id(),node.global_position,art.global_transform,art.modulate,art.self_modulate,int(art.flip_h)|int(art.flip_v)*2,node.z_index,art.z_index])
	return records

func _clear_dynamic_barrel_visuals()->void:
	for replica in _dynamic_barrel_visuals.values():
		if is_instance_valid(replica):replica.hide();replica.queue_free()
	_dynamic_barrel_visuals.clear()

func _apply_dynamic_barrel_visuals(records:Variant)->void:
	if not _is_lan_client() or not is_instance_valid(entities) or not records is Array:return
	var seen:Dictionary={}
	for record in records:
		if not record is Array or record.size()!=8:continue
		var ident:=int(record[0])
		var pos:Variant=record[1]
		var xf:Variant=record[2]
		if ident<=0 or seen.has(ident) or not pos is Vector2 or not pos.is_finite() or not xf is Transform2D or not xf.is_finite():continue
		seen[ident]=true
		var replica:=_dynamic_barrel_visuals.get(ident) as Node2D
		var created:=not is_instance_valid(replica)
		if created:
			replica=Node2D.new();replica.name="DynamicBarrelVisual_%d"%ident
			replica.set_meta("lobby_barrel_visual_id",ident)
			var art:=Sprite2D.new();art.name="Sprite2D";art.texture=LOBBY_BARREL_ART;art.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR
			replica.add_child(art);entities.add_child(replica)
			_dynamic_barrel_visuals[ident]=replica
		replica.global_position=pos;replica.z_index=int(record[6])
		var art:=replica.get_node("Sprite2D") as Sprite2D
		art.global_transform=xf;art.z_index=int(record[7])
		art.modulate=record[3];art.self_modulate=record[4]
		var flips:=int(record[5]);art.flip_h=bool(flips&1);art.flip_v=bool(flips&2)
		if created:GameGroundShadow.attach(replica,art,"barrel",-2)
	for ident in _dynamic_barrel_visuals.keys():
		if seen.has(ident):continue
		var replica:Node2D=_dynamic_barrel_visuals[ident]
		if is_instance_valid(replica):replica.hide();replica.queue_free()
		_dynamic_barrel_visuals.erase(ident)


func _broadcast_lobby_snapshot() -> void:
	if not has_node("/root/NetworkManager"):
		return
	var nm = get_node("/root/NetworkManager")
	if nm.get_connected_peer_count() == 0:
		return

	var p_arr: Array = []
	var bar_seat_mask:=0
	var bar_counter_mask:=0
	for slot in range(1, 5):
		var pl: PlayerEntity = players_by_slot.get(slot, null)
		if not is_instance_valid(pl):
			continue
		var wid := pl.active_weapon.weapon_id if pl.active_weapon else "pistol"
		var sit_index:=int(pl.get_meta("lobby_bar_seat",-1))
		if sit_index>=4:bar_counter_mask|=(clampi(sit_index-3,0,4)<<(3*(slot-1)))
		else:bar_seat_mask|=(clampi(sit_index+1,0,4)<<(3*(slot-1)))
		p_arr.append({
			"slot": slot,
			"x": pl.global_position.x,
			"y": pl.global_position.y,
			"vx": pl.velocity.x,
			"vy": pl.velocity.y,
			"ang": pl.facing_direction.angle(),
			"wid": wid,
			"name": pl.player_name,
			"skin": pl.skin_id,
			"ack":pl.remote_consumed_seq,"crouch":pl.is_crouching,"run":pl.is_sprinting,"stamina":pl.stamina
		})

	var barrels_state: Array = []
	for i in range(_range_barrels.size()):
		var b := _range_barrels[i]
		barrels_state.append(is_instance_valid(b) and not b.is_exploded)

	var dummy_state: Dictionary = {
		"alive": is_instance_valid(_range_dummy) and not _range_dummy.is_dead,
		"x": _range_dummy.global_position.x if is_instance_valid(_range_dummy) else DUMMY_POSITION.x,
		"y": _range_dummy.global_position.y if is_instance_valid(_range_dummy) else DUMMY_POSITION.y,
		"hp": _range_dummy.health if is_instance_valid(_range_dummy) else 0.0
	}

	var snap:Dictionary={
		"type": "lobby_snap",
		"mode": selected_mode,
		"world_index": selected_world_index,
		"difficulty": selected_difficulty,
		"lobby_day_elapsed":current_room.get_lobby_day_elapsed() if current_room is LobbyVietnamRoom else 0.,
		"players": p_arr,
		"barrels": barrels_state,
		"dynamic_barrel_art":_collect_dynamic_barrel_visuals(),
		"dummy": dummy_state
	}
	if bar_seat_mask!=0:snap["bs"]=bar_seat_mask
	if bar_counter_mask!=0:snap["bc"]=bar_counter_mask
	nm.send_world_snapshot(snap)


func _on_lobby_snapshot_received(raw_snap: Variant) -> void:
	if not (raw_snap is Dictionary):
		return
	var snap := raw_snap as Dictionary
	if str(snap.get("type", "")) != "lobby_snap":
		return

	var m_val := int(snap.get("mode", selected_mode))
	var d_val := clampi(int(snap.get("difficulty", selected_difficulty)), 0, MissionTypes.difficulty_count() - 1)
	if m_val != selected_mode or d_val != selected_difficulty:
		selected_mode = m_val
		selected_difficulty = d_val
		_update_zone_visuals()
		_update_hud_info()

	if current_room is LobbyVietnamRoom and snap.has("lobby_day_elapsed"):
		current_room.accept_host_day_phase(float(snap.lobby_day_elapsed))
	var local_slot := _get_local_player_index()
	for pd in snap.get("players", []):
		var slot := int(pd.get("slot", 0))
		var pl: PlayerEntity = players_by_slot.get(slot, null)
		if not is_instance_valid(pl):
			continue
		var auth_pos:=Vector2(float(pd["x"]),float(pd["y"]))
		var indoors:=is_instance_valid(_bar_room) and _bar_room.contains_world(auth_pos)
		var changed_space:=indoors!=is_in_blue_oyster(pl)
		var seat_idx:=((int(snap.get("bs",0))>>(3*(maxi(1,slot)-1)))&7)-1 if indoors else -1
		var counter_idx:=((int(snap.get("bc",0))>>(3*(maxi(1,slot)-1)))&7) if indoors else 0
		if counter_idx>=1 and counter_idx<=4:seat_idx=counter_idx+3
		if seat_idx>=_bar_room.player_seats.size():seat_idx=-1
		var changed_seat:=seat_idx!=int(pl.get_meta("lobby_bar_seat",-1))
		if changed_seat:_set_bar_seat_state(pl,seat_idx)
		if changed_space or changed_seat:
			pl.accept_lobby_portal_position(auth_pos)
			if not indoors:pl.z_index=0
		pl.set_meta("lobby_social_zone",indoors)
		pl.apply_network_state(
			auth_pos,
			Vector2(float(pd["vx"]), float(pd["vy"])),
			float(pd["ang"]),
			100.0,
			100.0,
			false,
			str(pd["wid"]),
			WeaponBase.INFINITE_AMMO,
			WeaponBase.INFINITE_AMMO,changed_space or changed_seat,{"ack":int(pd.get("ack",0)),"stamina":float(pd.get("stamina",pl.stamina)),"run":bool(pd.get("run",false))}
		)
		if is_instance_valid(pl.active_weapon):_set_training_inventory_count(pl.active_weapon)
		pl.is_crouching=bool(pd.get("crouch",false))
		if slot!=local_slot:pl.is_sprinting=bool(pd.get("run",false))
		if slot == local_slot:
			_update_weapon_hint(str(pd["wid"]).capitalize())

	if is_instance_valid(_bar_room):_bar_room.update_depth(players)
	_refresh_blue_oyster_view()
	_update_bar_interaction_panel()
	_apply_puppet_range(snap)
	_apply_dynamic_barrel_visuals(snap.get("dynamic_barrel_art",[]))


func _apply_puppet_range(snap: Dictionary) -> void:
	var barrels_state: Array = snap.get("barrels", [])
	for i in range(mini(barrels_state.size(), BARREL_POSITIONS.size())):
		var alive := bool(barrels_state[i])
		var pb := _puppet_barrels[i]
		if alive and not is_instance_valid(pb) and BARREL_SCENE:
			var packed:PackedScene=BARREL_SCENE
			if not packed.can_instantiate():
				packed=ResourceLoader.load("res://objects/barrel.tscn","PackedScene",ResourceLoader.CACHE_MODE_IGNORE) as PackedScene
			if packed==null or not packed.can_instantiate():continue
			pb = packed.instantiate() as Barrel
			if pb==null:continue
			pb.global_position = BARREL_POSITIONS[i]
			pb.set_physics_process(false)
			if pb.collision_shape:
				pb.collision_shape.set_deferred("disabled", true)
			entities.add_child(pb)
			_puppet_barrels[i] = pb
		elif not alive and is_instance_valid(pb):
			pb.queue_free()
			_puppet_barrels[i] = null

	var dummy_dict: Dictionary = snap.get("dummy", {})
	if not dummy_dict.is_empty():
		var d_alive := bool(dummy_dict.get("alive", false))
		if d_alive and not is_instance_valid(_puppet_dummy) and ZOMBIE_SCENE:
			_puppet_dummy = ZOMBIE_SCENE.instantiate() as ZombieEntity
			_puppet_dummy.global_position = DUMMY_POSITION
			_puppet_dummy.facing_direction=Vector2(-1,1).normalized()
			_puppet_dummy.set_physics_process(false)
			entities.add_child(_puppet_dummy)
			if _puppet_dummy.collision_shape:
				_puppet_dummy.collision_shape.set_deferred("disabled", true)
		elif d_alive and is_instance_valid(_puppet_dummy):
			_puppet_dummy.global_position = Vector2(float(dummy_dict.get("x", DUMMY_POSITION.x)), float(dummy_dict.get("y", DUMMY_POSITION.y)))
		elif not d_alive and is_instance_valid(_puppet_dummy):
			_puppet_dummy.queue_free()
			_puppet_dummy = null


func _on_lobby_event_received(event_name: String, payload: Dictionary) -> void:
	if not is_inside_tree():
		return
	match event_name:
		"creature_limb_sound":
			CreatureBase.play_confirmed_limb_sound(self,Vector2(payload.get("pos",Vector2.ZERO)))
		"player_reload":
			WeaponBase.replay_reload_feedback(self,_get_local_player(),payload)
		"player_shot":
			var slot:=int(payload.get("slot",0));var seq:=int(payload.get("seq",0))
			if slot>0 and seq>int(_last_remote_shot.get(slot,0)):
				_last_remote_shot[slot]=seq
				var actor:PlayerEntity=players_by_slot.get(slot,null)
				var listener:=_get_local_player()
				if not (actor==listener and is_instance_valid(actor) and actor.consumes_predicted_feedback(payload)):
					WeaponBase.replay_network_feedback(self,listener,actor,payload,false)
		"bullet_fx":
			if BULLET_SCENE and projectiles:
				var b := BULLET_SCENE.instantiate() as BulletProjectile
				b.set_meta("is_visual_only", true)
				b.global_position = payload.get("pos", Vector2.ZERO)
				b.direction = payload.get("dir", Vector2.RIGHT)
				b.speed = float(payload.get("spd", 700.0))
				b.max_range = float(payload.get("rng", 256.0))
				b.collision_layer = 0
				b.collision_mask = 1
				b.projectile_visual_id=str(payload.get("visual_id","pistol"))
				projectiles.add_child(b)
		"railgun_fx":
			if projectiles:
				var line := Line2D.new()
				line.top_level = true
				line.default_color = payload.get("col", Color(0.6, 0.6, 1.0, 0.75))
				line.width = float(payload.get("w", 3.0))
				line.points = payload.get("pts", PackedVector2Array())
				projectiles.add_child(line)
				get_tree().create_timer(0.08).timeout.connect(func():
					if is_instance_valid(line):
						line.queue_free()
				)
		"explosion_fx":
			if EXPLOSION_FX_SCENE and projectiles:
				var fx := EXPLOSION_FX_SCENE.instantiate() as ExplosionFX
				fx.global_position = payload.get("pos", Vector2.ZERO)
				fx.max_radius = float(payload.get("rad", 64.0))
				fx.duration = float(payload.get("dur", 0.55))
				fx.particle_count = int(payload.get("pc", 8))
				fx.is_mid_air = bool(payload.get("mid", false))
				fx.spawn_scorch = bool(payload.get("scorch", true))
				projectiles.add_child(fx)


func _unhandled_input(event: InputEvent) -> void:
	if is_instance_valid(_delta_table):return
	if is_instance_valid(_oyster.hub) and (_oyster.hub.is_tavern_open() or _oyster.hub.is_blackout_active()):return
	if event is InputEventKey and event.pressed and not event.echo:
		var key_ev := event as InputEventKey
		if key_ev.is_action_pressed("game_pause"):
			if _operation_screen and _operation_screen.visible:
				_operation_screen.close()
			elif not _active_modal.is_empty():
				_close_modals()
			else:
				_open_pause_modal()
			if get_viewport():
				get_viewport().set_input_as_handled()
			return

		if not is_in_blue_oyster(_get_local_player()) and is_instance_valid(_section_navigation) and _section_navigation.handle_section_key(key_ev):
			get_viewport().set_input_as_handled()
			return

		if not is_in_blue_oyster(_get_local_player()) and not is_any_menu_open() and (key_ev.keycode==KEY_L or key_ev.physical_keycode==KEY_L):
			_open_camp_loadout_screen()
			get_viewport().set_input_as_handled()
			return
		if not is_any_menu_open() and (key_ev.keycode == KEY_E or key_ev.physical_keycode == KEY_E):
			if _oyster.nearby and _oyster.close_enough(_get_local_player_index()):
				_oyster.send("watch")
				get_viewport().set_input_as_handled()
				return
			if not _active_zone_id.is_empty():
				_activate_zone(_active_zone_id)
				if get_viewport():
					get_viewport().set_input_as_handled()
				return

	if _is_lan_client() and not is_in_blue_oyster(_get_local_player()) and not is_any_menu_open() and event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP or event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			if has_node("/root/NetworkManager"):
				var act := "prev" if event.button_index == MOUSE_BUTTON_WHEEL_UP else "next"
				get_node("/root/NetworkManager").send_client_weapon_action(act, 0)
				if get_viewport():
					get_viewport().set_input_as_handled()


# ==============================================================================
# CAMERA & HELPERS
# ==============================================================================

func _update_camera(delta: float, snap: bool = false) -> void:
	if not camera:
		return
	if _local_bar_inside and is_instance_valid(_bar_room):
		var bounds:=_bar_room.world_bounds()
		var vp:=get_viewport_rect().size
		var fit:=clampf(minf(vp.x/bounds.size.x,vp.y/bounds.size.y)*.95,.75,3.8)
		camera.zoom=Vector2.ONE*fit
		camera.global_position=bounds.get_center()
		camera.reset_physics_interpolation()
		return
	_fit_camera_to_room()
	var target_pos := _last_camera_target
	var local_p := _get_local_player()
	if is_instance_valid(local_p):
		target_pos = local_p.global_position
		_last_camera_target = target_pos
	elif current_room:
		target_pos = current_room.get_room_bounds().get_center()

	var clamped := _clamp_camera_to_room(target_pos)
	if snap:
		camera.global_position = clamped
		camera.reset_physics_interpolation()
	else:
		camera.global_position = camera.global_position.lerp(clamped, clampf(delta * 10.0, 0.0, 1.0))
		camera.global_position = _clamp_camera_to_room(camera.global_position)


## The lobby room is smaller than a desktop window, so the camera is scaled
## to keep the whole camp on screen at any resolution. Without this the
## painted ground would be cut off and the player would walk into a void.
func _fit_camera_to_room() -> void:
	if not camera or not current_room:
		return
	var bounds := current_room.get_room_bounds()
	if bounds.size.x <= 0.0 or bounds.size.y <= 0.0:
		return
	var vp_size := Vector2(800.0, 600.0)
	if get_viewport():
		var rect_size := get_viewport_rect().size
		if rect_size.x > 0.0 and rect_size.y > 0.0:
			vp_size = rect_size
	var fit := minf(vp_size.x / bounds.size.x, vp_size.y / bounds.size.y)
	fit = clampf(fit*1.10, 0.75, 3.0)
	camera.zoom = Vector2(fit, fit)


func _clamp_camera_to_room(pos: Vector2) -> Vector2:
	if not current_room:
		return pos
	var bounds := current_room.get_room_bounds()
	var vp_size := Vector2(800.0, 600.0)
	if get_viewport():
		var rect_size := get_viewport_rect().size
		if rect_size.x > 0.0 and rect_size.y > 0.0:
			vp_size = rect_size
	if camera and camera.zoom.x > 0.0 and camera.zoom.y > 0.0:
		vp_size = vp_size / camera.zoom
	var half_vp := vp_size * 0.5
	var min_x := bounds.position.x + half_vp.x
	var max_x := bounds.end.x - half_vp.x
	var min_y := bounds.position.y + half_vp.y
	var max_y := bounds.end.y - half_vp.y
	return Vector2(
		bounds.get_center().x if min_x >= max_x else clampf(pos.x, min_x, max_x),
		bounds.get_center().y if min_y >= max_y else clampf(pos.y, min_y, max_y)
	)


func get_alive_players() -> Array[PlayerEntity]:
	var alive: Array[PlayerEntity] = []
	for p in players:
		if is_instance_valid(p) and not p.is_dead:
			alive.append(p)
	return alive


func _get_local_player_index() -> int:
	if _is_lan_client() and has_node("/root/NetworkManager"):
		return clampi(int(get_node("/root/NetworkManager").get_local_player_index()), 1, 4)
	return 1


func _get_local_player() -> PlayerEntity:
	var idx := _get_local_player_index()
	if players_by_slot.has(idx) and is_instance_valid(players_by_slot[idx]):
		return players_by_slot[idx]
	if not players.is_empty() and is_instance_valid(players[0]):
		return players[0]
	return null


func _is_lan_host() -> bool:
	return has_node("/root/NetworkManager") and get_node("/root/NetworkManager").is_host()


func _is_lan_client() -> bool:
	return has_node("/root/NetworkManager") and get_node("/root/NetworkManager").is_client()


func _get_connected_peer_count() -> int:
	return int(get_node("/root/NetworkManager").get_connected_peer_count()) if has_node("/root/NetworkManager") else 0


func _play_click_sfx() -> void:
	if has_node("/root/SoundManager"):
		get_node("/root/SoundManager").play_sound(SoundManager.SOUND_CLICK, 1.0)


# ==============================================================================
# HYBRID LOBBY HUD & MODALS
# ==============================================================================

func _build_lobby_ui() -> void:
	_ui_layer = CanvasLayer.new()
	_ui_layer.name = "LobbyUI"
	_ui_layer.layer = 10
	add_child(_ui_layer)

	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui_layer.add_child(root)

	_build_top_bar(root)
	_build_bottom_bar(root)
	_build_modals(root)


func _make_panel_style(bg: Color, border: Color, radius: int = 8) -> StyleBoxFlat:
	var st := StyleBoxFlat.new()
	st.bg_color = bg
	st.border_color = border
	st.set_border_width_all(2)
	st.set_corner_radius_all(radius)
	st.content_margin_left = 10
	st.content_margin_right = 10
	st.content_margin_top = 6
	st.content_margin_bottom = 6
	return st


func _make_hud_button(text_str: String, _bg: Color = Color(0.95, 0.95, 0.95, 0.96), _border: Color = Color.BLACK, _font_col: Color = Color(0.10, 0.10, 0.12, 1.0), font_size: int = 16) -> Button:
	var btn := Button.new()
	btn.text = text_str
	btn.focus_mode = Control.FOCUS_NONE
	VietnamTheme.apply_button(btn, font_size)
	if font_size<=14: btn.custom_minimum_size.y=32.0
	return btn


func _style_outlined_label(lbl: Label, size_px: int, col: Color = Color.WHITE) -> void:
	lbl.add_theme_font_override("font", FONT_BOLD)
	lbl.add_theme_font_size_override("font_size", size_px)
	lbl.add_theme_color_override("font_color", col)
	lbl.add_theme_color_override("font_outline_color", Color.BLACK)
	lbl.add_theme_constant_override("outline_size", 2)


func _build_top_bar(root: Control) -> void:
	var left_vbox := VBoxContainer.new()
	left_vbox.position = Vector2(12.0, 8.0)
	left_vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	left_vbox.add_theme_constant_override("separation", 4)
	root.add_child(left_vbox)

	_copy_ip_btn = _make_hud_button("IP: 127.0.0.1 (COPY)", Color(0.14, 0.16, 0.13, 0.88), Color.BLACK, Color(1.0, 0.92, 0.40, 1.0), 13)
	_copy_ip_btn.pressed.connect(_on_copy_ip_pressed)
	_copy_ip_btn.size_flags_horizontal=Control.SIZE_SHRINK_BEGIN
	left_vbox.add_child(_copy_ip_btn)

	_roster_label = Label.new()
	_roster_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_roster_label.visible = false
	_style_outlined_label(_roster_label, 13, Color.WHITE)
	left_vbox.add_child(_roster_label)

	_status_label = Label.new()
	_status_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_status_label.visible = false
	_status_label.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	_status_label.custom_minimum_size.x=224.
	_style_outlined_label(_status_label, 12, Color(1.0, 0.65, 0.55, 1.0))
	left_vbox.add_child(_status_label)

	var right_row := HBoxContainer.new()
	right_row.anchor_left = 1.0
	right_row.anchor_right = 1.0
	right_row.offset_left = -310.0
	right_row.offset_right = -10.0
	right_row.offset_top = 8.0
	right_row.offset_bottom = 38.0
	right_row.alignment = BoxContainer.ALIGNMENT_END
	right_row.add_theme_constant_override("separation", 6)
	root.add_child(right_row)

	var bestiary_btn := _make_hud_button("ДОСЬЕ", Color(0.28, 0.34, 0.22, 0.94), Color.BLACK, Color(0.95, 0.88, 0.62, 1.0), 13)
	bestiary_btn.pressed.connect(_open_bestiary_screen)
	right_row.add_child(bestiary_btn)

	var join_btn := _make_hud_button("ПОДКЛ.", Color(0.80, 0.10, 0.10, 1.0), Color.BLACK, Color.WHITE, 13)
	join_btn.pressed.connect(_open_join_modal)
	right_row.add_child(join_btn)

	var menu_btn := _make_hud_button("МЕНЮ [ESC]", Color(0.18, 0.20, 0.17, 0.92), Color.BLACK, Color.WHITE, 13)
	menu_btn.pressed.connect(_open_pause_modal)
	right_row.add_child(menu_btn)


func _build_bottom_bar(root: Control) -> void:
	_weapon_hint_label = Label.new()
	_weapon_hint_label.anchor_left = 0.0
	_weapon_hint_label.anchor_top = 1.0
	_weapon_hint_label.anchor_bottom = 1.0
	_weapon_hint_label.offset_left = 14.0
	_weapon_hint_label.offset_right = 220.0
	_weapon_hint_label.offset_top = -30.0
	_weapon_hint_label.offset_bottom = -8.0
	_weapon_hint_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_style_outlined_label(_weapon_hint_label, 14, Color.WHITE)
	_weapon_hint_label.text = "PISTOL"
	root.add_child(_weapon_hint_label)

	_prompt_label = Label.new()
	_prompt_label.anchor_left = 0.5
	_prompt_label.anchor_right = 0.5
	_prompt_label.anchor_top = 1.0
	_prompt_label.anchor_bottom = 1.0
	_prompt_label.offset_left = -220.0
	_prompt_label.offset_right = 220.0
	_prompt_label.offset_top = -34.0
	_prompt_label.offset_bottom = -8.0
	_prompt_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_prompt_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_prompt_label.visible = false
	_style_outlined_label(_prompt_label, 15, Color(1.0, 0.92, 0.40, 1.0))
	root.add_child(_prompt_label)


func _update_weapon_hint(w_name: String) -> void:
	if _weapon_hint_label and is_instance_valid(_weapon_hint_label):
		var p:=_get_local_player()
		var training:=is_instance_valid(p) and is_instance_valid(p.active_weapon) and p.active_weapon.max_ammo==WeaponBase.INFINITE_AMMO
		_weapon_hint_label.text=w_name.to_upper()+(" · ∞" if training else "")


func _build_modals(root: Control) -> void:
	_modal_backdrop = ColorRect.new()
	_modal_backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	VietnamTheme.apply_backdrop(_modal_backdrop)
	_modal_backdrop.visible = false
	root.add_child(_modal_backdrop)

	_build_join_modal(root)
	_build_skin_modal(root)
	_build_pause_modal(root)


func _make_centered_card(root: Control, w: float, h: float, pad_v: float = 18.0) -> PanelContainer:
	# Own full-rect holder per modal so VietnamTheme.add_frame tracks a separate frame for each card.
	var holder := Control.new()
	holder.name = "ModalHolder"
	holder.set_anchors_preset(Control.PRESET_FULL_RECT)
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(holder)

	var card := PanelContainer.new()
	card.anchor_left = 0.5
	card.anchor_right = 0.5
	card.anchor_top = 0.5
	card.anchor_bottom = 0.5
	card.offset_left = -w * 0.5
	card.offset_right = w * 0.5
	card.offset_top = -h * 0.5
	card.offset_bottom = h * 0.5
	card.visible = false
	VietnamTheme.apply_panel(card, 24.0, pad_v)
	holder.add_child(card)
	var frame := VietnamTheme.add_frame(holder, card, 16.0)
	if frame:
		frame.visible = false
		card.visibility_changed.connect(func():
			if is_instance_valid(frame):
				frame.visible = card.visible
		)
	if frame: card.set_meta("vietnam_frame", frame)
	return card


func _build_join_modal(root: Control) -> void:
	_join_panel = _make_centered_card(root, 600.0, 300.0)
	var vb := VBoxContainer.new()
	vb.alignment = BoxContainer.ALIGNMENT_CENTER
	vb.add_theme_constant_override("separation", 10)
	_join_panel.add_child(vb)

	var title := Label.new()
	title.text = "ПОДКЛЮЧЕНИЕ ПО IP"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	VietnamTheme.apply_label(title, true)
	title.add_theme_font_size_override("font_size", 20)
	vb.add_child(title)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	vb.add_child(row)

	_join_ip_input = LineEdit.new()
	_join_ip_input.text = "127.0.0.1"
	_join_ip_input.placeholder_text = "IP хоста (Radmin / Hamachi / LAN)"
	_join_ip_input.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	VietnamTheme.apply_line_edit(_join_ip_input)
	row.add_child(_join_ip_input)

	_join_port_input = LineEdit.new()
	_join_port_input.text = str(NetworkManager.DEFAULT_PORT)
	_join_port_input.custom_minimum_size = Vector2(72.0, 0.0)
	VietnamTheme.apply_line_edit(_join_port_input)
	row.add_child(_join_port_input)

	_join_status_label = Label.new()
	_join_status_label.text = "Введите IP хоста и порт, чтобы присоединиться к лобби."
	_join_status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_join_status_label.autowrap_mode = TextServer.AUTOWRAP_WORD
	VietnamTheme.apply_label(_join_status_label)
	_join_status_label.add_theme_font_size_override("font_size", 12)
	vb.add_child(_join_status_label)

	var btns := HBoxContainer.new()
	btns.alignment = BoxContainer.ALIGNMENT_CENTER
	btns.add_theme_constant_override("separation", 8)
	vb.add_child(btns)

	var conn_btn := _make_hud_button("ПОДКЛЮЧИТЬСЯ", Color(0.12, 0.56, 0.20, 1.0), Color(0.08, 0.38, 0.12, 1.0), Color.WHITE)
	conn_btn.pressed.connect(_on_connect_ip_pressed)
	btns.add_child(conn_btn)

	var own_btn := _make_hud_button("СВОЁ ЛОББИ", Color(0.76, 0.42, 0.08, 1.0), Color(0.55, 0.28, 0.04, 1.0), Color.WHITE)
	own_btn.pressed.connect(_on_back_to_own_lobby_pressed)
	btns.add_child(own_btn)

	var close_btn := _make_hud_button("ЗАКРЫТЬ")
	close_btn.pressed.connect(_close_modals)
	btns.add_child(close_btn)


func _build_skin_modal(root: Control) -> void:
	_skin_panel = _make_centered_card(root, 740.0, 500.0, 15.0)
	_skin_frame = _skin_panel.get_meta("vietnam_frame") as NinePatchRect if _skin_panel.has_meta("vietnam_frame") else null
	var vb:=VBoxContainer.new()
	vb.add_theme_constant_override("separation",10)
	_skin_panel.add_child(vb)

	var title:=Label.new()
	title.text="ОПЕРАТИВНИКИ"
	VietnamTheme.apply_label(title,true)
	title.add_theme_font_size_override("font_size",24)
	vb.add_child(title)

	var split:=HBoxContainer.new()
	split.size_flags_vertical=Control.SIZE_EXPAND_FILL
	split.add_theme_constant_override("separation",20)
	vb.add_child(split)

	# An unboxed roster, not a stack of full-size cards.
	var roster:=VBoxContainer.new()
	roster.custom_minimum_size.x=202.
	roster.size_flags_vertical=Control.SIZE_EXPAND_FILL
	roster.add_theme_constant_override("separation",2)
	split.add_child(roster)
	_skin_scroll=ScrollContainer.new()
	_skin_scroll.size_flags_vertical=Control.SIZE_EXPAND_FILL
	_skin_scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	roster.add_child(_skin_scroll)
	_style_skin_scroll(_skin_scroll)
	var scroll_hint:=Label.new()
	scroll_hint.text="%d В АРХИВЕ  ·  ↕"%SKIN_OPTIONS.size()
	scroll_hint.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
	VietnamTheme.apply_label(scroll_hint)
	scroll_hint.add_theme_font_size_override("font_size",11)
	scroll_hint.add_theme_color_override("font_color",Color("#aca98b"))
	roster.add_child(scroll_hint)
	var list_vb:=VBoxContainer.new()
	list_vb.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	list_vb.add_theme_constant_override("separation",2)
	_skin_scroll.add_child(list_vb)
	for s_opt in SKIN_OPTIONS:
		var sid:=str(s_opt["id"])
		var btn:=_make_hud_button(str(LoreDataScript.get_character(sid).get("callsign",s_opt["label"])),Color.BLACK,Color.BLACK,Color.WHITE,14)
		btn.alignment=HORIZONTAL_ALIGNMENT_LEFT
		btn.icon=preload("res://ui/lobby_operative_thumbnail.gd").get_portrait(sid)
		btn.icon_alignment=HORIZONTAL_ALIGNMENT_LEFT
		btn.add_theme_constant_override("icon_max_width",28)
		btn.add_theme_constant_override("h_separation",7)
		btn.custom_minimum_size.y=34.0
		btn.focus_mode=Control.FOCUS_ALL
		btn.pressed.connect(_on_select_skin_pressed.bind(sid))
		list_vb.add_child(btn)
		_skin_buttons[sid]=btn

	var line:=ColorRect.new()
	line.custom_minimum_size.x=1.0
	line.color=Color("#595c42")
	line.mouse_filter=Control.MOUSE_FILTER_IGNORE
	split.add_child(line)

	# Open field-archive composition: the authored, chamfered illustration
	# mount and full-body operative are the focal point. Text flows beside
	# the figure, not into another framed dialog or a grid of cards.
	var preview_vb:=VBoxContainer.new()
	preview_vb.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	preview_vb.size_flags_vertical=Control.SIZE_EXPAND_FILL
	preview_vb.add_theme_constant_override("separation",5)
	split.add_child(preview_vb)
	var archive_head:=HBoxContainer.new()
	preview_vb.add_child(archive_head)
	var archive:=Label.new()
	archive.text="ПОЛЕВОЙ АРХИВ  /  ЧЁРНЫЙ ЛОТОС"
	archive.add_theme_font_override("font",VietnamTheme.FONT_BOLD)
	archive.add_theme_font_size_override("font_size",11)
	archive.add_theme_color_override("font_color",Color("#ada982"))
	archive.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	archive_head.add_child(archive)
	_skin_archive_index=Label.new()
	_skin_archive_index.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
	_skin_archive_index.add_theme_font_override("font",VietnamTheme.FONT_BOLD)
	_skin_archive_index.add_theme_font_size_override("font_size",11)
	_skin_archive_index.add_theme_color_override("font_color",Color("#ada982"))
	archive_head.add_child(_skin_archive_index)
	_skin_preview_name=Label.new()
	_skin_preview_name.horizontal_alignment=HORIZONTAL_ALIGNMENT_LEFT
	VietnamTheme.apply_label(_skin_preview_name,true)
	_skin_preview_name.add_theme_font_size_override("font_size",28)
	preview_vb.add_child(_skin_preview_name)
	var field:=HBoxContainer.new()
	field.size_flags_vertical=Control.SIZE_EXPAND_FILL
	field.add_theme_constant_override("separation",14)
	preview_vb.add_child(field)
	_skin_preview_stage=Control.new()
	_skin_preview_stage.custom_minimum_size=Vector2(208,272)
	_skin_preview_stage.size_flags_horizontal=Control.SIZE_SHRINK_BEGIN
	_skin_preview_stage.size_flags_vertical=Control.SIZE_SHRINK_BEGIN
	_skin_preview_stage.mouse_filter=Control.MOUSE_FILTER_IGNORE
	_skin_preview_stage.clip_contents=false
	field.add_child(_skin_preview_stage)
	var mat:=TextureRect.new()
	mat.name="ArchiveIllustrationMat"
	mat.texture=load("res://assets/ui/vietnam/operative_file_mat.svg") as Texture2D
	mat.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	mat.stretch_mode=TextureRect.STRETCH_SCALE
	mat.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	# The full-height archive card sits behind the full silhouette. The
	# character is a foreground cutout, but no limb may leave its frame.
	mat.offset_left=0.;mat.offset_right=0.;mat.offset_top=0.;mat.offset_bottom=0.
	mat.mouse_filter=Control.MOUSE_FILTER_IGNORE
	mat.z_index=0
	_skin_preview_stage.add_child(mat)
	_skin_preview_holder=Node2D.new()
	_skin_preview_holder.z_index=24
	_skin_preview_stage.add_child(_skin_preview_holder)
	_skin_preview_sprite=AnimatedSprite2D.new()
	_skin_preview_sprite.position=_skin_preview_stage.custom_minimum_size*0.5
	_skin_preview_sprite.scale=Vector2.ONE*1.1
	_skin_preview_sprite.z_index=24
	_skin_preview_sprite.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR
	_skin_preview_stage.add_child(_skin_preview_sprite)
	var open_record:=VBoxContainer.new()
	open_record.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	open_record.size_flags_vertical=Control.SIZE_EXPAND_FILL
	open_record.add_theme_constant_override("separation",6)
	field.add_child(open_record)
	_skin_dossier_callsign=Label.new()
	_skin_dossier_callsign.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	_skin_dossier_callsign.add_theme_font_override("font",VietnamTheme.FONT_BOLD)
	_skin_dossier_callsign.add_theme_font_size_override("font_size",16)
	_skin_dossier_callsign.add_theme_color_override("font_color",VietnamTheme.COL_CREAM)
	open_record.add_child(_skin_dossier_callsign)
	_skin_dossier_profile=Label.new()
	_skin_dossier_profile.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	VietnamTheme.apply_label(_skin_dossier_profile)
	_skin_dossier_profile.add_theme_font_size_override("font_size",13)
	_skin_dossier_profile.add_theme_color_override("font_color",Color("#bbb68e"))
	open_record.add_child(_skin_dossier_profile)
	var rule:=ColorRect.new()
	rule.color=Color("#8e8050")
	rule.custom_minimum_size=Vector2(58,2)
	rule.size_flags_horizontal=Control.SIZE_SHRINK_BEGIN
	rule.mouse_filter=Control.MOUSE_FILTER_IGNORE
	open_record.add_child(rule)
	_skin_dossier_quote=Label.new()
	_skin_dossier_quote.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	_skin_dossier_quote.add_theme_font_override("font",VietnamTheme.FONT_BOLD)
	_skin_dossier_quote.add_theme_color_override("font_color",Color("#e4c990"))
	_skin_dossier_quote.add_theme_font_size_override("font_size",14)
	open_record.add_child(_skin_dossier_quote)
	# The exact lore excerpt is open on the same field, with only the full
	# record scrollable on request. The quote remains visible in both states.
	_skin_bio_scroll=ScrollContainer.new()
	_skin_bio_scroll.size_flags_vertical=Control.SIZE_SHRINK_BEGIN
	_skin_bio_scroll.custom_minimum_size.y=50.
	_skin_bio_scroll.resized.connect(func():call_deferred("_fit_skin_dossier_excerpt"))
	_skin_bio_scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	open_record.add_child(_skin_bio_scroll)
	_style_skin_scroll(_skin_bio_scroll)
	var bio:=VBoxContainer.new()
	bio.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	_skin_bio_scroll.add_child(bio)
	_skin_dossier_text=Label.new()
	_skin_dossier_text.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	VietnamTheme.apply_label(_skin_dossier_text)
	_skin_dossier_text.add_theme_font_size_override("font_size",13)
	_skin_dossier_text.add_theme_color_override("font_color",Color("#e4d9bd"))
	bio.add_child(_skin_dossier_text)
	_skin_details_button=Button.new()
	_skin_details_button.text="Полное личное дело  ›"
	_skin_details_button.alignment=HORIZONTAL_ALIGNMENT_LEFT
	_skin_details_button.custom_minimum_size.y=23.0
	_skin_details_button.add_theme_font_override("font",VietnamTheme.FONT_BOLD)
	_skin_details_button.add_theme_font_size_override("font_size",13)
	_skin_details_button.add_theme_color_override("font_color",VietnamTheme.COL_GOLD)
	_skin_details_button.add_theme_color_override("font_hover_color",VietnamTheme.COL_CREAM)
	for state in ["normal","hover","pressed","focus","disabled","hover_pressed"]:
		_skin_details_button.add_theme_stylebox_override(state,StyleBoxEmpty.new())
	_skin_details_button.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
	_skin_details_button.pressed.connect(func():
		_skin_details_open=not _skin_details_open
		_refresh_skin_dossier())
	open_record.add_child(_skin_details_button)

	var btns:=HBoxContainer.new()
	btns.add_theme_constant_override("separation",8)
	vb.add_child(btns)
	var name_lbl:=Label.new()
	name_lbl.text="ИМЯ ИГРОКА"
	VietnamTheme.apply_label(name_lbl)
	name_lbl.add_theme_font_size_override("font_size",13)
	btns.add_child(name_lbl)
	_skin_name_input=LineEdit.new()
	_skin_name_input.max_length=PlayerEntity.MAX_NAME_LENGTH
	_skin_name_input.placeholder_text="Имя игрока"
	_skin_name_input.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	VietnamTheme.apply_line_edit(_skin_name_input)
	_skin_name_input.add_theme_font_size_override("font_size",14)
	btns.add_child(_skin_name_input)
	var apply_btn:=_make_hud_button("ПРИМЕНИТЬ",Color.BLACK,Color.BLACK,Color.WHITE,14)
	apply_btn.pressed.connect(_on_apply_skin_pressed)
	btns.add_child(apply_btn)
	var close_btn:=_make_hud_button("ЗАКРЫТЬ",Color.BLACK,Color.BLACK,Color.WHITE,14)
	close_btn.pressed.connect(_close_modals)
	btns.add_child(close_btn)


func _style_skin_scroll(scroll:ScrollContainer)->void:
	var bar:=scroll.get_v_scroll_bar()
	var track:=VietnamTheme.flat_style(Color("#20291d"),Color.TRANSPARENT,0,0,2,0)
	var grab:=VietnamTheme.flat_style(Color("#92996b"),Color.TRANSPARENT,0,1,3,0)
	var hover:=VietnamTheme.flat_style(Color("#bba66e"),Color.TRANSPARENT,0,1,3,0)
	bar.add_theme_stylebox_override("scroll",track)
	bar.add_theme_stylebox_override("grabber",grab)
	bar.add_theme_stylebox_override("grabber_highlight",hover)
	bar.add_theme_stylebox_override("grabber_pressed",hover)


func _build_pause_modal(root: Control) -> void:
	_pause_panel = _make_centered_card(root, 480.0, 300.0)
	_pause_frame = _pause_panel.get_meta("vietnam_frame") as NinePatchRect if _pause_panel.has_meta("vietnam_frame") else null

	var vb := VBoxContainer.new()
	vb.alignment = BoxContainer.ALIGNMENT_CENTER
	vb.add_theme_constant_override("separation", 10)
	_pause_panel.add_child(vb)

	var title := Label.new()
	title.text = "FIREBASE MENU"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	VietnamTheme.apply_label(title, true)
	title.add_theme_font_size_override("font_size", 22)
	vb.add_child(title)

	var divider := ColorRect.new()
	divider.custom_minimum_size = Vector2(0.0, 2.0)
	divider.color = Color(0.45, 0.39, 0.24, 0.85)
	vb.add_child(divider)

	var res_btn := _make_hud_button("RESUME", Color(0.28, 0.46, 0.20, 1.0), Color.BLACK, Color.WHITE)
	res_btn.pressed.connect(_close_modals)
	vb.add_child(res_btn)

	var set_btn := _make_hud_button("SETTINGS (FPS / AUDIO)", Color(0.82, 0.72, 0.50, 1.0), Color.BLACK, Color.BLACK)
	set_btn.pressed.connect(_open_settings_overlay)
	vb.add_child(set_btn)

	var dossier_btn := _make_hud_button("ДОСЬЕ ПРОТИВНИКА", Color(0.32, 0.42, 0.24, 1.0), Color.BLACK, Color.WHITE)
	dossier_btn.pressed.connect(_open_bestiary_screen)
	vb.add_child(dossier_btn)

	var upd_btn := _make_hud_button("ОБНОВЛЕНИЯ", Color(0.82, 0.72, 0.50, 1.0), Color.BLACK, Color.BLACK)
	upd_btn.pressed.connect(_on_check_updates_pressed)
	vb.add_child(upd_btn)

	var quit_btn := _make_hud_button("QUIT GAME", Color(0.68, 0.16, 0.14, 1.0), Color.BLACK, Color.WHITE)
	quit_btn.pressed.connect(_on_quit_pressed)
	vb.add_child(quit_btn)


func _open_join_modal() -> void:
	_close_modals()
	_active_modal = "join"
	if _modal_backdrop:
		_modal_backdrop.visible = true
	if _join_panel:
		_join_panel.visible = true
	if _join_ip_input:
		_join_ip_input.grab_focus()
	_sync_lobby_players()


func _open_skin_modal() -> void:
	_close_modals()
	_active_modal = "skin"
	if has_node("/root/NetworkManager"):
		var nm = get_node("/root/NetworkManager")
		_pending_skin_id = nm.local_player_skin
		if _skin_name_input:
			_skin_name_input.text = nm.local_player_name
	_skin_details_open=false
	_refresh_skin_buttons()
	if _modal_backdrop:
		_modal_backdrop.visible = true
	if _skin_panel:
		_skin_panel.visible = true
	if _skin_frame:
		_skin_frame.visible = true
	LoreVoice.say(_skin_dossier_quote,"op_"+_pending_skin_id)
	if is_instance_valid(_skin_scroll) and _skin_buttons.has(_pending_skin_id):
		_skin_scroll.call_deferred("ensure_control_visible",_skin_buttons[_pending_skin_id])
	_sync_lobby_players()


func _open_pause_modal() -> void:
	_close_modals()
	_active_modal = "pause"
	if _modal_backdrop:
		_modal_backdrop.visible = true
	if _pause_panel:
		_pause_panel.visible = true
	if _pause_frame:
		_pause_frame.visible = true
	_sync_lobby_players()


func _open_settings_overlay() -> void:
	_close_modals()
	if not SETTINGS_SCENE or not _ui_layer:
		return
	_active_modal = "settings"
	var inst := SETTINGS_SCENE.instantiate() as Control
	if not inst:
		_active_modal = ""
		return
	if inst.has_method("set_overlay_mode"):
		inst.set_overlay_mode(true)
	if inst.has_signal("closed"):
		inst.closed.connect(_on_settings_closed)
	_ui_layer.add_child(inst)
	_settings_overlay = inst
	_sync_lobby_players()


func _on_settings_closed() -> void:
	if is_instance_valid(_settings_overlay):
		_settings_overlay.queue_free()
	_settings_overlay = null
	_active_modal = ""
	_sync_lobby_players()


func _close_modals() -> void:
	_active_modal = ""
	if _operation_screen:
		_operation_screen.visible = false
	if _difficulty_screen:
		_difficulty_screen.visible = false
	if _bestiary_screen:
		_bestiary_screen.visible = false
	if _armory_screen:
		_armory_screen.visible = false
	if _loadout_screen:
		_loadout_screen.visible = false
	if _modal_backdrop:
		_modal_backdrop.visible = false
	if _join_panel:
		_join_panel.visible = false
	if _skin_panel:
		_skin_panel.visible = false
	if _skin_frame:
		_skin_frame.visible = false
	if _pause_panel:
		_pause_panel.visible = false
	if _pause_frame:
		_pause_frame.visible = false
	if is_instance_valid(_settings_overlay):
		_settings_overlay.queue_free()
		_settings_overlay = null
	_sync_lobby_players()


func _refresh_skin_buttons() -> void:
	for sid in _skin_buttons.keys():
		var btn:Button=_skin_buttons[sid]
		if not is_instance_valid(btn):continue
		var selected:=str(sid)==_pending_skin_id
		var style:=VietnamTheme.flat_style(Color("#465337") if selected else Color("#2c3926"),Color("#d5bb78"),0,0,6,2)
		style.border_width_left=2 if selected else 0
		var hover:=VietnamTheme.flat_style(Color("#3d4832"),Color("#857b57"),0,0,6,2)
		hover.border_width_left=2
		btn.add_theme_stylebox_override("normal",style)
		btn.add_theme_stylebox_override("hover",hover)
		btn.add_theme_stylebox_override("focus",hover)
		btn.add_theme_stylebox_override("pressed",hover)
		btn.add_theme_color_override("font_color",VietnamTheme.COL_GOLD if selected else VietnamTheme.COL_CREAM)
		if selected and is_instance_valid(_skin_scroll):
			_skin_scroll.call_deferred("ensure_control_visible",btn)
	_refresh_static_skin_pose()
	_refresh_skin_dossier()

func _refresh_skin_dossier()->void:
	var char_lore:Dictionary=LoreDataScript.get_character(_pending_skin_id)
	if _skin_preview_name:_skin_preview_name.text=str(char_lore.get("callsign","НЕОПОЗНАННЫЙ"))
	if _skin_archive_index:
		var ordinal:=0
		for i in SKIN_OPTIONS.size():
			if str(SKIN_OPTIONS[i].id)==_pending_skin_id:ordinal=i+1;break
		_skin_archive_index.text="%02d / %02d"%[ordinal,SKIN_OPTIONS.size()]
	var role_parts:=str(char_lore.get("role","")).split("//",false,1)
	if _skin_dossier_callsign:_skin_dossier_callsign.text=role_parts[0].strip_edges() if not role_parts.is_empty() else ""
	if _skin_dossier_profile:_skin_dossier_profile.text=role_parts[1].strip_edges() if role_parts.size()>1 else ""
	if _skin_dossier_text:
		var body:=str(char_lore.get("dossier","")).strip_edges()
		# A literal initial sentence of canon, not a new character biography.
		var first_stop:=body.find(". ")
		var intro:=body.substr(0,first_stop+1) if first_stop>=0 else body
		_skin_dossier_text.text=body if _skin_details_open else intro
	if _skin_dossier_quote:
		_skin_dossier_quote.text=str(char_lore.get("quote","")).strip_edges()
		_skin_dossier_quote.visible=not _skin_dossier_quote.text.is_empty()
	if _skin_details_button:_skin_details_button.text="Свернуть личное дело  ‹" if _skin_details_open else "Полное личное дело  ›"
	if is_instance_valid(_skin_bio_scroll):
		_skin_bio_scroll.scroll_vertical=0
		call_deferred("_fit_skin_dossier_excerpt")


func _fit_skin_dossier_excerpt()->void:
	if not is_instance_valid(_skin_bio_scroll) or not is_instance_valid(_skin_dossier_text):return
	# Brief notes keep the action immediately under the last line, rather
	# than anchored far below in an empty scroll window. Expand only when
	# the viewer explicitly requests the full file.
	var wanted:=50. if _skin_details_open else clampf(ceilf(_skin_dossier_text.get_combined_minimum_size().y)+4.,50.,124.)
	_skin_bio_scroll.size_flags_vertical=Control.SIZE_EXPAND_FILL if _skin_details_open else Control.SIZE_SHRINK_BEGIN
	if not is_equal_approx(_skin_bio_scroll.custom_minimum_size.y,wanted):_skin_bio_scroll.custom_minimum_size.y=wanted


func _refresh_static_skin_pose()->void:
	if not is_instance_valid(_skin_preview_holder):return
	if is_instance_valid(_skin_preview_rig):
		_skin_preview_rig.hide()
		_skin_preview_rig.queue_free()
		_skin_preview_rig=null
	_skin_preview_sprite.stop()
	_skin_preview_sprite.hide()
	var rig:=preload("res://ui/lobby_skin_preview_rig.gd").new()
	_skin_preview_holder.add_child(rig)
	if rig.configure(_pending_skin_id,Vector2.ONE,Vector2.ZERO):
		_skin_preview_rig=rig
		rig.set_reference_item_mode(false)
		rig.set_weapon_mode("")
		rig.update_pose(1,Vector2(1,1).normalized(),Vector2.ZERO,false,false,0.016,Color.WHITE)
		var bounds:=Rect2()
		var found:=false
		for key in rig.ORDER:
			var part:Sprite2D=rig.get_part(key)
			if not is_instance_valid(part) or not part.visible or not is_instance_valid(part.texture):continue
			var xform:=rig.get_global_transform().affine_inverse()*part.get_global_transform()
			var r:=xform*part.get_rect()
			bounds=r if not found else bounds.merge(r)
			found=true
		if found and bounds.size.x>0.0 and bounds.size.y>0.0:
			var stage:=_skin_preview_stage.custom_minimum_size
			# Fit the complete native cutout to the actual mount interior,
			# including ears, helmet, hands and both boots. Preserve foreground depth.
			var factor:=minf((stage.x-46.0)/bounds.size.x,(stage.y-56.0)/bounds.size.y)
			rig.scale=Vector2.ONE*factor
			rig.position=Vector2(stage.x*.5-bounds.get_center().x*factor,stage.y-28.-bounds.end.y*factor)
			return
	rig.hide();rig.queue_free();_skin_preview_rig=null
	# Compatibility fallback is also a single frame, never a walking loop.
	var frames_path := "res://assets/characters/%s_frames.tres" % _pending_skin_id
	if ResourceLoader.exists(frames_path):
		_skin_preview_sprite.sprite_frames=load(frames_path)
		for anim in ["handgun_stand_1","stand_1","idle_1"]:
			if _skin_preview_sprite.sprite_frames.has_animation(anim):
				_skin_preview_sprite.animation=anim
				_skin_preview_sprite.frame=0
				_skin_preview_sprite.stop()
				var tex:Texture2D=_skin_preview_sprite.sprite_frames.get_frame_texture(anim,0)
				if is_instance_valid(tex) and tex.get_size().x>0 and tex.get_size().y>0:
					var stage:=_skin_preview_stage.custom_minimum_size
					var fit:=minf((stage.x-46.)/tex.get_size().x,(stage.y-56.)/tex.get_size().y)
					_skin_preview_sprite.scale=Vector2.ONE*fit
					_skin_preview_sprite.position=Vector2(stage.x*.5,stage.y-28.-tex.get_size().y*fit*.5)
				_skin_preview_sprite.show()
				break


func _on_select_skin_pressed(sid: String) -> void:
	_play_click_sfx()
	_pending_skin_id = sid
	_skin_details_open=false
	_refresh_skin_buttons()
	LoreVoice.say(_skin_dossier_quote,"op_"+sid)


func _on_apply_skin_pressed() -> void:
	_play_click_sfx()
	var clean_name := _skin_name_input.text if _skin_name_input else "Player"
	if has_node("/root/NetworkManager"):
		get_node("/root/NetworkManager").save_local_profile(clean_name, _pending_skin_id)
	_close_modals()


func _on_connect_ip_pressed() -> void:
	_play_click_sfx()
	if not has_node("/root/NetworkManager"):
		return
	var ip := _join_ip_input.text.strip_edges() if _join_ip_input else ""
	var port_text:=_join_port_input.text.strip_edges() if _join_port_input else str(NetworkManager.DEFAULT_PORT)
	if not port_text.is_valid_int() or int(port_text)<1024 or int(port_text)>65535:
		if _join_status_label:_join_status_label.text="Введите порт от 1024 до 65535."
		return
	var port:=int(port_text)
	if ip.is_empty():
		if _join_status_label:
			_join_status_label.text = "Укажите IP хоста."
		return
	if _join_status_label:
		_join_status_label.text = "Подключение к %s:%d…" % [ip, port]
	var err: int = get_node("/root/NetworkManager").join_game(ip, port)
	if err != OK and _join_status_label:
		_join_status_label.text = _join_error_message(err)


func _on_back_to_own_lobby_pressed() -> void:
	_play_click_sfx()
	_close_modals()
	_rehost_after_disconnect()


func _on_copy_ip_pressed() -> void:
	if _is_lan_client() or _detected_ips.is_empty():
		return
	_play_click_sfx()
	DisplayServer.clipboard_set(str(_detected_ips[0]["ip"]))
	_ip_copied_feedback = true
	if _copy_ip_btn and is_instance_valid(_copy_ip_btn):
		_copy_ip_btn.text = "СКОПИРОВАНО"
	if is_inside_tree():
		var t := get_tree().create_timer(1.5)
		t.timeout.connect(func():
			_ip_copied_feedback = false
			if is_instance_valid(self) and is_inside_tree():
				_update_hud_info()
		)


func _on_check_updates_pressed() -> void:
	_play_click_sfx()
	_close_modals()
	if has_node("/root/Updater"):
		get_node("/root/Updater").check_for_updates(true)


func _on_quit_pressed() -> void:
	_play_click_sfx()
	if has_node("/root/NetworkManager"):
		get_node("/root/NetworkManager").disconnect_network()
	if get_tree():
		get_tree().quit(0)


func _update_hud_info() -> void:
	var nm: Node = get_node("/root/NetworkManager") if has_node("/root/NetworkManager") else null
	if nm and _detected_ips.is_empty():
		_detected_ips = nm.get_local_ipv4_addresses()

	if _copy_ip_btn and is_instance_valid(_copy_ip_btn) and not _ip_copied_feedback:
		if _is_lan_client():
			_copy_ip_btn.text = "ЛОББИ ХОСТА"
			_copy_ip_btn.disabled = true
		elif _offline_host_reason.is_empty():
			var ip_txt := str(_detected_ips[0]["ip"]) if not _detected_ips.is_empty() else "127.0.0.1"
			_copy_ip_btn.text = "IP: %s (копировать)" % ip_txt
			_copy_ip_btn.disabled = false
		else:
			_copy_ip_btn.text = _offline_host_reason
			_copy_ip_btn.disabled = true

	if _roster_label and is_instance_valid(_roster_label):
		var names: PackedStringArray = []
		for slot in range(1, 5):
			var p: PlayerEntity = players_by_slot.get(slot, null)
			if is_instance_valid(p):
				names.append(p.player_name)
		if names.size() > 1:
			_roster_label.text = "ОТРЯД (%d/4): %s" % [names.size(), ", ".join(names)]
			_roster_label.visible = true
		else:
			_roster_label.text = ""
			_roster_label.visible = false

	if _status_label and is_instance_valid(_status_label) and _status_label.text.is_empty():
		_status_label.visible = false
const DELTA_TABLE = preload("res://ui/delta9_table.gd")
var _delta_table:Control
var _delta_button:Button

var _duel_button:Button
var _party_buttons:Array[Button]=[]
var _oyster := preload("res://world/rooms/oyster_session.gd").new()
@onready var _join_game := _make_hud_button("ПРИНЯТЬ")
@onready var _decline_game := _make_hud_button("ОТКАЗАТЬСЯ")
func _open_delta_table(duel:=false)->void:
	var p:=_get_local_player()
	if not is_in_blue_oyster(p) or int(p.get_meta("lobby_bar_seat",-1))<0 or is_any_menu_open():return
	_oyster.send("duel" if duel else "cards")

func _show_oyster_game(data:Dictionary)->void:
	if is_instance_valid(_delta_table):_delta_table.queue_free()
	var scene:Script = preload("res://ui/oyster_duel.gd") if data.duel else DELTA_TABLE
	if data.game in ["foam","fate","toast"]:scene=preload("res://ui/oyster_party.gd")
	var panel = scene.new()
	_delta_table=panel
	panel.stage.skins=data.skins
	panel.seat=data.seat
	panel.skin=data.skins[0]
	if data.game in ["foam","fate","toast"]:
		panel.names=data.names
		panel.mode=data.game
		if data.game=="toast":panel.toast_drink_id=str(data.get("drink_id",""))
		panel.action.connect(func(index,color,version):_oyster.send("input",index,color,version))
	elif data.duel:
		panel.shared=true
		panel.tap.connect(func():_oyster.send("tap"))
	else:
		panel.names=data.names
		panel.state=data.state
		panel.action.connect(func(index,color,version):_oyster.send("play",index,color,version))
	panel.tree_exiting.connect(func():
		if _delta_table==panel and is_inside_tree() and not is_queued_for_deletion():
			_delta_table=null
			_oyster.send("leave")
	)
	_bar_interact_panel.get_parent().add_child(_delta_table)
	_bar_interact_panel.hide()
	if data.running:panel.start_round()
	else:_oyster.send("ready")
