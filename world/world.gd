class_name WorldScene
extends Node2D

signal game_over(reason: String)

@onready var entities: Node2D = $Entities
@onready var projectiles: Node2D = $Projectiles
@onready var collectables: Node2D = $Collectables
@onready var camera: Camera2D = $Camera2D

var current_room: RoomBase = null
var spawner: Spawner = null
var upgrade_manager: UpgradeManager = null
var hud: InGameHUD = null
var players: Array[PlayerEntity] = []

var player_scene: PackedScene = preload("res://entities/player.tscn")
var spawner_scene: PackedScene = preload("res://world/spawner.tscn")
var hud_scene: PackedScene = preload("res://ui/hud.tscn")
var barrel_scene: PackedScene = preload("res://objects/barrel.tscn")
var supply_pickup_scene: PackedScene = preload("res://objects/supply_pickup.tscn")
var zombie_scene: PackedScene = preload("res://entities/zombie.tscn")
var devil_scene: PackedScene = preload("res://entities/devil.tscn")
var mine_scene: PackedScene = preload("res://objects/mine.tscn")
var fake_wall_scene: PackedScene = preload("res://objects/fake_wall.tscn")
var bullet_scene: PackedScene = preload("res://weapons/bullet.tscn")
var grenade_scene: PackedScene = preload("res://weapons/grenade_projectile.tscn")
var rocket_scene: PackedScene = preload("res://weapons/rocket_projectile.tscn")
var fireball_scene: PackedScene = preload("res://weapons/fireball_projectile.tscn")
var explosion_fx_scene: PackedScene = preload("res://effects/explosion_fx.tscn")
var blood_splat_scene: PackedScene = preload("res://effects/blood_splat.tscn")
var blood_pool_scene: PackedScene = preload("res://effects/blood_pool.tscn")

var is_game_over: bool = false
var is_deathmatch: bool = false
var p1_frags: int = 0
var p2_frags: int = 0
var player_frags: Array[int] = [0, 0, 0, 0]
var kill_limit: int = 10
var respawn_delay: float = 2.0

var _bg_backdrop: CanvasLayer = null
var _last_camera_target: Vector2 = Vector2.ZERO
var _lan_hud_strip: Control = null
var _lan_hud_labels: Array[Label] = []
var spectated_player: PlayerEntity = null

# LAN Multiplayer runtime state (unused when NetworkManager.is_network_active() is false)
const NET_WEAPON_IDS: Array[String] = [
	"pistol", "shotgun", "uzi", "grenade", "barrel",
	"mine", "rocket", "railgun", "fake_wall"
]

var _net_hooks_connected: bool = false
var _next_net_id: int = 100
var _net_snapshot_accum: float = 0.0
var _net_enemies: Dictionary = {}
var _net_objects: Dictionary = {}
var _net_projectiles: Dictionary = {}
var _net_last_wave: int = 1
var _net_last_unlocked_mask: int = 1
var _net_peer_to_slot: Dictionary = {}
var _net_slot_to_peer: Dictionary = {}
var _net_disconnected_slots: Dictionary = {}
var _brute_kills_count: int = 0


func _ready() -> void:
	_ensure_dark_backdrop()
	RenderingServer.set_default_clear_color(Color(0.29, 0.278, 0.259, 1.0))

	if has_node("/root/GameManager"):
		var gm = get_node("/root/GameManager")
		gm.current_world = self
		if get_tree() and get_tree().current_scene == self:
			if gm.current_state != GameManager.State.RUN_WORLD and gm.current_state != GameManager.State.INIT_WORLD:
				gm.change_state(GameManager.State.INIT_WORLD)
		gm.world_started.emit(self)

	# Fallback if world is loaded directly without calling setup_world first
	if current_room == null:
		var room_to_load: PackedScene = preload("res://world/rooms/room_0001.tscn")
		var p_cnt := 1
		if has_node("/root/GameManager"):
			var gm2 = get_node("/root/GameManager")
			var room_num_str := "%04d" % (clampi(int(gm2.selected_world_index), 0, 17) + 1)
			var room_path := "res://world/rooms/room_%s.tscn" % room_num_str
			if ResourceLoader.exists(room_path):
				var loaded_room := load(room_path) as PackedScene
				if loaded_room:
					room_to_load = loaded_room
			p_cnt = maxi(int(gm2.player_count), 1)
		setup_world(room_to_load, p_cnt)


func _ensure_dark_backdrop() -> void:
	if _bg_backdrop and is_instance_valid(_bg_backdrop):
		return
	_bg_backdrop = CanvasLayer.new()
	_bg_backdrop.name = "DarkBackdrop"
	_bg_backdrop.layer = -100
	var rect := ColorRect.new()
	rect.color = Color(0.29, 0.278, 0.259, 1.0)
	rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bg_backdrop.add_child(rect)
	add_child(_bg_backdrop)


func _process(delta: float) -> void:
	_update_spectator_state()
	if _is_lan_client():
		_interpolate_client_puppets(delta)


func _unhandled_input(event: InputEvent) -> void:
	if is_game_over:
		return
	if get_tree() and get_tree().paused:
		return
	if hud and is_instance_valid(hud) and hud.is_paused:
		return

	if is_spectating():
		if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			cycle_spectated_player(1)
			if get_viewport():
				get_viewport().set_input_as_handled()
			return
		if event is InputEventKey and event.pressed and not event.echo:
			var key_ev := event as InputEventKey
			var is_prev: bool = (key_ev.keycode == KEY_Q or key_ev.physical_keycode == KEY_Q or key_ev.is_action_pressed("p1_prev_weapon"))
			var is_next: bool = (key_ev.keycode == KEY_E or key_ev.physical_keycode == KEY_E or key_ev.is_action_pressed("p1_next_weapon"))
			if is_prev:
				cycle_spectated_player(-1)
				if get_viewport():
					get_viewport().set_input_as_handled()
				return
			elif is_next:
				cycle_spectated_player(1)
				if get_viewport():
					get_viewport().set_input_as_handled()
				return
		return

	if _is_lan_client() and event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP or event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			var local_p := _get_local_player()
			if is_instance_valid(local_p) and not local_p.is_dead and has_node("/root/NetworkManager"):
				var act := "prev" if event.button_index == MOUSE_BUTTON_WHEEL_UP else "next"
				get_node("/root/NetworkManager").send_client_weapon_action(act, 0)
				if get_viewport():
					get_viewport().set_input_as_handled()


func _physics_process(delta: float) -> void:
	_update_camera(delta, false)
	if is_game_over or not _is_lan_active():
		return
	if _is_lan_host():
		_net_snapshot_accum += delta
		if _net_snapshot_accum >= (1.0 / 25.0) - 0.001:
			_net_snapshot_accum = 0.0
			_broadcast_world_snapshot()
	elif _is_lan_client():
		_send_local_client_input()


func _update_camera(delta: float, snap: bool = false) -> void:
	if not camera:
		return

	var target_pos := _last_camera_target
	if is_spectating() and is_instance_valid(spectated_player) and not spectated_player.is_dead:
		target_pos = spectated_player.global_position
		_last_camera_target = target_pos
	elif _is_lan_active():
		var local_p := _get_local_player()
		if is_instance_valid(local_p) and not local_p.is_dead:
			target_pos = local_p.global_position
			_last_camera_target = target_pos
		else:
			var alive := get_alive_players()
			if not alive.is_empty():
				target_pos = alive[0].global_position
				_last_camera_target = target_pos
			elif not players.is_empty() and is_instance_valid(players[0]):
				target_pos = players[0].global_position
				_last_camera_target = target_pos
			elif current_room:
				target_pos = current_room.get_room_bounds().get_center()
	else:
		# Track midpoint of alive players (matching CWorld.TrackThing)
		var sum_pos := Vector2.ZERO
		var alive_count := 0
		for p in players:
			if is_instance_valid(p) and not p.is_dead:
				sum_pos += p.global_position
				alive_count += 1

		if alive_count > 0:
			target_pos = sum_pos / float(alive_count)
			_last_camera_target = target_pos
		elif not players.is_empty() and is_instance_valid(players[0]):
			target_pos = players[0].global_position
			_last_camera_target = target_pos
		elif current_room:
			target_pos = current_room.get_room_bounds().get_center()

	var clamped_target := _clamp_camera_to_room(target_pos)
	if snap:
		camera.global_position = clamped_target
		camera.reset_physics_interpolation()
	else:
		camera.global_position = camera.global_position.lerp(clamped_target, clampf(delta * 10.0, 0.0, 1.0))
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

	var cx := bounds.get_center().x if min_x >= max_x else clampf(pos.x, min_x, max_x)
	var cy := bounds.get_center().y if min_y >= max_y else clampf(pos.y, min_y, max_y)
	return Vector2(cx, cy)


func _clear_previous_world_state(clear_room: bool) -> void:
	for p in players:
		if is_instance_valid(p):
			if p.get_parent():
				p.get_parent().remove_child(p)
			p.free()
	players.clear()

	var container := _get_entities_container()
	if container:
		for child in container.get_children():
			container.remove_child(child)
			child.free()

	var coll := _get_collectables_container()
	if coll:
		for child in coll.get_children():
			coll.remove_child(child)
			child.free()

	if projectiles and is_instance_valid(projectiles):
		for child in projectiles.get_children():
			projectiles.remove_child(child)
			child.free()

	spectated_player = null

	if spawner and is_instance_valid(spawner):
		spawner.stop_spawner()
		if spawner.get_parent():
			spawner.get_parent().remove_child(spawner)
		spawner.free()
		spawner = null

	if upgrade_manager and is_instance_valid(upgrade_manager):
		if upgrade_manager.get_parent():
			upgrade_manager.get_parent().remove_child(upgrade_manager)
		upgrade_manager.free()
		upgrade_manager = null

	if hud and is_instance_valid(hud):
		if hud.get_parent():
			hud.get_parent().remove_child(hud)
		hud.queue_free()
		hud = null

	_net_enemies.clear()
	_net_objects.clear()
	_net_projectiles.clear()
	_net_last_wave = 1
	_net_last_unlocked_mask = 1
	_net_snapshot_accum = 0.0
	_net_peer_to_slot.clear()
	_net_slot_to_peer.clear()
	_net_disconnected_slots.clear()
	_lan_hud_strip = null
	_lan_hud_labels.clear()
	_brute_kills_count = 0

	if clear_room and current_room and is_instance_valid(current_room):
		if current_room.get_parent():
			current_room.get_parent().remove_child(current_room)
		current_room.free()
		current_room = null


