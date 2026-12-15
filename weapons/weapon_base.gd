class_name WeaponBase
extends Node2D

signal weapon_fired(weapon: WeaponBase)
signal ammo_changed(current_ammo: int, total_ammo: int)
signal weapon_empty(weapon: WeaponBase)

const INFINITE_AMMO: int = 999999
const CELL_SIZE_PX: float = 32.0
const LOGIC_FPS: float = 25.0

@export var weapon_id: String = "weapon"
@export var weapon_name: String = "Weapon"
@export var damage: float = 25.0
@export var fire_rate: float = 10.0 # frames at 25 FPS
@export var cooldown_time: float = 0.25 # seconds between shots
@export var is_auto: bool = false
@export var max_ammo: int = INFINITE_AMMO
@export var spread_angle: float = 0.0 # in radians or degrees
@export var range_px: float = 256.0 # 8 cells default

var ammo: int = INFINITE_AMMO
var cooldown_timer: float = 0.0
var weapon_owner: Node2D = null
var wide_shot: int = 0
var bigger_bang: int = 0
var cluster_explode: int = 0

var _base_captured: bool = false
var _base_damage: float = 25.0
var _base_fire_rate: float = 10.0
var _base_max_ammo: int = INFINITE_AMMO
var _base_range_px: float = 256.0
var _applied_upgrades: Dictionary = {}
var _last_fire_attempt_tick: int = -1

@export var projectile_scene: PackedScene = null


func _init() -> void:
	ammo = max_ammo


func _ready() -> void:
	_capture_base_stats()
	ammo = max_ammo
	ammo_changed.emit(ammo, max_ammo)
	if get_parent() is Node2D:
		weapon_owner = get_parent()


func _capture_base_stats() -> void:
	if _base_captured:
		return
	_base_captured = true
	_base_damage = damage
	_base_fire_rate = fire_rate
	_base_max_ammo = max_ammo
	_base_range_px = range_px


func apply_as2_upgrades(props: Dictionary) -> void:
	_capture_base_stats()
	if props.is_empty():
		return

	if props.get("FatalDamage", false):
		damage = _base_damage * 10.0
	elif props.get("QuadDamage", false):
		damage = _base_damage * 4.0
	elif props.get("DoubleDamage", false):
		damage = _base_damage * 2.0

	if props.get("RapidFire", false):
		fire_rate = maxf(roundf(_base_fire_rate / 4.0), 2.0)
		cooldown_time = fire_rate / LOGIC_FPS
		cooldown_timer = 0.0
		is_auto = true
	elif props.get("FastFire", false):
		is_auto = true

	if props.get("BiggerBang", false):
		bigger_bang = 2
	elif props.get("BigBang", false):
		bigger_bang = 1

	if props.get("ClusterExplode", false):
		cluster_explode = 1

	if props.get("WiderShot", false):
		wide_shot = 2
	elif props.get("WideShot", false):
		wide_shot = 1

	if props.get("InfinateAmmo", false) and not _applied_upgrades.get("InfinateAmmo", false):
		_applied_upgrades["InfinateAmmo"] = true
		max_ammo = INFINITE_AMMO
		ammo = INFINITE_AMMO
		ammo_changed.emit(ammo, max_ammo)
	elif props.get("QuadAmmo", false) and not _applied_upgrades.get("QuadAmmo", false):
		_applied_upgrades["QuadAmmo"] = true
		if _base_max_ammo != INFINITE_AMMO:
			max_ammo = _base_max_ammo * 4
			ammo = max_ammo
			ammo_changed.emit(ammo, max_ammo)
	elif props.get("DoubleAmmo", false) and not _applied_upgrades.get("DoubleAmmo", false):
		_applied_upgrades["DoubleAmmo"] = true
		if _base_max_ammo != INFINITE_AMMO:
			max_ammo = _base_max_ammo * 2
			ammo = max_ammo
			ammo_changed.emit(ammo, max_ammo)

	if props.get("InfinateRange", false):
		range_px = 100.0 * CELL_SIZE_PX
	elif props.get("LongShot", false):
		range_px = _base_range_px * 1.5


func _physics_process(delta: float) -> void:
	if cooldown_timer > 0.0:
		cooldown_timer = maxf(0.0, cooldown_timer - delta)


func can_fire() -> bool:
	if cooldown_timer > 0.0:
		return false
	if is_empty():
		return false
	return true


func is_empty() -> bool:
	if max_ammo == INFINITE_AMMO:
		return false
	return ammo <= 0


func fire(from_pos: Vector2, direction: Vector2) -> bool:
	if is_inside_tree():
		var tick: int = Engine.get_physics_frames()
		if not is_auto and _last_fire_attempt_tick >= 0 and tick == _last_fire_attempt_tick + 1:
			_last_fire_attempt_tick = tick
			return false
		_last_fire_attempt_tick = tick

	if not can_fire():
		if is_empty():
			weapon_empty.emit(self)
		return false

	if not _spawn_projectiles(from_pos, direction):
		return false

	cooldown_timer = cooldown_time

	if max_ammo != INFINITE_AMMO:
		ammo = maxi(0, ammo - 1)
		ammo_changed.emit(ammo, max_ammo)

	_play_fire_sound()
	weapon_fired.emit(self)
	return true


func _spawn_projectiles(from_pos: Vector2, direction: Vector2) -> bool:
	if projectile_scene:
		var proj = projectile_scene.instantiate()
		if "damage" in proj:
			proj.damage = damage
		if "direction" in proj:
			proj.direction = direction.normalized()
		if "max_range" in proj and range_px > 0.0:
			proj.max_range = range_px
		proj.global_position = from_pos
		if "source_owner" in proj:
			proj.source_owner = weapon_owner
		_add_projectile_to_world(proj)
	return true


func _add_projectile_to_world(proj: Node2D) -> void:
	if is_inside_tree() and get_tree().current_scene:
		var container := get_tree().current_scene.get_node_or_null("Projectiles")
		if container and (proj is Area2D or proj is Line2D):
			container.add_child(proj)
		else:
			var entities_node := get_tree().current_scene.get_node_or_null("Entities")
			if entities_node and not (proj is Area2D or proj is Line2D):
				entities_node.add_child(proj)
			else:
				get_tree().current_scene.add_child(proj)
	elif get_parent():
		get_parent().add_child(proj)
	else:
		add_child(proj)


func _play_fire_sound() -> void:
	pass


func add_ammo(amount: int) -> void:
	if max_ammo == INFINITE_AMMO:
		return
	ammo = mini(max_ammo, ammo + amount)
	ammo_changed.emit(ammo, max_ammo)


func reset_cooldown() -> void:
	cooldown_timer = 0.0
	_last_fire_attempt_tick = -1
