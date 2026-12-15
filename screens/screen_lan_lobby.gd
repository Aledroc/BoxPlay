class_name ScreenLanLobby
extends Control

const ROOM_NAMES: Array[String] = [
	"BOXY", "BUTTONS", "MAZEY", "GLADIATOR", "STRIP", "TIGHT",
	"COLUMNS", "CASTLE", "BIG BOXY", "RECTY", "PATCHY", "FOREST BOX",
	"TIGHT 2", "MASSIVE", "THIN LINE", "4 CASTLES", "THE STRIPS", "BIG ONE"
]

const DIFFICULTY_NAMES: Array[String] = [
	"Beginner",
	"Intermediate",
	"Hard"
]

const SKIN_OPTIONS: Array[Dictionary] = [
	{"id": "gijoe", "label": "HELLDIVER", "short": "HELLDIVER", "card": "res://assets/screens/char_card_2.png"},
	{"id": "bond", "label": "JOHN WICK", "short": "WICK", "card": "res://assets/screens/char_card_0.png"},
	{"id": "swat", "label": "DOOMSLAYER", "short": "DOOM", "card": "res://assets/screens/char_card_1.png"},
	{"id": "bambo", "label": "T-800", "short": "T-800", "card": "res://assets/screens/char_card_3.png"},
	{"id": "chief", "label": "MASTER CHIEF", "short": "CHIEF", "card": "res://assets/screens/char_card_1.png"},
	{"id": "gordon", "label": "GORDON FREEMAN", "short": "FREEMAN", "card": "res://assets/screens/char_card_2.png"},
	{"id": "mando", "label": "MANDALORIAN", "short": "MANDO", "card": "res://assets/screens/char_card_1.png"},
	{"id": "deadpool", "label": "DEADPOOL", "short": "DEADPOOL", "card": "res://assets/screens/char_card_3.png"},
	{"id": "rambo", "label": "RAMBO", "short": "RAMBO", "card": "res://assets/screens/char_card_3.png"},
	{"id": "robocop", "label": "ROBOCOP", "short": "ROBOCOP", "card": "res://assets/screens/char_card_1.png"},
	{"id": "kratos", "label": "KRATOS", "short": "KRATOS", "card": "res://assets/screens/char_card_2.png"},
	{"id": "leon", "label": "LEON KENNEDY", "short": "LEON", "card": "res://assets/screens/char_card_0.png"}
]

const SLOT_COLORS: Dictionary = {
	1: Color(0.78, 0.12, 0.12, 1.0),
	2: Color(0.12, 0.40, 0.85, 1.0),
	3: Color(0.10, 0.55, 0.20, 1.0),
	4: Color(0.85, 0.45, 0.05, 1.0)
}

const COL_IDLE := Color(0.267, 0.267, 0.267, 1.0)
const COL_MUTED := Color(0.55, 0.55, 0.58, 1.0)
const COL_SUCCESS := Color(0.10, 0.48, 0.16, 1.0)
const COL_WAIT := Color(0.70, 0.42, 0.0, 1.0)
const COL_ERROR := Color(0.78, 0.12, 0.12, 1.0)

@onready var back_button: Button = $BackButton
@onready var host_tab_btn: Button = $TabRow/HostTabBtn
@onready var join_tab_btn: Button = $TabRow/JoinTabBtn

@onready var name_input: LineEdit = $MainCard/Margin/CardVBox/ProfileRow/NameInput
@onready var skin_preview: TextureRect = $MainCard/Margin/CardVBox/ProfileRow/SkinPreviewFrame/SkinPreview
@onready var skin_select: OptionButton = $MainCard/Margin/CardVBox/ProfileRow/SkinSelect