## Initialize world with room and players
func setup_world(room_scene: PackedScene, p_count: int = 1) -> void:
	_ensure_dark_backdrop()
	_clear_previous_world_state(room_scene != null)
	is_game_over = false
	p1_frags = 0
	p2_frags = 0
	player_frags = [0, 0, 0, 0]

	# Detect GameMode from GameManager
	if has_node("/root/GameManager"):
		var gm = get_node("/root/GameManager")
		if gm.game_mode == GameManager.GameMode.DEATHMATCH:
			is_deathmatch = true
			p_count = clampi(maxi(p_count, 2), 2, 4)
		elif gm.game_mode == GameManager.GameMode.COOP:
			p_count = clampi(maxi(p_count, 2), 2, 4)
		else:
			is_deathmatch = false

	# In LAN mode, player count comes from the lobby roster / connected peers (2..4)
	if _is_lan_active() and has_node("/root/NetworkManager"):
		var nm = get_node("/root/NetworkManager")
		var roster: Array[Dictionary] = nm.get_sorted_roster()
		if roster.size() >= 2:
			p_count = clampi(roster.size(), 2, 4)
		else:
			p_count = clampi(maxi(p_count, nm.get_connected_peer_count() + 1), 2, 4)

	# Read Kill Limit from SaveData if available (unless kill_limit was set externally, e.g. in tests)
	if is_deathmatch and kill_limit <= 0 and has_node("/root/SaveData"):
		var sd = get_node("/root/SaveData")
		if "game_amount" in sd:
			match sd.game_amount:
				0: kill_limit = 5
				1: kill_limit = 10
				2: kill_limit = 20
				3: kill_limit = 50
				_: kill_limit = sd.game_amount if sd.game_amount > 0 else 10
	elif is_deathmatch and kill_limit <= 0:
		kill_limit = 10

	# Instantiate and place room
	if room_scene:
		current_room = room_scene.instantiate() as RoomBase
		add_child(current_room)
		move_child(current_room, 0) # behind entities

	# Spawn Players
	_spawn_players(p_count)

	if _is_lan_client():
		for p in players:
			if is_instance_valid(p):
				p.is_network_puppet = true
	elif _is_lan_host():
		for p in players:
			if is_instance_valid(p) and p.player_index >= 2:
				p.is_remote_controlled = true

	# Spawn initial room barrels and supply pickups (Client receives them from Host snapshot)
	if not _is_lan_client():
		_spawn_room_barrels()
		_spawn_room_pickups()

	# Snap camera immediately to player / room bounds
	_update_camera(1.0, true)

	# In DeathMatch, equip all weapons immediately
	if is_deathmatch and not _is_lan_client():
		_equip_deathmatch_arsenal()

	# Setup HUD
	_setup_hud(p_count)

	# Setup UpgradeManager (handles milestones in coop/single; paused on client)
	_setup_upgrade_manager()
	if _is_lan_client() and upgrade_manager:
		upgrade_manager.set_physics_process(false)
	_sync_local_player_hud()

	# In DeathMatch (or on LAN Client), zombies do NOT spawn locally
	if not is_deathmatch and not _is_lan_client():
		_setup_spawner()

	_setup_network_world_hooks()

	# Start zombie ambience only on offline / Host when zombies are active (Host forwards SFX to Client)
	if not _is_lan_client() and has_node("/root/SoundManager"):
		var sm = get_node("/root/SoundManager")
		if not is_deathmatch:
			sm.start_zombie_ambience()

	if _is_lan_host():
		call_deferred("_broadcast_world_snapshot")


func _spawn_room_barrels() -> void:
	if not current_room or not barrel_scene:
		return
	var container := _get_entities_container()
	for pos in current_room.get_barrel_spawn_positions():
		var barrel := barrel_scene.instantiate()
		if not barrel:
			continue
		barrel.global_position = pos
		if container:
			container.add_child(barrel)
		else:
			add_child(barrel)


func _spawn_room_pickups() -> void:
	if not current_room or not supply_pickup_scene:
		return
	for pos in current_room.get_pickup_spawn_positions():
		_create_supply_pickup(pos, false)


func _spawn_dropped_pickup(pos: Vector2) -> SupplyPickup:
	if not supply_pickup_scene or _is_lan_client():
		return null
	if current_room:
		var bounds := current_room.get_room_bounds()
		if not bounds.has_point(pos):
			return null
	return _create_supply_pickup(pos, true)


func _create_supply_pickup(pos: Vector2, is_temporary: bool) -> SupplyPickup:
	if not supply_pickup_scene:
		return null
	var pickup := supply_pickup_scene.instantiate() as SupplyPickup
	if not pickup:
		return null
	pickup.global_position = pos
	if is_temporary:
		pickup.set_delete_counter(10.0) # AS2 CWorld.as:245: CMain.mFPS * 10
	pickup.picked_up.connect(_on_supply_pickup_collected)
	var container := _get_collectables_container()
	if container:
		container.add_child(pickup)
	else:
		add_child(pickup)
	if _is_lan_host():
		_assign_net_id(pickup)
	return pickup


func _on_supply_pickup_collected(_pickup: SupplyPickup, player: PlayerEntity, result: Dictionary) -> void:
	if not is_instance_valid(player):
		return

	var msg := str(result.get("message", ""))
	var res_type := str(result.get("type", ""))

	if res_type == "ammo" and upgrade_manager and is_instance_valid(upgrade_manager) and hud and is_instance_valid(hud):
		if player == _get_local_player():
			var wid := str(result.get("weapon_id", ""))
			var slot_idx := upgrade_manager.get_slot_for_weapon_id(wid)
			if slot_idx > 0:
				var ammo_val := int(result.get("ammo", 0))
				var max_a := int(result.get("max_ammo", 0))
				var ammo_str := "INF" if max_a >= WeaponBase.INFINITE_AMMO else str(ammo_val)
				hud.set_slot_ammo(slot_idx, ammo_str)

	if not msg.is_empty():
		if _is_lan_host() and has_node("/root/NetworkManager"):
			if player.player_index == _get_local_player_index():
				if hud and is_instance_valid(hud):
					hud.add_message_upgrade(msg)
			else:
				get_node("/root/NetworkManager").send_world_event("pickup_msg", {
					"slot": player.player_index,
					"text": msg
				})
		elif hud and is_instance_valid(hud):
			var hud_text := msg
			if players.size() > 1:
				hud_text = "P%d %s" % [player.player_index, msg]
			hud.add_message_upgrade(hud_text)


func _equip_deathmatch_arsenal() -> void:
	for p in players:
		if not is_instance_valid(p):
			continue
		# Boxhead 9 weapons: Pistol, Shotgun, UZI, Grenade, Barrel, Mine, Rocket, Railgun, FakeWall
		var arsenal = [
			WeaponPistol.new(),
			WeaponShotgun.new(),
			WeaponUZI.new(),
			WeaponGrenade.new(),
			WeaponBarrelDeployer.new(),
			WeaponMine.new(),
			WeaponRocket.new(),
			WeaponRailgun.new(),
			WeaponFakeWall.new()
		]
		for w in arsenal:
			p.equip_weapon(w)
		p.select_weapon_by_slot(1)


func _get_local_player_index() -> int:
	if _is_lan_client() and has_node("/root/NetworkManager"):
		var idx := int(get_node("/root/NetworkManager").get_local_player_index())
		return clampi(idx, 1, maxi(players.size(), 1))
	return 1


func _get_local_player() -> PlayerEntity:
	var local_idx := _get_local_player_index()
	for p in players:
		if is_instance_valid(p) and p.player_index == local_idx:
			return p
	if not players.is_empty() and is_instance_valid(players[0]):
		return players[0]
	return null


func _get_player_by_index(slot_idx: int) -> PlayerEntity:
	for p in players:
		if is_instance_valid(p) and p.player_index == slot_idx:
			return p
	return null


func _sync_local_player_hud() -> void:
	if not hud or not is_instance_valid(hud):
		return
	var local_p := _get_local_player()
	if local_p and local_p.active_weapon:
		_on_player_weapon_changed(local_p, local_p.active_weapon)
	_update_lan_hud_strip()


func _setup_hud(p_count: int) -> void:
	if not hud and hud_scene:
		hud = hud_scene.instantiate() as InGameHUD
		add_child(hud)
		hud.set_2player_mode(p_count > 1)
		if is_deathmatch:
			hud.setup_deathmatch(true, kill_limit)
			# Unlock all slots on HUD
			for slot in range(1, 10):
				hud.set_slot_unlocked(slot, true)

		# Connect HUD slot clicks to local player weapon selection
		hud.weapon_slot_clicked.connect(func(slot_idx: int):
			if is_game_over:
				return
			var local_p := _get_local_player()
			if not is_instance_valid(local_p) or local_p.is_dead:
				return
			if _is_lan_client():
				if has_node("/root/NetworkManager"):
					get_node("/root/NetworkManager").send_client_weapon_action("slot", slot_idx)
			else:
				local_p.select_weapon_by_slot(slot_idx)
		)
		if hud.has_signal("game_over_retry_pressed"):
			hud.game_over_retry_pressed.connect(_on_game_over_retry)
		if hud.has_signal("game_over_menu_pressed"):
			hud.game_over_menu_pressed.connect(_on_game_over_menu)
		_build_lan_hud_strip(p_count)


func _build_lan_hud_strip(p_count: int) -> void:
	_lan_hud_strip = null
	_lan_hud_labels.clear()
	if p_count <= 2 or not hud or not is_instance_valid(hud):
		return
	var root_ctrl := hud.get_node_or_null("RootControl") as Control
	if not root_ctrl:
		return

	var strip := HBoxContainer.new()
	strip.name = "LanPlayersStrip"
	strip.position = Vector2(12.0, 8.0)
	strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	strip.add_theme_constant_override("separation", 8)
	root_ctrl.add_child(strip)
	_lan_hud_strip = strip

	for i in range(players.size()):
		var p := players[i]
		if not is_instance_valid(p):
			continue
		var lbl := Label.new()
		lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		lbl.add_theme_font_size_override("font_size", 12)
		lbl.add_theme_color_override("font_color", p.get_slot_color())
		lbl.add_theme_color_override("font_outline_color", Color.BLACK)
		lbl.add_theme_constant_override("outline_size", 3)
		strip.add_child(lbl)
		_lan_hud_labels.append(lbl)
	_update_lan_hud_strip()


