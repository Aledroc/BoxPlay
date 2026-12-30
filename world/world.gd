class_name WorldScene
extends Node2D

## Lightweight base scene for the "operations" system.
##
## The classic room-based combat mode (room maps, waves, DeathMatch and the
## UpgradeManager) is gone: the operation scene
## (res://world/missions/mission_world.gd extends WorldScene) spawns its own
## waves, enemies and tasks.
##
## What is left in the base:
##   * the room (current_room) and its bounds, used to clamp the camera,
##   * the players (players) with their died / health_changed /
##     active_weapon_changed subscriptions,
##   * the combat HUD (res://ui/hud.tscn) and its updates,
##   * camera, spectator mode, run end and the debrief screen,
##   * the LAN exchange: the host pushes a snapshot 25 times per second, the
##     client sends its input back.
##
## Snapshot format (matches NetworkManager, do not change it):
##   {"k": "mission",
##    "en": [[id:int, kind:String, x:float, y:float, hp:float], ...],
##    "ob": [[id:int, kind:String, x:float, y:float], ...],
##    "pj": [[id:int, x:float, y:float], ...],
##    "pl": [[slot:int, x:float, y:float, aim_x:float, aim_y:float], ...],
##    "ms": {"phase": String, "station": int, "status": String,
##           "progress": float, "modifiers": Array, "done": bool}}
##
## Extension points for the operation scene:
##   * get_mission_state()  - the "ms" block of the snapshot,
##   * mission_state        - the same, but as a plain dictionary to fill in,
##   * net_object_scenes    - kind -> PackedScene for props of the operation,
##   * collect_run_stats()  - the numbers shown on the debrief screen,
##   * _create_net_enemy() / _create_net_object() / _create_net_projectile()
##                           - what the client spawns out of a snapshot.

signal game_over(reason: String)

# =============================================================================
# SCENE NODES
# =============================================================================

@onready var entities: Node2D = get_node_or_null("Entities")
@onready var projectiles: Node2D = get_node_or_null("Projectiles")
@onready var collectables: Node2D = get_node_or_null("Collectables")
@onready var camera: Camera2D = get_node_or_null("Camera2D")

# =============================================================================
# PUBLIC STATE
# =============================================================================

var current_room: RoomBase = null
var players: Array[PlayerEntity] = []
var hud: InGameHUD = null
var upgrade_manager: UpgradeManager = null # the operation has no economy yet
var is_game_over: bool = false
var spectator_target: PlayerEntity = null

## The operation points the camera at the task for a moment, so the squad
## sees where it has to go.
var camera_look_target: Vector2 = Vector2.ZERO
var camera_look_time: float = 0.0
var camera_look_duration: float = 0.0



## The operation writes its own state here (phase, station, modifiers).
## It is sent to the clients inside the "ms" block of the snapshot.
var mission_state: Dictionary = {}

## kind -> PackedScene. The operation registers its own props here so the
## client can rebuild them out of a snapshot ("jeep", "flag", ...).
var net_object_scenes: Dictionary = {}
var _net_vehicle_pilots:Dictionary={}
var _leaving_world:=false
# Low-volume, short-lived presentation events also ride the next world
# snapshots. This avoids a reliable-channel backlog hiding a confirmed
# impact during a slow client's mission load.
signal mech_presentation_replayed(event_name:String,payload:Dictionary)
const MECH_FX_RECORD:=9
var _mech_fx_next:=0
var _mech_fx_recent:Array[Dictionary]=[]
var _mech_fx_seen:Dictionary={}
var _mech_fx_last:=0


## Run counters. The base counts the kills of everything it sees dying,
## the operation may add to them.
var run_kills: int = 0
var run_score: int = 0
var run_station: int = 1

# =============================================================================
# CONSTANTS & PRELOADS
# =============================================================================

const ExplosionHelper = preload("res://weapons/explosion_helper.gd")
const SNAPSHOT_INTERVAL: float = 1.0 / 25.0
const MAX_PLAYERS: int = 4
const DEFAULT_SPAWN: Vector2 = Vector2(160.0, 240.0)
## The colour behind the strip of the operation: dark jungle, not a grey
## screen.
const DARK_COLOR: Color = Color(0.05, 0.07, 0.04, 1.0)

var player_scene: PackedScene = preload("res://entities/player.tscn")
var hud_scene: PackedScene = null
var zombie_scene: PackedScene = preload("res://entities/zombie.tscn")
var devil_scene: PackedScene = preload("res://entities/devil.tscn")
var barrel_scene: PackedScene = preload("res://objects/barrel.tscn")
var mine_scene: PackedScene = preload("res://objects/mine.tscn")
var supply_pickup_scene: PackedScene = preload("res://objects/supply_pickup.tscn")

# =============================================================================
# INTERNAL STATE
# =============================================================================

var _bg_backdrop: CanvasLayer = null
var _last_camera_target: Vector2 = Vector2.ZERO
var _net_hooks_connected: bool = false
var _net_snapshot_accum: float = 0.0
var _net_registry_timer: float = 0.0
var _net_registry_dirty: bool = true
const NET_ENEMY_KINDS: Array[String] = [
	"zombie", "runner", "brute", "devil", "runner_special",
	"screamer", "spitter", "swamper", "bomber", "tank", "queen",
	"sov_rifle","sov_scout","sov_radio","sov_guard","sov_officer","sov_dog","sov_tank","sov_air",
	"vn_bamboo","vn_shadow","vn_weaver","vn_magpie","vn_thunder","vn_gong","vn_elder",
]
const NET_PROJ_PATHS: Array[String] = [
	"res://assets/sprites/weapons/bullet_projectile.svg",
]

var _snapshot_tick: int = 0
var _last_applied_snapshot_tick: int = 0
var _client_input_sequence:int=0
var _last_remote_shot:Dictionary={}
var _next_net_id: int = 1
var _net_enemies: Dictionary = {}     # net id -> Node2D
var _net_objects: Dictionary = {}     # net id -> Node2D
var _net_projectiles: Dictionary = {} # net id -> Node2D
var _net_kinds: Dictionary = {}       # net id -> String
var _net_enemy_targets: Dictionary = {}   # net id -> {"pos": Vector2, "vel": Vector2}
var _net_proj_targets: Dictionary = {}    # net id -> {"pos": Vector2, "vel": Vector2}
var _net_last_enemy_mask: Dictionary = {} # net id -> int
var _net_last_enemy_state: Dictionary = {} # net id -> Array [pos_x, pos_y, hp, mask, pose_sig]
var _net_last_obj_sig: Dictionary = {}    # net id -> Array
var _net_jitter_ema: float = 0.0
var _net_loss_ema: float = 0.0
var _time_since_last_snap: float = 0.0
var _snapshot_retry_accum: float = 0.0
var _enemy_rewind_history: Array[Dictionary] = []
var _enemy_rewind_time: float = 0.0
var _last_broadcast_msec: int = 0
var _prop_cache: Dictionary = {}

# =============================================================================
# LIFECYCLE
# =============================================================================

func _ready() -> void:
	add_child(preload("res://effects/blood_receivers.gd").new())
	_ensure_dark_backdrop()
	RenderingServer.set_default_clear_color(DARK_COLOR)

	if has_node("/root/GameManager"):
		var gm = get_node("/root/GameManager")
		gm.current_world = self
		if get_tree() and get_tree().current_scene == self:
			if gm.current_state != GameManager.State.RUN_WORLD and gm.current_state != GameManager.State.INIT_WORLD:
				gm.change_state(GameManager.State.INIT_WORLD)
		gm.world_started.emit(self)

	# The room always comes from the caller: the operation passes its own
	# strip in setup_world(), the old default room is gone for good.


func _process(delta: float) -> void:
	_update_spectator_state()
	_update_net_interpolation(delta)


func _update_net_interpolation(delta: float) -> void:
	_time_since_last_snap += delta
	var badness := clampf(_net_loss_ema * 2.5 + _net_jitter_ema * 12.0, 0.0, 1.0)
	var smooth_rate := lerpf(18.0, 8.5, badness)
	var alpha := 1.0 - exp(-smooth_rate * delta)
	var stale := minf(_time_since_last_snap, 0.28)
	var extrap_scale := stale * exp(-4.0 * stale)
	for id in _net_enemy_targets.keys():
		var node = _net_enemies.get(id, null)
		if not is_instance_valid(node):
			_net_enemy_targets.erase(id)
			continue
		var target: Dictionary = _net_enemy_targets[id]
		var vel: Vector2 = target.get("vel", Vector2.ZERO)
		var extrap := vel * extrap_scale
		if extrap.length_squared() > 90.0 * 90.0:
			extrap = extrap.normalized() * 90.0
		var tpos: Vector2 = target["pos"] + extrap
		node.global_position = node.global_position.lerp(tpos, alpha)
	for id in _net_proj_targets.keys():
		var node = _net_projectiles.get(id, null)
		if not is_instance_valid(node):
			_net_proj_targets.erase(id)
			continue
		var target: Dictionary = _net_proj_targets[id]
		var tpos: Vector2 = target["pos"]
		node.global_position = node.global_position.lerp(tpos, alpha)


func _get_snapshot_interval() -> float:
	if is_inside_tree() and has_node("/root/GameManager"):
		var gm = get_node("/root/GameManager")
		if gm.has_method("is_poor_connection") and bool(gm.is_poor_connection()):
			return SNAPSHOT_INTERVAL * 1.75
	return SNAPSHOT_INTERVAL


func _physics_process(delta: float) -> void:
	_update_camera(delta, false)
	if is_game_over or not _is_lan_active():
		return
	if _is_lan_host():
		var interval := _get_snapshot_interval()
		_net_snapshot_accum += delta
		if _net_snapshot_accum >= (interval - 0.001):
			_net_snapshot_accum = fmod(_net_snapshot_accum, interval)
			_broadcast_world_snapshot()
	elif _is_lan_client():
		_send_local_client_input()
		if _time_since_last_snap > 2.0:
			_snapshot_retry_accum += delta
			if _snapshot_retry_accum >= 2.0:
				_snapshot_retry_accum = 0.0
				var nm := get_node_or_null("/root/NetworkManager")
				if nm and nm.has_method("request_world_snapshot"):
					nm.request_world_snapshot()
		else:
			_snapshot_retry_accum = 0.0


func _unhandled_input(event: InputEvent) -> void:
	if is_game_over:
		return
	var tree := get_tree()
	if tree and tree.paused:
		return
	if hud and is_instance_valid(hud) and hud.is_paused:
		return
	if not is_spectating():
		return
	var direction:=_spectator_cycle_direction(event)
	if direction==0:return
	cycle_spectated_player(direction)
	get_viewport().set_input_as_handled()


# Shared viewer-only bindings. The operation must forward these before
# any of its own ordinary input handlers, while a living local actor keeps
# its existing controls. The return value also distinguishes repeat/release.
func _spectator_cycle_direction(event:InputEvent)->int:
	if event is InputEventMouseButton:
		return 1 if event.pressed and event.button_index==MOUSE_BUTTON_LEFT else 0
	if not event is InputEventKey or not event.pressed or event.echo:return 0
	if event.keycode in [KEY_Q,KEY_LEFT] or event.physical_keycode in [KEY_Q,KEY_LEFT]:return -1
	if event.keycode in [KEY_E,KEY_RIGHT] or event.physical_keycode in [KEY_E,KEY_RIGHT]:return 1
	return 0


func _ensure_dark_backdrop() -> void:
	if _bg_backdrop and is_instance_valid(_bg_backdrop):
		return
	_bg_backdrop = CanvasLayer.new()
	_bg_backdrop.name = "DarkBackdrop"
	_bg_backdrop.layer = -100
	var rect := ColorRect.new()
	rect.color = DARK_COLOR
	rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bg_backdrop.add_child(rect)
	add_child(_bg_backdrop)


# =============================================================================
# SETUP
# =============================================================================

## Builds the world: the room, the players, the HUD and the LAN hooks.
## A null room scene keeps the room that was set from the outside.
func setup_world(room_scene: PackedScene, p_count: int = 1) -> void:
	_ensure_dark_backdrop()
	_clear_previous_world_state(room_scene != null)
	is_game_over = false
	spectator_target = null
	run_kills = 0
	run_score = 0
	run_station = 1
	mission_state = {}
	_prop_cache.clear()

	# Only the players that really joined take part: a single player plays
	# alone, the lobby host must not walk around as a second body.
	if _is_lan_active() and has_node("/root/NetworkManager"):
		var nm = get_node("/root/NetworkManager")
		var peers: int = int(nm.get_connected_peer_count())
		if peers > 0:
			p_count = clampi(peers + 1, 2, MAX_PLAYERS)

	# The room: null means "keep the one that is already here".
	if room_scene != null:
		var room := room_scene.instantiate() as RoomBase
		if room:
			current_room = room
			add_child(current_room)
			move_child(current_room, 0) # behind the entities
		else:
			current_room = null

	if current_room == null:
		push_warning("WorldScene: no room - the camera is not clamped to a level.")

	_spawn_players(p_count)

	# LAN: the client only moves puppets, the host drives the remote players.
	if _is_lan_client():
		for p in players:
			if is_instance_valid(p):
				p.is_network_puppet = true
				p.is_local_network_player=p==_get_local_player()
	elif _is_lan_host():
		for p in players:
			if is_instance_valid(p) and p.player_index >= 2:
				p.is_remote_controlled = true

	_update_camera(1.0, true)
	# The camera of the lobby may still be the current one when the world
	# starts: the camera of the world has to take over.
	# TEMP-OFF _ensure_camera_current()
	_setup_hud(p_count)
	_sync_local_player_hud()
	_setup_network_world_hooks()

	if _is_lan_host():
		call_deferred("_broadcast_world_snapshot")


