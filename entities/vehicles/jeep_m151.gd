class_name JeepM151
extends CharacterBody2D

const JEEP_ART:Texture2D=preload("res://assets/lobby/decor/jeep.svg")
const ExplosionHelper = preload("res://weapons/explosion_helper.gd")

signal driver_entered(jeep: JeepM151, player: PlayerEntity)
signal driver_exited(jeep: JeepM151, player: PlayerEntity)
signal destroyed(jeep: JeepM151, pos: Vector2)

@export var max_health: float = 400.0
@export var max_speed: float = 320.0 # ~2.5x player speed (128 px/s)
@export var accel: float = 420.0
@export var turn_speed: float = 2.6
@export var interact_radius: float = 56.0
@export var ram_damage: float = 120.0
@export var ram_min_speed: float = 60.0
@export var ram_knockback: float = 380.0
@export var ram_cooldown_sec: float = 0.35

var health: float = 400.0
var is_dead: bool = false
var driver: PlayerEntity = null
var _ram_cooldowns: Dictionary = {}
var _current_speed: float = 0.0
var _collision_shape: CollisionShape2D = null


func _init() -> void:
	health = max_health
	add_to_group("vehicles")


var _volume_sky_shadow:Polygon2D
var _volume_light_occluder:LightOccluder2D

func _ready() -> void:
	_volume_sky_shadow=GameGroundShadow.volume_cast(self,"jeep",Vector2(0,24),68.,38.)
	_volume_light_occluder=GameGroundShadow.body_occluder(self)
	GameGroundShadow.update_body_occluder(_volume_light_occluder,Vector2(0,24),68.,25.,GameGroundShadow.FLASHLIGHT_MASK,true)
	health = max_health
	if _collision_shape == null:
		var shape := RectangleShape2D.new()
		shape.size = Vector2(54.0, 30.0)
		_collision_shape = CollisionShape2D.new()
		_collision_shape.shape = shape
		add_child(_collision_shape)
	var engine:=VehicleAudio.new()
	engine.name="EngineLoop"
	engine.heavy=false
	add_child(engine)

	queue_redraw()


func _unhandled_input(event: InputEvent) -> void:
	if is_dead:
		return
	if event is InputEventKey:
		var ke := event as InputEventKey
		if ke.pressed and not ke.echo and ke.keycode == KEY_E:
			if driver != null:
				exit()
				get_viewport().set_input_as_handled()
			else:
				var nearest := _find_nearest_player()
				if nearest != null and enter(nearest):
					get_viewport().set_input_as_handled()


func _find_nearest_player() -> PlayerEntity:
	if not is_inside_tree():
		return null
	var best: PlayerEntity = null
	var best_dist := interact_radius
	for node in get_tree().get_nodes_in_group("players"):
		if node is PlayerEntity:
			var p := node as PlayerEntity
			if p.is_dead or p.input_locked:
				continue
			var d := global_position.distance_to(p.global_position)
			if d <= best_dist:
				best_dist = d
				best = p
	return best


func enter(player: PlayerEntity) -> bool:
	if is_dead or driver != null or player == null or not is_instance_valid(player) or player.is_dead:
		return false
	driver = player
	driver.visible = false
	driver.input_locked = true
	driver.lobby_invulnerable = true
	driver.global_position = global_position
	driver_entered.emit(self, driver)
	queue_redraw()
	return true


func exit() -> PlayerEntity:
	if driver == null or not is_instance_valid(driver):
		driver = null
		return null
	var exited := driver
	driver = null
	exited.visible = true
	exited.input_locked = false
	exited.lobby_invulnerable = false
	exited.global_position = global_position + Vector2.from_angle(rotation + PI * 0.5) * 34.0
	driver_exited.emit(self, exited)
	queue_redraw()
	return exited