func _update_lan_hud_strip() -> void:
	if _lan_hud_labels.is_empty():
		return
	for i in range(mini(_lan_hud_labels.size(), players.size())):
		var lbl := _lan_hud_labels[i]
		var p := players[i]
		if not is_instance_valid(lbl) or not is_instance_valid(p):
			continue
		var hp_str := "DEAD" if p.is_dead else "%d%%" % int(round(100.0 * p.health / maxf(p.max_health, 1.0)))
		if _net_disconnected_slots.has(p.player_index):
			hp_str = "LEFT"
		if is_deathmatch:
			var f_cnt := player_frags[p.player_index - 1] if p.player_index - 1 < player_frags.size() else 0
			lbl.text = "P%d %s: %d (%s)" % [p.player_index, p.player_name, f_cnt, hp_str]
		else:
			lbl.text = "P%d %s: %s" % [p.player_index, p.player_name, hp_str]


func _setup_upgrade_manager() -> void:
	if not upgrade_manager:
		upgrade_manager = UpgradeManager.new()
		add_child(upgrade_manager)

	upgrade_manager.setup(self, hud, players)
	if _is_lan_host():
		if not upgrade_manager.weapon_upgraded.is_connected(_on_host_weapon_upgraded):
			upgrade_manager.weapon_upgraded.connect(_on_host_weapon_upgraded)


func _get_entities_container() -> Node2D:
	if entities:
		return entities
	return get_node_or_null("Entities") as Node2D


func _get_collectables_container() -> Node2D:
	if collectables:
		return collectables
	return get_node_or_null("Collectables") as Node2D


func _spawn_players(count: int) -> void:
	players.clear()
	_net_peer_to_slot.clear()
	_net_slot_to_peer.clear()
	_net_disconnected_slots.clear()

	var slot_profiles: Dictionary = {}
	if _is_lan_active() and has_node("/root/NetworkManager"):
		var nm = get_node("/root/NetworkManager")
		for entry in nm.get_sorted_roster():
			var s := clampi(int(entry.get("slot", 0)), 1, 4)
			var pid := int(entry.get("peer_id", 0))
			slot_profiles[s] = entry
			if pid > 0:
				_net_peer_to_slot[pid] = s
				_net_slot_to_peer[s] = pid

	var container = _get_entities_container()
	var reserved_spawns: Array[Vector2] = []
	for i in range(1, count + 1):
		var p: PlayerEntity = player_scene.instantiate() as PlayerEntity
		p.player_index = i
		if slot_profiles.has(i):
			var info: Dictionary = slot_profiles[i]
			p.player_name = str(info.get("name", "Player %d" % i))
			p.skin_id = str(info.get("skin", ""))
		if container:
			container.add_child(p)
		else:
			add_child(p)

		# Spawn position from room with player/wall/obstacle clearance check
		var preferred_pos := Vector2(200 + (i - 1) * 80, 300)
		if current_room:
			if current_room.has_method("get_player_spawn_position"):
				preferred_pos = current_room.get_player_spawn_position(i)
			else:
				preferred_pos = current_room.get_p1_spawn_position() if i == 1 else current_room.get_p2_spawn_position()
		var safe_pos := _find_safe_player_spawn_pos(preferred_pos, p, reserved_spawns)
		p.global_position = safe_pos
		reserved_spawns.append(safe_pos)

		# Hook death check
		p.died.connect(_on_player_died)
		
		# Hook health change to HUD
		p.health_changed.connect(func(cur_hp: float, max_hp: float):
			if hud and is_instance_valid(hud):
				hud.set_player_health(p.player_index, cur_hp, max_hp)
			_update_lan_hud_strip()
		)

		# Hook weapon change & ammo to HUD
		p.active_weapon_changed.connect(func(plr: PlayerEntity, wep: WeaponBase):
			_on_player_weapon_changed(plr, wep)
		)

		players.append(p)


func _is_player_spawn_spot_clear(pos: Vector2, exclude_player: PlayerEntity, reserved_positions: Array[Vector2], min_player_dist: float) -> bool:
	if current_room and current_room.has_method("is_point_clear_of_walls"):
		if not current_room.is_point_clear_of_walls(pos, 15.0):
			return false

	var min_player_sq := min_player_dist * min_player_dist
	for p in players:
		if is_instance_valid(p) and p != exclude_player and not p.is_dead:
			if p.global_position.distance_squared_to(pos) < min_player_sq:
				return false

	for rp in reserved_positions:
		if rp.distance_squared_to(pos) < min_player_sq:
			return false

	var container := _get_entities_container()
	if container:
		var min_obs_sq := 28.0 * 28.0
		for child in container.get_children():
			if child is StaticBody2D and child != exclude_player:
				if child.global_position.distance_squared_to(pos) < min_obs_sq:
					return false

	return true


func _find_safe_player_spawn_pos(preferred_pos: Vector2, exclude_player: PlayerEntity = null, reserved_positions: Array[Vector2] = [], min_player_dist: float = 34.0) -> Vector2:
	if _is_player_spawn_spot_clear(preferred_pos, exclude_player, reserved_positions, min_player_dist):
		return preferred_pos

	var search_radii: Array[float] = [36.0, 52.0, 72.0, 96.0]
	for radius in search_radii:
		for i in range(12):
			var angle := (TAU * float(i)) / 12.0
			var cand: Vector2 = preferred_pos + Vector2(cos(angle), sin(angle)) * radius
			if _is_player_spawn_spot_clear(cand, exclude_player, reserved_positions, min_player_dist):
				return cand

	if current_room and current_room.has_method("get_spawn_points_player"):
		var room_pts: Array[Vector2] = current_room.get_spawn_points_player()
		for pt in room_pts:
			if _is_player_spawn_spot_clear(pt, exclude_player, reserved_positions, min_player_dist):
				return pt
		var fallback_radii: Array[float] = [36.0, 52.0]
		for pt in room_pts:
			for radius in fallback_radii:
				for i in range(8):
					var angle := (TAU * float(i)) / 8.0
					var cand: Vector2 = pt + Vector2(cos(angle), sin(angle)) * radius
					if _is_player_spawn_spot_clear(cand, exclude_player, reserved_positions, min_player_dist):
						return cand

	if current_room:
		var bounds: Rect2 = current_room.get_playable_bounds().grow(-16.0) if current_room.has_method("get_playable_bounds") else current_room.get_room_bounds().grow(-16.0)
		var best_pos := Vector2.ZERO
		var best_dist_sq := INF
		var found := false
		var y := bounds.position.y
		while y <= bounds.end.y:
			var x := bounds.position.x
			while x <= bounds.end.x:
				var cand := Vector2(x, y)
				if _is_player_spawn_spot_clear(cand, exclude_player, reserved_positions, 28.0):
					var d_sq := cand.distance_squared_to(preferred_pos)
					if d_sq < best_dist_sq:
						best_dist_sq = d_sq
						best_pos = cand
						found = true
				x += 28.0
			y += 28.0
		if found:
			return best_pos
		return Vector2(
			clampf(preferred_pos.x, bounds.position.x, bounds.end.x),
			clampf(preferred_pos.y, bounds.position.y, bounds.end.y)
		)

	return preferred_pos


func _on_player_weapon_changed(plr: PlayerEntity, wep: WeaponBase) -> void:
	var local_idx := _get_local_player_index()
	if plr.player_index != local_idx or not hud or not is_instance_valid(hud):
		return
	if not wep:
		return

	var is_inf = (wep.max_ammo == WeaponBase.INFINITE_AMMO)
	hud.set_weapon(wep.weapon_name, wep.ammo, wep.max_ammo, is_inf)

	if upgrade_manager and is_instance_valid(upgrade_manager):
		var slot_idx = upgrade_manager.get_slot_for_weapon_id(wep.weapon_id)
		if slot_idx > 0:
			hud.select_weapon_slot(slot_idx)

	# Connect ammo change if not already connected
	if not wep.ammo_changed.is_connected(_on_weapon_ammo_changed):
		wep.ammo_changed.connect(_on_weapon_ammo_changed)


func _on_weapon_ammo_changed(current_ammo: int, total_ammo: int) -> void:
	if not hud or not is_instance_valid(hud):
		return
	var local_p := _get_local_player()
	if not local_p:
		return
	var active_w = local_p.active_weapon
	if not active_w:
		return

	var is_inf = (total_ammo == WeaponBase.INFINITE_AMMO)
	hud.set_weapon(active_w.weapon_name, current_ammo, total_ammo, is_inf)

	if upgrade_manager and is_instance_valid(upgrade_manager):
		var slot_idx = upgrade_manager.get_slot_for_weapon_id(active_w.weapon_id)
		if slot_idx > 0:
			var ammo_str = "INF" if is_inf else str(current_ammo)
			hud.set_slot_ammo(slot_idx, ammo_str)


func _setup_spawner() -> void:
	if spawner_scene:
		spawner = spawner_scene.instantiate() as Spawner
		add_child(spawner)
		var container = _get_entities_container()
		if current_room:
			spawner.setup(current_room, container)
		else:
			spawner.setup(null, container)

		# Connect zombie & devil spawning to track kills for UpgradeManager
		spawner.zombie_spawned.connect(_on_zombie_spawned)
		if spawner.has_signal("devil_spawned"):
			spawner.devil_spawned.connect(_on_zombie_spawned)

		# Connect wave completion & wave start to resurrect downed teammates
		spawner.wave_completed.connect(_on_wave_completed)
		spawner.wave_started.connect(func(w_num: int):
			if hud and is_instance_valid(hud):
				hud.set_wave(w_num)
			_on_wave_started(w_num)
		)


func _on_wave_completed(_w_num: int) -> void:
	_resurrect_downed_players()


func _on_wave_started(_w_num: int) -> void:
	_resurrect_downed_players()


func _resurrect_downed_players() -> void:
	if is_game_over or is_deathmatch:
		return

	# In Cooperative / LAN mode:
	# If any teammate is alive, resurrect any downed/dead player with partial health (50 HP)
	var any_alive: bool = false
	var living_player: PlayerEntity = null
	for p in players:
		if is_instance_valid(p) and not p.is_dead:
			any_alive = true
			living_player = p
			break

	var revived_any := false
	if any_alive:
		var reserved_revives: Array[Vector2] = []
		for p in players:
			if is_instance_valid(p) and p.is_dead:
				if _net_disconnected_slots.has(p.player_index):
					continue
				var preferred_pos := p.global_position
				if living_player and is_instance_valid(living_player):
					# Spawn close to teammate or at room spawn
					preferred_pos = living_player.global_position + Vector2(36.0, 0.0)
				elif current_room:
					if current_room.has_method("get_player_spawn_position"):
						preferred_pos = current_room.get_player_spawn_position(p.player_index)
					else:
						preferred_pos = current_room.get_p1_spawn_position() if p.player_index == 1 else current_room.get_p2_spawn_position()

				var revive_pos := _find_safe_player_spawn_pos(preferred_pos, p, reserved_revives)
				reserved_revives.append(revive_pos)
				# Revive with 50.0 HP (half health)
				p.resurrect(50.0, revive_pos)
				revived_any = true
				if hud and is_instance_valid(hud):
					hud.set_player_health(p.player_index, p.health, p.max_health)
		_update_lan_hud_strip()
	if revived_any:
		_update_spectator_state()
		if _is_lan_host():
			_broadcast_world_snapshot()