func _clear_previous_world_state(clear_room: bool) -> void:
	for p in players:
		if not is_instance_valid(p):
			continue
		if p.died.is_connected(_on_player_died):
			p.died.disconnect(_on_player_died)
		if p.health_changed.is_connected(_on_player_health_changed):
			p.health_changed.disconnect(_on_player_health_changed)
		if p.active_weapon_changed.is_connected(_on_player_weapon_changed):
			p.active_weapon_changed.disconnect(_on_player_weapon_changed)
		_free_node(p)
	players.clear()

	_clear_container(entities)
	_clear_container(projectiles)
	_clear_container(collectables)

	spectator_target = null
	_net_enemies.clear()
	_net_objects.clear()
	_net_projectiles.clear()
	_net_kinds.clear()
	_net_enemy_targets.clear()
	_net_proj_targets.clear()
	_net_last_enemy_mask.clear()
	_net_last_enemy_state.clear()
	_net_last_obj_sig.clear()
	_enemy_rewind_history.clear()
	_enemy_rewind_time = 0.0
	_last_applied_snapshot_tick = 0
	_next_net_id = 1
	_net_snapshot_accum = 0.0
	_client_input_sequence=0
	_last_remote_shot.clear()

	if hud and is_instance_valid(hud):
		hud.queue_free()
		hud = null

	if clear_room and current_room and is_instance_valid(current_room):
		_free_node(current_room)
		current_room = null


func _clear_container(container: Node) -> void:
	if container == null or not is_instance_valid(container):
		return
	for child in container.get_children():
		_free_node(child)


## Leaves the tree at once and frees the node at the end of the frame.
func _free_node(node: Node) -> void:
	if node == null or not is_instance_valid(node):
		return
	var parent := node.get_parent()
	if parent:
		parent.remove_child(node)
	node.queue_free()


func dispose() -> void:
	_disconnect_network_world_hooks()
	_clear_previous_world_state(true)
	_net_hooks_connected = false


# =============================================================================
# PLAYERS
# =============================================================================

func _spawn_players(count: int) -> void:
	var p_count := clampi(count, 1, MAX_PLAYERS)
	var slots:Array[int]=[]
	if _is_lan_active():
		var nm:=get_node("/root/NetworkManager")
		for info in nm.get_sorted_roster():
			var slot:=int(info.get("slot",0))
			if slot in range(1,MAX_PLAYERS+1) and not slots.has(slot):slots.append(slot)
	if slots.is_empty():
		for i in p_count:slots.append(i+1)
	for slot in slots:_spawn_player_for_slot(slot)

# Runtime roster changes create just the newly admitted presentation actor.
func _spawn_player_for_slot(slot:int)->PlayerEntity:
	if slot<1 or slot>MAX_PLAYERS:return null
	var existing:=_get_player_by_index(slot)
	if is_instance_valid(existing):return existing
	var container:Node=entities if entities!=null else self
	var pl:=player_scene.instantiate() as PlayerEntity
	if not pl:return null
	pl.player_index=slot
	if self is MissionWorld and _is_lan_active():
		pl.use_operation_upgrade_levels=true
		pl.operation_upgrade_levels=get_node("/root/NetworkManager").get_operation_upgrade_levels(slot)
		pl.operation_weapon_branches=get_node("/root/NetworkManager").get_operation_weapon_branches(slot)
	if _is_lan_client():
		pl.is_network_puppet=true
		pl.is_local_network_player=slot==int(get_node("/root/NetworkManager").get_local_player_index())
	elif _is_lan_host() and slot>=2:pl.is_remote_controlled=true
	container.add_child(pl)
	pl.global_position=_player_spawn_position(slot)
	_apply_roster_profile(pl)
	pl.died.connect(_on_player_died)
	pl.health_changed.connect(_on_player_health_changed)
	pl.active_weapon_changed.connect(_on_player_weapon_changed)
	pl.confirmed_shot.connect(_on_confirmed_player_shot)
	if pl.active_weapon:pl.active_weapon.ammo_changed.connect(_on_weapon_ammo_changed)
	players.append(pl)
	return pl


func _player_spawn_position(slot_idx: int) -> Vector2:
	if current_room and is_instance_valid(current_room):
		return current_room.get_player_spawn_position(slot_idx)
	return DEFAULT_SPAWN + Vector2(72.0 * float(slot_idx - 1), 0.0)


## The lobby sends the names and the skins of the players, use them.
func _apply_roster_profile(pl: PlayerEntity) -> void:
	if not _is_lan_active() or not has_node("/root/NetworkManager"):
		return
	var nm = get_node("/root/NetworkManager")
	if not nm.has_method("get_sorted_roster"):
		return
	for entry in nm.get_sorted_roster():
		if int(entry.get("slot", 0)) != pl.player_index:
			continue
		var p_name := str(entry.get("name", ""))
		if not p_name.is_empty():
			pl.player_name = p_name
		var skin := str(entry.get("skin", ""))
		if not skin.is_empty():
			pl.skin_id = skin
		return


func get_alive_players() -> Array[PlayerEntity]:
	var out: Array[PlayerEntity] = []
	for p in players:
		if is_instance_valid(p) and not p.is_dead:
			out.append(p)
	return out


func _get_player_by_index(slot_idx: int) -> PlayerEntity:
	for p in players:
		if is_instance_valid(p) and p.player_index == slot_idx:
			return p
	return null


func _get_local_player() -> PlayerEntity:
	if _is_lan_active() and has_node("/root/NetworkManager"):
		var nm = get_node("/root/NetworkManager")
		if nm.has_method("get_local_player_index"):
			var pl := _get_player_by_index(int(nm.get_local_player_index()))
			if pl != null:
				return pl
	return _get_player_by_index(1)


func _on_player_health_changed(current_health: float, max_health: float) -> void:
	var local := _get_local_player()
	if local == null:
		return
	if hud and is_instance_valid(hud):
		hud.set_player_health(local.player_index, current_health, max_health)


# =============================================================================
# HUD
# =============================================================================

func _setup_hud(p_count: int) -> void:
	if hud and is_instance_valid(hud):
		hud.queue_free()
		hud = null
	# Defer the HUD scene until the world and autoload script dependencies
	# have finished loading; an eager circular load can return an empty scene.
	if hud_scene == null or not hud_scene.can_instantiate():
		hud_scene = ResourceLoader.load("res://ui/hud.tscn", "PackedScene", ResourceLoader.CACHE_MODE_IGNORE) as PackedScene
	if hud_scene == null or not hud_scene.can_instantiate():
		push_error("Operation HUD could not be loaded")
		return
	var hud_inst := hud_scene.instantiate() as InGameHUD
	if hud_inst == null:
		return
	add_child(hud_inst)
	hud = hud_inst
	hud.set_2player_mode(p_count > 1)
	hud.set_slot_unlocked(1, true)
	hud.weapon_slot_clicked.connect(_on_hud_weapon_slot_clicked)
	hud.game_over_menu_pressed.connect(_on_hud_menu_pressed)
	hud.quit_requested.connect(_on_hud_quit_pressed)


func _sync_local_player_hud() -> void:
	if hud == null or not is_instance_valid(hud):
		return
	var pl := _get_local_player()
	if pl == null or not is_instance_valid(pl):
		hud.set_player_health(1, 0.0, 100.0)
		return
	hud.set_player_health(pl.player_index, pl.health, pl.max_health)
	if pl.active_weapon:
		hud.set_weapon(pl.active_weapon.weapon_name, pl.active_weapon.ammo, pl.active_weapon.max_ammo)
		if not pl.operation_slots_enabled:hud.select_weapon_slot(_weapon_slot_for(pl.active_weapon.weapon_id))


func _on_player_weapon_changed(plr: PlayerEntity, wep: WeaponBase) -> void:
	if plr==null:return
	if wep==null:
		if plr==_get_local_player() and is_instance_valid(hud):hud.set_weapon("Мачете",0,0,true)
		return
	if hud == null or not is_instance_valid(hud):
		return
	if plr != _get_local_player():
		return
	hud.set_weapon(wep.weapon_name, wep.ammo, wep.max_ammo)
	if not plr.operation_slots_enabled:hud.select_weapon_slot(_weapon_slot_for(wep.weapon_id))


func _on_weapon_ammo_changed(current_ammo: int, total_ammo: int) -> void:
	if hud == null or not is_instance_valid(hud):
		return
	var pl := _get_local_player()
	if pl == null or not is_instance_valid(pl) or pl.active_weapon == null:
		return
	hud.set_weapon(pl.active_weapon.weapon_name, current_ammo, total_ammo)


func _weapon_slot_for(weapon_id: String) -> int:
	return int(PlayerEntity.WEAPON_SLOT_ORDER.get(weapon_id, 1))


func _on_hud_weapon_slot_clicked(slot_index: int) -> void:
	var pl := _get_local_player()
	if pl and is_instance_valid(pl):
		if _is_lan_client():get_node("/root/NetworkManager").send_client_weapon_action("slot",slot_index)
		else:pl.select_weapon_by_slot(slot_index)


func _on_hud_menu_pressed() -> void:
	_leave_world_for_lobby()

func _on_hud_quit_pressed() -> void:
	_leave_world_for_lobby()

# One transition owner, rather than both the HUD and the world disposing
# the same scene. Keep the old host socket alive briefly to notify clients.
func _leave_world_for_lobby()->void:
	if _leaving_world:return
	_leaving_world=true
	is_game_over=true
	var nm:=get_node_or_null("/root/NetworkManager")
	if nm and nm.is_host():await nm.leave_host_operation()
	elif nm and nm.is_network_active():nm.disconnect_network()
	if is_inside_tree():_change_world_to_scene("res://world/lobby_world.tscn")


# =============================================================================
# CAMERA
# =============================================================================

## Looks at a place for a moment and comes back to the player.
func look_at_place(pos: Vector2, duration: float = 1.6) -> void:
	camera_look_target = pos
	camera_look_time = 0.0
	camera_look_duration = maxf(duration, 0.1)


## The camera of the world takes the screen over. Without it the view of
## the old scene stays and the world looks frozen.
func _ensure_camera_current() -> void:
	if camera == null or not is_instance_valid(camera):
		return
	if not camera.enabled:
		camera.enabled = true
	if not camera.is_current():
		camera.make_current()


func _update_camera(delta: float, snap: bool = false) -> void:
	if camera == null:
		return
	# Safety net: the camera of the world always keeps the screen.
	if not camera.is_current():
		camera.make_current()

	var target_pos := _last_camera_target
	if is_spectating() and is_instance_valid(spectator_target) and not spectator_target.is_dead:
		target_pos = spectator_target.global_position
	else:
		var local := _get_local_player()
		if is_instance_valid(local) and not local.is_dead:
			target_pos = local.global_position
		else:
			var alive := get_alive_players()
			if not alive.is_empty():
				target_pos = alive[0].global_position
			elif not players.is_empty() and is_instance_valid(players[0]):
				target_pos = players[0].global_position
			elif current_room and is_instance_valid(current_room):
				target_pos = current_room.get_room_bounds().get_center()
	_last_camera_target = target_pos

	# A short look at the task of the operation blends over the player.
	var look_weight := 0.0
	if camera_look_duration > 0.0 and camera_look_time < camera_look_duration:
		camera_look_time += delta
		var t := clampf(camera_look_time / camera_look_duration, 0.0, 1.0)
		look_weight = sin(PI * t)
	if look_weight > 0.001:
		target_pos = target_pos.lerp(camera_look_target, look_weight)

	var clamped_target := _clamp_camera_to_room(target_pos)
	if snap:
		camera.global_position = clamped_target
		camera.reset_physics_interpolation()
	else:
		camera.global_position = camera.global_position.lerp(clamped_target, clampf(delta * 10.0, 0.0, 1.0))
	camera.global_position = _clamp_camera_to_room(camera.global_position)


## Baseline view used by the existing camera boundaries. An operation may
## have a strictly presentation-only crop without changing this geometry.
func _camera_logic_zoom() -> Vector2:
	return camera.zoom if is_instance_valid(camera) else Vector2.ONE


