class_name LobbyWorld
extends Node2D

## Playable Boxhead 2Play Lobby / Hub scene.
## Launches immediately on game start, auto-hosts LAN on DEFAULT_PORT,
## lets 1-4 players walk around & shoot on the range, and provides interactive
## floor pads + hybrid UI for mode/map/skin selection and Join IP.

const LOBBY_VIETNAM_ROOM_SCENE: PackedScene = preload("res://world/rooms/lobby_vietnam_room.tscn")
const PLAYER_SCENE: PackedScene = preload("res://entities/player.tscn")
const BARREL_SCENE: PackedScene = preload("res://objects/barrel.tscn")
const ZOMBIE_SCENE: PackedScene = preload("res://entities/zombie.tscn")
const BULLET_SCENE: PackedScene = preload("res://weapons/bullet.tscn")
const EXPLOSION_FX_SCENE: PackedScene = preload("res://effects/explosion_fx.tscn")
const BLOOD_SPLAT_SCENE: PackedScene = preload("res://effects/blood_splat.tscn")
const SETTINGS_SCENE: PackedScene = preload("res://screens/screen_settings.tscn")
const FONT_BOLD: FontFile = preload("res://assets/hud/calibri_bold.ttf")
const FONT_REGULAR: FontFile = preload("res://assets/hud/calibri.ttf")

const TEX_TERM_START: Texture2D = preload("res://assets/lobby/terminal_start.png")
const TEX_TERM_MODE: Texture2D = preload("res://assets/lobby/terminal_mode.png")
const TEX_TERM_MAP: Texture2D = preload("res://assets/lobby/terminal_map.png")
const TEX_TERM_SKIN: Texture2D = preload("res://assets/lobby/terminal_skin.png")
const TEX_RANGE_MAT: Texture2D = preload("res://assets/lobby/range_mat.png")
const TEX_MENU_FRAME: Texture2D = preload("res://assets/lobby/vietnam_menu_frame.png")

const ROOM_NAMES: Array[String] = [
	"BOXY", "BUTTONS", "MAZEY", "GLADIATOR", "STRIP", "TIGHT",
	"COLUMNS", "CASTLE", "BIG BOXY", "RECTY", "PATCHY", "FOREST BOX",
	"TIGHT 2", "MASSIVE", "THIN LINE", "4 CASTLES", "THE STRIPS", "BIG ONE"
]

const SKIN_OPTIONS: Array[Dictionary] = [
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
	{"id": "leon", "label": "LEON KENNEDY"}
]

const NET_WEAPON_IDS: Array[String] = [
	"pistol", "shotgun", "uzi", "grenade", "barrel",
	"mine", "rocket", "railgun"
]

const BARREL_POSITIONS: Array[Vector2] = [
	Vector2(520.0, 360.0),
	Vector2(580.0, 360.0)
]
const DUMMY_POSITION: Vector2 = Vector2(554.0, 425.0)
const ZONE_RADIUS: float = 52.0
const SNAPSHOT_INTERVAL: float = 1.0 / 25.0

@onready var camera: Camera2D = $Camera2D
@onready var entities: Node2D = $Entities
@onready var projectiles: Node2D = $Projectiles
@onready var collectables: Node2D = $Collectables

var current_room: RoomBase = null
var players: Array[PlayerEntity] = []
var players_by_slot: Dictionary = {}
var is_game_over: bool = false

var selected_mode: int = GameManager.GameMode.SINGLE
var selected_world_index: int = 0
var selected_difficulty: int = 0

var _bg_backdrop: CanvasLayer = null
var _ui_layer: CanvasLayer = null
var _zones_root: Node2D = null
var _zones: Array[Dictionary] = []
var _active_zone_id: String = ""
var _last_camera_target: Vector2 = Vector2(352.0, 272.0)

var _range_barrels: Array[Barrel] = [null, null]
var _range_barrel_respawn_pending: Array[bool] = [false, false]
var _range_dummy: ZombieEntity = null
var _range_dummy_respawn_pending: bool = false
var _puppet_barrels: Array[Barrel] = [null, null]
var _puppet_dummy: ZombieEntity = null

var _net_hooks_connected: bool = false
var _snapshot_accum: float = 0.0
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
var _skin_frame: TextureRect = null
var _skin_name_input: LineEdit = null
var _skin_buttons: Dictionary = {}
var _skin_preview_sprite: AnimatedSprite2D = null
var _skin_preview_name: Label = null
var _pending_skin_id: String = "gijoe"

var _pause_panel: PanelContainer = null
var _pause_frame: TextureRect = null
var _settings_overlay: Control = null


func _ready() -> void:
	_ensure_dark_backdrop()
	RenderingServer.set_default_clear_color(Color(0.149, 0.267, 0.125, 1.0))
	y_sort_enabled = true

	if has_node("/root/GameManager"):
		var gm = get_node("/root/GameManager")
		gm.delete_world()
		selected_mode = int(gm.game_mode)
		selected_world_index = clampi(int(gm.selected_world_index), 0, ROOM_NAMES.size() - 1)
		if gm.current_state != GameManager.State.MAIN:
			gm.change_state(GameManager.State.MAIN)

	if has_node("/root/SaveData"):
		selected_difficulty = clampi(int(get_node("/root/SaveData").difficulty), 0, 2)

	if has_node("/root/SoundManager"):
		var sm = get_node("/root/SoundManager")
		sm.stop_zombie_ambience()
		sm.stop_music()

	_load_lobby_room()
	_create_lobby_zones()
	_build_lobby_ui()
	_init_network_lobby()
	_sync_lobby_players()
	_setup_shooting_range()
	_update_zone_visuals()
	_update_prompt_banner()
	_update_hud_info()
	_update_camera(1.0, true)