func _on_zombie_spawned(zombie_instance: CharacterBody2D) -> void:
	if zombie_instance.has_signal("died"):
		zombie_instance.died.connect(_on_zombie_died)


func _on_zombie_died(zombie: CreatureBase) -> void:
	if upgrade_manager and is_instance_valid(upgrade_manager):
		upgrade_manager.register_kill(zombie)
	if is_game_over or _is_lan_client() or not is_instance_valid(zombie):
		return
	# AS2 CWorld.as:218-226 + D.7: Every Devil, every 2nd Brute, and every 5th killed Zombie drops a 10s temporary SupplyPickup
	var is_brute := zombie is ZombieEntity and "zombie_variant" in zombie and str(zombie.zombie_variant) == "brute"
	if is_brute:
		_brute_kills_count += 1
	if zombie is Devil:
		_spawn_dropped_pickup(zombie.global_position)
	elif is_brute and (_brute_kills_count % 2 == 0):
		_spawn_dropped_pickup(zombie.global_position)
	elif upgrade_manager and upgrade_manager.total_kills > 0 and upgrade_manager.total_kills % 5 == 0:
		_spawn_dropped_pickup(zombie.global_position)


func _on_player_died(dead_player: CreatureBase) -> void:
	if _is_lan_client():
		_update_spectator_state()
		return
	if is_game_over:
		return

	if is_deathmatch:
		_handle_deathmatch_player_death(dead_player)
		return

	# Standard Cooperative / Single Player mode: Check if all players are dead
	var all_dead: bool = true
	for p in players:
		if is_instance_valid(p) and not p.is_dead:
			all_dead = false
			break

	if all_dead and not is_game_over:
		is_game_over = true
		game_over.emit("player dead")
		_trigger_game_over("player dead")
	else:
		_update_spectator_state()


func _handle_deathmatch_player_death(dead_player: CreatureBase) -> void:
	var dead_p := dead_player as PlayerEntity
	if not dead_p:
		return

	# AS2 CWorld.as:230-233: DeathMatch player death drops a 10s temporary SupplyPickup
	if not _is_lan_client():
		_spawn_dropped_pickup(dead_p.global_position)

	# Award frag to the attacking player
	var killer_p: PlayerEntity = null
	if dead_p.last_attacker is PlayerEntity:
		killer_p = dead_p.last_attacker as PlayerEntity
	elif dead_p.last_attacker != null and "source_owner" in dead_p.last_attacker and dead_p.last_attacker.source_owner is PlayerEntity:
		killer_p = dead_p.last_attacker.source_owner as PlayerEntity
	elif players.size() == 2:
		# In classic 2-player Boxhead PvP: the opposing player gets the frag
		for p in players:
			if is_instance_valid(p) and p != dead_p:
				killer_p = p
				break

	if killer_p and killer_p != dead_p:
		var k_idx := clampi(killer_p.player_index - 1, 0, player_frags.size() - 1)
		player_frags[k_idx] += 1
	elif players.size() == 2:
		# If suicide and no killer found in 2-player mode, credit opponent
		var opp_idx := 1 if dead_p.player_index == 1 else 0
		player_frags[opp_idx] += 1

	p1_frags = player_frags[0]
	p2_frags = player_frags[1]

	if hud and is_instance_valid(hud):
		hud.update_deathmatch_frags(p1_frags, p2_frags)
	_update_lan_hud_strip()

	# Update GameManager scores
	if has_node("/root/GameManager"):
		var gm = get_node("/root/GameManager")
		gm.set_scores(p1_frags, p2_frags)

	# Check for Match Win across all active players
	var winner_slot := -1
	for i in range(mini(players.size(), player_frags.size())):
		if player_frags[i] >= kill_limit:
			winner_slot = i + 1
			break

	if winner_slot != -1:
		is_game_over = true
		var reason := "player%d wins" % winner_slot
		if players.size() == 2 and p1_frags == p2_frags:
			reason = "draw"
		game_over.emit(reason)
		_trigger_game_over(reason)
		return

	# If match continues, schedule respawn for dead player
	_schedule_player_respawn(dead_p)


func _schedule_player_respawn(player: PlayerEntity) -> void:
	get_tree().create_timer(respawn_delay).timeout.connect(func():
		if is_game_over or not is_instance_valid(player):
			return
		_respawn_player(player)
	)


func _respawn_player(player: PlayerEntity) -> void:
	if _net_disconnected_slots.has(player.player_index):
		return
	var preferred_pos := Vector2.ZERO
	if current_room:
		if current_room.has_method("get_player_spawn_position"):
			preferred_pos = current_room.get_player_spawn_position(player.player_index)
		else:
			preferred_pos = current_room.get_p1_spawn_position() if player.player_index == 1 else current_room.get_p2_spawn_position()
	else:
		preferred_pos = Vector2(200 + (player.player_index - 1) * 120, 300)

	var spawn_pos := _find_safe_player_spawn_pos(preferred_pos, player)
	player.reset_state(spawn_pos)
	if hud and is_instance_valid(hud):
		hud.set_player_health(player.player_index, player.health, player.max_health)
	_update_lan_hud_strip()


func get_alive_players() -> Array[PlayerEntity]:
	var alive: Array[PlayerEntity] = []
	for p in players:
		if is_instance_valid(p) and not p.is_dead and not _net_disconnected_slots.has(p.player_index):
			alive.append(p)
	return alive


func is_spectating() -> bool:
	if is_game_over or is_deathmatch:
		return false
	var local_p := _get_local_player()
	if not is_instance_valid(local_p) or not local_p.is_dead:
		return false
	return not get_alive_players().is_empty()


func _update_spectator_state() -> void:
	if not is_spectating():
		spectated_player = null
		if hud and is_instance_valid(hud) and hud.has_method("set_spectating"):
			hud.set_spectating(false)
		return

	var alive := get_alive_players()
	if not is_instance_valid(spectated_player) or spectated_player.is_dead or not alive.has(spectated_player):
		spectated_player = alive[0]

	if hud and is_instance_valid(hud) and hud.has_method("set_spectating"):
		var target_name := spectated_player.player_name.strip_edges()
		if target_name.is_empty():
			target_name = "Player %d" % spectated_player.player_index
		hud.set_spectating(true, target_name, spectated_player.get_slot_color())


func cycle_spectated_player(direction: int = 1) -> PlayerEntity:
	if not is_spectating():
		return null
	var alive := get_alive_players()
	if alive.is_empty():
		return null
	var cur_idx := alive.find(spectated_player)
	if cur_idx == -1:
		spectated_player = alive[0]
	else:
		var step := 1 if direction >= 0 else -1
		spectated_player = alive[posmod(cur_idx + step, alive.size())]
	_update_spectator_state()
	return spectated_player


func _trigger_game_over(reason: String) -> void:
	if _is_lan_client():
		return
	var final_score := 0
	var final_kills := 0
	var final_wave := 1
	if upgrade_manager and is_instance_valid(upgrade_manager):
		final_score = upgrade_manager.score
		final_kills = upgrade_manager.total_kills
	if spawner and is_instance_valid(spawner):
		final_wave = spawner.current_wave

	if has_node("/root/GameManager"):
		var gm = get_node("/root/GameManager")
		if not is_deathmatch and upgrade_manager and is_instance_valid(upgrade_manager):
			gm.set_scores(final_score, 0)
			gm.total_kills = final_kills
		elif is_deathmatch:
			final_score = gm.player1_score + gm.player2_score
		gm.current_wave = final_wave

		if _is_lan_host() and has_node("/root/NetworkManager"):
			var w_idx := -1
			for idx in range(1, 5):
				if reason == "player%d wins" % idx:
					w_idx = idx - 1
					break
			get_node("/root/NetworkManager").send_match_ended(
				reason,
				gm.player1_score,
				gm.player2_score,
				w_idx,
				gm.total_kills,
				gm.current_wave
			)

		if reason == "player dead":
			_show_game_over_overlay(final_score, final_kills, final_wave, false)
			gm.set_debrief_pending(reason)
			return

		gm.on_world_complete(reason)
	elif reason == "player dead":
		_show_game_over_overlay(final_score, final_kills, final_wave, false)


func _show_game_over_overlay(final_score: int, final_kills: int, final_wave: int, is_lan_client_flag: bool) -> void:
	if spawner and is_instance_valid(spawner):
		spawner.stop_spawner()
	_update_spectator_state()
	if has_node("/root/SoundManager"):
		get_node("/root/SoundManager").play_sound(SoundManager.SOUND_WORLD_END)
	if hud and is_instance_valid(hud) and hud.has_method("show_game_over"):
		hud.show_game_over(final_score, final_kills, final_wave, is_lan_client_flag)


func _on_game_over_retry() -> void:
	if _is_lan_host() and has_node("/root/NetworkManager"):
		var nm = get_node("/root/NetworkManager")
		if nm.get_connected_peer_count() > 0:
			nm.start_lan_match(nm.synced_mode, nm.synced_world_index, nm.synced_difficulty)
			return
		nm.disconnect_network()
		_change_world_to_scene("res://world/lobby_world.tscn")
		return
	if _is_lan_client() and has_node("/root/NetworkManager"):
		_change_world_to_scene("res://world/lobby_world.tscn")
		return

	var p_count := maxi(players.size(), 1)
	if has_node("/root/GameManager"):
		var gm = get_node("/root/GameManager")
		gm.set_scores(0, 0)
		gm.total_kills = 0
		gm.current_wave = 1
		gm.change_state(GameManager.State.INIT_WORLD)
		if gm.game_mode == GameManager.GameMode.COOP:
			p_count = 2
		elif gm.game_mode == GameManager.GameMode.SINGLE:
			p_count = 1
	setup_world(null, p_count)


func _on_game_over_menu() -> void:
	if has_node("/root/GameManager"):
		get_node("/root/GameManager").change_state(GameManager.State.MAIN)
	_change_world_to_scene("res://world/lobby_world.tscn")