@onready var host_content: VBoxContainer = $MainCard/Margin/CardVBox/HostContent
@onready var ip_select: OptionButton = $MainCard/Margin/CardVBox/HostContent/IpRow/IpSelect
@onready var copy_ip_btn: Button = $MainCard/Margin/CardVBox/HostContent/IpRow/CopyIpBtn
@onready var refresh_ip_btn: Button = $MainCard/Margin/CardVBox/HostContent/IpRow/RefreshIpBtn
@onready var mode_select: OptionButton = $MainCard/Margin/CardVBox/HostContent/ModePortRow/ModeSelect
@onready var host_port_input: LineEdit = $MainCard/Margin/CardVBox/HostContent/ModePortRow/HostPortInput
@onready var map_select: OptionButton = $MainCard/Margin/CardVBox/HostContent/MapRow/MapSelect
@onready var diff_select: OptionButton = $MainCard/Margin/CardVBox/HostContent/DiffRow/DiffSelect
@onready var host_server_btn: Button = $MainCard/Margin/CardVBox/HostContent/HostButtonsRow/HostServerBtn
@onready var start_match_btn: Button = $MainCard/Margin/CardVBox/HostContent/HostButtonsRow/StartMatchBtn
@onready var host_status_label: Label = $MainCard/Margin/CardVBox/HostContent/HostStatusLabel

@onready var join_content: VBoxContainer = $MainCard/Margin/CardVBox/JoinContent
@onready var join_ip_input: LineEdit = $MainCard/Margin/CardVBox/JoinContent/JoinAddrRow/JoinIpInput
@onready var join_port_input: LineEdit = $MainCard/Margin/CardVBox/JoinContent/JoinAddrRow/JoinPortInput
@onready var connect_btn: Button = $MainCard/Margin/CardVBox/JoinContent/ConnectBtn
@onready var join_status_label: Label = $MainCard/Margin/CardVBox/JoinContent/JoinInfoBox/VBox/JoinStatusLabel
@onready var synced_settings_label: Label = $MainCard/Margin/CardVBox/JoinContent/JoinInfoBox/VBox/SyncedSettingsLabel

@onready var roster_title: Label = $MainCard/Margin/CardVBox/RosterBox/RosterVBox/RosterTitle
@onready var slot1_label: Label = $MainCard/Margin/CardVBox/RosterBox/RosterVBox/RosterGrid/Slot1Label
@onready var slot2_label: Label = $MainCard/Margin/CardVBox/RosterBox/RosterVBox/RosterGrid/Slot2Label
@onready var slot3_label: Label = $MainCard/Margin/CardVBox/RosterBox/RosterVBox/RosterGrid/Slot3Label
@onready var slot4_label: Label = $MainCard/Margin/CardVBox/RosterBox/RosterVBox/RosterGrid/Slot4Label

var _detected_ips: Array[Dictionary] = []
var _selected_ip: String = ""
var _is_host_tab: bool = true
var _updating_profile_ui: bool = false

var _tab_style_active: StyleBoxFlat
var _tab_style_active_hover: StyleBoxFlat
var _tab_style_inactive: StyleBoxFlat
var _tab_style_inactive_hover: StyleBoxFlat


func _ready() -> void:
	_build_tab_styles()
	_populate_selectors()
	_load_profile_into_ui()
	_refresh_ip_addresses()
	_connect_ui_signals()
	_connect_network_signals()
	_set_active_tab(true)
	_sync_ui_from_network_state()


func _build_tab_styles() -> void:
	_tab_style_active = StyleBoxFlat.new()
	_tab_style_active.bg_color = Color(0.82, 0.14, 0.14, 1.0)
	_tab_style_active.set_corner_radius_all(10)

	_tab_style_active_hover = StyleBoxFlat.new()
	_tab_style_active_hover.bg_color = Color(0.92, 0.20, 0.20, 1.0)
	_tab_style_active_hover.set_corner_radius_all(10)

	_tab_style_inactive = StyleBoxFlat.new()
	_tab_style_inactive.bg_color = Color(0.88, 0.88, 0.88, 0.95)
	_tab_style_inactive.set_border_width_all(1)
	_tab_style_inactive.border_color = Color(0.76, 0.76, 0.76, 1.0)
	_tab_style_inactive.set_corner_radius_all(10)

	_tab_style_inactive_hover = StyleBoxFlat.new()
	_tab_style_inactive_hover.bg_color = Color(0.94, 0.82, 0.82, 1.0)
	_tab_style_inactive_hover.set_border_width_all(1)
	_tab_style_inactive_hover.border_color = Color(0.82, 0.14, 0.14, 0.7)
	_tab_style_inactive_hover.set_corner_radius_all(10)