func _exit_tree() -> void:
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

	# Flat painted shooting range mat under barrels & target dummy
	if TEX_RANGE_MAT:
		var mat_sprite := Sprite2D.new()
		mat_sprite.name = "ShootingRangeMat"
		mat_sprite.texture = TEX_RANGE_MAT
		mat_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		mat_sprite.scale = Vector2(0.25, 0.25)
		mat_sprite.position = Vector2(552.0, 392.0)
		_zones_root.add_child(mat_sprite)

	var specs: Array[Dictionary] = [
		{"id": "start", "pos": Vector2(352.0, 140.0), "tex": TEX_TERM_START, "label_y": -64.0},
		{"id": "mode", "pos": Vector2(150.0, 175.0), "tex": TEX_TERM_MODE, "label_y": -64.0},
		{"id": "map", "pos": Vector2(554.0, 175.0), "tex": TEX_TERM_MAP, "label_y": -54.0},
		{"id": "skin", "pos": Vector2(150.0, 390.0), "tex": TEX_TERM_SKIN, "label_y": -66.0}
	]

	var shadow_pts := PackedVector2Array([
		Vector2(-24.0, -4.0),
		Vector2(24.0, -4.0),
		Vector2(24.0, 10.0),
		Vector2(-24.0, 10.0)
	])

	for spec in specs:
		var z_node := Node2D.new()
		z_node.name = "Terminal_%s" % str(spec["id"]).capitalize()
		z_node.position = spec["pos"]
		if entities:
			entities.add_child(z_node)
		else:
			_zones_root.add_child(z_node)

		var shadow := Polygon2D.new()
		shadow.polygon = shadow_pts
		shadow.color = Color(0.0, 0.0, 0.0, 0.22)
		shadow.z_index = -1
		z_node.add_child(shadow)

		var tex: Texture2D = spec["tex"]
		var spr := Sprite2D.new()
		spr.texture = tex
		spr.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		spr.scale = Vector2(0.25, 0.25)
		if tex:
			spr.position = Vector2(0.0, -tex.get_size().y * spr.scale.y * 0.36)
		z_node.add_child(spr)

		var lbl := Label.new()
		lbl.position = Vector2(-64.0, float(spec["label_y"]))
		lbl.size = Vector2(128.0, 22.0)
		lbl.z_index = 15
		lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		lbl.add_theme_font_override("font", FONT_BOLD)
		lbl.add_theme_font_size_override("font_size", 13)
		lbl.add_theme_color_override("font_color", Color.WHITE)
		lbl.add_theme_color_override("font_outline_color", Color.BLACK)
		lbl.add_theme_constant_override("outline_size", 4)
		z_node.add_child(lbl)

		_zones.append({
			"id": spec["id"],
			"pos": spec["pos"],
			"node": z_node,
			"sprite": spr,
			"label": lbl
		})


func _get_zone_text(zone_id: String, is_active: bool = false) -> String:
	var is_client := _is_lan_client()
	var suffix := " [E]" if is_active else ""
	match zone_id:
		"start":
			return "HOST STARTS" if is_client else ("START" + suffix)
		"mode":
			var m_name := _get_mode_display_name(selected_mode)
			return m_name if is_client else (m_name + suffix)
		"map":
			var r_txt := "ROOM %d" % (selected_world_index + 1)
			return r_txt if is_client else (r_txt + suffix)
		"skin":
			return "SKIN" + suffix
	return ""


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
		var lbl: Label = z["label"]
		var spr: Sprite2D = z.get("sprite", null)
		var is_active := (zid == _active_zone_id)
		lbl.text = _get_zone_text(zid, is_active)
		lbl.add_theme_color_override("font_color", Color(1.0, 0.92, 0.35, 1.0) if is_active else Color.WHITE)
		if is_instance_valid(spr):
			spr.modulate = Color(1.18, 1.18, 1.18, 1.0) if is_active else Color.WHITE


func _update_active_zone() -> void:
	var local_p := _get_local_player()
	var prev_id := _active_zone_id
	_active_zone_id = ""
	if is_instance_valid(local_p) and _active_modal.is_empty():
		var best_dist_sq := ZONE_RADIUS * ZONE_RADIUS
		for z in _zones:
			var d_sq := local_p.global_position.distance_squared_to(z["pos"] as Vector2)
			if d_sq <= best_dist_sq:
				best_dist_sq = d_sq
				_active_zone_id = str(z["id"])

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
	var is_client := _is_lan_client()
	match _active_zone_id:
		"start":
			_prompt_label.text = "WAITING FOR HOST..." if is_client else "[E] START • %s" % ROOM_NAMES[selected_world_index]
		"mode":
			_prompt_label.text = "MODE: %s" % _get_mode_display_name(selected_mode) if is_client else "[E] MODE: %s" % _get_mode_display_name(selected_mode)
		"map":
			_prompt_label.text = "MAP: %d — %s" % [selected_world_index + 1, ROOM_NAMES[selected_world_index]] if is_client else "[E] MAP: %d — %s" % [selected_world_index + 1, ROOM_NAMES[selected_world_index]]
		"skin":
			_prompt_label.text = "[E] SKIN & NAME"


func _activate_zone(zone_id: String) -> void:
	match zone_id:
		"start":
			_trigger_start_match()
		"mode":
			_cycle_mode()
		"map":
			_cycle_map()
		"skin":
			_open_skin_modal()