func _change_world_to_scene(scene_path: String) -> void:
	var tree := get_tree()
	if not tree or not ResourceLoader.exists(scene_path):
		return
	tree.paused = false
	if has_node("/root/GameManager"):
		var gm = get_node("/root/GameManager")
		if gm.current_world == self:
			gm.current_world = null
	dispose()
	tree.call_deferred("change_scene_to_file", scene_path)


func dispose() -> void:
	_disconnect_network_world_hooks()
	if spawner and is_instance_valid(spawner):
		spawner.stop_spawner()
	if has_node("/root/SoundManager"):
		var sm = get_node("/root/SoundManager")
		sm.stop_zombie_ambience()
		sm.stop_music()


# ==============================================================================
# LAN MULTIPLAYER SYNC (ACTIVE ONLY WHEN NetworkManager.is_network_active())
# ==============================================================================

func _is_lan_active() -> bool:
	return has_node("/root/NetworkManager") and get_node("/root/NetworkManager").is_network_active()


func _is_lan_host() -> bool:
	return has_node("/root/NetworkManager") and get_node("/root/NetworkManager").is_host()


func _is_lan_client() -> bool:
	return has_node("/root/NetworkManager") and get_node("/root/NetworkManager").is_client()


func _setup_network_world_hooks() -> void:
	if _net_hooks_connected or not _is_lan_active():
		return
	_net_hooks_connected = true
	var nm = get_node("/root/NetworkManager")

	if _is_lan_host():
		if not nm.client_input_received.is_connected(_on_client_input_received):
			nm.client_input_received.connect(_on_client_input_received)
		if not nm.client_weapon_action_received.is_connected(_on_client_weapon_action_received):
			nm.client_weapon_action_received.connect(_on_client_weapon_action_received)
		if not nm.peer_disconnected.is_connected(_on_lan_peer_disconnected_mid_match):
			nm.peer_disconnected.connect(_on_lan_peer_disconnected_mid_match)

		var ent_container := _get_entities_container()
		if ent_container and not ent_container.child_entered_tree.is_connected(_on_host_entity_added):
			ent_container.child_entered_tree.connect(_on_host_entity_added)
		if projectiles and not projectiles.child_entered_tree.is_connected(_on_host_projectile_added):
			projectiles.child_entered_tree.connect(_on_host_projectile_added)
		if has_node("/root/SoundManager"):
			var sm = get_node("/root/SoundManager")
			if not sm.sound_played.is_connected(_on_host_sound_played):
				sm.sound_played.connect(_on_host_sound_played)

		# Assign net_ids to any existing barrels/entities/pickups spawned before hooks connected
		if ent_container:
			for child in ent_container.get_children():
				_on_host_entity_added(child)
		var coll_container := _get_collectables_container()
		if coll_container:
			for child in coll_container.get_children():
				if is_instance_valid(child) and child is SupplyPickup:
					_assign_net_id(child)

	elif _is_lan_client():
		if not nm.world_snapshot_received.is_connected(_on_world_snapshot_received):
			nm.world_snapshot_received.connect(_on_world_snapshot_received)
		if not nm.world_event_received.is_connected(_on_world_event_received):
			nm.world_event_received.connect(_on_world_event_received)
		if not nm.match_ended_received.is_connected(_on_match_ended_received):
			nm.match_ended_received.connect(_on_match_ended_received)
		if not nm.server_disconnected.is_connected(_on_lan_server_disconnected_mid_match):
			nm.server_disconnected.connect(_on_lan_server_disconnected_mid_match)


func _disconnect_network_world_hooks() -> void:
	if not _net_hooks_connected:
		return
	_net_hooks_connected = false

	if has_node("/root/NetworkManager"):
		var nm = get_node("/root/NetworkManager")
		if nm.client_input_received.is_connected(_on_client_input_received):
			nm.client_input_received.disconnect(_on_client_input_received)
		if nm.client_weapon_action_received.is_connected(_on_client_weapon_action_received):
			nm.client_weapon_action_received.disconnect(_on_client_weapon_action_received)
		if nm.peer_disconnected.is_connected(_on_lan_peer_disconnected_mid_match):
			nm.peer_disconnected.disconnect(_on_lan_peer_disconnected_mid_match)
		if nm.world_snapshot_received.is_connected(_on_world_snapshot_received):
			nm.world_snapshot_received.disconnect(_on_world_snapshot_received)
		if nm.world_event_received.is_connected(_on_world_event_received):
			nm.world_event_received.disconnect(_on_world_event_received)
		if nm.match_ended_received.is_connected(_on_match_ended_received):
			nm.match_ended_received.disconnect(_on_match_ended_received)
		if nm.server_disconnected.is_connected(_on_lan_server_disconnected_mid_match):
			nm.server_disconnected.disconnect(_on_lan_server_disconnected_mid_match)

	if has_node("/root/SoundManager"):
		var sm = get_node("/root/SoundManager")
		if sm.sound_played.is_connected(_on_host_sound_played):
			sm.sound_played.disconnect(_on_host_sound_played)


func _on_lan_peer_disconnected_mid_match(id: int) -> void:
	if is_game_over:
		return
	var slot := int(_net_peer_to_slot.get(id, 0))
	if slot == 0 and has_node("/root/NetworkManager"):
		slot = get_node("/root/NetworkManager").get_peer_slot(id)
	_net_peer_to_slot.erase(id)
	if slot > 0:
		_net_slot_to_peer.erase(slot)
		_net_disconnected_slots[slot] = true
		var p := _get_player_by_index(slot)
		if is_instance_valid(p):
			p.set_remote_input(Vector2.ZERO, Vector2.ZERO, false)
			p.is_remote_controlled = false
			var msg := "%s disconnected." % p.player_name
			if hud and is_instance_valid(hud):
				hud.add_message_info(msg)
			if has_node("/root/NetworkManager"):
				get_node("/root/NetworkManager").send_world_event("hud_msg", {"kind": "info", "text": msg})
			if not p.is_dead:
				p.die()
		_update_lan_hud_strip()

	var remaining_peers := 0
	if has_node("/root/NetworkManager"):
		remaining_peers = get_node("/root/NetworkManager").get_connected_peer_count()
	if remaining_peers == 0:
		_handle_mid_match_disconnect("All clients disconnected from match.")


func _on_lan_server_disconnected_mid_match() -> void:
	if is_game_over:
		return
	_handle_mid_match_disconnect("Host disconnected from match.")


func _handle_mid_match_disconnect(reason: String) -> void:
	is_game_over = true
	if has_node("/root/NetworkManager"):
		var nm = get_node("/root/NetworkManager")
		nm.disconnect_reason = reason
		nm.disconnect_network()
	var tree := get_tree()
	if tree:
		tree.paused = false
		if has_node("/root/GameManager"):
			get_node("/root/GameManager").delete_world()
		tree.call_deferred("change_scene_to_file", "res://world/lobby_world.tscn")


# --- Host: Receive Client Input ---

func _get_slot_for_peer(peer_id: int) -> int:
	if _net_peer_to_slot.has(peer_id):
		return int(_net_peer_to_slot[peer_id])
	if has_node("/root/NetworkManager"):
		var s := int(get_node("/root/NetworkManager").get_peer_slot(peer_id))
		if s > 0:
			_net_peer_to_slot[peer_id] = s
			_net_slot_to_peer[s] = peer_id
			return s
	return 2


func _on_client_input_received(peer_id: int, input_data: Dictionary) -> void:
	var slot := _get_slot_for_peer(peer_id)
	if _net_disconnected_slots.has(slot):
		return
	var target_p := _get_player_by_index(slot)
	if not is_instance_valid(target_p):
		return
	var move_v: Vector2 = input_data.get("move", Vector2.ZERO)
	var aim_v: Vector2 = input_data.get("aim", Vector2.ZERO)
	var fire_b: bool = bool(input_data.get("fire", false))
	target_p.set_remote_input(move_v, aim_v, fire_b)


func _on_client_weapon_action_received(peer_id: int, action_type: String, value: int) -> void:
	var slot := _get_slot_for_peer(peer_id)
	if _net_disconnected_slots.has(slot):
		return
	var target_p := _get_player_by_index(slot)
	if not is_instance_valid(target_p) or target_p.is_dead:
		return
	match action_type:
		"next":
			target_p.next_weapon()
		"prev":
			target_p.prev_weapon()
		"slot":
			target_p.select_weapon_by_slot(value)


# --- Client: Send Local P1 Input for Assigned Local Player ---

func _send_local_client_input() -> void:
	if not has_node("/root/InputManager") or not has_node("/root/NetworkManager"):
		return
	var im = get_node("/root/InputManager")
	var nm = get_node("/root/NetworkManager")
	var local_p := _get_local_player()
	var input_blocked := (hud and is_instance_valid(hud) and hud.is_paused) or (is_instance_valid(local_p) and local_p.is_dead)
	if input_blocked:
		nm.send_client_input({
			"move": Vector2.ZERO,
			"aim": Vector2.ZERO,
			"fire": false
		})
		return

	var move_v: Vector2 = im.get_p1_move_vector()
	var aim_v: Vector2 = move_v
	if is_instance_valid(local_p) and local_p.use_mouse_aim:
		aim_v = (get_global_mouse_position() - local_p.global_position).normalized()
	var fire_b: bool = im.is_p1_firing(true)

	nm.send_client_input({
		"move": move_v,
		"aim": aim_v,
		"fire": fire_b
	})

	if im.is_p1_next_weapon():
		nm.send_client_weapon_action("next", 0)
	elif im.is_p1_prev_weapon():
		nm.send_client_weapon_action("prev", 0)
	var shortcut := int(im.get_selected_weapon_shortcut())
	if shortcut != -1:
		nm.send_client_weapon_action("slot", shortcut)


# --- Host: Broadcast Snapshot & Events ---

func _assign_net_id(node: Node) -> int:
	if node.has_meta("net_id"):
		return int(node.get_meta("net_id"))
	var id := _next_net_id
	_next_net_id += 1
	node.set_meta("net_id", id)
	return id