func _physics_process(delta: float) -> void:
	GameGroundShadow.refresh_cast(_volume_sky_shadow)
	if is_dead:
		return

	# Tick ram cooldowns
	if not _ram_cooldowns.is_empty():
		var expired: Array[int] = []
		for nid in _ram_cooldowns.keys():
			var t := float(_ram_cooldowns[nid]) - delta
			if t <= 0.0:
				expired.append(nid)
			else:
				_ram_cooldowns[nid] = t
		for nid in expired:
			_ram_cooldowns.erase(nid)

	var throttle := 0.0
	var steer := 0.0
	if driver != null and is_instance_valid(driver) and not driver.is_dead:
		if is_inside_tree() and has_node("/root/InputManager"):
			var im := get_node("/root/InputManager")
			var mv: Vector2 = im.get_p1_move_vector() if driver.player_index == 1 else im.get_p2_move_vector()
			throttle = -mv.y
			steer = mv.x
		elif is_inside_tree():
			if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP):
				throttle += 1.0
			if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN):
				throttle -= 1.0
			if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT):
				steer += 1.0
			if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT):
				steer -= 1.0

	if absf(throttle) > 0.01:
		_current_speed = move_toward(_current_speed, throttle * max_speed, accel * delta)
	else:
		_current_speed = move_toward(_current_speed, 0.0, accel * 1.4 * delta)

	if absf(_current_speed) > 10.0 and absf(steer) > 0.01:
		var dir_sign := 1.0 if _current_speed >= 0.0 else -1.0
		rotation += steer * turn_speed * dir_sign * delta

	velocity = Vector2.from_angle(rotation) * _current_speed
	if is_inside_tree():
		move_and_slide()
	else:
		global_position += velocity * delta

	if driver != null and is_instance_valid(driver):
		driver.global_position = global_position
		queue_redraw()

	if absf(_current_speed) >= ram_min_speed:
		_check_ram_targets()


func _check_ram_targets() -> void:
	var targets: Array = []
	if is_inside_tree():
		targets = get_tree().get_nodes_in_group("creatures")
	if targets.is_empty():
		return
	var forward := Vector2.from_angle(rotation)
	for node in targets:
		if not is_instance_valid(node) or node == driver:
			continue
		if not (node is Node2D):
			continue
		var n2 := node as Node2D
		if "is_dead" in n2 and bool(n2.is_dead):
			continue
		if global_position.distance_to(n2.global_position) <= 34.0:
			apply_ram_to(n2, forward)


func apply_ram_to(target: Node2D, dir: Vector2 = Vector2.ZERO) -> bool:
	if target == null or not is_instance_valid(target) or target == driver:
		return false
	var nid: int = target.get_instance_id()
	if _ram_cooldowns.has(nid):
		return false
	if not target.has_method("take_damage"):
		return false
	var push_dir := dir.normalized() if dir.length_squared() > 0.001 else Vector2.from_angle(rotation)
	target.take_damage(ram_damage, self, push_dir * ram_knockback)
	_ram_cooldowns[nid] = ram_cooldown_sec
	return true


func take_damage(amount: float, _attacker: Node = null, _knockback: Vector2 = Vector2.ZERO, _source_type: String = "") -> void:
	if is_dead:
		return
	health = maxf(0.0, health - amount)
	queue_redraw()
	if health <= 0.0:
		die()


func die() -> void:
	if is_dead:
		return
	is_dead = true
	health = 0.0
	if driver != null:
		exit()
	destroyed.emit(self, global_position)
	if is_inside_tree():
		ExplosionHelper.detonate(self, global_position, 220.0, 110.0, self, 1, 0, true)
	queue_free()


func _draw() -> void:
	# Same approved isometric vehicle art used in the firebase and missions.
	# Keep the sprite in world projection while vehicle heading still drives
	# physics; mirror the silhouette instead of tilting it upside down.
	draw_set_transform(Vector2.ZERO,-global_rotation)
	draw_texture_rect(GameGroundShadow.CONTACT,Rect2(-34,15,68,24),false)
	var art:=JEEP_ART
	if art:
		var facing:=Vector2.from_angle(global_rotation)
		var flip:=1.0 if facing.x<0 else -1.0
		draw_set_transform(Vector2(0,-5),-global_rotation,Vector2(flip,1))
		draw_texture_rect(art,Rect2(-37,-28,74,60),false)
		draw_set_transform(Vector2.ZERO,-global_rotation)
		if is_instance_valid(driver):
			var rig=driver.visual_root.get("_body_rig") if driver.visual_root else null
			if rig and rig.is_configured():
				var head:Texture2D=rig.get_part("head").texture
				if head:draw_texture_rect(head,Rect2(flip*6-7,-11,15,15),false)

	# Health bar if damaged
	if health < max_health:
		var ratio := clampf(health / maxf(max_health, 1.0), 0.0, 1.0)
		draw_rect(Rect2(-20, -24, 40, 4), Color(0.1, 0.1, 0.1, 0.8))
		draw_rect(Rect2(-20, -24, 40.0 * ratio, 4), Color(0.35, 0.85, 0.35, 1.0) if ratio > 0.35 else Color(0.95, 0.3, 0.25, 1.0))