func _clamp_camera_to_room(pos: Vector2) -> Vector2:
	if current_room == null or not is_instance_valid(current_room):
		return pos
	var bounds := current_room.get_room_bounds()
	var vp_size := Vector2(800.0, 600.0)
	if get_viewport():
		var rect_size := get_viewport_rect().size
		if rect_size.x > 0.0 and rect_size.y > 0.0:
			vp_size = rect_size
	var logic_zoom := _camera_logic_zoom()
	if logic_zoom.x > 0.0 and logic_zoom.y > 0.0:
		vp_size = vp_size / logic_zoom

	var half_vp := vp_size * 0.5
	var min_x := bounds.position.x + half_vp.x
	var max_x := bounds.end.x - half_vp.x
	var min_y := bounds.position.y + half_vp.y
	var max_y := bounds.end.y - half_vp.y

	var cx := bounds.get_center().x if min_x >= max_x else clampf(pos.x, min_x, max_x)
	var cy := bounds.get_center().y if min_y >= max_y else clampf(pos.y, min_y, max_y)
	# The squad always stays on the screen. The camera may look a little
	# past the edge of the room, but it never runs away from the player.
	var local := _get_local_player()
	if is_instance_valid(local) and not local.is_dead:
		var margin := 140.0
		cx = clampf(cx, local.global_position.x - vp_size.x + margin,
			local.global_position.x + vp_size.x - margin)
	return Vector2(cx, cy)


# =============================================================================
# SPECTATOR
# =============================================================================

func is_spectating() -> bool:
	var local := _get_local_player()
	if is_instance_valid(local) and not local.is_dead:
		return false
	return not get_alive_players().is_empty()


func cycle_spectated_player(direction: int = 1) -> void:
	var alive := get_alive_players()
	if alive.is_empty():
		spectator_target = null
		return
	var idx := alive.find(spectator_target)
	var next_idx := 0
	if idx >= 0:
		next_idx = posmod(idx + (1 if direction >= 0 else -1), alive.size())
	spectator_target = alive[next_idx]
	_update_spectator_state()


func _update_spectator_state() -> void:
	if hud == null or not is_instance_valid(hud):
		return
	if not is_spectating():
		spectator_target = null
		hud.set_spectating(false)
		return
	if spectator_target == null or not is_instance_valid(spectator_target) or spectator_target.is_dead:
		var alive := get_alive_players()
		spectator_target = alive[0] if not alive.is_empty() else null
	if spectator_target:
		hud.set_spectating(true, spectator_target.player_name, spectator_target.get_slot_color())


# =============================================================================
# END OF THE RUN
# =============================================================================

## Finishes the run: the debrief screen gets the numbers of the run.
func _trigger_game_over(reason: String) -> void:
	if is_game_over:
		return
	is_game_over = true
	var stats := collect_run_stats()
	var score := int(stats.get("score", 0))
	var kills := int(stats.get("kills", 0))
	var wave := int(stats.get("wave", 1))

	if hud and is_instance_valid(hud):
		hud.show_game_over(score, kills, wave, _is_lan_client())

	_publish_run_stats(stats)

	# LAN: the host tells the clients that the run is over.
	if _is_lan_host() and has_node("/root/NetworkManager"):
		var nm = get_node("/root/NetworkManager")
		var mission_result:=network_mission_result()
		if nm.has_method("send_match_ended"):
			nm.send_match_ended(reason,score,0,-1,kills,wave,mission_result)
		_award_legacy_world_score(mission_result,score,kills,wave,reason)

	game_over.emit(reason)
	_open_debrief(reason)


# Normal arcade worlds may award their score. A mission already has a
# separate authoritative XP calculation; its kills are statistics, not
# a second XP payment. Keep the existing legacy reward path unchanged.
func _award_legacy_world_score(mission_result:Dictionary,score:int,kills:int,wave:int,reason:String,persist:bool=true)->bool:
	if self is MissionWorld or not mission_result.is_empty():return false
	var gm:=get_node_or_null("/root/GameManager")
	if gm and gm.has_method("award_all_clients_progression"):
		var reward_key:="world_end:%d:%d:%s"%[wave,kills,reason]
		return int(gm.award_all_clients_progression(reward_key,maxi(0,score),{},[],persist))>0
	return false


## The numbers of the run for the debrief screen.
func collect_run_stats() -> Dictionary:
	var score := run_score
	var kills := run_kills
	if has_node("/root/GameManager"):
		var gm = get_node("/root/GameManager")
		if score <= 0:
			score = int(gm.player1_score) + int(gm.player2_score)
		if kills <= 0:
			kills = int(gm.total_kills)
	return {
		"score": score,
		"kills": kills,
		"wave": _mission_station_number(),
		"phase": _read_optional_string("phase", "")
	}


## The debrief reads the stats from the GameManager, so they go there first.
func _publish_run_stats(stats: Dictionary) -> void:
	if not has_node("/root/GameManager"):
		return
	var gm = get_node("/root/GameManager")
	gm.player1_score = int(stats.get("score", 0))
	gm.player2_score = 0
	gm.total_kills = int(stats.get("kills", 0))
	gm.current_wave = int(stats.get("wave", 1))


func network_mission_result()->Dictionary:
	return {}


func _open_debrief(reason: String) -> void:
	var tree := get_tree()
	if tree == null:
		return
	tree.paused = false
	if has_node("/root/GameManager"):
		var gm = get_node("/root/GameManager")
		if gm.current_state != GameManager.State.DEBRIEF:
			gm.on_world_complete("player dead")
			return
	var debrief_path := "res://screens/screen_debrief.tscn"
	if ResourceLoader.exists(debrief_path):
		tree.call_deferred("change_scene_to_file", debrief_path)


## Leaves the world for another scene (the lobby in most cases).
func _change_world_to_scene(scene_path: String) -> void:
	var path := scene_path.strip_edges()
	if path.is_empty():
		return
	if not ResourceLoader.exists(path):
		push_warning("WorldScene: scene not found: %s" % path)
		return
	var tree := get_tree()
	if tree == null:
		return
	tree.paused = false
	if has_node("/root/GameManager"):
		var gm = get_node("/root/GameManager")
		if gm.current_world == self:
			gm.current_world = null
	tree.call_deferred("change_scene_to_file", path)


var friendly_fire_kills: int = 0


func _on_player_died(dead_player: CreatureBase) -> void:
	if dead_player == null or not is_instance_valid(dead_player):
		return
	if dead_player is PlayerEntity:
		var dp := dead_player as PlayerEntity
		if dp.last_attacker is PlayerEntity and dp.last_attacker != dp:
			friendly_fire_kills += 1
			if has_node("/root/GameManager"):
				get_node("/root/GameManager").friendly_fire_kills += 1
		if hud and is_instance_valid(hud):
			hud.set_player_health((dead_player as PlayerEntity).player_index, 0.0, 100.0)
		if _is_lan_client():
			# The host decides when the run is over.
			_update_spectator_state()
			return
		if get_alive_players().is_empty() and not is_game_over:
			# Deferred: the operation may want to end the run with its own reason.
			call_deferred("_trigger_game_over", "ВСЕ ПОГИБЛИ")
			return
		_update_spectator_state()
	else:
		_register_kill(dead_player)


# =============================================================================
# NETWORK
# =============================================================================

func _is_lan_active() -> bool:
	if not has_node("/root/NetworkManager"):
		return false
	return bool(get_node("/root/NetworkManager").is_network_active())


func _is_lan_host() -> bool:
	if not _is_lan_active():
		return false
	return bool(get_node("/root/NetworkManager").is_host())


func _is_lan_client() -> bool:
	if not _is_lan_active():
		return false
	return bool(get_node("/root/NetworkManager").is_client())


func _setup_network_world_hooks() -> void:
	if _net_hooks_connected:
		return
	if not has_node("/root/NetworkManager"):
		return
	var nm = get_node("/root/NetworkManager")
	if nm.has_signal("peer_disconnected") and not nm.peer_disconnected.is_connected(_on_world_peer_disconnected):
		nm.peer_disconnected.connect(_on_world_peer_disconnected)
	if nm.has_signal("server_disconnected") and not nm.server_disconnected.is_connected(_on_world_server_disconnected):
		nm.server_disconnected.connect(_on_world_server_disconnected)
	if nm.has_signal("client_input_received") and not nm.client_input_received.is_connected(_on_client_input_received):
		nm.client_input_received.connect(_on_client_input_received)
	if nm.has_signal("client_weapon_action_received") and not nm.client_weapon_action_received.is_connected(_on_client_utility_action_received):
		nm.client_weapon_action_received.connect(_on_client_utility_action_received)
	if nm.has_signal("world_snapshot_received") and not nm.world_snapshot_received.is_connected(_on_world_snapshot_received):
		nm.world_snapshot_received.connect(_on_world_snapshot_received)
	if nm.has_signal("world_event_received") and not nm.world_event_received.is_connected(_on_lobby_event_received):
		nm.world_event_received.connect(_on_lobby_event_received)
	_connect_match_ended(nm)
	_net_hooks_connected = true


func _connect_match_ended(nm: Node) -> void:
	# The signal is connected only when it still has the expected signature.
	for s in nm.get_signal_list():
		if str(s.get("name", "")) != "match_ended_received":
			continue
		if (s.get("args", []) as Array).size() != 6:
			return
		if not nm.match_ended_received.is_connected(_on_match_ended_received):
			nm.match_ended_received.connect(_on_match_ended_received)
		return


func _disconnect_network_world_hooks() -> void:
	if not _net_hooks_connected:
		return
	if has_node("/root/NetworkManager"):
		var nm = get_node("/root/NetworkManager")
		if nm.peer_disconnected.is_connected(_on_world_peer_disconnected):
			nm.peer_disconnected.disconnect(_on_world_peer_disconnected)
		if nm.has_signal("server_disconnected") and nm.server_disconnected.is_connected(_on_world_server_disconnected):
			nm.server_disconnected.disconnect(_on_world_server_disconnected)
		if nm.client_input_received.is_connected(_on_client_input_received):
			nm.client_input_received.disconnect(_on_client_input_received)
		if nm.client_weapon_action_received.is_connected(_on_client_utility_action_received):
			nm.client_weapon_action_received.disconnect(_on_client_utility_action_received)
		if nm.world_snapshot_received.is_connected(_on_world_snapshot_received):
			nm.world_snapshot_received.disconnect(_on_world_snapshot_received)
		if nm.world_event_received.is_connected(_on_lobby_event_received):
			nm.world_event_received.disconnect(_on_lobby_event_received)
		if nm.match_ended_received.is_connected(_on_match_ended_received):
			nm.match_ended_received.disconnect(_on_match_ended_received)
	_net_hooks_connected = false


# A disconnected peer is not a dead operative: no death, reinforcements or
# private simulation remains. Release real occupants before freeing the
# actor, while preserving unrelated occupied seats and their slot numbers.
func _on_world_server_disconnected() -> void:
	if _leaving_world or not is_inside_tree():
		return
	_net_enemy_targets.clear()
	_net_proj_targets.clear()
	_snapshot_retry_accum = 0.0
	if is_game_over:
		return
	_leave_world_for_lobby()

func _on_world_peer_disconnected(_peer:int)->void:
	if not is_inside_tree() or not _is_lan_host():return
	var nm:=get_node_or_null("/root/NetworkManager")
	if nm == null:return
	var roster:Dictionary={1:true}
	for info in nm.get_sorted_roster():roster[int(info.get("slot",0))]=true
	for p in players.duplicate():
		if is_instance_valid(p) and not roster.has(p.player_index):_remove_departed_player(p,true)

func _remove_departed_player(player:PlayerEntity,authority:bool)->void:
	if not is_inside_tree() or not is_instance_valid(player) or not players.has(player):return
	player.remote_move_vec=Vector2.ZERO;player.remote_fire=false;player.remote_fire_alt=false
	player.velocity=Vector2.ZERO;player.move_velocity=Vector2.ZERO
	var tree := get_tree()
	if tree != null:
		for vehicle in tree.get_nodes_in_group("vehicles"):
			if vehicle is FurryMech and vehicle.driver==player:
				if authority:vehicle.exit();vehicle.velocity=Vector2.ZERO
				else:vehicle.driver=null
			elif vehicle is JeepM151 and player in vehicle.riders:
				vehicle.leave(player,true)
	if authority:_on_departing_authoritative_player(player)
	_net_vehicle_pilots.erase(player.player_index)
	if spectator_target==player:spectator_target=null
	if player.died.is_connected(_on_player_died):player.died.disconnect(_on_player_died)
	if player.health_changed.is_connected(_on_player_health_changed):player.health_changed.disconnect(_on_player_health_changed)
	if player.active_weapon_changed.is_connected(_on_player_weapon_changed):player.active_weapon_changed.disconnect(_on_player_weapon_changed)
	if player.confirmed_shot.is_connected(_on_confirmed_player_shot):player.confirmed_shot.disconnect(_on_confirmed_player_shot)
	player.set_physics_process(false);player.collision_layer=0;player.collision_mask=0
	players.erase(player)
	_free_node(player)
	_update_spectator_state()

func _on_departing_authoritative_player(_player:PlayerEntity)->void:
	pass


## Host: pushes the state of the world to the clients (25 times per second).
func _broadcast_world_snapshot() -> void:
	if not is_inside_tree() or not _is_lan_host() or not has_node("/root/NetworkManager"):
		return
	if multiplayer.multiplayer_peer == null:
		return
	var now_msec := Time.get_ticks_msec()
	if _last_broadcast_msec > 0 and (now_msec - _last_broadcast_msec) < 12:
		return
	var nm = get_node("/root/NetworkManager")
	if nm.get_connected_peer_count() == 0:
		return
	_last_broadcast_msec = now_msec
	nm.send_world_snapshot(_build_world_snapshot())