func _on_host_entity_added(node: Node) -> void:
	if not is_instance_valid(node) or not has_node("/root/NetworkManager"):
		return
	var nm = get_node("/root/NetworkManager")
	if node is ZombieEntity or node is Devil:
		var nid := _assign_net_id(node)
		if node is ZombieEntity and node.has_signal("attacked_target"):
			if not node.attacked_target.is_connected(_on_host_enemy_attacked):
				node.attacked_target.connect(_on_host_enemy_attacked.bind(nid, 0))
		elif node is Devil and node.has_signal("fireball_shot"):
			if not node.fireball_shot.is_connected(_on_host_devil_fired):
				node.fireball_shot.connect(_on_host_devil_fired.bind(nid))
	elif node is Barrel or node is ProximityMine or node is FakeWall:
		_assign_net_id(node)
	elif node is BloodSplatEffect:
		nm.send_world_event("blood_fx", {
			"pos": node.global_position,
			"dir": node.splat_direction,
			"pool": false
		})
	elif node is BloodPoolEffect:
		nm.send_world_event("blood_fx", {
			"pos": node.global_position,
			"pool": true
		})


func _on_host_enemy_attacked(_target: Node2D, _dmg: float, nid: int, kind: int) -> void:
	if has_node("/root/NetworkManager"):
		get_node("/root/NetworkManager").send_world_event("enemy_attack", {"id": nid, "kind": kind})


func _on_host_devil_fired(_fb: Node2D, nid: int) -> void:
	if has_node("/root/NetworkManager"):
		get_node("/root/NetworkManager").send_world_event("enemy_attack", {"id": nid, "kind": 1})


func _on_host_projectile_added(node: Node) -> void:
	if not is_instance_valid(node) or not has_node("/root/NetworkManager"):
		return
	var nm = get_node("/root/NetworkManager")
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
	elif node is GrenadeProjectile or node is RocketProjectile or node is FireballProjectile or node is ProximityMine:
		_assign_net_id(node)


func _on_host_weapon_upgraded(_slot_idx: int, _wep_id: String, upgrade_info: Dictionary) -> void:
	if upgrade_info.has("name") and has_node("/root/NetworkManager"):
		get_node("/root/NetworkManager").send_world_event("hud_msg", {
			"kind": "upgrade",
			"text": str(upgrade_info["name"])
		})


func _on_host_sound_played(sound_id: String, _pos: Vector2) -> void:
	if not _is_lan_host() or not is_inside_tree():
		return
	if sound_id == SoundManager.SOUND_CLICK:
		return
	if has_node("/root/NetworkManager"):
		get_node("/root/NetworkManager").send_world_event("sfx", {"id": sound_id})


func _broadcast_world_snapshot() -> void:
	if not has_node("/root/NetworkManager"):
		return
	var nm = get_node("/root/NetworkManager")
	if nm.get_connected_peer_count() == 0:
		return

	var enemies_arr: Array = []
	var objects_arr: Array = []
	var container := _get_entities_container()
	if container:
		for child in container.get_children():
			if not is_instance_valid(child):
				continue
			if child is ZombieEntity:
				var nid := _assign_net_id(child)
				var v_idx: int = 0
				match str(child.zombie_variant):
					"runner": v_idx = 1
					"brute": v_idx = 2
				enemies_arr.append([nid, 0, child.global_position.x, child.global_position.y, child.velocity.x, child.velocity.y, child.facing_direction.angle(), child.is_dead, v_idx])
			elif child is Devil:
				var nid := _assign_net_id(child)
				enemies_arr.append([nid, 1, child.global_position.x, child.global_position.y, child.velocity.x, child.velocity.y, child.facing_direction.angle(), child.is_dead, 0])
			elif child is Barrel:
				var nid := _assign_net_id(child)
				objects_arr.append([nid, 0, child.global_position.x, child.global_position.y, 0])
			elif child is ProximityMine:
				var nid := _assign_net_id(child)
				var st := int(child.is_armed) | (int(child.is_triggered) << 1)
				objects_arr.append([nid, 1, child.global_position.x, child.global_position.y, st])
			elif child is FakeWall:
				var nid := _assign_net_id(child)
				var ratio: float = float(child.health) / maxf(float(child.max_health), 1.0)
				objects_arr.append([nid, 2, child.global_position.x, child.global_position.y, ratio])

	var coll := _get_collectables_container()
	if coll:
		for child in coll.get_children():
			if not is_instance_valid(child):
				continue
			if child is SupplyPickup:
				var pk := child as SupplyPickup
				var nid := _assign_net_id(pk)
				var alpha_milli := clampi(roundi(pk.modulate.a * 1000.0), 0, 1000)
				var st := (int(pk.is_available) & 1) | (alpha_milli << 1)
				objects_arr.append([nid, 3, pk.global_position.x, pk.global_position.y, st])

	var projs_arr: Array = []
	if projectiles:
		for p in projectiles.get_children():
			if not is_instance_valid(p):
				continue
			if p is ProximityMine:
				var nid := _assign_net_id(p)
				var st := int(p.is_armed) | (int(p.is_triggered) << 1)
				objects_arr.append([nid, 1, p.global_position.x, p.global_position.y, st])
			elif p is GrenadeProjectile:
				var nid := _assign_net_id(p)
				var vis_rot: float = p.visual_root.rotation if p.visual_root else p.rotation
				projs_arr.append([nid, 0, p.global_position.x, p.global_position.y, vis_rot])
			elif p is RocketProjectile:
				var nid := _assign_net_id(p)
				projs_arr.append([nid, 1, p.global_position.x, p.global_position.y, p.rotation])
			elif p is FireballProjectile:
				var nid := _assign_net_id(p)
				projs_arr.append([nid, 2, p.global_position.x, p.global_position.y, p.rotation])

	var buf := StreamPeerBuffer.new()
	buf.put_32(upgrade_manager.score if upgrade_manager else 0)
	buf.put_u16(clampi(upgrade_manager.current_multiplier if upgrade_manager else 1, 1, 65535))
	buf.put_u16(clampi(upgrade_manager.max_multiplier if upgrade_manager else 1, 1, 65535))
	var c_timer: float = upgrade_manager.combo_timer if upgrade_manager else 0.0
	var c_decay: float = upgrade_manager.COMBO_DECAY_TIME if upgrade_manager else 3.0
	buf.put_u16(clampi(roundi(c_timer * 1000.0), 0, 65535))
	buf.put_u16(clampi(roundi(c_decay * 1000.0), 1, 65535))
	buf.put_u16(_get_unlocked_slots_mask())
	buf.put_u16(clampi(spawner.current_wave if spawner else 1, 1, 65535))
	buf.put_u16(clampi(p1_frags, 0, 65535))
	buf.put_u16(clampi(p2_frags, 0, 65535))

	var p_count: int = clampi(players.size(), 0, 4)
	buf.put_u8(p_count)
	for i in range(p_count):
		var pl: PlayerEntity = players[i]
		if is_instance_valid(pl):
			_write_player_to_buffer(buf, pl)
		else:
			buf.put_16(0); buf.put_16(0); buf.put_16(0); buf.put_16(0); buf.put_16(0)
			buf.put_u16(0); buf.put_u16(100); buf.put_u8(1); buf.put_u8(0); buf.put_32(0); buf.put_32(0)

	for i in range(p_count):
		var pl: PlayerEntity = players[i]
		var pl_ammos: Dictionary = _serialize_player_slot_ammos(pl) if is_instance_valid(pl) else {}
		buf.put_u8(pl_ammos.size())
		for slot_k in pl_ammos.keys():
			buf.put_u8(int(slot_k))
			buf.put_32(int(pl_ammos[slot_k]))

	buf.put_u16(enemies_arr.size())
	for e in enemies_arr:
		buf.put_u32(int(e[0]))
		var v_idx := int(e[8]) if e.size() > 8 else 0
		buf.put_u8((int(e[1]) & 1) | ((int(e[7]) & 1) << 1) | ((v_idx & 3) << 2))
		buf.put_16(clampi(roundi(float(e[2])), -32767, 32767))
		buf.put_16(clampi(roundi(float(e[3])), -32767, 32767))
		buf.put_16(clampi(roundi(float(e[4])), -32767, 32767))
		buf.put_16(clampi(roundi(float(e[5])), -32767, 32767))
		buf.put_16(clampi(roundi(float(e[6]) * 1000.0), -32767, 32767))

	buf.put_u16(objects_arr.size())
	for o in objects_arr:
		buf.put_u32(int(o[0]))
		var okind: int = int(o[1])
		buf.put_u8(okind)
		buf.put_16(clampi(roundi(float(o[2])), -32767, 32767))
		buf.put_16(clampi(roundi(float(o[3])), -32767, 32767))
		if okind == 2:
			buf.put_u16(clampi(roundi(float(o[4]) * 1000.0), 0, 1000))
		else:
			buf.put_u16(int(o[4]))

	buf.put_u16(projs_arr.size())
	for pr in projs_arr:
		buf.put_u32(int(pr[0]))
		buf.put_u8(int(pr[1]))
		buf.put_16(clampi(roundi(float(pr[2])), -32767, 32767))
		buf.put_16(clampi(roundi(float(pr[3])), -32767, 32767))
		buf.put_16(clampi(roundi(wrapf(float(pr[4]), -PI, PI) * 1000.0), -32767, 32767))

	for i in range(p_count):
		var f_val: int = player_frags[i] if i < player_frags.size() else 0
		buf.put_u16(clampi(f_val, 0, 65535))

	nm.send_world_snapshot(buf.data_array)


func _write_player_to_buffer(buf: StreamPeerBuffer, p: PlayerEntity) -> void:
	var wid := "pistol"
	var ammo := WeaponBase.INFINITE_AMMO
	var max_ammo := WeaponBase.INFINITE_AMMO
	var slot := 1
	if p.active_weapon:
		wid = p.active_weapon.weapon_id
		ammo = p.active_weapon.ammo
		max_ammo = p.active_weapon.max_ammo
		if upgrade_manager:
			var s := upgrade_manager.get_slot_for_weapon_id(wid)
			if s > 0:
				slot = s
	var wid_idx: int = maxi(0, NET_WEAPON_IDS.find(wid))
	var flags_slot: int = (int(p.is_dead) & 1) | ((slot & 0x0F) << 1)
	buf.put_16(clampi(roundi(p.global_position.x), -32767, 32767))
	buf.put_16(clampi(roundi(p.global_position.y), -32767, 32767))
	buf.put_16(clampi(roundi(p.velocity.x), -32767, 32767))
	buf.put_16(clampi(roundi(p.velocity.y), -32767, 32767))
	buf.put_16(clampi(roundi(p.facing_direction.angle() * 1000.0), -32767, 32767))
	buf.put_u16(clampi(roundi(p.health), 0, 65535))
	buf.put_u16(clampi(roundi(p.max_health), 1, 65535))
	buf.put_u8(flags_slot)
	buf.put_u8(wid_idx)
	buf.put_32(ammo)
	buf.put_32(max_ammo)