func _cycle_mode() -> void:
	if _is_lan_client():
		return
	var peer_count := _get_connected_peer_count()
	if selected_mode == GameManager.GameMode.SINGLE:
		selected_mode = GameManager.GameMode.COOP
	elif selected_mode == GameManager.GameMode.COOP:
		selected_mode = GameManager.GameMode.DEATHMATCH
	else:
		selected_mode = GameManager.GameMode.COOP if peer_count > 0 else GameManager.GameMode.SINGLE

	if has_node("/root/GameManager"):
		get_node("/root/GameManager").set_game_mode(selected_mode as GameManager.GameMode)
	if _is_lan_host() and has_node("/root/NetworkManager"):
		get_node("/root/NetworkManager").sync_lobby_settings(selected_mode, selected_world_index, selected_difficulty)
	_play_click_sfx()
	_update_zone_visuals()
	_update_prompt_banner()
	_update_hud_info()


func _cycle_map() -> void:
	if _is_lan_client():
		return
	selected_world_index = (selected_world_index + 1) % ROOM_NAMES.size()
	if has_node("/root/GameManager"):
		get_node("/root/GameManager").selected_world_index = selected_world_index
	if _is_lan_host() and has_node("/root/NetworkManager"):
		get_node("/root/NetworkManager").sync_lobby_settings(selected_mode, selected_world_index, selected_difficulty)
	_play_click_sfx()
	_update_zone_visuals()
	_update_prompt_banner()
	_update_hud_info()


func _trigger_start_match() -> void:
	if _is_lan_client():
		return
	_play_click_sfx()

	var nm: Node = get_node("/root/NetworkManager") if has_node("/root/NetworkManager") else null
	if nm and nm.is_host() and nm.get_connected_peer_count() > 0:
		var lan_mode := selected_mode
		if lan_mode == GameManager.GameMode.SINGLE:
			lan_mode = GameManager.GameMode.COOP
		nm.start_lan_match(lan_mode, selected_world_index, selected_difficulty)
		return

	if nm:
		nm.disconnect_network()

	var room_num_str := "%04d" % (clampi(selected_world_index, 0, ROOM_NAMES.size() - 1) + 1)
	var room_res_path := "res://world/rooms/room_%s.tscn" % room_num_str
	var room_packed: PackedScene = load(room_res_path) as PackedScene if ResourceLoader.exists(room_res_path) else null
	if not room_packed:
		room_packed = load("res://world/rooms/room_0001.tscn") as PackedScene

	if has_node("/root/GameManager"):
		var gm = get_node("/root/GameManager")
		gm.set_game_mode(selected_mode as GameManager.GameMode)
		gm.selected_world_index = selected_world_index
		gm.player_count = 1 if selected_mode == GameManager.GameMode.SINGLE else 2
		gm.set_scores(0, 0)
		gm.total_kills = 0
		gm.current_wave = 1
		gm.change_state(GameManager.State.INIT_WORLD)

	var world_packed := load("res://world/world.tscn") as PackedScene
	if not world_packed:
		return
	var tree := get_tree()
	if not tree:
		return
	var prev_scene := tree.current_scene
	var world_inst := world_packed.instantiate() as WorldScene
	tree.root.add_child(world_inst)
	tree.current_scene = world_inst
	if prev_scene and is_instance_valid(prev_scene) and prev_scene != world_inst:
		prev_scene.queue_free()
	var p_cnt := 1 if selected_mode == GameManager.GameMode.SINGLE else 2
	world_inst.setup_world(room_packed, p_cnt)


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
	var barrel := BARREL_SCENE.instantiate() as Barrel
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
	_attach_dummy_label(dummy)
	dummy.died.connect(_on_range_dummy_died)
	_range_dummy = dummy


func _attach_dummy_label(dummy: Node2D) -> void:
	var lbl := Label.new()
	lbl.text = "TARGET"
	lbl.position = Vector2(-42.0, -76.0)
	lbl.size = Vector2(84.0, 18.0)
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.add_theme_font_override("font", FONT_BOLD)
	lbl.add_theme_font_size_override("font_size", 11)
	lbl.add_theme_color_override("font_color", Color(1.0, 0.85, 0.25, 1.0))
	lbl.add_theme_color_override("font_outline_color", Color.BLACK)
	lbl.add_theme_constant_override("outline_size", 3)
	dummy.add_child(lbl)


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
	for w in arsenal:
		w.max_ammo = WeaponBase.INFINITE_AMMO
		w.ammo = WeaponBase.INFINITE_AMMO
		p.equip_weapon(w)
	p.select_weapon_by_slot(1)


# ==============================================================================
# PLAYERS & NETWORKING
# ==============================================================================

func _init_network_lobby() -> void:
	if not has_node("/root/NetworkManager"):
		return
	var nm = get_node("/root/NetworkManager")
	_connect_network_hooks()

	if not nm.is_network_active():
		var err: int = nm.host_game(NetworkManager.DEFAULT_PORT)
		if err != OK:
			_offline_host_reason = "Offline (Port %d busy) — use JOIN IP" % NetworkManager.DEFAULT_PORT
		else:
			_offline_host_reason = ""
			nm.sync_lobby_settings(selected_mode, selected_world_index, selected_difficulty)
	else:
		_offline_host_reason = ""
		if nm.is_host():
			nm.sync_lobby_settings(selected_mode, selected_world_index, selected_difficulty)
		else:
			selected_mode = int(nm.synced_mode)
			selected_world_index = clampi(int(nm.synced_world_index), 0, ROOM_NAMES.size() - 1)
			selected_difficulty = clampi(int(nm.synced_difficulty), 0, 2)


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
			players_by_slot[slot] = p
			players.append(p)
			if not is_client:
				_equip_lobby_arsenal(p)

		p.player_name = str(info.get("name", "Player %d" % slot))
		p.skin_id = str(info.get("skin", ""))
		p.is_network_puppet = is_client
		p.is_remote_controlled = (is_host and slot >= 2) or (not is_client and not _active_modal.is_empty() and slot == _get_local_player_index())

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