func _encode_player_extension(p:PlayerEntity)->Array:
	var flags:=int(p.is_crouching)|int(p.is_sprinting)*2|int(p.stratagem_input_active)*8|int(p.stratagem_holding)*16|int(p.is_stunned())*32|int(p.carrying_cargo)*64|int(p.carrying_shell)*128|int(p.operation_grenade_selected)*256
	var wid:=""
	var values:=PackedInt32Array([0,0,0,0,-1,flags])
	var motion:=PackedFloat32Array([p.velocity.x,p.velocity.y,0.])
	if p.active_weapon:
		var w:=p.active_weapon
		wid=w.weapon_id
		values=PackedInt32Array([w.ammo,w.max_ammo,w.mag_ammo,w.mag_size,w.magazines_left,flags|int(w.is_reloading)*4])
		motion[2]=w.reload_timer
	values.append_array(PackedInt32Array([roundi(p.health*10.),roundi(p.max_health*10.),int(p.is_dead),p.remote_consumed_seq,roundi(p.stamina*10.),p.medkits,int(p.carried_trophies.get("dogtag",0)),int(p.carried_trophies.get("intel",0)),int(p.carried_trophies.get("blackbox",0))]))
	# Reuse the mission-prop's stable allowlist; never send arbitrary
	# resource paths. One extra integer only while carrying an item.
	if p.carrying_cargo:values.append(MissionWorld.NETWORK_PROP_ART.find(p.cargo_texture.resource_path) if p.cargo_texture else -1)
	var poison:float=float(p.active_statuses.get(DamageSystem.STATUS_POISON,{}).get("time_left",0.))
	var slow:float=float(p.active_statuses.get(DamageSystem.STATUS_SLOW,{}).get("time_left",0.))
	if p.brush_clear_timer>0. or poison>0. or slow>0. or p.akimbo_momentum_left>0. or p.avatar_dash_left>0.:
		motion.append_array(PackedFloat32Array([p.brush_clear_timer,p.brush_clear_direction.x,p.brush_clear_direction.y,poison,slow,p.akimbo_momentum_left,p.avatar_dash_left]))
	var packet: Array=[wid,values,motion]
	if p.operation_slots_enabled:packet.append([p.operation_selected_slot,p.operation_loadout_ids(),p.operation_loadout_ammo()])
	return packet

func _decode_player_extension(raw:Variant)->Dictionary:
	# The previously released six-field snapshot used a dictionary. New
	# clients still read that version and original five-field snapshots.
	if raw is Dictionary:return raw
	if not raw is Array or raw.size()<3 or not raw[1] is PackedInt32Array or not raw[2] is PackedFloat32Array:return {}
	var v:PackedInt32Array=raw[1]
	var m:PackedFloat32Array=raw[2]
	if v.size()<6 or m.size()<3:return {}
	var state:Dictionary={"wid":str(raw[0]),"ammo":v[0],"max":v[1],"mag":v[2],"size":v[3],"spare":v[4],"crouch":bool(v[5]&1),"run":bool(v[5]&2),"reload":bool(v[5]&4),"vx":m[0],"vy":m[1],"rt":m[2],"brush":0.}
	if v.size()>=9:
		state["hp"]=float(v[6])*.1;state["max_hp"]=float(v[7])*.1;state["dead"]=bool(v[8]);state["poison"]=0.;state["slow"]=0.
	if v.size()>=12:
		state["ack"]=v[9];state["stamina"]=float(v[10])*.1;state["medkits"]=v[11]
		state["radio"]=bool(v[5]&8);state["holding"]=bool(v[5]&16);state["stunned"]=bool(v[5]&32);state["carrying"]=bool(v[5]&64);state["heavy_cargo"]=bool(v[5]&128);state["inventory_g_selected"]=bool(v[5]&256)
	if v.size()>=15:state["trophies"]=PackedInt32Array([v[12],v[13],v[14]])
	if v.size()>=16:state["cargo_art"]=v[15]
	if m.size()>=6:
		state["brush"]=m[3];state["brush_x"]=m[4];state["brush_y"]=m[5]
	if m.size()>=8:
		state["poison"]=m[6];state["slow"]=m[7]
	if m.size()>=9:state["akimbo_momentum"]=m[8]
	if m.size()>=10:state["avatar_dash"]=m[9]
	if raw.size()>=4 and raw[3] is Array:state["operation_slots"]=raw[3]
	return state

# Sparse presentation state: each active enemy contributes only seven
# bytes. The base 28-byte record and idle population remain unchanged.
const ENEMY_POSE_RECORD:=7
func _enemy_pose_fraction(remaining:float,duration:float)->int:
	return clampi(roundi(255.*remaining/maxf(.001,duration)),1,255)

func _append_enemy_action_pose(packet:PackedByteArray,id:int,node:CreatureBase)->void:
	if node.is_dead or not is_instance_valid(node.visual_root):return
	var visual=node.visual_root
	var attack:=clampi(ceili(float(visual.get("_attack_anim_timer"))*100.),0,255)
	var special:=0
	var cast_release:=0
	if node is VietnamUnit:
		attack=mini(attack,127)
		special=(clampi(roundi(127.*node.warning_fraction()),1,127) if node.role_visual_active() else 0)|(128 if node.is_burning() else 0)
		cast_release=(1 if node.role_tree_active() else 0)|(2 if node.role_buff_active() else 0)|(4 if node.role_guard_active() else 0)
	elif node is SovietUnit:
		# Beta protocol 156: keep the compact record. High bits represent
		# presentation-only role state; the guest never runs ability logic.
		attack=mini(attack,127)|(128 if node.role_mode_left>0. else 0)
		special=(clampi(roundi(127.*node.tell_left/maxf(.001,node.tell_duration)),1,127) if node.tell_left>0. else 0)|(128 if node.is_burning() else 0)
		cast_release=clampi(ceili(127.*node.reload_left/1.65),0,127)|(128 if node.role_buff_left>0. else 0)
	elif node.is_ground_emerging():
		# 255 is reserved for a birth, normal attack animations are <1s.
		# The two other bytes carry reveal kind and remaining fraction.
		attack=255
		special=2 if node.emerge_source=="water" else (3 if node.emerge_source=="nest" else 1)
		cast_release=_enemy_pose_fraction(node.emerge_timer,node.emerge_total)
	elif node is Devil and node.is_attacking:special=_enemy_pose_fraction(node.windup_timer,node.attack_windup_duration)
	elif node is ScreamerEntity and node.scream_state=="screaming":special=_enemy_pose_fraction(node.scream_timer,node.scream_duration)
	elif node is SpitterEntity and node.spit_state=="windup":special=_enemy_pose_fraction(node.spit_timer,node.spit_windup)
	elif node is SwamperEntity and node.submerged:special=255
	elif node is BomberEntity and node.fuse_active:special=_enemy_pose_fraction(node.fuse_timer,BomberEntity.FUSE_DURATION)
	elif node is TankEntity and node.is_charging:special=_enemy_pose_fraction(node.charge_timer,TankEntity.CHARGE_DURATION)
	elif node is QueenEntity:
		if node.acid_charge_remaining>0.:special=_enemy_pose_fraction(node.acid_charge_remaining,QueenEntity.ACID_CHARGE_DURATION)
		cast_release=clampi(ceili(float(visual.get("_queen_cast_release"))*100.),0,255)
	if attack==0 and special==0 and cast_release==0:return
	var offset:=packet.size();packet.resize(offset+ENEMY_POSE_RECORD)
	packet.encode_u32(offset,id);packet[offset+4]=attack;packet[offset+5]=special;packet[offset+6]=cast_release

func _snapshot_enemy_facing(node:Node2D)->Vector2:
	var facing:Vector2=node.facing_direction if "facing_direction" in node else Vector2.RIGHT
	# The host rig deliberately turns towards the actual cast while winding
	# up, not towards the previous locomotion direction.
	if node is SpitterEntity:
		if node.spit_state=="windup" and is_instance_valid(node.current_target):
			var direction:Vector2=node.current_target.global_position-node.global_position
			if direction.length_squared()>.01:return direction.normalized()
		elif is_instance_valid(node.visual_root) and node.visual_root._attack_anim_timer>0. and node.visual_root._acid_visual_direction.length_squared()>.01:
			return node.visual_root._acid_visual_direction
	return facing

func _read_enemy_action_poses(raw:Variant)->Dictionary:
	var result:Dictionary={}
	if not raw is PackedByteArray or raw.size()%ENEMY_POSE_RECORD!=0:return result
	for offset in range(0,raw.size(),ENEMY_POSE_RECORD):
		result[raw.decode_u32(offset)]=Vector3i(raw[offset+4],raw[offset+5],raw[offset+6])
	return result

# The fields below are consumed by existing authored rigs and telegraph
# drawings. Client physics is disabled; never call attack/ability methods,
# emit gameplay signals or apply damage here.
func _apply_enemy_action_pose(node:CreatureBase,pose:Vector3i)->void:
	if not node.get_meta("network_visual_puppet",false) or not is_instance_valid(node.visual_root):return
	var visual=node.visual_root
	if node is SovietUnit or node is VietnamUnit:node.apply_wire_pose(pose);return
	# Reserved birth marker keeps Queen cast and Swamper concealment
	# distinct; no increase in snapshot size or duplicate gameplay events.
	if pose.x==255 and pose.y in [1,2,3]:
		node.apply_replica_ground_emerge(float(pose.z)/255.,["","ground","water","nest"][pose.y])
		visual._attack_anim_timer=0.
		if node is SwamperEntity:node.submerged=false
		if node is QueenEntity:
			node.acid_charge_remaining=0.
			visual._queen_cast_release=0.
		return
	node.apply_replica_ground_emerge(0.)
	var active:=pose.y>0 and not node.is_dead
	var fraction:=float(pose.y)/255.
	visual._attack_anim_timer=float(pose.x)*.01 if not node.is_dead else 0.
	if node is Devil:
		node.is_attacking=active;node.windup_timer=fraction*node.attack_windup_duration if active else 0.
	elif node is ScreamerEntity:
		var changed:bool=node.scream_state=="screaming" or active
		node.scream_state="screaming" if active else "idle";node.scream_timer=fraction*node.scream_duration if active else 0.
		if changed:node.queue_redraw()
	elif node is SpitterEntity:
		var changed:bool=node.spit_state=="windup" or active
		node.spit_state="windup" if active else "idle";node.spit_timer=fraction*node.spit_windup if active else 0.
		visual._acid_visual_direction=node.facing_direction if pose.x>0 else Vector2.ZERO
		if changed:node.queue_redraw()
	elif node is SwamperEntity:
		var changed:bool=node.submerged!=active
		node.submerged=active
		if changed:node.queue_redraw()
	elif node is BomberEntity:
		var changed:bool=node.fuse_active or active
		node.fuse_active=active;node.fuse_timer=fraction*BomberEntity.FUSE_DURATION if active else 0.
		if changed:node.queue_redraw()
	elif node is TankEntity:
		var changed:bool=node.is_charging or active
		node.is_charging=active;node.charge_timer=fraction*TankEntity.CHARGE_DURATION if active else 0.
		node.charge_direction=node.facing_direction
		if changed:node.queue_redraw()
	elif node is QueenEntity:
		node.acid_charge_remaining=fraction*QueenEntity.ACID_CHARGE_DURATION if active else 0.
		node.acid_cast_target=node.global_position+node.facing_direction*50.
		visual._queen_cast_dir=node.facing_direction
		visual._queen_cast_release=float(pose.z)*.01 if not node.is_dead else 0.