func _serialize_player_slot_ammos(p: PlayerEntity) -> Dictionary:
	var res := {}
	if not upgrade_manager:
		return res
	for w in p.weapons:
		var slot := upgrade_manager.get_slot_for_weapon_id(w.weapon_id)
		if slot > 0:
			res[slot] = w.ammo
	return res


func _get_unlocked_slots_mask() -> int:
	var mask := 1
	if upgrade_manager:
		for slot in range(1, 10):
			if upgrade_manager.is_slot_unlocked(slot):
				mask |= (1 << (slot - 1))
	return mask


# --- Client: Apply Authoritative Snapshots & Events ---

func _on_world_snapshot_received(raw_snap: Variant) -> void:
	if not is_inside_tree() or is_game_over:
		return

	var snap: Dictionary = {}
	if raw_snap is PackedByteArray:
		snap = _decode_snapshot_buffer(raw_snap as PackedByteArray)
	elif raw_snap is Dictionary:
		snap = raw_snap as Dictionary
	else:
		return

	var p_dicts: Array = snap.get("players", [])
	if p_dicts.is_empty():
		if snap.has("p1") and not snap["p1"].is_empty():
			p_dicts.append(snap["p1"])
		if snap.has("p2") and not snap["p2"].is_empty():
			p_dicts.append(snap["p2"])

	var local_arr_idx := _get_local_player_index() - 1
	for i in range(mini(players.size(), p_dicts.size())):
		var pl := players[i]
		var pd: Dictionary = p_dicts[i]
		if not is_instance_valid(pl) or pd.is_empty():
			continue
		pl.apply_network_state(
			Vector2(float(pd["x"]), float(pd["y"])),
			Vector2(float(pd["vx"]), float(pd["vy"])),
			float(pd["ang"]),
			float(pd["hp"]),
			float(pd["mhp"]),
			bool(pd["dead"]),
			str(pd["wid"]),
			int(pd["ammo"]),
			int(pd["mammo"])
		)
		if i == local_arr_idx and hud and is_instance_valid(hud):
			var is_inf := (int(pd["mammo"]) >= WeaponBase.INFINITE_AMMO)
			var slot_idx := int(pd.get("slot", 1))
			var w_name: String = str(pd["wid"]).capitalize()
			if upgrade_manager and upgrade_manager.SLOT_CONFIG.has(slot_idx):
				w_name = str(upgrade_manager.SLOT_CONFIG[slot_idx]["name"])
			hud.set_weapon(w_name, int(pd["ammo"]), int(pd["mammo"]), is_inf)
			hud.select_weapon_slot(slot_idx)

	_apply_client_hud_snapshot(snap)
	_apply_client_enemies(snap.get("en", []))
	_apply_client_objects(snap.get("obj", []))
	_apply_client_projectiles(snap.get("prj", []))
	_update_spectator_state()


func _decode_snapshot_buffer(bytes: PackedByteArray) -> Dictionary:
	var buf := StreamPeerBuffer.new()
	buf.data_array = bytes
	if bytes.size() < 21:
		return {}
	var score_val := buf.get_32()
	var mult_val := buf.get_u16()
	var max_mult_val := buf.get_u16()
	var c_timer := float(buf.get_u16()) / 1000.0
	var c_decay := float(buf.get_u16()) / 1000.0
	var unlocked_mask := buf.get_u16()
	var wave_val := buf.get_u16()
	var p1_f := buf.get_u16()
	var p2_f := buf.get_u16()

	var p_count := buf.get_u8()
	var p_dicts: Array[Dictionary] = []
	for _i in range(p_count):
		var px := float(buf.get_16())
		var py := float(buf.get_16())
		var pvx := float(buf.get_16())
		var pvy := float(buf.get_16())
		var pang := float(buf.get_16()) / 1000.0
		var php := float(buf.get_u16())
		var pmhp := float(buf.get_u16())
		var flags_slot := buf.get_u8()
		var pdead := (flags_slot & 1) != 0
		var pslot := (flags_slot >> 1) & 0x0F
		var wid_idx := buf.get_u8()
		var pwid: String = NET_WEAPON_IDS[wid_idx] if wid_idx < NET_WEAPON_IDS.size() else "pistol"
		var pammo := buf.get_32()
		var pmammo := buf.get_32()
		p_dicts.append({
			"x": px, "y": py, "vx": pvx, "vy": pvy, "ang": pang,
			"hp": php, "mhp": pmhp, "dead": pdead, "wid": pwid,
			"ammo": pammo, "mammo": pmammo, "slot": pslot
		})

	var p_ammos: Array[Dictionary] = []
	for _i in range(p_count):
		var am_dict := {}
		var ammo_cnt := buf.get_u8()
		for _j in range(ammo_cnt):
			var sl := buf.get_u8()
			var am := buf.get_32()
			am_dict[sl] = am
		p_ammos.append(am_dict)

	var enemies_arr: Array = []
	var en_cnt := buf.get_u16()
	for _i in range(en_cnt):
		var nid := buf.get_u32()
		var kd := buf.get_u8()
		var kind := kd & 1
		var dead := (kd & 2) != 0
		var v_idx := (kd >> 2) & 3
		var variant_str := "normal"
		if v_idx == 1:
			variant_str = "runner"
		elif v_idx == 2:
			variant_str = "brute"
		var ex := float(buf.get_16())
		var ey := float(buf.get_16())
		var evx := float(buf.get_16())
		var evy := float(buf.get_16())
		var eang := float(buf.get_16()) / 1000.0
		enemies_arr.append([nid, kind, ex, ey, evx, evy, eang, dead, variant_str])

	var objects_arr: Array = []
	var obj_cnt := buf.get_u16()
	for _i in range(obj_cnt):
		var nid := buf.get_u32()
		var kind := buf.get_u8()
		var ox := float(buf.get_16())
		var oy := float(buf.get_16())
		var st_raw := buf.get_u16()
		var st_val: Variant = (float(st_raw) / 1000.0) if kind == 2 else st_raw
		objects_arr.append([nid, kind, ox, oy, st_val])

	var projs_arr: Array = []
	var prj_cnt := buf.get_u16()
	for _i in range(prj_cnt):
		var nid := buf.get_u32()
		var kind := buf.get_u8()
		var prx := float(buf.get_16())
		var pry := float(buf.get_16())
		var prot := float(buf.get_16()) / 1000.0
		projs_arr.append([nid, kind, prx, pry, prot])

	var p_frags_arr: Array[int] = [p1_f, p2_f, 0, 0]
	if buf.get_available_bytes() >= p_count * 2:
		for i in range(p_count):
			var f_val := buf.get_u16()
			if i < p_frags_arr.size():
				p_frags_arr[i] = f_val

	return {
		"players": p_dicts,
		"p1": p_dicts[0] if p_dicts.size() >= 1 else {},
		"p2": p_dicts[1] if p_dicts.size() >= 2 else {},
		"p_ammos": p_ammos,
		"p2_ammos": p_ammos[1] if p_ammos.size() >= 2 else {},
		"p_frags": p_frags_arr,
		"score": score_val,
		"mult": mult_val,
		"max_mult": max_mult_val,
		"c_timer": c_timer,
		"c_decay": c_decay,
		"unlocked": unlocked_mask,
		"wave": wave_val,
		"p1_f": p1_f,
		"p2_f": p2_f,
		"en": enemies_arr,
		"obj": objects_arr,
		"prj": projs_arr,
	}


func _apply_client_hud_snapshot(snap: Dictionary) -> void:
	var score_val := int(snap.get("score", 0))
	var mult_val := int(snap.get("mult", 1))
	var max_mult_val := int(snap.get("max_mult", 1))
	var c_timer := float(snap.get("c_timer", 0.0))
	var c_decay := float(snap.get("c_decay", 3.0))
	var unlocked_mask := int(snap.get("unlocked", 1))
	var wave_val := int(snap.get("wave", 1))

	if upgrade_manager and is_instance_valid(upgrade_manager):
		upgrade_manager.score = score_val
		upgrade_manager.current_multiplier = mult_val
		upgrade_manager.max_multiplier = max_mult_val
		upgrade_manager.combo_timer = c_timer
		upgrade_manager.COMBO_DECAY_TIME = c_decay
		for slot in range(1, 10):
			upgrade_manager.unlocked_slots[slot] = (unlocked_mask & (1 << (slot - 1))) != 0

	var snap_frags: Array = snap.get("p_frags", [])
	for i in range(mini(snap_frags.size(), player_frags.size())):
		player_frags[i] = int(snap_frags[i])

	if not hud or not is_instance_valid(hud):
		return

	if is_deathmatch:
		var p1_f := int(snap.get("p1_f", 0))
		var p2_f := int(snap.get("p2_f", 0))
		if p1_f != p1_frags or p2_f != p2_frags:
			p1_frags = p1_f
			p2_frags = p2_f
			hud.update_deathmatch_frags(p1_frags, p2_frags)
	else:
		if hud.current_score != score_val or hud.current_multiplier != mult_val:
			hud.set_score(score_val, mult_val)

		if unlocked_mask != _net_last_unlocked_mask:
			_net_last_unlocked_mask = unlocked_mask
			for slot in range(1, 10):
				var is_unl := (unlocked_mask & (1 << (slot - 1))) != 0
				hud.set_slot_unlocked(slot, is_unl)

		if wave_val != _net_last_wave:
			_net_last_wave = wave_val
			hud.set_wave(wave_val)

	var local_arr_idx := _get_local_player_index() - 1
	var p_ammos_arr: Array = snap.get("p_ammos", [])
	var local_ammos: Dictionary = {}
	if local_arr_idx >= 0 and local_arr_idx < p_ammos_arr.size():
		local_ammos = p_ammos_arr[local_arr_idx]
	elif snap.has("p2_ammos"):
		local_ammos = snap.get("p2_ammos", {})

	for slot in range(1, 10):
		if (unlocked_mask & (1 << (slot - 1))) == 0:
			hud.set_slot_ammo(slot, "-")
		elif slot == 1:
			hud.set_slot_ammo(1, "INF")
		elif local_ammos.has(slot):
			hud.set_slot_ammo(slot, str(int(local_ammos[slot])))
	_update_lan_hud_strip()