func _on_lobby_player_weapon_changed(plr: PlayerEntity, wep: WeaponBase) -> void:
	if not is_instance_valid(plr) or not wep:
		return
	if plr == _get_local_player():
		_update_weapon_hint(wep.weapon_name)


func _on_lobby_roster_updated(_roster: Dictionary) -> void:
	_sync_lobby_players()


func _on_lobby_settings_updated(mode: int, world_idx: int, diff: int) -> void:
	selected_mode = mode
	selected_world_index = clampi(world_idx, 0, ROOM_NAMES.size() - 1)
	selected_difficulty = clampi(diff, 0, 2)
	_update_zone_visuals()
	_update_prompt_banner()
	_update_hud_info()


func _on_connected_to_server() -> void:
	_offline_host_reason = ""
	_clear_shooting_range()
	_close_modals()
	_sync_lobby_players()
	_update_zone_visuals()
	_update_prompt_banner()
	_update_hud_info()


func _on_connection_failed() -> void:
	var reason := "Connection failed."
	if has_node("/root/NetworkManager"):
		var nm = get_node("/root/NetworkManager")
		if not nm.disconnect_reason.is_empty():
			reason = nm.disconnect_reason
	if _join_status_label and is_instance_valid(_join_status_label):
		_join_status_label.text = reason
	_rehost_after_disconnect()


func _on_server_disconnected() -> void:
	var reason := "Host disconnected."
	if has_node("/root/NetworkManager"):
		var nm = get_node("/root/NetworkManager")
		if not nm.disconnect_reason.is_empty():
			reason = nm.disconnect_reason
	_rehost_after_disconnect()
	if _status_label and is_instance_valid(_status_label):
		_status_label.text = reason
		_status_label.visible = not reason.is_empty()


func _rehost_after_disconnect() -> void:
	if not is_inside_tree():
		return
	_clear_shooting_range()
	if has_node("/root/NetworkManager"):
		var nm = get_node("/root/NetworkManager")
		var err: int = nm.host_game(NetworkManager.DEFAULT_PORT)
		if err != OK:
			_offline_host_reason = "Offline (Port %d busy)" % NetworkManager.DEFAULT_PORT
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
	p.set_remote_input(
		input_data.get("move", Vector2.ZERO),
		input_data.get("aim", Vector2.ZERO),
		bool(input_data.get("fire", false))
	)
	if bool(input_data.get("interact", false)):
		_try_remote_skin_hint(p)


func _try_remote_skin_hint(_p: PlayerEntity) -> void:
	pass


func _on_client_weapon_action_received(peer_id: int, action_type: String, value: int) -> void:
	if not has_node("/root/NetworkManager"):
		return
	var slot: int = int(get_node("/root/NetworkManager").get_peer_slot(peer_id))
	var p: PlayerEntity = players_by_slot.get(slot, null)
	if not is_instance_valid(p):
		return
	match action_type:
		"next":
			p.next_weapon()
		"prev":
			p.prev_weapon()
		"slot":
			p.select_weapon_by_slot(value)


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
			"rng": node.max_range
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


func _physics_process(delta: float) -> void:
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
	if not has_node("/root/InputManager") or not has_node("/root/NetworkManager"):
		return
	var im = get_node("/root/InputManager")
	var nm = get_node("/root/NetworkManager")
	if not _active_modal.is_empty():
		nm.send_client_input({"move": Vector2.ZERO, "aim": Vector2.ZERO, "fire": false})
		return

	var move_v: Vector2 = im.get_p1_move_vector()
	var aim_v: Vector2 = move_v
	var local_p := _get_local_player()
	if is_instance_valid(local_p) and local_p.use_mouse_aim:
		aim_v = (get_global_mouse_position() - local_p.global_position).normalized()
	var fire_b: bool = im.is_p1_firing(true)

	nm.send_client_input({"move": move_v, "aim": aim_v, "fire": fire_b})
	if im.is_p1_next_weapon():
		nm.send_client_weapon_action("next", 0)
	elif im.is_p1_prev_weapon():
		nm.send_client_weapon_action("prev", 0)
	var shortcut := int(im.get_selected_weapon_shortcut())
	if shortcut != -1:
		nm.send_client_weapon_action("slot", shortcut)