func _build_world_snapshot() -> Dictionary:
	_snapshot_tick += 1
	_net_registry_timer -= SNAPSHOT_INTERVAL
	_refresh_net_registry()

	var player_positions: Array[Vector2] = []
	for p in players:
		if is_instance_valid(p):
			player_positions.append(p.global_position)
	var has_players := not player_positions.is_empty()
	var send_far_enemies := _snapshot_tick == 1 or (_snapshot_tick % 4) == 0
	const FAR_DIST_SQ := 1100.0 * 1100.0
	_enemy_rewind_time += SNAPSHOT_INTERVAL
	var rewind_entry: Dictionary
	var rewind_positions: Dictionary
	if _enemy_rewind_history.size() >= 12:
		rewind_entry = _enemy_rewind_history.pop_front()
		rewind_positions = rewind_entry["pos"]
		rewind_positions.clear()
		rewind_entry["t"] = _enemy_rewind_time
	else:
		rewind_positions = {}
		rewind_entry = {"t": _enemy_rewind_time, "pos": rewind_positions}

	var enemies: Array = []
	var enemy_poses:=PackedByteArray()
	var soviet_trauma:=PackedByteArray()
	for id in _net_enemies.keys():
		var node = _net_enemies[id]
		if not is_instance_valid(node):
			continue
		var int_id := int(id)
		var npos: Vector2 = node.global_position
		rewind_positions[int_id] = npos
		if has_players and not send_far_enemies:
			var is_near := false
			for ppos in player_positions:
				if npos.distance_squared_to(ppos) <= FAR_DIST_SQ:
					is_near = true
					break
			if not is_near:
				continue
		var cb := node as CreatureBase
		var hp := snappedf(cb.health if cb != null else 100.0, 1.0)
		var limb_mask := cb.limb_mask if cb != null else 0
		var is_dead := cb.is_dead if cb != null else false
		var visual_facing:=_snapshot_enemy_facing(node)
		var prev_poses_size := enemy_poses.size()
		if cb != null:_append_enemy_action_pose(enemy_poses,int_id,cb)
		var pose_changed := enemy_poses.size() != prev_poses_size
		var vel: Vector2 = cb.velocity if cb != null else Vector2.ZERO
		var hit_dir: Vector2 = cb.last_limb_hit_direction if cb != null else Vector2.ZERO
		var hit_pos: Vector2 = cb.last_limb_hit_position if cb != null else Vector2.ZERO
		var kind_str := str(_net_kinds.get(id, "zombie"))
		var kind_idx := NET_ENEMY_KINDS.find(kind_str)
		var kind_wire: Variant = kind_idx if kind_idx >= 0 else kind_str
		# Existing status integer has unused upper bits. Cosmetic habitat is
		# independent of low five limb bits and the explicit death bit.
		var biome_code:=clampi(int(node.get_meta("appearance_biome",0)),0,4)
		# Four habitat choices fit the two unused bits of the existing byte.
		# Unknown/non-mission actors use the exact same ID-derived fallback
		# as the local rig (no ambiguity or larger packet on rocky ground).
		if biome_code==0:biome_code=1+posmod(floori(float(int_id)/3.),4)
		var packed_mask := (int(limb_mask) & 31) | (32 if is_dead else 0) | ((biome_code-1)<<6)
		var prev_mask: int = int(_net_last_enemy_mask.get(int_id, -1))
		_net_last_enemy_mask[int_id] = packed_mask
		var qx := snappedf(npos.x, 0.5)
		var qy := snappedf(npos.y, 0.5)
		if _net_last_enemy_state.has(int_id):
			var prev_st: Array = _net_last_enemy_state[int_id]
			if not send_far_enemies and not pose_changed and absf(qx - float(prev_st[0])) < 1.0 and absf(qy - float(prev_st[1])) < 1.0 and is_equal_approx(hp, float(prev_st[2])) and packed_mask == int(prev_st[3]):
				continue
			prev_st[0] = qx
			prev_st[1] = qy
			prev_st[2] = hp
			prev_st[3] = packed_mask
		else:
			_net_last_enemy_state[int_id] = [qx, qy, hp, packed_mask]
		var e_entry: Array = [
			int_id, kind_wire,
			qx, qy, hp,
			packed_mask,
			snappedf(visual_facing.x, 0.05), snappedf(visual_facing.y, 0.05),
			snappedf(vel.x, 0.05), snappedf(vel.y, 0.05),
		]
		if packed_mask != prev_mask:
			e_entry.append(snappedf(hit_dir.x, 0.05))
			e_entry.append(snappedf(hit_dir.y, 0.05))
			e_entry.append(snappedf(hit_pos.x, 0.5))
			e_entry.append(snappedf(hit_pos.y, 0.5))
		enemies.append(e_entry)
		if (cb is SovietUnit or cb is VietnamUnit) and cb.supports_limb_damage():cb.visual_root._body_rig.append_wire(soviet_trauma,int_id)

	_enemy_rewind_history.append(rewind_entry)

	var objects: Array = []
	for id in _net_objects.keys():
		var node = _net_objects[id]
		if not is_instance_valid(node):
			continue
		var kind:=str(_net_kinds.get(id,"prop"))
		if node is TrophyPickup and node.is_collected:continue
		# An unregistered generic Node2D had no client replica at all. Do not
		# spend packet budget describing scenery the client already generates.
		if kind=="prop" and not net_object_scenes.has(kind):continue
		var extra:Variant=_net_object_extra(node,kind)
		var ox: float = node.global_position.x
		var oy: float = node.global_position.y
		if _net_last_obj_sig.has(id):
			var prev_obj: Array = _net_last_obj_sig[id]
			if not send_far_enemies and prev_obj[0] == ox and prev_obj[1] == oy and prev_obj[2] == extra:
				continue
			prev_obj[0] = ox
			prev_obj[1] = oy
			prev_obj[2] = extra
		else:
			_net_last_obj_sig[id] = [ox, oy, extra]
		var entry:Array=[int(id),kind,ox,oy]
		if extra!=null:entry.append(extra)
		objects.append(entry)

	var shots: Array = []
	for id in _net_projectiles.keys():
		var node = _net_projectiles[id]
		if not is_instance_valid(node):
			continue
		# Player bullet feedback has a short independent cosmetic tracer.
		if node is BulletProjectile and node.source_owner is PlayerEntity:continue
		var art: Sprite2D = null
		if node.has_meta("_cached_art"):
			var cached = node.get_meta("_cached_art")
			if is_instance_valid(cached):
				art = cached as Sprite2D
		else:
			art = node.get_node_or_null("VisualRoot/Sprite2D") as Sprite2D
			if not art:art = node.get_node_or_null("Visual") as Sprite2D
			if art:node.set_meta("_cached_art", art)
		var path:=art.texture.resource_path if art and art.texture else ""
		var path_idx := NET_PROJ_PATHS.find(path)
		var path_wire: Variant = path_idx if path_idx >= 0 else path
		# Send the rendered transform, not the collision node transform. A
		# thrown sprite spins on VisualRoot while its game-body stays upright.
		var art_pos:Vector2=art.global_position if art else node.global_position
		var art_angle:float=art.global_rotation if art else node.global_rotation
		var art_scale:Vector2=art.global_scale if art else Vector2.ONE*.19
		shots.append([int(id),snappedf(art_pos.x, 0.5),snappedf(art_pos.y, 0.5),snappedf(art_angle, 0.05),path_wire,art_scale.x,art_scale.y])

	var plist: Array = []
	for p in players:
		if not is_instance_valid(p):
			continue
		var aim := p.current_aim_direction
		if aim == Vector2.ZERO:
			aim = p.facing_direction
		plist.append([p.player_index,snappedf(p.global_position.x, 0.5),snappedf(p.global_position.y, 0.5),snappedf(aim.x, 0.05),snappedf(aim.y, 0.05),_encode_player_extension(p)])

	var packet:Dictionary={"k":"mission","tk":_snapshot_tick,"en_full":send_far_enemies,"en":enemies,"ob":objects,"pj":shots,"pl":plist,"ms":get_mission_state()}
	if not enemy_poses.is_empty():packet["ep"]=enemy_poses
	if not soviet_trauma.is_empty():packet["st"]=soviet_trauma
	if is_instance_valid(current_room) and current_room.has_method("get_brush_packet"):
		var brush:PackedByteArray=current_room.get_brush_packet()
		if not brush.is_empty():packet["brush"]=brush
	if is_instance_valid(current_room) and current_room.has_method("get_forest_hazard_packet"):
		var hazards:PackedByteArray=current_room.get_forest_hazard_packet()
		if not hazards.is_empty():packet["fh"]=hazards
	if is_instance_valid(current_room) and current_room.has_method("get_reaction_packet"):
		var environment:PackedByteArray=current_room.get_reaction_packet()
		if not environment.is_empty():packet["env"]=environment
	var fx:=_pack_recent_mech_visuals()
	if not fx.is_empty():packet["mfx"]=fx
	return packet


## Client: rebuilds the world out of the snapshot of the host.
func _on_world_snapshot_received(snap: Variant) -> void:
	if not (snap is Dictionary):
		return
	var data := snap as Dictionary
	if str(data.get("k", "")) != "mission":
		return
	_apply_world_snapshot(data)


func get_rewound_enemy_pos(enemy_id: int, rewind_sec: float) -> Vector2:
	var node = _net_enemies.get(enemy_id, null)
	var fallback: Vector2 = node.global_position if is_instance_valid(node) else Vector2.ZERO
	if _enemy_rewind_history.is_empty():
		return fallback
	var target_t := _enemy_rewind_time - maxf(rewind_sec, 0.0)
	var best: Dictionary = _enemy_rewind_history[0]
	for entry in _enemy_rewind_history:
		if float(entry["t"]) <= target_t:
			best = entry
	var pos_map: Dictionary = best["pos"]
	return pos_map.get(enemy_id, fallback)