func _apply_client_enemies(enemies_arr: Array) -> void:
	var seen_ids: Dictionary = {}
	var container := _get_entities_container()

	for entry in enemies_arr:
		var nid := int(entry[0])
		var kind := int(entry[1])
		var pos := Vector2(float(entry[2]), float(entry[3]))
		var vel := Vector2(float(entry[4]), float(entry[5]))
		var ang := float(entry[6])
		var dead := bool(entry[7])
		var variant_str: String = str(entry[8]) if entry.size() > 8 else "normal"
		seen_ids[nid] = true

		var enemy: CreatureBase = _net_enemies.get(nid, null)
		if not is_instance_valid(enemy):
			if dead:
				continue
			enemy = (devil_scene.instantiate() if kind == 1 else zombie_scene.instantiate()) as CreatureBase
			if not enemy:
				continue
			enemy.global_position = pos
			enemy.set_physics_process(false)
			if container:
				container.add_child(enemy)
			else:
				add_child(enemy)
			if kind == 0 and enemy.has_method("apply_variant"):
				enemy.apply_variant(variant_str)
			if enemy.collision_shape:
				enemy.collision_shape.set_deferred("disabled", true)
			enemy.set_meta("net_target_pos", pos)
			_net_enemies[nid] = enemy
		elif kind == 0 and "zombie_variant" in enemy and str(enemy.zombie_variant) != variant_str:
			if enemy.has_method("apply_variant"):
				enemy.apply_variant(variant_str)

		enemy.set_meta("net_target_pos", pos)
		enemy.velocity = vel
		enemy.facing_direction = Vector2.from_angle(ang)
		if dead and not enemy.is_dead:
			enemy.is_dead = true
			enemy.velocity = Vector2.ZERO
			if enemy.collision_shape:
				enemy.collision_shape.set_deferred("disabled", true)
			enemy._play_death_animation()

	for nid in _net_enemies.keys():
		if not seen_ids.has(nid):
			var stale = _net_enemies[nid]
			_net_enemies.erase(nid)
			if is_instance_valid(stale) and not stale.is_dead:
				stale.queue_free()


func _apply_client_objects(objects_arr: Array) -> void:
	var seen_ids: Dictionary = {}
	var container := _get_entities_container()

	for entry in objects_arr:
		var nid := int(entry[0])
		var kind := int(entry[1])
		var pos := Vector2(float(entry[2]), float(entry[3]))
		var state_val = entry[4]
		seen_ids[nid] = true

		var obj: Node2D = _net_objects.get(nid, null)
		if not is_instance_valid(obj):
			if kind == 0:
				obj = barrel_scene.instantiate() as Node2D
			elif kind == 1:
				obj = mine_scene.instantiate() as Node2D
			elif kind == 2:
				obj = fake_wall_scene.instantiate() as Node2D
			elif kind == 3 and supply_pickup_scene:
				obj = supply_pickup_scene.instantiate() as Node2D
				if obj is SupplyPickup:
					(obj as SupplyPickup).is_network_puppet = true
			if not obj:
				continue
			obj.global_position = pos
			obj.set_physics_process(false)
			if obj is Area2D:
				(obj as Area2D).monitoring = false
				(obj as Area2D).monitorable = false
			var target_parent: Node2D = _get_collectables_container() if kind == 3 else container
			if target_parent:
				target_parent.add_child(obj)
			else:
				add_child(obj)
			_net_objects[nid] = obj

		obj.global_position = pos
		if kind == 1 and obj is ProximityMine:
			var st := int(state_val)
			var armed := (st & 1) != 0
			var trig := (st & 2) != 0
			if armed and not obj.is_armed:
				obj.is_armed = true
				if obj.armed_indicator:
					obj.armed_indicator.color = Color(1.0, 0.1, 0.1, 1.0)
				if obj.mine_sprite:
					var armed_tex = load("res://assets/sprites/objects/mine_armed.png")
					if armed_tex:
						obj.mine_sprite.texture = armed_tex
			if trig and obj.mine_sprite:
				var blink := (int(Time.get_ticks_msec() / 66) % 2 == 0)
				obj.mine_sprite.modulate = Color(1.5, 0.3, 0.3, 1.0) if blink else Color.WHITE
		elif kind == 2 and obj is FakeWall:
			var ratio := float(state_val)
			if obj.visual_root:
				obj.visual_root.modulate = Color(1.0, ratio, ratio, 1.0)
		elif kind == 3 and obj is SupplyPickup:
			var st := int(state_val)
			var avail := (st & 1) != 0
			var alpha_val := clampf(float(st >> 1) / 1000.0, 0.0, 1.0)
			(obj as SupplyPickup).is_available = avail
			obj.visible = avail
			obj.modulate.a = alpha_val

	for nid in _net_objects.keys():
		if not seen_ids.has(nid):
			var stale = _net_objects[nid]
			_net_objects.erase(nid)
			if is_instance_valid(stale):
				stale.queue_free()


func _apply_client_projectiles(projs_arr: Array) -> void:
	var seen_ids: Dictionary = {}
	var parent_node := projectiles if projectiles else self

	for entry in projs_arr:
		var nid := int(entry[0])
		var kind := int(entry[1])
		var pos := Vector2(float(entry[2]), float(entry[3]))
		var rot := float(entry[4])
		seen_ids[nid] = true

		var prj: Node2D = _net_projectiles.get(nid, null)
		if not is_instance_valid(prj):
			if kind == 0:
				prj = grenade_scene.instantiate() as Node2D
			elif kind == 1:
				prj = rocket_scene.instantiate() as Node2D
			elif kind == 2:
				prj = fireball_scene.instantiate() as Node2D
			if not prj:
				continue
			prj.global_position = pos
			prj.set_physics_process(false)
			if prj is Area2D:
				(prj as Area2D).monitoring = false
				(prj as Area2D).monitorable = false
			parent_node.add_child(prj)
			_net_projectiles[nid] = prj

		prj.global_position = pos
		if kind == 0 and "visual_root" in prj and prj.visual_root:
			prj.visual_root.rotation = rot
		elif kind == 1:
			prj.rotation = rot
			if "smoke_effect" in prj and prj.smoke_effect and is_instance_valid(prj.smoke_effect):
				prj.smoke_effect.global_position = pos - Vector2.from_angle(rot) * 12.0
		elif kind == 2:
			prj.rotation = rot
			var spr = prj.get_node_or_null("VisualRoot/Sprite2D")
			if spr:
				spr.rotation += 0.3

	for nid in _net_projectiles.keys():
		if not seen_ids.has(nid):
			var stale = _net_projectiles[nid]
			_net_projectiles.erase(nid)
			if is_instance_valid(stale):
				if "smoke_effect" in stale and stale.smoke_effect and is_instance_valid(stale.smoke_effect):
					if stale.smoke_effect.has_method("stop_emitting"):
						stale.smoke_effect.stop_emitting()
				stale.queue_free()


func _interpolate_client_puppets(delta: float) -> void:
	for nid in _net_enemies.keys():
		var enemy = _net_enemies[nid]
		if not is_instance_valid(enemy) or enemy.is_dead:
			continue
		if enemy.has_meta("net_target_pos"):
			var tgt: Vector2 = enemy.get_meta("net_target_pos")
			if enemy.global_position.distance_to(tgt) > 64.0:
				enemy.global_position = tgt
			else:
				enemy.global_position = enemy.global_position.lerp(tgt, clampf(delta * 20.0, 0.0, 1.0))


func _on_world_event_received(event_name: String, payload: Dictionary) -> void:
	if not is_inside_tree() or is_game_over:
		return

	match event_name:
		"bullet_fx":
			if bullet_scene and projectiles:
				var b = bullet_scene.instantiate() as BulletProjectile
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
			if explosion_fx_scene and projectiles:
				var fx = explosion_fx_scene.instantiate() as ExplosionFX
				fx.global_position = payload.get("pos", Vector2.ZERO)
				fx.max_radius = float(payload.get("rad", 64.0))
				fx.duration = float(payload.get("dur", 0.55))
				fx.particle_count = int(payload.get("pc", 8))
				fx.is_mid_air = bool(payload.get("mid", false))
				fx.spawn_scorch = bool(payload.get("scorch", true))
				projectiles.add_child(fx)
		"blood_fx":
			var container := _get_entities_container()
			var p_node: Node = container if container else self
			if bool(payload.get("pool", false)):
				if blood_pool_scene:
					var pool = blood_pool_scene.instantiate()
					pool.global_position = payload.get("pos", Vector2.ZERO)
					p_node.add_child(pool)
			else:
				if blood_splat_scene:
					var splat = blood_splat_scene.instantiate()
					splat.global_position = payload.get("pos", Vector2.ZERO)
					if splat.has_method("init_splat"):
						splat.init_splat(payload.get("dir", Vector2.ZERO))
					p_node.add_child(splat)
		"enemy_attack":
			var nid := int(payload.get("id", -1))
			var enemy = _net_enemies.get(nid, null)
			if is_instance_valid(enemy):
				if enemy.has_signal("fireball_shot") and int(payload.get("kind", 0)) == 1:
					enemy.fireball_shot.emit(null)
				elif enemy.has_signal("attacked_target"):
					enemy.attacked_target.emit(null, 0.0)
		"hud_msg":
			if hud and is_instance_valid(hud):
				var kind := str(payload.get("kind", "info"))
				var txt := str(payload.get("text", ""))
				if kind == "upgrade":
					hud.add_message_upgrade(txt)
				elif kind == "critical":
					hud.add_message_critical(txt)
				else:
					hud.add_message_info(txt)
		"pickup_msg":
			if hud and is_instance_valid(hud) and int(payload.get("slot", -1)) == _get_local_player_index():
				var txt := str(payload.get("text", ""))
				if not txt.is_empty():
					hud.add_message_upgrade(txt)
		"sfx":
			if has_node("/root/SoundManager"):
				var sid := str(payload.get("id", ""))
				if not sid.is_empty():
					get_node("/root/SoundManager").play_sound(sid, 1.0)


func _on_match_ended_received(reason: String, p1_score: int, p2_score: int, winner_idx: int, total_kills_val: int, wave_val: int) -> void:
	if hud and is_instance_valid(hud) and hud.game_over_overlay and hud.game_over_overlay.visible:
		return
	is_game_over = true
	if has_node("/root/GameManager"):
		var gm = get_node("/root/GameManager")
		gm.set_scores(p1_score, p2_score)
		gm.winner_index = winner_idx
		gm.total_kills = total_kills_val
		gm.current_wave = wave_val
		game_over.emit(reason)
		if reason == "player dead":
			_show_game_over_overlay(p1_score + p2_score, total_kills_val, wave_val, true)
			gm.set_debrief_pending(reason)
		else:
			gm.on_world_complete(reason)
	elif reason == "player dead":
		game_over.emit(reason)
		_show_game_over_overlay(p1_score + p2_score, total_kills_val, wave_val, true)