func _broadcast_lobby_snapshot() -> void:
	if not has_node("/root/NetworkManager"):
		return
	var nm = get_node("/root/NetworkManager")
	if nm.get_connected_peer_count() == 0:
		return

	var p_arr: Array = []
	for slot in range(1, 5):
		var pl: PlayerEntity = players_by_slot.get(slot, null)
		if not is_instance_valid(pl):
			continue
		var wid := pl.active_weapon.weapon_id if pl.active_weapon else "pistol"
		p_arr.append({
			"slot": slot,
			"x": pl.global_position.x,
			"y": pl.global_position.y,
			"vx": pl.velocity.x,
			"vy": pl.velocity.y,
			"ang": pl.facing_direction.angle(),
			"wid": wid,
			"name": pl.player_name,
			"skin": pl.skin_id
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

	nm.send_world_snapshot({
		"type": "lobby_snap",
		"mode": selected_mode,
		"world_index": selected_world_index,
		"difficulty": selected_difficulty,
		"players": p_arr,
		"barrels": barrels_state,
		"dummy": dummy_state
	})


func _on_lobby_snapshot_received(raw_snap: Variant) -> void:
	if not (raw_snap is Dictionary):
		return
	var snap := raw_snap as Dictionary
	if str(snap.get("type", "")) != "lobby_snap":
		return

	var m_val := int(snap.get("mode", selected_mode))
	var w_val := clampi(int(snap.get("world_index", selected_world_index)), 0, ROOM_NAMES.size() - 1)
	if m_val != selected_mode or w_val != selected_world_index:
		selected_mode = m_val
		selected_world_index = w_val
		_update_zone_visuals()
		_update_hud_info()

	var local_slot := _get_local_player_index()
	for pd in snap.get("players", []):
		var slot := int(pd.get("slot", 0))
		var pl: PlayerEntity = players_by_slot.get(slot, null)
		if not is_instance_valid(pl):
			continue
		pl.apply_network_state(
			Vector2(float(pd["x"]), float(pd["y"])),
			Vector2(float(pd["vx"]), float(pd["vy"])),
			float(pd["ang"]),
			100.0,
			100.0,
			false,
			str(pd["wid"]),
			WeaponBase.INFINITE_AMMO,
			WeaponBase.INFINITE_AMMO
		)
		if slot == local_slot:
			_update_weapon_hint(str(pd["wid"]).capitalize())

	_apply_puppet_range(snap)


func _apply_puppet_range(snap: Dictionary) -> void:
	var barrels_state: Array = snap.get("barrels", [])
	for i in range(mini(barrels_state.size(), BARREL_POSITIONS.size())):
		var alive := bool(barrels_state[i])
		var pb := _puppet_barrels[i]
		if alive and not is_instance_valid(pb) and BARREL_SCENE:
			pb = BARREL_SCENE.instantiate() as Barrel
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
			_puppet_dummy.set_physics_process(false)
			entities.add_child(_puppet_dummy)
			if _puppet_dummy.collision_shape:
				_puppet_dummy.collision_shape.set_deferred("disabled", true)
			_attach_dummy_label(_puppet_dummy)
		elif d_alive and is_instance_valid(_puppet_dummy):
			_puppet_dummy.global_position = Vector2(float(dummy_dict.get("x", DUMMY_POSITION.x)), float(dummy_dict.get("y", DUMMY_POSITION.y)))
		elif not d_alive and is_instance_valid(_puppet_dummy):
			_puppet_dummy.queue_free()
			_puppet_dummy = null


func _on_lobby_event_received(event_name: String, payload: Dictionary) -> void:
	if not is_inside_tree():
		return
	match event_name:
		"bullet_fx":
			if BULLET_SCENE and projectiles:
				var b := BULLET_SCENE.instantiate() as BulletProjectile
				b.set_meta("is_visual_only", true)
				b.global_position = payload.get("pos", Vector2.ZERO)
				b.direction = payload.get("dir", Vector2.RIGHT)
				b.speed = float(payload.get("spd", 700.0))
				b.max_range = float(payload.get("rng", 256.0))
				b.collision_mask = 1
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
	if event is InputEventKey and event.pressed and not event.echo:
		var key_ev := event as InputEventKey
		if key_ev.keycode == KEY_ESCAPE or key_ev.physical_keycode == KEY_ESCAPE:
			if not _active_modal.is_empty():
				_close_modals()
			else:
				_open_pause_modal()
			if get_viewport():
				get_viewport().set_input_as_handled()
			return

		if _active_modal.is_empty() and (key_ev.keycode == KEY_E or key_ev.physical_keycode == KEY_E):
			if not _active_zone_id.is_empty():
				_activate_zone(_active_zone_id)
				if get_viewport():
					get_viewport().set_input_as_handled()
				return

	if _is_lan_client() and _active_modal.is_empty() and event is InputEventMouseButton and event.pressed:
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


func _make_hud_button(text_str: String, bg: Color = Color(0.95, 0.95, 0.95, 0.96), border: Color = Color.BLACK, font_col: Color = Color(0.10, 0.10, 0.12, 1.0)) -> Button:
	var btn := Button.new()
	btn.text = text_str
	btn.focus_mode = Control.FOCUS_NONE
	btn.add_theme_font_override("font", FONT_BOLD)
	btn.add_theme_font_size_override("font_size", 12)
	btn.add_theme_color_override("font_color", font_col)
	btn.add_theme_color_override("font_hover_color", Color.WHITE if bg.get_luminance() < 0.5 else Color(0.80, 0.10, 0.10, 1.0))
	btn.add_theme_stylebox_override("normal", _make_panel_style(bg, border, 4))
	btn.add_theme_stylebox_override("hover", _make_panel_style(bg.lightened(0.08) if bg.get_luminance() < 0.5 else Color.WHITE, Color.BLACK, 4))
	btn.add_theme_stylebox_override("pressed", _make_panel_style(bg.darkened(0.12), border, 4))
	return btn


func _style_outlined_label(lbl: Label, size_px: int, col: Color = Color.WHITE) -> void:
	lbl.add_theme_font_override("font", FONT_BOLD)
	lbl.add_theme_font_size_override("font_size", size_px)
	lbl.add_theme_color_override("font_color", col)
	lbl.add_theme_color_override("font_outline_color", Color.BLACK)
	lbl.add_theme_constant_override("outline_size", 4)


func _build_top_bar(root: Control) -> void:
	var left_vbox := VBoxContainer.new()
	left_vbox.position = Vector2(12.0, 8.0)
	left_vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	left_vbox.add_theme_constant_override("separation", 4)
	root.add_child(left_vbox)

	_copy_ip_btn = _make_hud_button("IP: 127.0.0.1 (COPY)", Color(0.14, 0.16, 0.13, 0.88), Color.BLACK, Color(1.0, 0.92, 0.40, 1.0))
	_copy_ip_btn.pressed.connect(_on_copy_ip_pressed)
	left_vbox.add_child(_copy_ip_btn)

	_roster_label = Label.new()
	_roster_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_roster_label.visible = false
	_style_outlined_label(_roster_label, 13, Color.WHITE)
	left_vbox.add_child(_roster_label)

	_status_label = Label.new()
	_status_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_status_label.visible = false
	_style_outlined_label(_status_label, 12, Color(1.0, 0.65, 0.55, 1.0))
	left_vbox.add_child(_status_label)

	var right_row := HBoxContainer.new()
	right_row.anchor_left = 1.0
	right_row.anchor_right = 1.0
	right_row.offset_left = -210.0
	right_row.offset_right = -10.0
	right_row.offset_top = 8.0
	right_row.offset_bottom = 38.0
	right_row.alignment = BoxContainer.ALIGNMENT_END
	right_row.add_theme_constant_override("separation", 6)
	root.add_child(right_row)

	var join_btn := _make_hud_button("JOIN", Color(0.80, 0.10, 0.10, 1.0), Color.BLACK, Color.WHITE)
	join_btn.pressed.connect(_open_join_modal)
	right_row.add_child(join_btn)

	var menu_btn := _make_hud_button("MENU [ESC]", Color(0.18, 0.20, 0.17, 0.92), Color.BLACK, Color.WHITE)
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
		_weapon_hint_label.text = w_name.to_upper()


func _build_modals(root: Control) -> void:
	_modal_backdrop = ColorRect.new()
	_modal_backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	_modal_backdrop.color = Color(0.05, 0.09, 0.04, 0.68)
	_modal_backdrop.visible = false
	root.add_child(_modal_backdrop)

	_build_join_modal(root)
	_build_skin_modal(root)
	_build_pause_modal(root)


func _make_centered_card(root: Control, w: float, h: float) -> PanelContainer:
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
	card.add_theme_stylebox_override("panel", _make_panel_style(Color(0.95, 0.95, 0.95, 0.98), Color(0.82, 0.14, 0.14, 1.0), 10))
	root.add_child(card)
	return card


func _build_join_modal(root: Control) -> void:
	_join_panel = _make_centered_card(root, 380.0, 230.0)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 10)
	_join_panel.add_child(vb)

	var title := Label.new()
	title.text = "JOIN HOST BY IP"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_override("font", FONT_BOLD)
	title.add_theme_font_size_override("font_size", 20)
	title.add_theme_color_override("font_color", Color(0.82, 0.14, 0.14, 1.0))
	vb.add_child(title)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	vb.add_child(row)

	_join_ip_input = LineEdit.new()
	_join_ip_input.text = "127.0.0.1"
	_join_ip_input.placeholder_text = "Host IP (Radmin / Hamachi / LAN)"
	_join_ip_input.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(_join_ip_input)

	_join_port_input = LineEdit.new()
	_join_port_input.text = str(NetworkManager.DEFAULT_PORT)
	_join_port_input.custom_minimum_size = Vector2(72.0, 0.0)
	row.add_child(_join_port_input)

	_join_status_label = Label.new()
	_join_status_label.text = "Enter host IP address to walk into their lobby."
	_join_status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_join_status_label.autowrap_mode = TextServer.AUTOWRAP_WORD
	_join_status_label.add_theme_font_override("font", FONT_REGULAR)
	_join_status_label.add_theme_font_size_override("font_size", 12)
	_join_status_label.add_theme_color_override("font_color", Color(0.22, 0.22, 0.25, 1.0))
	vb.add_child(_join_status_label)

	var btns := HBoxContainer.new()
	btns.alignment = BoxContainer.ALIGNMENT_CENTER
	btns.add_theme_constant_override("separation", 8)
	vb.add_child(btns)

	var conn_btn := _make_hud_button("CONNECT", Color(0.12, 0.56, 0.20, 1.0), Color(0.08, 0.38, 0.12, 1.0), Color.WHITE)
	conn_btn.pressed.connect(_on_connect_ip_pressed)
	btns.add_child(conn_btn)

	var own_btn := _make_hud_button("OWN LOBBY", Color(0.76, 0.42, 0.08, 1.0), Color(0.55, 0.28, 0.04, 1.0), Color.WHITE)
	own_btn.pressed.connect(_on_back_to_own_lobby_pressed)
	btns.add_child(own_btn)

	var close_btn := _make_hud_button("CLOSE")
	close_btn.pressed.connect(_close_modals)
	btns.add_child(close_btn)


func _build_skin_modal(root: Control) -> void:
	_skin_panel = _make_centered_card(root, 560.0, 380.0)
	var skin_card_style := _make_panel_style(Color(0.18, 0.23, 0.14, 0.98), Color(0.07, 0.09, 0.06, 1.0), 4)
	skin_card_style.set_border_width_all(3)
	skin_card_style.content_margin_left = 18
	skin_card_style.content_margin_right = 18
	skin_card_style.content_margin_top = 14
	skin_card_style.content_margin_bottom = 14
	_skin_panel.add_theme_stylebox_override("panel", skin_card_style)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 8)
	_skin_panel.add_child(vb)

	var title := Label.new()
	title.text = "OPERATIVE & NICKNAME"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_style_outlined_label(title, 22, Color(0.95, 0.84, 0.36, 1.0))
	vb.add_child(title)

	var divider := ColorRect.new()
	divider.custom_minimum_size = Vector2(0.0, 2.0)
	divider.color = Color(0.62, 0.53, 0.33, 0.85)
	vb.add_child(divider)

	var dark_border := Color(0.07, 0.09, 0.06, 1.0)
	var name_row := HBoxContainer.new()
	name_row.add_theme_constant_override("separation", 8)
	vb.add_child(name_row)

	var name_lbl := Label.new()
	name_lbl.text = "CALLSIGN:"
	_style_outlined_label(name_lbl, 14, Color(0.95, 0.91, 0.78, 1.0))
	name_row.add_child(name_lbl)

	_skin_name_input = LineEdit.new()
	_skin_name_input.max_length = PlayerEntity.MAX_NAME_LENGTH
	_skin_name_input.placeholder_text = "Your Nickname"
	_skin_name_input.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_skin_name_input.add_theme_font_override("font", FONT_BOLD)
	_skin_name_input.add_theme_font_size_override("font_size", 14)
	_skin_name_input.add_theme_color_override("font_color", Color(0.96, 0.93, 0.82, 1.0))
	_skin_name_input.add_theme_stylebox_override("normal", _make_panel_style(Color(0.11, 0.14, 0.09, 0.98), Color(0.62, 0.53, 0.33, 0.85), 4))
	name_row.add_child(_skin_name_input)

	var split := HBoxContainer.new()
	split.size_flags_vertical = Control.SIZE_EXPAND_FILL
	split.add_theme_constant_override("separation", 12)
	vb.add_child(split)

	# Left column: scrollable skin list
	var list_panel := PanelContainer.new()
	list_panel.custom_minimum_size = Vector2(225.0, 200.0)
	list_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	list_panel.add_theme_stylebox_override("panel", _make_panel_style(Color(0.12, 0.16, 0.10, 0.95), dark_border, 4))
	split.add_child(list_panel)

	var scroll := ScrollContainer.new()
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	list_panel.add_child(scroll)

	var list_vb := VBoxContainer.new()
	list_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list_vb.add_theme_constant_override("separation", 5)
	scroll.add_child(list_vb)

	for s_opt in SKIN_OPTIONS:
		var sid: String = str(s_opt["id"])
		var btn := _make_hud_button(str(s_opt["label"]))
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		btn.custom_minimum_size = Vector2(0.0, 30.0)
		btn.pressed.connect(_on_select_skin_pressed.bind(sid))
		list_vb.add_child(btn)
		_skin_buttons[sid] = btn

	# Right column: live Boxhead skin preview
	var preview_panel := PanelContainer.new()
	preview_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	preview_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	preview_panel.add_theme_stylebox_override("panel", _make_panel_style(Color(0.11, 0.15, 0.09, 0.96), Color(0.62, 0.53, 0.33, 0.85), 4))
	split.add_child(preview_panel)

	var preview_vb := VBoxContainer.new()
	preview_vb.alignment = BoxContainer.ALIGNMENT_CENTER
	preview_vb.add_theme_constant_override("separation", 6)
	preview_panel.add_child(preview_vb)

	var stage := Control.new()
	stage.custom_minimum_size = Vector2(180.0, 145.0)
	stage.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	preview_vb.add_child(stage)

	_skin_preview_sprite = AnimatedSprite2D.new()
	_skin_preview_sprite.position = Vector2(90.0, 80.0)
	_skin_preview_sprite.scale = Vector2(0.85, 0.85)
	_skin_preview_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	stage.add_child(_skin_preview_sprite)

	_skin_preview_name = Label.new()
	_skin_preview_name.text = "HELLDIVER"
	_skin_preview_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_style_outlined_label(_skin_preview_name, 18, Color(0.95, 0.84, 0.36, 1.0))
	preview_vb.add_child(_skin_preview_name)

	var preview_sub := Label.new()
	preview_sub.text = "READY FOR DEPLOYMENT"
	preview_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_style_outlined_label(preview_sub, 11, Color(0.82, 0.78, 0.62, 1.0))
	preview_vb.add_child(preview_sub)

	var btns := HBoxContainer.new()
	btns.alignment = BoxContainer.ALIGNMENT_CENTER
	btns.add_theme_constant_override("separation", 12)
	vb.add_child(btns)

	var apply_btn := _make_hud_button("APPLY", Color(0.28, 0.46, 0.20, 1.0), dark_border, Color.WHITE)
	apply_btn.pressed.connect(_on_apply_skin_pressed)
	btns.add_child(apply_btn)

	var close_btn := _make_hud_button("CLOSE", Color(0.68, 0.16, 0.14, 1.0), dark_border, Color.WHITE)
	close_btn.pressed.connect(_close_modals)
	btns.add_child(close_btn)

	if TEX_MENU_FRAME:
		var outset := 16.0
		_skin_frame = TextureRect.new()
		_skin_frame.name = "VietnamSkinFrame"
		_skin_frame.texture = TEX_MENU_FRAME
		_skin_frame.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		_skin_frame.stretch_mode = TextureRect.STRETCH_SCALE
		_skin_frame.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		_skin_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_skin_frame.z_index = 2
		_skin_frame.anchor_left = 0.5
		_skin_frame.anchor_right = 0.5
		_skin_frame.anchor_top = 0.5
		_skin_frame.anchor_bottom = 0.5
		_skin_frame.offset_left = _skin_panel.offset_left - outset
		_skin_frame.offset_right = _skin_panel.offset_right + outset
		_skin_frame.offset_top = _skin_panel.offset_top - outset
		_skin_frame.offset_bottom = _skin_panel.offset_bottom + outset
		_skin_frame.visible = false
		root.add_child(_skin_frame)