func _apply_world_snapshot(snap: Dictionary) -> void:
	var tk := int(snap.get("tk", 0))
	if tk > 0 and tk <= _last_applied_snapshot_tick:
		return
	if tk > 0:
		if _last_applied_snapshot_tick > 0:
			var gap := tk - _last_applied_snapshot_tick - 1
			var inst_loss := clampf(float(gap) / maxf(1.0, float(gap + 1)), 0.0, 1.0)
			_net_loss_ema = lerpf(_net_loss_ema, inst_loss, 0.25)
			var inst_jitter := absf(_time_since_last_snap - SNAPSHOT_INTERVAL)
			_net_jitter_ema = lerpf(_net_jitter_ema, clampf(inst_jitter, 0.0, 0.5), 0.25)
		_last_applied_snapshot_tick = tk
	_time_since_last_snap = 0.0
	var en_full := bool(snap.get("en_full", true))

	# --- enemies
	var enemy_poses:=_read_enemy_action_poses(snap.get("ep",PackedByteArray()))
	var soviet_trauma:Dictionary={}
	var raw_trauma:Variant=snap.get("st",PackedByteArray())
	if raw_trauma is PackedByteArray and raw_trauma.size()%9==0:
		for offset in range(0,raw_trauma.size(),9):
			var unit_id:int=raw_trauma.decode_u32(offset)
			if not soviet_trauma.has(unit_id):soviet_trauma[unit_id]={}
			soviet_trauma[unit_id][int(raw_trauma[offset+4])]=raw_trauma.decode_u32(offset+5)
	var seen: Dictionary = {}
	for entry in snap.get("en", []):
		if not (entry is Array) or (entry as Array).size() < 5:
			continue
		var id := int(entry[0])
		var kind_raw: Variant = entry[1]
		var kind: String = NET_ENEMY_KINDS[int(kind_raw)] if (kind_raw is int and int(kind_raw) >= 0 and int(kind_raw) < NET_ENEMY_KINDS.size()) else str(kind_raw)
		var pos := Vector2(float(entry[2]), float(entry[3]))
		var hp := float(entry[4])
		var vel := Vector2(float(entry[8]), float(entry[9])) if entry.size() >= 10 else Vector2.ZERO
		seen[id] = true
		var node = _net_enemies.get(id, null)
		var new_enemy:=node==null or not is_instance_valid(node)
		var appearance_biome:=((int(entry[5])>>6)&3)+1 if entry.size()>=6 else 0
		if new_enemy:
			node = _create_net_enemy(kind, id, pos,appearance_biome)
			if node == null:
				continue
			_net_enemies[id] = node
			_net_kinds[id] = kind
			node.global_position = pos
		elif node.global_position.distance_to(pos) > 240.0:
			node.global_position = pos
		_net_enemy_targets[id] = {"pos": pos, "vel": vel}
		if "health" in node:
			if not new_enemy and node is CreatureBase and not node.is_dead and hp>0.0 and float(node.health)-hp>.5:
				node.play_infected_reaction(false,pos)
			node.set("health", maxf(hp, 0.0))
		if entry.size()>=8 and "facing_direction" in node:
			node.facing_direction=Vector2(float(entry[6]),float(entry[7]))
		if entry.size()>=10 and "velocity" in node:
			node.velocity=vel
		if entry.size()>=6 and node.has_method("apply_limb_mask"):
			# New fields are optional: old snapshots still update the mask,
			# while fresh changes include the host's visual impact direction.
			var impact_dir:=Vector2(float(entry[10]),float(entry[11])) if entry.size()>=12 else Vector2.ZERO
			var impact_pos:Vector2=Vector2(float(entry[12]),float(entry[13])) if entry.size()>=14 else node.global_position
			node.apply_limb_mask(int(entry[5])&31,not new_enemy and entry.size()>=14,impact_dir,impact_pos)
		# Health is quantized for the replica; the explicit state bit prevents
		# a very small positive game HP from looking like a confirmed death.
		if entry.size()>=6 and node is CreatureBase and (int(entry[5])&32)!=0:
			node.apply_replica_death_visual(new_enemy)
		if node is CreatureBase:_apply_enemy_action_pose(node,enemy_poses.get(id,Vector3i.ZERO))
		if (node is SovietUnit or node is VietnamUnit) and node.supports_limb_damage() and soviet_trauma.has(id):node.visual_root._body_rig.apply_wire(soviet_trauma[id],new_enemy)
	if en_full:
		for id in _net_enemies.keys().duplicate():
			if seen.has(id):
				continue
			var node = _net_enemies[id]
			_free_node(node)
			_net_enemies.erase(id)
			_net_kinds.erase(id)
			_net_enemy_targets.erase(id)
			_net_last_enemy_mask.erase(id)
			_net_last_enemy_state.erase(id)

	# --- objects
	seen = {}
	for entry in snap.get("ob", []):
		if not (entry is Array) or (entry as Array).size() < 4:
			continue
		var id := int(entry[0])
		var kind := str(entry[1])
		var pos := Vector2(float(entry[2]), float(entry[3]))
		seen[id] = true
		var node = _net_objects.get(id, null)
		if node == null or not is_instance_valid(node):
			node = _create_net_object(kind, id, pos, entry)
			if node == null:
				continue
			_net_objects[id] = node
			_net_kinds[id] = kind
		_apply_net_object_state(node,kind,pos,entry)
	if en_full:
		for id in _net_objects.keys().duplicate():
			if seen.has(id):
				continue
			var node = _net_objects[id]
			_free_node(node)
			_net_objects.erase(id)
			_net_kinds.erase(id)
			_net_last_obj_sig.erase(id)

	# --- projectiles
	seen = {}
	for entry in snap.get("pj", []):
		if not (entry is Array) or (entry as Array).size() < 3:
			continue
		var id := int(entry[0])
		var pos := Vector2(float(entry[1]), float(entry[2]))
		seen[id] = true
		var node = _net_projectiles.get(id, null)
		var new_proj := node == null or not is_instance_valid(node)
		if new_proj:
			node = _create_net_projectile(id, pos, entry)
			if node == null:
				continue
			_net_projectiles[id] = node
			node.global_position = pos
		elif node.global_position.distance_to(pos) > 240.0:
			node.global_position = pos
		_net_proj_targets[id] = {"pos": pos, "vel": Vector2.ZERO}
		if entry.size()>=4:node.rotation=float(entry[3])
	for id in _net_projectiles.keys().duplicate():
		if seen.has(id):
			continue
		var node = _net_projectiles[id]
		_free_node(node)
		_net_projectiles.erase(id)
		_net_proj_targets.erase(id)

	# --- players
	var seen_players:Dictionary={}
	for entry in snap.get("pl", []):
		if not (entry is Array) or (entry as Array).size() < 5:
			continue
		var slot := int(entry[0])
		seen_players[slot]=true
		var pos := Vector2(float(entry[1]), float(entry[2]))
		var aim := Vector2(float(entry[3]), float(entry[4]))
		var pl := _get_player_by_index(slot)
		if not is_instance_valid(pl) and self is MissionWorld and _is_lan_client():
			for member in get_node("/root/NetworkManager").get_sorted_roster():
				if int(member.slot)==slot:
					pl=_spawn_player_for_slot(slot)
					break
		if not is_instance_valid(pl):continue
		var wid := ""
		var ammo := 0
		var max_ammo := 0
		if pl.active_weapon:
			wid = pl.active_weapon.weapon_id
			ammo = pl.active_weapon.ammo
			max_ammo = pl.active_weapon.max_ammo
		var state:Dictionary=_decode_player_extension(entry[5]) if entry.size()>=6 else {}
		var vel:=pl.velocity
		if not state.is_empty():
			wid=str(state.get("wid",wid))
			ammo=int(state.get("ammo",ammo))
			max_ammo=int(state.get("max",max_ammo))
			vel=Vector2(float(state.get("vx",vel.x)),float(state.get("vy",vel.y)))
			pl.is_crouching=bool(state.get("crouch",pl.is_crouching))
			if state.has("stunned"):pl.stun_timer=1. if bool(state.stunned) else 0.
			if state.has("inventory_g_selected") and not pl.is_local_network_player:
				pl.operation_grenade_selected=bool(state.inventory_g_selected)
			if not pl.is_local_network_player:
				pl.is_sprinting=bool(state.get("run",pl.is_sprinting))
				pl.stratagem_input_active=bool(state.get("radio",false))
				pl.stratagem_holding=bool(state.get("holding",false))
			if state.has("brush"):
				if float(state.brush)>pl.brush_clear_timer+.16:pl._brush_swing_played=false
				pl.brush_clear_timer=float(state.brush)
				pl.brush_clear_direction=Vector2(float(state.get("brush_x",pl.brush_clear_direction.x)),float(state.get("brush_y",pl.brush_clear_direction.y)))
		if state.has("operation_slots"):pl.apply_operation_slots_snapshot(state.operation_slots)
		pl.apply_network_state(
			pos, vel, aim.angle(), float(state.get("hp",pl.health)), float(state.get("max_hp",pl.max_health)), bool(state.get("dead",pl.is_dead)),
			wid, ammo, max_ammo,false,state
		)
		if state.has("carrying"):
			pl.carrying_cargo=bool(state.carrying) and not pl.is_dead
			pl.carrying_shell=pl.carrying_cargo and bool(state.get("heavy_cargo",false))
			var cargo_index:=int(state.get("cargo_art",-1))
			if pl.carrying_cargo and cargo_index>=0 and cargo_index<MissionWorld.NETWORK_PROP_ART.size():
				var path:String=MissionWorld.NETWORK_PROP_ART[cargo_index]
				if not pl.cargo_texture or pl.cargo_texture.resource_path!=path:pl.cargo_texture=load(path) as Texture2D
			else:pl.cargo_texture=null
		for status_key in ["poison","slow"]:
			if not state.has(status_key):continue
			var status_id:StringName=DamageSystem.STATUS_POISON if status_key=="poison" else DamageSystem.STATUS_SLOW
			var remain:float=float(state[status_key])
			if remain>0.:
				if not pl.has_status(status_id):
					pl.apply_status(status_id,remain)
					if status_id==DamageSystem.STATUS_POISON:pl.show_forest_hazard_notice("ЯД",Color("#d2da84"))
				pl.active_statuses[status_id]["time_left"]=remain
			elif pl.has_status(status_id):pl.clear_status(status_id)

	# Only a complete authoritative roster snapshot can remove remote
	# presentation actors. Omitted player arrays in partial QA/legacy data
	# are not departures, and the local controlled slot is never removed.
	if _is_lan_client():
		var local_slot:int=get_node("/root/NetworkManager").get_local_player_index()
		if seen_players.has(1) and seen_players.has(local_slot):
			for p in players.duplicate():
				if is_instance_valid(p) and p.player_index!=local_slot and not seen_players.has(p.player_index):_remove_departed_player(p,false)

	_sync_net_vehicle_pilots(true)
	_apply_recent_mech_visuals(snap.get("mfx",PackedFloat32Array()))
	if snap.has("brush") and snap.brush is PackedByteArray and is_instance_valid(current_room) and current_room.has_method("apply_brush_packet"):
		current_room.apply_brush_packet(snap.brush)
	if snap.has("fh") and snap.fh is PackedByteArray and is_instance_valid(current_room) and current_room.has_method("apply_forest_hazard_packet"):
		current_room.apply_forest_hazard_packet(snap.fh)
	if snap.has("env") and snap.env is PackedByteArray and is_instance_valid(current_room) and current_room.has_method("apply_reaction_packet"):
		current_room.apply_reaction_packet(snap.env)
	# --- mission state
	var ms = snap.get("ms", {})
	if ms is Dictionary:
		mission_state = (ms as Dictionary).duplicate(true)
		_on_mission_state_received(mission_state)


## Hook for the operation: the state of the run arrived from the host.
func _on_mission_state_received(state: Dictionary) -> void:
	pass


## The state of the operation that goes into the "ms" block of the snapshot.
func get_mission_state() -> Dictionary:
	var state := {
		"phase": _read_optional_string("phase", "run"),
		"station": _mission_station_number(),
		"status": "",
		"progress": 0.0,
		"modifiers": [],
		"done": false
	}
	for key in mission_state.keys():
		state[key] = mission_state[key]
	return state


## Host: the input of a client drives the player of that client.
## Only the host gets this signal: the RPC behind it is host only.
func _on_client_input_received(peer_id: int, input_data: Dictionary) -> void:
	# Lobby and mission number their inputs independently. A late lobby
	# sequence must never become the mission's first acknowledged input.
	if _is_lan_client() or input_data.get("lobby", false):
		return
	# Older clients don't tag lobby input. During insertion, readiness
	# arrives via the separate reliable intro_ready action.
	if self is MissionWorld and (self as MissionWorld).phase == "landing":
		return
	var slot := 0
	if has_node("/root/NetworkManager"):
		var nm = get_node("/root/NetworkManager")
		if nm.has_method("get_peer_slot"):
			slot = int(nm.get_peer_slot(peer_id))
	var pl := _get_player_by_index(slot) if slot > 0 else null
	if pl == null or not is_instance_valid(pl):
		return
	pl.is_remote_controlled = true
	var move_v := Vector2(input_data.get("move", Vector2.ZERO))
	var aim_v := Vector2(input_data.get("aim", Vector2.ZERO))
	pl.set_remote_input(move_v,aim_v,bool(input_data.get("fire",false)),int(input_data.get("seq",0)),bool(input_data.get("run",false)),bool(input_data.get("radio",false)),bool(input_data.get("holding",false)),bool(input_data.get("alt",false)),input_data.get("cursor",null))


# Reliable utility request. The host chooses the actual nearby gate and
# validates the player's current body, cooldown and terrain proximity.
func _on_client_utility_action_received(peer_id:int,action_type:String,value:int)->void:
	if _is_lan_client():return
	var nm:=get_node_or_null("/root/NetworkManager")
	if not nm:return
	var player:=_get_player_by_index(nm.get_peer_slot(peer_id))
	if not is_instance_valid(player):return
	# Reliable inventory UI requests are ordered per operative. No item
	# is consumed on selection, cancellation or an old duplicate message.
	if action_type=="inventory_select":
		var seq:=value>>1
		if seq<=player.operation_selection_seq:return
		player.operation_selection_seq=seq
		player.set_operation_grenade_selection(bool(value&1))
		nm.send_world_event("inventory_selection",{"slot":player.player_index,"seq":seq,"selected":player.operation_grenade_selected})
		return
	if action_type=="grenade":
		if value<=player.operation_selection_seq:return
		var confirmed:=player.operation_grenade_selected and player.can_select_operation_grenade()
		player.operation_selection_seq=value
		player.set_operation_grenade_selection(false);player.remote_fire=false
		if confirmed:player.throw_operation_grenade()
		nm.send_world_event("inventory_selection",{"slot":player.player_index,"seq":value,"selected":false})
		return
	if player.is_dead or player.airlift_active:return
	match action_type:
		"mech":
			var vehicle:=FurryMech.nearest_for(player)
			if is_instance_valid(vehicle):vehicle.toggle_pilot(player)
		"clear_brush":player.request_brush_clear()
		"reload":player.try_reload()
		"crouch":player.toggle_crouch()
		"medkit":player.try_use_medkit()
		"next":player.next_weapon()
		"prev":player.prev_weapon()
		"slot":player.select_weapon_by_slot(value)

func _on_confirmed_player_shot(player:PlayerEntity,payload:Dictionary)->void:
	if not _is_lan_host():return
	payload["slot"]=player.player_index
	payload["actor_pos"]=player.global_position
	get_node("/root/NetworkManager").send_world_event("player_shot",payload)


# Send the same confirmed vehicle or world impact visual by reliable RPC and in a bounded compact
# snapshot tail. Both deliveries use a single monotonically increasing ID;
# the receiving client replays the graphics and existing sound exactly once.
func broadcast_mech_visual(event_name:String,payload:Dictionary)->void:
	if not _is_lan_host():return
	_mech_fx_next+=1
	var data:=payload.duplicate()
	data["fx_seq"]=_mech_fx_next
	var pos:Vector2=data.get("pos",Vector2.ZERO)
	var record:PackedFloat32Array
	if event_name=="mech_visual_feedback":
		var direction:Vector2=data.get("dir",Vector2.RIGHT)
		record=PackedFloat32Array([_mech_fx_next,int(data.get("mount",0)),int(data.get("vehicle",-1)),pos.x,pos.y,direction.x,direction.y,float(data.get("range",0.)),int(bool(data.get("tracer",false)))])
	else:
		var tint:Color=data.get("smoke_color",Color.TRANSPARENT)
		var rgb:=int(roundi(tint.r*255.)<<16)|int(roundi(tint.g*255.)<<8)|roundi(tint.b*255.)
		record=PackedFloat32Array([_mech_fx_next,3 if event_name=="object_impact_visual" else 2,0,pos.x,pos.y,float(data.get("radius",0.)),int(bool(data.get("sound",true))),rgb,int(tint.a>0.)])
	_mech_fx_recent.append({"ms":Time.get_ticks_msec(),"record":record})
	while _mech_fx_recent.size()>8:_mech_fx_recent.pop_front()
	get_node("/root/NetworkManager").send_world_event(event_name,data)

func _pack_recent_mech_visuals()->PackedFloat32Array:
	var now:=Time.get_ticks_msec()
	while not _mech_fx_recent.is_empty() and now-int(_mech_fx_recent[0].ms)>850:_mech_fx_recent.pop_front()
	var data:=PackedFloat32Array()
	for event in _mech_fx_recent:data.append_array(event.record)
	return data