func _set_active_tab(is_host_tab: bool) -> void:
	_is_host_tab = is_host_tab
	if host_content:
		host_content.visible = is_host_tab
	if join_content:
		join_content.visible = not is_host_tab

	if host_tab_btn:
		host_tab_btn.add_theme_stylebox_override("normal", _tab_style_active if is_host_tab else _tab_style_inactive)
		host_tab_btn.add_theme_stylebox_override("hover", _tab_style_active_hover if is_host_tab else _tab_style_inactive_hover)
		host_tab_btn.add_theme_color_override("font_color", Color.WHITE if is_host_tab else COL_IDLE)
		host_tab_btn.add_theme_color_override("font_hover_color", Color.WHITE if is_host_tab else Color(0.82, 0.14, 0.14, 1.0))

	if join_tab_btn:
		join_tab_btn.add_theme_stylebox_override("normal", _tab_style_inactive if is_host_tab else _tab_style_active)
		join_tab_btn.add_theme_stylebox_override("hover", _tab_style_inactive_hover if is_host_tab else _tab_style_active_hover)
		join_tab_btn.add_theme_color_override("font_color", COL_IDLE if is_host_tab else Color.WHITE)
		join_tab_btn.add_theme_color_override("font_hover_color", Color(0.82, 0.14, 0.14, 1.0) if is_host_tab else Color.WHITE)


func _set_tabs_locked(host_locked: bool, join_locked: bool) -> void:
	if host_tab_btn:
		host_tab_btn.disabled = host_locked
	if join_tab_btn:
		join_tab_btn.disabled = join_locked


func _populate_selectors() -> void:
	if skin_select:
		skin_select.clear()
		for i in range(SKIN_OPTIONS.size()):
			skin_select.add_item(str(SKIN_OPTIONS[i]["label"]), i)
		skin_select.select(0)

	if mode_select:
		mode_select.clear()
		mode_select.add_item("Cooperative", GameManager.GameMode.COOP)
		mode_select.add_item("DeathMatch", GameManager.GameMode.DEATHMATCH)
		mode_select.select(0)

	if map_select:
		map_select.clear()
		for i in range(ROOM_NAMES.size()):
			map_select.add_item("Map %d - %s" % [i + 1, ROOM_NAMES[i]], i)
		map_select.select(0)

	if diff_select:
		diff_select.clear()
		for i in range(DIFFICULTY_NAMES.size()):
			diff_select.add_item(DIFFICULTY_NAMES[i], i)
		var default_diff := 0
		if has_node("/root/SaveData"):
			default_diff = clampi(int(get_node("/root/SaveData").difficulty), 0, DIFFICULTY_NAMES.size() - 1)
		diff_select.select(default_diff)


func _load_profile_into_ui() -> void:
	_updating_profile_ui = true
	var p_name := "Player"
	var p_skin := "gijoe"
	if has_node("/root/NetworkManager"):
		var prof: Dictionary = get_node("/root/NetworkManager").load_local_profile()
		p_name = str(prof.get("name", "Player"))
		p_skin = str(prof.get("skin", "gijoe"))

	if name_input:
		name_input.max_length = 16
		name_input.text = p_name
	_select_skin_by_id(p_skin)
	_updating_profile_ui = false


func _select_skin_by_id(skin_id: String) -> void:
	var idx := 0
	for i in range(SKIN_OPTIONS.size()):
		if str(SKIN_OPTIONS[i]["id"]) == skin_id:
			idx = i
			break
	if skin_select:
		skin_select.select(idx)
	_update_skin_preview(idx)


func _update_skin_preview(idx: int) -> void:
	if not skin_preview or idx < 0 or idx >= SKIN_OPTIONS.size():
		return
	var tex_path := str(SKIN_OPTIONS[idx]["card"])
	if ResourceLoader.exists(tex_path):
		skin_preview.texture = load(tex_path) as Texture2D


func _get_selected_skin_id() -> String:
	if skin_select and skin_select.selected >= 0 and skin_select.selected < SKIN_OPTIONS.size():
		return str(SKIN_OPTIONS[skin_select.selected]["id"])
	return "gijoe"