func _build_pause_modal(root: Control) -> void:
	_pause_panel = _make_centered_card(root, 320.0, 270.0)
	var pause_style := _make_panel_style(Color(0.18, 0.23, 0.14, 0.98), Color(0.07, 0.09, 0.06, 1.0), 4)
	pause_style.set_border_width_all(3)
	pause_style.content_margin_left = 16
	pause_style.content_margin_right = 16
	pause_style.content_margin_top = 14
	pause_style.content_margin_bottom = 14
	_pause_panel.add_theme_stylebox_override("panel", pause_style)

	var vb := VBoxContainer.new()
	vb.alignment = BoxContainer.ALIGNMENT_CENTER
	vb.add_theme_constant_override("separation", 10)
	_pause_panel.add_child(vb)

	var title := Label.new()
	title.text = "FIREBASE MENU"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_style_outlined_label(title, 22, Color(0.95, 0.84, 0.36, 1.0))
	vb.add_child(title)

	var divider := ColorRect.new()
	divider.custom_minimum_size = Vector2(0.0, 2.0)
	divider.color = Color(0.62, 0.53, 0.33, 0.85)
	vb.add_child(divider)

	var dark_border := Color(0.07, 0.09, 0.06, 1.0)
	var khaki_bg := Color(0.82, 0.72, 0.50, 1.0)
	var khaki_text := Color(0.10, 0.12, 0.08, 1.0)

	var res_btn := _make_hud_button("RESUME", Color(0.28, 0.46, 0.20, 1.0), dark_border, Color.WHITE)
	res_btn.pressed.connect(_close_modals)
	vb.add_child(res_btn)

	var set_btn := _make_hud_button("SETTINGS (FPS / AUDIO)", khaki_bg, dark_border, khaki_text)
	set_btn.pressed.connect(_open_settings_overlay)
	vb.add_child(set_btn)

	var upd_btn := _make_hud_button("CHECK UPDATES", khaki_bg, dark_border, khaki_text)
	upd_btn.pressed.connect(_on_check_updates_pressed)
	vb.add_child(upd_btn)

	var quit_btn := _make_hud_button("QUIT GAME", Color(0.68, 0.16, 0.14, 1.0), dark_border, Color.WHITE)
	quit_btn.pressed.connect(_on_quit_pressed)
	vb.add_child(quit_btn)

	if TEX_MENU_FRAME:
		var outset := 14.0
		_pause_frame = TextureRect.new()
		_pause_frame.name = "VietnamPauseFrame"
		_pause_frame.texture = TEX_MENU_FRAME
		_pause_frame.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		_pause_frame.stretch_mode = TextureRect.STRETCH_SCALE
		_pause_frame.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		_pause_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_pause_frame.z_index = 2
		_pause_frame.anchor_left = 0.5
		_pause_frame.anchor_right = 0.5
		_pause_frame.anchor_top = 0.5
		_pause_frame.anchor_bottom = 0.5
		_pause_frame.offset_left = _pause_panel.offset_left - outset
		_pause_frame.offset_right = _pause_panel.offset_right + outset
		_pause_frame.offset_top = _pause_panel.offset_top - outset
		_pause_frame.offset_bottom = _pause_panel.offset_bottom + outset
		_pause_frame.visible = false
		root.add_child(_pause_frame)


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
	_refresh_skin_buttons()
	if _modal_backdrop:
		_modal_backdrop.visible = true
	if _skin_panel:
		_skin_panel.visible = true
	if _skin_frame:
		_skin_frame.visible = true
	if _skin_name_input:
		_skin_name_input.grab_focus()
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
	var dark_border := Color(0.07, 0.09, 0.06, 1.0)
	for sid in _skin_buttons.keys():
		var btn: Button = _skin_buttons[sid]
		if not is_instance_valid(btn):
			continue
		var selected := (str(sid) == _pending_skin_id)
		var bg := Color(0.28, 0.46, 0.20, 1.0) if selected else Color(0.82, 0.72, 0.50, 1.0)
		var bdr := Color(0.95, 0.84, 0.36, 1.0) if selected else dark_border
		btn.add_theme_stylebox_override("normal", _make_panel_style(bg, bdr, 4))
		btn.add_theme_stylebox_override("hover", _make_panel_style(bg.lightened(0.08), bdr, 4))
		btn.add_theme_stylebox_override("pressed", _make_panel_style(bg.darkened(0.1), bdr, 4))
		btn.add_theme_color_override("font_color", Color(0.98, 0.90, 0.42, 1.0) if selected else Color(0.10, 0.12, 0.08, 1.0))

	if _skin_preview_sprite:
		var frames_path := "res://assets/characters/%s_frames.tres" % _pending_skin_id
		if ResourceLoader.exists(frames_path):
			_skin_preview_sprite.sprite_frames = load(frames_path)
			var anim := "handgun_walk_1"
			if not _skin_preview_sprite.sprite_frames.has_animation(anim):
				anim = "handgun_stand_1"
			if _skin_preview_sprite.sprite_frames.has_animation(anim):
				_skin_preview_sprite.play(anim)

	if _skin_preview_name:
		for s_opt in SKIN_OPTIONS:
			if str(s_opt["id"]) == _pending_skin_id:
				_skin_preview_name.text = str(s_opt["label"])
				break