func _apply_recent_mech_visuals(raw:Variant)->void:
	if not raw is PackedFloat32Array or raw.size()%MECH_FX_RECORD!=0 or raw.size()>8*MECH_FX_RECORD:return
	for i in range(0,raw.size(),MECH_FX_RECORD):
		var sequence:=int(raw[i])
		var kind:=int(raw[i+1])
		var pos:=Vector2(raw[i+3],raw[i+4])
		if not pos.is_finite():continue
		if kind in [2,3]:
			var rgb:=clampi(int(raw[i+7]),0,16777215)
			var tint:=Color8((rgb>>16)&255,(rgb>>8)&255,rgb&255) if bool(raw[i+8]) else Color.TRANSPARENT
			_apply_confirmed_mech_visual("mech_impact_visual" if kind==2 else "object_impact_visual",{"fx_seq":sequence,"pos":pos,"radius":raw[i+5],"sound":bool(raw[i+6]),"smoke_color":tint})
		elif kind in [0,1]:
			var direction:=Vector2(raw[i+5],raw[i+6])
			if not direction.is_finite():continue
			_apply_confirmed_mech_visual("mech_visual_feedback",{"fx_seq":sequence,"vehicle":int(raw[i+2]),"mount":kind,"pos":pos,"dir":direction,"id":"m60" if kind==0 else "m79","cue":"Weapon.UZI.Fire.wav" if kind==0 else "Weapon.ShotGun.Fire.wav","flash":false,"tracer":bool(raw[i+8]),"range":raw[i+7]})

func _apply_confirmed_mech_visual(event_name:String,payload:Dictionary)->void:
	var sequence:=int(payload.get("fx_seq",0))
	if sequence<=0 or sequence<=_mech_fx_last-128 or _mech_fx_seen.has(sequence):return
	var vehicle:FurryMech=null
	if event_name=="mech_visual_feedback":
		vehicle=_net_objects.get(int(payload.get("vehicle",-1)),null) as FurryMech
		# A reliable event can arrive before its visual puppet. Leave it
		# unconsumed so the next snapshot can create the mount first.
		if not is_instance_valid(vehicle):return
	_mech_fx_seen[sequence]=true
	_mech_fx_last=maxi(_mech_fx_last,sequence)
	while _mech_fx_seen.size()>128:_mech_fx_seen.erase(_mech_fx_seen.keys()[0])
	if event_name=="mech_visual_feedback":
		vehicle.replay_visual_feedback(payload)
		WeaponBase.replay_network_feedback(self,_get_local_player(),null,payload)
	elif event_name in ["mech_impact_visual","object_impact_visual"]:
		ExplosionHelper.replay_network_visual(self,payload.get("pos",Vector2.ZERO),float(payload.get("radius",0.)),bool(payload.get("sound",true)),payload.get("smoke_color",Color.TRANSPARENT))
	mech_presentation_replayed.emit(event_name,payload)


## Client: the events of the world (messages, sounds, explosions).
func _on_lobby_event_received(event_name: String, payload: Dictionary) -> void:
	match event_name:
		"inventory_selection":
			var actor:=_get_player_by_index(int(payload.get("slot",0)))
			if is_instance_valid(actor):actor.acknowledge_operation_selection(int(payload.get("seq",0)),bool(payload.get("selected",false)))
		"creature_limb_sound":
			CreatureBase.play_confirmed_limb_sound(self,Vector2(payload.get("pos",Vector2.ZERO)))
		"creature_action_sound":
			CreatureBase.play_confirmed_creature_action(self,str(payload.get("cue","")),Vector2(payload.get("pos",Vector2.ZERO)))
		"player_reload":
			WeaponBase.replay_reload_feedback(self,_get_local_player(),payload)
		"player_shot":
			var slot:=int(payload.get("slot",0));var seq:=int(payload.get("seq",0))
			if slot>0 and seq>int(_last_remote_shot.get(slot,0)):
				_last_remote_shot[slot]=seq
				var actor:=_get_player_by_index(slot)
				var listener:=_get_local_player()
				if not (actor==listener and is_instance_valid(actor) and actor.consumes_predicted_feedback(payload)):
					WeaponBase.replay_network_feedback(self,listener,actor,payload)
		"mech_visual_feedback","mech_impact_visual","object_impact_visual":
			_apply_confirmed_mech_visual(event_name,payload)
		"stratagem_arrived":
			var id:=str(payload.get("id",""))
			var data:=StratagemData.get_stratagem(id)
			var receiver:=_get_local_player()
			var pos:Vector2=payload.get("pos",Vector2.ZERO)
			if not data.is_empty() and is_instance_valid(receiver) and pos.is_finite():
				var sm:=get_node_or_null("/root/SoundManager")
				var cue:="Stratagem.Drop.Air.wav" if str(data.get("category",""))=="strike" else "Stratagem.Drop.Heavy.wav"
				if sm:sm.play_sound_positional(cue,receiver.global_position,pos,1000.)
		"mission_message":
			if hud and is_instance_valid(hud):
				hud.add_message(str(payload.get("text", "")))
		"pickup_confirmed","trophy_collected":
			var receiver:=_get_local_player()
			if is_instance_valid(receiver) and receiver.player_index==int(payload.get("slot",0)):
				var sm:=get_node_or_null("/root/SoundManager")
				if sm:sm.play_sound(sm.SOUND_PICKUP,1.0)
		"pickup_msg":
			if hud and is_instance_valid(hud):
				hud.add_message("P%d %s" % [int(payload.get("slot", 1)), str(payload.get("text", ""))])


## Client: the host ended the run.
func _on_match_ended_received(reason: String, p1_score: int, p2_score: int, winner_idx: int, total_kills: int, wave: int) -> void:
	is_game_over = true
	if hud and is_instance_valid(hud):
		hud.show_game_over(p1_score + p2_score, total_kills, wave, true)


## Client: sends the input of the local player to the host.
func _send_local_client_input()->void:
	if not _is_lan_client() or not has_node("/root/NetworkManager"):return
	var nm:=get_node("/root/NetworkManager")
	if nm.get_connected_peer_count()==0:return
	var pl:=_get_local_player()
	var im:=get_node_or_null("/root/InputManager")
	if not is_instance_valid(pl) or not im:return
	_client_input_sequence+=1
	if is_instance_valid(pl.network_mech):
		var blocked:=pl.is_dead or pl.map_open or pl.is_stunned() or pl.stratagem_input_active or pl.stratagem_holding or (is_instance_valid(hud) and hud.is_paused)
		var movement:Vector2=Vector2.ZERO if blocked else im.get_p1_move_vector()
		var aim_delta:=get_global_mouse_position()-pl.network_mech.global_position
		var aim:=aim_delta.normalized() if aim_delta.length_squared()>1. else pl.current_aim_direction
		nm.send_client_input({"move":movement,"aim":aim,"fire":not blocked and (im.is_p1_firing(false) or im.is_p1_firing(true)),"alt":not blocked and im.is_p1_fire_alt(),"seq":_client_input_sequence})
		return
	var radio:=pl.stratagem_input_active
	var holding:=pl.stratagem_holding
	var blocked:=pl.is_dead or pl.input_locked or pl.map_open or pl.is_stunned() or radio or (is_instance_valid(hud) and hud.is_paused)
	var move_v:Vector2=Vector2.ZERO if blocked else im.get_p1_move_vector()
	var aim_v:=move_v
	if pl.use_mouse_aim:
		var mouse_delta:=get_global_mouse_position()-pl.global_position
		if mouse_delta.length_squared()>1.:aim_v=mouse_delta.normalized()
	var firing:bool=not blocked and not holding and not pl.operation_grenade_selected and not pl.operation_confirm_click_latch and pl.stratagem_throw_timer<=0. and (im.is_p1_firing(true) or Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT))
	var run:bool=not blocked and im.is_p1_sprinting()
	pl.set_prediction_input(move_v,aim_v,_client_input_sequence,run)
	pl.predict_shot_feedback(self,firing,_client_input_sequence)
	nm.send_client_input({"move":move_v,"aim":aim_v,"fire":firing,"seq":_client_input_sequence,"run":run,"radio":radio,"holding":holding,"cursor":get_global_mouse_position() if pl.use_mouse_aim else null})
	if blocked or holding:return
	if im.is_p1_clear_brush_just_pressed():nm.send_client_weapon_action("clear_brush")
	if im.is_p1_reload_just_pressed():nm.send_client_weapon_action("reload")
	if im.is_p1_crouch_just_pressed():nm.send_client_weapon_action("crouch")
	if im.is_p1_medkit_just_pressed():nm.send_client_weapon_action("medkit")
	if im.is_p1_next_weapon():nm.send_client_weapon_action("next")
	elif im.is_p1_prev_weapon():nm.send_client_weapon_action("prev")
	var shortcut:int=im.get_selected_weapon_shortcut()
	if shortcut!=-1:nm.send_client_weapon_action("slot",shortcut)

# =============================================================================
# NETWORK ENTITIES
# =============================================================================

## Every enemy, object and projectile of the world gets an id, so the
## clients can create, move and remove them by that id.
func _refresh_net_registry(force_full: bool = false) -> void:
	for registry in [_net_enemies, _net_objects, _net_projectiles]:
		for id in registry.keys():
			var node = registry[id]
			if node == null or not is_instance_valid(node):
				registry.erase(id)
				_net_kinds.erase(id)
				if registry == _net_enemies:
					_net_enemy_targets.erase(id)
					_net_last_enemy_mask.erase(id)
					_net_last_enemy_state.erase(id)
				elif registry == _net_objects:
					_net_last_obj_sig.erase(id)
				elif registry == _net_projectiles:
					_net_proj_targets.erase(id)

	if not force_full and not _net_registry_dirty and _net_registry_timer > 0.0:
		return
	_net_registry_dirty = false
	_net_registry_timer = 0.35

	for node in _net_candidates():
		if node == null or not is_instance_valid(node):
			continue
		if node.has_meta("net_id"):
			continue
		var kind := _classify_net_node(node)
		if kind.is_empty():
			continue
		var id := _next_net_id
		_next_net_id += 1
		node.set_meta("net_id", id)
		_net_kinds[id] = kind
		match kind:
			"zombie", "runner", "brute", "runner_special", "devil", "screamer", "spitter", "swamper", "bomber", "tank", "queen", "sov_rifle","sov_scout","sov_radio","sov_guard","sov_officer","sov_dog","sov_tank","sov_air","vn_bamboo","vn_shadow","vn_weaver","vn_magpie","vn_thunder","vn_gong","vn_elder":
				_net_enemies[id] = node
				_connect_enemy_death(node)
			"proj":
				_net_projectiles[id] = node
			_:
				_net_objects[id] = node


func _net_candidates() -> Array[Node]:
	var out: Array[Node] = []
	for container in [entities, collectables, projectiles]:
		if container and is_instance_valid(container):
			for child in container.get_children():
				out.append(child)
	for child in get_children():
		if child is Node2D and child != current_room:
			out.append(child)
	# Delivered cargo may be reparented to its station; keep tracking its
	# real host-owned visual even when it is not a direct world child.
	for node in get_tree().get_nodes_in_group("mission_network_props"):
		if is_instance_valid(node) and is_ancestor_of(node) and not out.has(node):out.append(node)
	return out


func _classify_net_node(node: Node) -> String:
	if node.has_meta("network_fx_replicated"):return ""
	if node is SmokeCloudEffect and node.duration>=2.:return "zone_smoke"
	if node is EnvironmentFire and not node.campfire:return "zone_fire"
	if node is FlareLightEffect:return "zone_flare"
	if node is DeltaTrapEffect:return "zone_delta_trap"
	if node is FurryMech:return "vehicle:mech"
	if node.has_meta("mission_prop_kind"):return "mission_prop:"+str(node.get_meta("mission_prop_kind"))
	if node is PlayerEntity:
		return ""
	# Every specialist inherits ZombieEntity. The older broad type test
	# silently turned them into ordinary zombies on remote clients.
	# Legacy zombie_variant="runner" retains its wire identifier.
	if node is SovietUnit or node is VietnamUnit:return node.role_id
	if node is CreatureBase:
		var monster_kind:String=node.monster_id
		if monster_kind=="runner":return "runner_special"
		if monster_kind in ["devil","screamer","spitter","swamper","bomber","tank","queen"]:return monster_kind
	if node is ZombieEntity:
		var variant := str((node as ZombieEntity).zombie_variant)
		if variant == "runner" or variant == "brute":
			return variant
		return "zombie"
	if node is Devil:
		return "devil"
	if node is Barrel:
		return "barrel"
	if node is ProximityMine:
		return "mine"
	if node is SupplyPickup:
		return "pickup"
	if node is TrophyPickup:return "trophy" if not node.is_collected else ""
	if projectiles and node.get_parent() == projectiles:
		return "proj"
	return "prop"


func _connect_enemy_death(node: Node) -> void:
	if not node.has_signal("died"):
		return
	if node.is_connected("died", _on_net_enemy_died):
		return
	node.connect("died", _on_net_enemy_died)


func _on_net_enemy_died(dead: CreatureBase) -> void:
	_register_kill(dead)