func _get_entered_player_name() -> String:
	var raw := name_input.text if name_input else "Player"
	if has_node("/root/NetworkManager"):
		return get_node("/root/NetworkManager").sanitize_player_name(raw)
	var clean := raw.strip_edges().substr(0, 16)
	return "Player" if clean.is_empty() else clean


func _commit_local_profile() -> void:
	if _updating_profile_ui:
		return
	var clean_name := _get_entered_player_name()
	var skin_id := _get_selected_skin_id()
	if has_node("/root/NetworkManager"):
		get_node("/root/NetworkManager").save_local_profile(clean_name, skin_id)
	_refresh_roster_display()


func _connect_ui_signals() -> void:
	if name_input:
		name_input.text_changed.connect(func(_new_text: String):
			_commit_local_profile()
		)
		name_input.text_submitted.connect(func(_new_text: String):
			_commit_local_profile()
		)
	if skin_select:
		skin_select.item_selected.connect(func(idx: int):
			_play_click()
			_update_skin_preview(idx)
			_commit_local_profile()
		)
	if host_tab_btn:
		host_tab_btn.pressed.connect(func():
			if not _is_host_tab:
				_play_click()
				_set_active_tab(true)
		)
	if join_tab_btn:
		join_tab_btn.pressed.connect(func():
			if _is_host_tab:
				_play_click()
				_set_active_tab(false)
		)
	if refresh_ip_btn:
		refresh_ip_btn.pressed.connect(func():
			_play_click()
			_refresh_ip_addresses()
		)
	if ip_select:
		ip_select.item_selected.connect(_on_ip_item_selected)
	if copy_ip_btn:
		copy_ip_btn.pressed.connect(_on_copy_ip_pressed)
	if host_server_btn:
		host_server_btn.pressed.connect(_on_host_server_pressed)
	if start_match_btn:
		start_match_btn.pressed.connect(_on_start_match_pressed)
	if mode_select:
		mode_select.item_selected.connect(func(_idx: int):
			_play_click()
			_push_host_lobby_settings()
		)
	if map_select:
		map_select.item_selected.connect(func(_idx: int):
			_play_click()
			_push_host_lobby_settings()
		)
	if diff_select:
		diff_select.item_selected.connect(func(_idx: int):
			_play_click()
			_push_host_lobby_settings()
		)
	if connect_btn:
		connect_btn.pressed.connect(_on_connect_pressed)
	if back_button:
		back_button.pressed.connect(_on_back_pressed)


func _connect_network_signals() -> void:
	if not has_node("/root/NetworkManager"):
		return
	var nm = get_node("/root/NetworkManager")
	if not nm.peer_connected.is_connected(_on_peer_connected):
		nm.peer_connected.connect(_on_peer_connected)
	if not nm.peer_disconnected.is_connected(_on_peer_disconnected):
		nm.peer_disconnected.connect(_on_peer_disconnected)
	if not nm.connected_to_server.is_connected(_on_connected_to_server):
		nm.connected_to_server.connect(_on_connected_to_server)
	if not nm.connection_failed.is_connected(_on_connection_failed):
		nm.connection_failed.connect(_on_connection_failed)
	if not nm.server_disconnected.is_connected(_on_server_disconnected):
		nm.server_disconnected.connect(_on_server_disconnected)
	if not nm.lobby_settings_updated.is_connected(_on_lobby_settings_updated):
		nm.lobby_settings_updated.connect(_on_lobby_settings_updated)
	if not nm.lobby_roster_updated.is_connected(_on_lobby_roster_updated):
		nm.lobby_roster_updated.connect(_on_lobby_roster_updated)