func _on_select_skin_pressed(sid: String) -> void:
	_play_click_sfx()
	_pending_skin_id = sid
	_refresh_skin_buttons()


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
	var port := int(_join_port_input.text) if (_join_port_input and _join_port_input.text.is_valid_int()) else NetworkManager.DEFAULT_PORT
	if ip.is_empty():
		if _join_status_label:
			_join_status_label.text = "Please enter host IP."
		return
	if _join_status_label:
		_join_status_label.text = "Connecting to %s:%d..." % [ip, port]
	var err: int = get_node("/root/NetworkManager").join_game(ip, port)
	if err != OK and _join_status_label:
		_join_status_label.text = "Could not start connection (error %d)." % err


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
		_copy_ip_btn.text = "COPIED!"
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
			_copy_ip_btn.text = "CLIENT — Host Lobby"
			_copy_ip_btn.disabled = true
		elif _offline_host_reason.is_empty():
			var ip_txt := str(_detected_ips[0]["ip"]) if not _detected_ips.is_empty() else "127.0.0.1"
			_copy_ip_btn.text = "IP: %s (COPY)" % ip_txt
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
			_roster_label.text = "SQUAD (%d/4): %s" % [names.size(), ", ".join(names)]
			_roster_label.visible = true
		else:
			_roster_label.text = ""
			_roster_label.visible = false

	if _status_label and is_instance_valid(_status_label) and _status_label.text.is_empty():
		_status_label.visible = false