## Every enemy that dies counts as a kill of the run.
func _register_kill(dead: Node) -> void:
	if _is_lan_client():
		return
	run_kills += 1
	var value := 100
	if dead != null and "score_value" in dead:
		value = int(dead.get("score_value"))
	run_score += value


## Client: the enemy of the snapshot. The operation may replace it.
func _create_net_enemy(kind: String, id: int, pos: Vector2, appearance_biome:int=0) -> Node2D:
	var scene: PackedScene = null
	match kind:
		"vn_bamboo","vn_shadow","vn_weaver","vn_magpie","vn_thunder","vn_gong","vn_elder":
			scene=load("res://entities/vietnam_unit.tscn") as PackedScene
		"sov_rifle","sov_scout","sov_radio","sov_guard","sov_officer","sov_dog","sov_tank","sov_air":
			scene=load("res://entities/soviet_unit.tscn") as PackedScene
		"zombie", "runner", "brute":
			scene = zombie_scene
		"devil":
			scene = devil_scene
		"runner_special":
			scene = preload("res://entities/runner.tscn")
		"screamer":
			scene = preload("res://entities/screamer.tscn")
		"spitter":
			scene = preload("res://entities/spitter.tscn")
		"swamper":
			scene = preload("res://entities/swamper.tscn")
		"bomber":
			scene = preload("res://entities/bomber.tscn")
		"tank":
			scene = preload("res://entities/tank.tscn")
		"queen":
			scene = preload("res://entities/queen.tscn")
	if scene == null:
		return null
	var node := scene.instantiate() as Node2D
	if node == null:
		return null
	if node is SovietUnit or node is VietnamUnit:node.role_id=kind
	if node is ZombieEntity and kind in ["zombie","runner","brute"]:
		(node as ZombieEntity).zombie_variant = kind
	# Same cosmetic identity on host and replica without new snapshot fields.
	node.set_meta("gait_visual_id",id)
	node.set_meta("appearance_biome",appearance_biome)
	entities.add_child(node)
	if (node is SovietUnit or node is VietnamUnit) and "difficulty_index" in self:node.apply_difficulty(MissionTypes.difficulty_by_index(int(get("difficulty_index"))))
	node.global_position = pos
	node.set_meta("network_visual_puppet",true)
	node.set_physics_process(false) # the host owns the fight
	return node


## Client: the object of the snapshot. The operation registers its own props
## in net_object_scenes, unknown kinds stay invisible.
func _net_object_extra(node:Node2D,kind:String)->Variant:
	if kind=="trophy" and node is TrophyPickup:return maxi(0,TrophyPickup.TROPHY_TYPES.find(node.trophy_type))
	if kind=="zone_smoke" and node is SmokeCloudEffect:return node.network_visual_state()
	if kind=="zone_fire" and node is EnvironmentFire:return node.network_visual_state()
	if kind=="zone_flare" and node is FlareLightEffect:return node.network_visual_state()
	if kind=="zone_delta_trap" and node is DeltaTrapEffect:return node.network_visual_state()
	if kind=="mine" and node is ProximityMine:
		return PackedInt32Array([int(node.is_armed)|int(node.is_triggered)*2,1 if node.catalog_art=="mission" else (2 if node.catalog_art=="claymore" else 0),roundi(maxf(0.,node.detonate_timer)*1000.)])
	if kind=="barrel" and node is Barrel:
		var art:=node.get_node_or_null("VisualRoot/Sprite2D") as Sprite2D
		return int(art!=null and art.texture!=null and art.texture.resource_path=="res://assets/missions/drum.svg")
	if kind=="pickup" and node is SupplyPickup:
		var flags:=int(node.is_available)|int(node.has_meta("supply_cache_visual"))*2|int(node.delete_on_pickup)*4
		var result:Array=[str(node.get_meta("weapon_id","")),flags,roundi(clampf(node.modulate.a,0.,1.)*255.)]
		if node.shared_total>0:result.append_array([node.shared_total,node.shared_stock,node.shared_reserved,node.shared_claimed,int(ceil(node.shared_hold)),int(node.shared_share_radius),int(node.shared_medical)])
		return result
	if kind=="vehicle:mech":
		var vehicle:=node as CharacterBody2D
		var pilot:PlayerEntity=vehicle.get("driver")
		var aim:Vector2=vehicle.get("aim_direction")
		return PackedFloat32Array([vehicle.global_rotation,vehicle.velocity.x,vehicle.velocity.y,float(vehicle.get("health")),float(pilot.player_index) if is_instance_valid(pilot) else 0.,aim.x,aim.y])
	return null

func _apply_net_object_state(node:Node2D,kind:String,pos:Vector2,entry:Array)->void:
	if kind in ["zone_smoke","zone_fire","zone_flare","zone_delta_trap"]:
		node.global_position=pos
		if entry.size()>=5 and entry[4] is PackedFloat32Array:node.apply_network_presentation(entry[4])
		return
	if kind=="mine" and node is ProximityMine:
		node.global_position=pos
		if entry.size()>=5 and entry[4] is PackedInt32Array:node.apply_network_presentation(entry[4])
		return
	if kind=="pickup" and node is SupplyPickup:
		node.global_position=pos
		if entry.size()>=5 and entry[4] is Array and entry[4].size() in [3,10]:
			var data:Array=entry[4];var flags:=int(data[1])
			node.is_available=bool(flags&1);node.visible=node.is_available
			node.delete_on_pickup=bool(flags&4);node.modulate.a=clampf(float(data[2])/255.,0.,1.)
			if not str(data[0]).is_empty():node.set_meta("weapon_id",str(data[0]))
			if data.size()==10:
				node.shared_total=clampi(int(data[3]),1,8);node.shared_stock=clampi(int(data[4]),0,node.shared_total)
				node.shared_reserved=int(data[5])&15;node.shared_claimed=int(data[6])&15;node.shared_hold=clampf(float(data[7]),0.,25.)
				node.shared_share_radius=clampf(float(data[8]),96.,140.);node.shared_medical=bool(data[9]);node.apply_shared_art()
		return
	if kind=="vehicle:mech" and entry.size()>=5 and entry[4] is PackedFloat32Array:
		var state:PackedFloat32Array=entry[4]
		if state.size()>=7:node.call("apply_network_visual",pos,state,_get_player_by_index(int(state[4])))
		return
	node.global_position=pos

# Update after the player state (which can independently revive an actor).
# When an occupied vehicle disappears, its pilot is visible again. Do not
# overwrite visibility of an unrelated entity that never occupied a vehicle.
func _sync_net_vehicle_pilots(release_only:bool=false)->void:
	var occupied:Dictionary={}
	for id in _net_objects:
		if str(_net_kinds.get(id,""))!="vehicle:mech":continue
		var vehicle:Node2D=_net_objects[id]
		if not is_instance_valid(vehicle):continue
		var pilot:PlayerEntity=vehicle.get("driver")
		if is_instance_valid(pilot) and not pilot.is_dead:occupied[pilot.player_index]=vehicle
	# Release old mech ownership before M151 processes transfers. A new
	# mech is attached AFTER the server's four seat updates in MissionWorld.
	for slot in _net_vehicle_pilots.keys():
		if not occupied.has(slot):
			var old:PlayerEntity=_net_vehicle_pilots[slot]
			if is_instance_valid(old):old.set_network_mech(null)
			_net_vehicle_pilots.erase(slot)
	if release_only:return
	for slot in occupied:
		var vehicle:CharacterBody2D=occupied[slot]
		var pilot:PlayerEntity=vehicle.get("driver")
		pilot.set_network_mech(vehicle)
		_net_vehicle_pilots[slot]=pilot

func _create_net_object(kind: String, id: int, pos: Vector2, _entry:Array=[]) -> Node2D:
	if kind=="zone_smoke":
		if _entry.size()<5 or not _entry[4] is PackedFloat32Array or _entry[4].size() not in [6,10]:return null
		var data:PackedFloat32Array=_entry[4]
		var smoke:=load("res://effects/smoke_cloud.tscn").instantiate() as SmokeCloudEffect
		smoke.visual_replica=true;smoke.duration=data[0];smoke.start_scale=data[1];smoke.end_scale=data[2];smoke.hold_fraction=data[3]
		entities.add_child(smoke);smoke.global_position=pos;smoke.apply_network_presentation(data)
		return smoke
	if kind=="zone_delta_trap":
		if _entry.size()<5 or not _entry[4] is PackedFloat32Array or _entry[4].size()!=2:return null
		var trap:=DeltaTrapEffect.new();trap.visual_replica=true;entities.add_child(trap);trap.global_position=pos;trap.apply_network_presentation(_entry[4]);return trap
	if kind=="zone_flare":
		if _entry.size()<5 or not _entry[4] is PackedFloat32Array or _entry[4].size()!=3:return null
		var flare_data:PackedFloat32Array=_entry[4]
		var flare:=FlareLightEffect.new();flare.visual_replica=true
		flare.duration=flare_data[0];flare.radius=flare_data[1]
		entities.add_child(flare);flare.global_position=pos;flare.apply_network_presentation(flare_data)
		return flare
	if kind=="zone_fire":
		if _entry.size()<5 or not _entry[4] is PackedFloat32Array or _entry[4].size()!=3:return null
		var data:PackedFloat32Array=_entry[4]
		var fire:=EnvironmentFire.new();fire.visual_replica=true;fire.burn_duration=data[0];fire.fire_size=data[1]
		entities.add_child(fire);fire.global_position=pos;fire.apply_network_presentation(data)
		return fire
	if kind=="vehicle:mech":
		var visual:=FurryMech.new()
		visual.set_meta("network_visual_puppet",true);entities.add_child(visual);visual.global_position=pos
		return visual
	var scene: PackedScene = net_object_scenes.get(kind, null)
	if scene == null:
		match kind:
			"barrel":
				scene = barrel_scene
			"mine":
				scene = mine_scene
			"pickup":
				scene = supply_pickup_scene
	if scene == null:
		return null
	var node := scene.instantiate() as Node2D
	if node == null:
		return null
	if node is ProximityMine:
		node.visual_replica=true;node.monitoring=false
		if _entry.size()>=5 and _entry[4] is PackedInt32Array and _entry[4].size()==3:
			node.catalog_art="mission" if int(_entry[4][1])==1 else ("claymore" if int(_entry[4][1])==2 else "")
	elif node is Barrel:node.visual_replica=true
	if node is SupplyPickup:
		# Replicas cannot collect, heal, or respawn independently of the host.
		node.is_network_puppet=true;node.monitoring=false
	entities.add_child(node)
	node.global_position = pos
	if node is Barrel and _entry.size()>=5 and int(_entry[4])==1:
		var art:=node.get_node_or_null("VisualRoot/Sprite2D") as Sprite2D
		if art:art.texture=preload("res://assets/missions/drum.svg");art.scale=Vector2.ONE*.18
	return node


## Client: the projectile of the snapshot.
func _create_net_projectile(id:int,pos:Vector2,entry:Array=[])->Node2D:
	var node:=Node2D.new();node.name="NetProjectile"
	var spr:=Sprite2D.new()
	var path_raw: Variant = entry[4] if entry.size()>=5 else ""
	var path: String = NET_PROJ_PATHS[int(path_raw)] if (path_raw is int and int(path_raw) >= 0 and int(path_raw) < NET_PROJ_PATHS.size()) else str(path_raw)
	var tex:Texture2D=null
	if path.begins_with("res://assets/") and ResourceLoader.exists(path):tex=load(path) as Texture2D
	if tex==null:tex=preload("res://assets/sprites/weapons/bullet_projectile.svg")
	spr.texture=tex;spr.scale=Vector2(float(entry[5]),float(entry[6])) if entry.size()>=7 else Vector2.ONE*.19
	node.add_child(spr);projectiles.add_child(node);node.global_position=pos
	return node


# =============================================================================
# HELPERS
# =============================================================================

## The number of the station of the operation, 1 when there is none.
func _mission_station_number() -> int:
	var idx := _read_optional_int(["station_index", "current_station"], -1)
	if idx >= 0:
		return idx + 1
	return maxi(1, run_station)


func _read_optional_int(names: Array, fallback: int) -> int:
	for n in names:
		if _has_property(str(n)):
			return int(self.get(str(n)))
	return fallback


func _read_optional_string(name: String, fallback: String) -> String:
	if _has_property(name):
		return str(self.get(name))
	return fallback


func _has_property(prop: String) -> bool:
	if _prop_cache.is_empty():
		for p in get_property_list():
			_prop_cache[str(p.get("name", ""))] = true
	return _prop_cache.has(prop)


# =============================================================================
# STUBS OF THE REMOVED SYSTEMS
# =============================================================================
# The classic combat mode (room maps, waves, DeathMatch, UpgradeManager) is
# gone. The waves are spawned by the operation itself. The stubs below stay
# only so that old callers still compile.

## Removed: the spawner of the waves. The operation spawns its own waves.
var spawner: Spawner = null

## Removed: the DeathMatch mode.
var is_deathmatch: bool = false

## Removed: the upgrade economy of the classic mode.
func _on_zombie_spawned(_zombie: ZombieEntity) -> void:
	pass