func _sync_ui_from_network_state() -> void:
	if not has_node("/root/NetworkManager"):
		return
	var nm = get_node("/root/NetworkManager")

	if nm.is_host():
		_set_active_tab(true)
		_set_tabs_locked(false, true)
		_select_option_by_id(mode_select, nm.synced_mode)
		_select_option_by_id(map_select, nm.synced_world_index)
		_select_option_by_id(diff_select, nm.synced_difficulty)
		if host_server_btn:
			host_server_btn.text = "STOP  HOSTING"
		if connect_btn:
			connect_btn.disabled = true
		var peer_cnt: int = nm.get_connected_peer_count()
		if peer_cnt >= 1:
			_set_host_status("%d client(s) connected (%d/4 players). Ready to start!" % [peer_cnt, peer_cnt + 1], COL_SUCCESS)
			if start_match_btn:
				start_match_btn.disabled = false
		else:
			_set_host_status("Hosting on port %d. Waiting for players (1/4)..." % _get_port(host_port_input), COL_WAIT)
			if start_match_btn:
				start_match_btn.disabled = true
	elif nm.is_client():
		_set_active_tab(false)
		_set_tabs_locked(true, false)
		if host_server_btn:
			host_server_btn.disabled = true
		if start_match_btn:
			start_match_btn.disabled = true
		if connect_btn:
			connect_btn.text = "DISCONNECT"
		_set_join_status("Connected to Host! Waiting for host to start...", COL_SUCCESS)
		_update_synced_settings_display(nm.synced_mode, nm.synced_world_index, nm.synced_difficulty)
	else:
		_reset_lobby_ui_idle()
		if not nm.disconnect_reason.is_empty():
			_set_host_status(nm.disconnect_reason, COL_ERROR)
			_set_join_status(nm.disconnect_reason, COL_ERROR)
			nm.disconnect_reason = ""

	_refresh_roster_display()


func _reset_lobby_ui_idle() -> void:
	_set_tabs_locked(false, false)
	if host_server_btn:
		host_server_btn.text = "HOST  SERVER"
		host_server_btn.disabled = false
	if start_match_btn:
		start_match_btn.disabled = true
	if connect_btn:
		connect_btn.text = "CONNECT"
		connect_btn.disabled = false
	_set_host_status("Click HOST SERVER to open a 2-4 player LAN lobby.", COL_IDLE)
	_set_join_status("Enter the Host's Radmin / Hamachi / LAN IP and press CONNECT.", COL_IDLE)
	if synced_settings_label:
		synced_settings_label.text = "Host Lobby Settings: Waiting for connection..."
	_refresh_roster_display()


func _refresh_ip_addresses() -> void:
	if not ip_select or not has_node("/root/NetworkManager"):
		return
	var nm = get_node("/root/NetworkManager")
	_detected_ips = nm.get_local_ipv4_addresses()
	ip_select.clear()
	_selected_ip = ""

	if _detected_ips.is_empty():
		ip_select.add_item("127.0.0.1 (Local test only)")
		_selected_ip = "127.0.0.1"
		ip_select.select(0)
		return

	for i in range(_detected_ips.size()):
		var entry: Dictionary = _detected_ips[i]
		ip_select.add_item(str(entry["label"]), i)

	ip_select.select(0)
	_on_ip_item_selected(0)


func _on_ip_item_selected(idx: int) -> void:
	if idx >= 0 and idx < _detected_ips.size():
		_selected_ip = str(_detected_ips[idx]["ip"])
	elif not _detected_ips.is_empty():
		_selected_ip = str(_detected_ips[0]["ip"])


func _on_copy_ip_pressed() -> void:
	_play_click()
	if _selected_ip.is_empty():
		return
	DisplayServer.clipboard_set(_selected_ip)
	_set_host_status("Copied %s to clipboard!" % _selected_ip, COL_SUCCESS)


func _on_host_server_pressed() -> void:
	_play_click()
	if not has_node("/root/NetworkManager"):
		return
	var nm = get_node("/root/NetworkManager")

	if nm.is_host():
		nm.disconnect_network()
		_reset_lobby_ui_idle()
		return

	_commit_local_profile()
	var port := _get_port(host_port_input)
	var err: Error = nm.host_game(port)
	if err != OK:
		_set_host_status("Failed to host on port %d (err %d). Try another port." % [port, err], COL_ERROR)
		return

	_push_host_lobby_settings()
	_set_tabs_locked(false, true)
	if host_server_btn:
		host_server_btn.text = "STOP  HOSTING"
	if start_match_btn:
		start_match_btn.disabled = true
	if connect_btn:
		connect_btn.disabled = true
	_set_host_status("Hosting UDP port %d. Waiting for players (1/4)..." % port, COL_WAIT)
	_refresh_roster_display()


func _on_start_match_pressed() -> void:
	if has_node("/root/SoundManager"):
		get_node("/root/SoundManager").play_sound(SoundManager.SOUND_WORLD_END)
	if not has_node("/root/NetworkManager"):
		return
	var nm = get_node("/root/NetworkManager")
	if not nm.is_host() or nm.get_connected_peer_count() < 1:
		_set_host_status("Wait for at least 1 player to connect before starting!", COL_ERROR)
		return

	_commit_local_profile()
	var mode := _get_selected_mode()
	var map_idx := _get_selected_map()
	var diff_idx := _get_selected_difficulty()
	nm.start_lan_match(mode, map_idx, diff_idx)


func _on_connect_pressed() -> void:
	_play_click()
	if not has_node("/root/NetworkManager"):
		return
	var nm = get_node("/root/NetworkManager")

	if nm.is_network_active():
		nm.disconnect_network()
		_reset_lobby_ui_idle()
		return

	var target_ip := join_ip_input.text.strip_edges() if join_ip_input else ""
	if target_ip.is_empty():
		_set_join_status("Enter the Host's Radmin / Hamachi / LAN IP first.", COL_ERROR)
		return

	_commit_local_profile()
	var port := _get_port(join_port_input)
	var err: Error = nm.join_game(target_ip, port)
	if err != OK:
		_set_join_status("Could not start client connection (err %d)." % err, COL_ERROR)
		return

	_set_tabs_locked(true, false)
	if host_server_btn:
		host_server_btn.disabled = true
	if connect_btn:
		connect_btn.text = "CANCEL"
	_set_join_status("Connecting to %s:%d..." % [target_ip, port], COL_WAIT)


func _on_back_pressed() -> void:
	if has_node("/root/SoundManager"):
		get_node("/root/SoundManager").play_sound(SoundManager.SOUND_WORLD_END)
	_commit_local_profile()
	if has_node("/root/NetworkManager"):
		get_node("/root/NetworkManager").disconnect_network()
	get_tree().change_scene_to_file("res://screens/screen_main.tscn")


func _push_host_lobby_settings() -> void:
	if not has_node("/root/NetworkManager"):
		return
	var nm = get_node("/root/NetworkManager")
	nm.sync_lobby_settings(_get_selected_mode(), _get_selected_map(), _get_selected_difficulty())


func _on_peer_connected(_id: int) -> void:
	if not has_node("/root/NetworkManager"):
		return
	var nm = get_node("/root/NetworkManager")
	if nm.is_host():
		_push_host_lobby_settings()
		var cnt: int = nm.get_connected_peer_count()
		if start_match_btn:
			start_match_btn.disabled = (cnt < 1)
		_set_host_status("%d client(s) connected (%d/4 players). Click START MATCH!" % [cnt, cnt + 1], COL_SUCCESS)
	_refresh_roster_display()


func _on_peer_disconnected(_id: int) -> void:
	if not has_node("/root/NetworkManager"):
		return
	var nm = get_node("/root/NetworkManager")
	if nm.is_host():
		var cnt: int = nm.get_connected_peer_count()
		if start_match_btn:
			start_match_btn.disabled = (cnt < 1)
		if cnt >= 1:
			_set_host_status("A player left (%d/4 players remaining)." % (cnt + 1), COL_WAIT)
		else:
			_set_host_status("All clients disconnected. Waiting for players (1/4)...", COL_WAIT)
	_refresh_roster_display()


func _on_connected_to_server() -> void:
	if connect_btn:
		connect_btn.text = "DISCONNECT"
	_set_join_status("Connected to Host! Waiting for host to start...", COL_SUCCESS)
	_refresh_roster_display()


func _on_connection_failed() -> void:
	_reset_lobby_ui_idle()
	_set_join_status("Connection failed! Check Host IP, port, and Radmin/Hamachi.", COL_ERROR)


func _on_server_disconnected() -> void:
	_reset_lobby_ui_idle()
	_set_join_status("Host closed the server or disconnected.", COL_ERROR)


func _on_lobby_settings_updated(mode: int, world_index: int, difficulty: int) -> void:
	_update_synced_settings_display(mode, world_index, difficulty)


func _on_lobby_roster_updated(_roster: Dictionary) -> void:
	_refresh_roster_display()


func _refresh_roster_display() -> void:
	var slot_labels: Array[Label] = [slot1_label, slot2_label, slot3_label, slot4_label]
	var slot_entries: Dictionary = {}

	var active := false
	if has_node("/root/NetworkManager"):
		var nm = get_node("/root/NetworkManager")
		active = nm.is_network_active()
		if active:
			for entry in nm.get_sorted_roster():
				var s := int(entry.get("slot", 0))
				if s >= 1 and s <= 4:
					slot_entries[s] = entry

	if not active:
		slot_entries[1] = {
			"slot": 1,
			"name": _get_entered_player_name(),
			"skin": _get_selected_skin_id()
		}

	var filled_count := slot_entries.size()
	if roster_title:
		roster_title.text = "LOBBY PLAYERS (%d / 4)" % filled_count if active else "LOCAL PROFILE PREVIEW (1 / 4)"

	for s in range(1, 5):
		var lbl: Label = slot_labels[s - 1]
		if not lbl:
			continue
		if slot_entries.has(s):
			var info: Dictionary = slot_entries[s]
			var skin_short := _skin_short_name(str(info.get("skin", "gijoe")))
			lbl.text = "[P%d] %s (%s)" % [s, str(info.get("name", "Player")), skin_short]
			lbl.add_theme_color_override("font_color", SLOT_COLORS.get(s, COL_IDLE))
		else:
			lbl.text = "[P%d] Waiting..." % s
			lbl.add_theme_color_override("font_color", COL_MUTED)


func _skin_short_name(skin_id: String) -> String:
	for opt in SKIN_OPTIONS:
		if str(opt["id"]) == skin_id:
			return str(opt["short"])
	return skin_id.to_upper()


func _update_synced_settings_display(mode: int, world_index: int, difficulty: int) -> void:
	if not synced_settings_label:
		return
	var mode_str := "DeathMatch" if mode == GameManager.GameMode.DEATHMATCH else "Cooperative"
	var map_idx := clampi(world_index, 0, ROOM_NAMES.size() - 1)
	var map_str := "Map %d - %s" % [map_idx + 1, ROOM_NAMES[map_idx]]
	var diff_idx := clampi(difficulty, 0, DIFFICULTY_NAMES.size() - 1)
	var diff_str := DIFFICULTY_NAMES[diff_idx]
	synced_settings_label.text = (
		"Host Settings: %s  |  %s  |  %s" % [mode_str, map_str, diff_str]
	)


func _get_port(line_edit: LineEdit) -> int:
	if line_edit and line_edit.text.strip_edges().is_valid_int():
		return clampi(line_edit.text.strip_edges().to_int(), 1024, 65535)
	return NetworkManager.DEFAULT_PORT


func _get_selected_mode() -> int:
	if mode_select and mode_select.selected >= 0:
		return mode_select.get_item_id(mode_select.selected)
	return GameManager.GameMode.COOP


func _get_selected_map() -> int:
	if map_select and map_select.selected >= 0:
		return map_select.get_item_id(map_select.selected)
	return 0


func _get_selected_difficulty() -> int:
	if diff_select and diff_select.selected >= 0:
		return diff_select.get_item_id(diff_select.selected)
	return 0


func _select_option_by_id(opt: OptionButton, id_val: int) -> void:
	if not opt:
		return
	for i in range(opt.item_count):
		if opt.get_item_id(i) == id_val:
			opt.select(i)
			return


func _set_host_status(msg: String, col: Color) -> void:
	if host_status_label:
		host_status_label.text = msg
		host_status_label.visible = not msg.is_empty()
		host_status_label.add_theme_color_override("font_color", col)


func _set_join_status(msg: String, col: Color) -> void:
	if join_status_label:
		join_status_label.text = msg
		join_status_label.add_theme_color_override("font_color", col)


func _play_click() -> void:
	if has_node("/root/SoundManager"):
		get_node("/root/SoundManager").play_sound(SoundManager.SOUND_CLICK)
