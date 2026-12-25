class_name JeepM151
extends CharacterBody2D

const ExplosionHelper = preload("res://weapons/explosion_helper.gd")

signal driver_entered(jeep: JeepM151, player: PlayerEntity)
signal driver_exited(jeep: JeepM151, player: PlayerEntity)
signal destroyed(jeep: JeepM151, pos: Vector2)

@export var max_health: float = 400.0
@export var max_speed: float = 320.0 # ~2.5x player speed (128 px/s)
@export var accel: float = 235.0
@export var turn_speed: float = 2.6
@export var interact_radius: float = 83.0
@export var ram_damage: float = 120.0
@export var ram_min_speed: float = 8.0
@export var ram_knockback: float = 380.0
@export var ram_cooldown_sec: float = 0.35

var health: float = 400.0
var is_dead: bool = false
var driver: PlayerEntity = null
var branch_id: String = ""
var branch_accent: Color = Color.WHITE
var max_turret_ammo: int = 200
var turret_ammo: int = 200
var _base_max_health: float = 400.0
var _base_ram_damage: float = 120.0
var _base_turret_ammo: int = 200
var _ram_cooldowns: Dictionary = {}
var _current_speed: float = 0.0
var _collision_shape: CollisionShape2D = null


const JeepSprite := preload("res://world/missions/escort_jeep.gd")
const RIDER_SCALE := 1.32
const DISPLAY_SCALE := 0.98
const WHEELBASE := 64.0
const REVERSE_LIMIT := 125.0
const BRAKING := 620.0
const ROLL_RESISTANCE := 88.0
# Seat centers in the same model coordinates as tools/escort_jeep.mjs.
const SEATS := JeepSprite.SEATS
var riders: Array[PlayerEntity] = [null, null, null, null]
var _saved: Dictionary = {}
var replica := false
var _network_target := Vector2.ZERO
var _received := false
var _art := JeepSprite.new()
var _view := Node2D.new()
var _occupant := _art.cabin
var _bar := Node2D.new()
var _branch_fx := Node2D.new()
var _steering := 0.0
var _contacts := {}
var _impact_flash := 0.0


func _init() -> void:
	health = max_health
	add_to_group("vehicles")


func _ready() -> void:
	motion_mode = MOTION_MODE_FLOATING
	# Terrain blocks the chassis. Infected are handled by the impact query.
	collision_layer = 1
	collision_mask = 1
	rotation = -PI * 0.5
	_base_max_health = max_health
	_base_ram_damage = ram_damage
	_base_turret_ammo = max_turret_ammo
	health = max_health
	turret_ammo = max_turret_ammo
	var shape := RectangleShape2D.new()
	shape.size = Vector2(103, 50)
	_collision_shape = CollisionShape2D.new()
	_collision_shape.shape = shape
	add_child(_collision_shape)
	_view.name = "VehicleView"
	_view.scale = Vector2.ONE * DISPLAY_SCALE
	_view.rotation = -rotation
	add_child(_view)
	_view.add_child(_art)
	_art.drive(Vector2.UP, 0.0)
	_art.draw_rider.connect(_draw_rider)
	_branch_fx.z_index = 2
	_branch_fx.draw.connect(_draw_branch_fx)
	_view.add_child(_branch_fx)
	_bar.z_index = 3
	_bar.draw.connect(_draw_health)
	_view.add_child(_bar)
	var engine := VehicleAudio.new()
	engine.name = "EngineLoop"
	add_child(engine)
	if branch_id.is_empty() and not replica and UpgradeManager.get_level("jeep_m151", "stratagem") > 0:
		apply_branch_mods(UpgradeManager.get_stratagem_modifiers("jeep_m151"))


func apply_branch_mods(mods: Dictionary) -> void:
	branch_id = str(mods.get("branch_id", ""))
	var accent_raw = mods.get("accent_color", Color.WHITE)
	if accent_raw is Color:
		branch_accent = accent_raw
	elif accent_raw is String and not str(accent_raw).is_empty():
		branch_accent = Color(str(accent_raw))
	else:
		branch_accent = Color.WHITE

	max_health = _base_max_health
	ram_damage = _base_ram_damage
	max_turret_ammo = _base_turret_ammo

	if branch_id == "a":
		# Jungle Ram: x2.5 ram damage, +60% HP, spiky steel wedge bumper.
		ram_damage = _base_ram_damage * 2.5
		max_health = _base_max_health * 1.6
	elif branch_id == "b":
		# Mobile Pillbox: +50% turret ammo, armored gun shield on turret.
		max_turret_ammo = roundi(float(_base_turret_ammo) * 1.5)

	health = max_health
	turret_ammo = max_turret_ammo
	if is_instance_valid(_bar):
		_bar.queue_redraw()
	if is_instance_valid(_branch_fx):
		_branch_fx.queue_redraw()


func _unhandled_input(event: InputEvent) -> void:
	if is_dead or not event is InputEventKey or not event.pressed or event.echo:
		return
	var nm := get_node_or_null("/root/NetworkManager")
	var online: bool = nm != null and nm.is_network_active()
	var key: int = event.physical_keycode if event.physical_keycode else event.keycode
	var slot := [KEY_E, KEY_PERIOD, KEY_KP_3, KEY_KP_4].find(key) + 1
	if online:
		if slot != 1:
			return
		slot = nm.get_local_player_index()
	if slot == 0:
		return
	for p in get_tree().get_nodes_in_group("players"):
		if p is PlayerEntity and p.player_index == slot and not p.is_dead and not p.map_open:
			if nearest_for(p) != self:
				return
			if replica:
				nm.send_client_weapon_action("jeep")
			else:
				toggle_seat(p)
			get_viewport().set_input_as_handled()
			return


static func nearest_for(player: PlayerEntity) -> JeepM151:
	var best: JeepM151
	var distance := INF
	for car in player.get_tree().get_nodes_in_group("vehicles"):
		if not car is JeepM151 or car.is_dead or car.is_queued_for_deletion():
			continue
		if player in car.riders:
			return car
		var d := player.global_position.distance_to(car.global_position)
		if d <= car.interact_radius and d < distance and null in car.riders:
			best = car
			distance = d
	return best


func toggle_seat(player: PlayerEntity) -> void:
	if player in riders:
		leave(player)
	elif global_position.distance_to(player.global_position) <= interact_radius:
		enter(player)


func enter(player: PlayerEntity) -> bool:
	if is_dead or not is_instance_valid(player) or player.is_dead or null not in riders:
		return false
	if player.input_locked or player.map_open or player.carrying_cargo or player.is_diving:
		return false
	_seat(player, riders.find(null))
	return true


func _seat(player: PlayerEntity, index: int) -> void:
	riders[index] = player
	_saved[player] = [player.collision_layer, player.collision_mask, player.lobby_invulnerable, player.visible, player.input_locked]
	player.collision_layer = 0
	player.collision_mask = 0
	player.visible = false
	player.input_locked = true
	player.lobby_invulnerable = true
	player.move_velocity = Vector2.ZERO
	player.velocity = Vector2.ZERO
	player.knockback_velocity = Vector2.ZERO
	player.global_position = global_position
	player.facing_direction = Vector2.from_angle(rotation)
	if index == 0:
		driver = player
		driver_entered.emit(self, player)
	_occupant.queue_redraw()


func _exit_tree() -> void:
	is_dead = true
	_empty()


func _empty() -> void:
	for p in riders.duplicate():
		if is_instance_valid(p):
			leave(p, true)


func _exit_point(player: PlayerEntity) -> Vector2:
	var index := riders.find(player)
	var side := -1.0 if index % 2 == 0 else 1.0
	var x: float = SEATS[index].x
	if not is_inside_tree() or is_queued_for_deletion():
		return global_position + Vector2(x, side * 46).rotated(rotation)
	var query := PhysicsShapeQueryParameters2D.new()
	var shape := CircleShape2D.new()
	shape.radius = 13.0
	query.shape = shape
	query.collision_mask = 7
	query.exclude = [player.get_rid(), get_rid()]
	var space := get_world_2d().direct_space_state
	for offset in [Vector2(x,side*46),Vector2(x,-side*46),Vector2(31,-46),Vector2(31,46),Vector2(-69,0),Vector2(69,0)]:
		var target := global_position + Vector2(offset).rotated(rotation)
		query.transform = Transform2D(0.0, target)
		if space.intersect_shape(query, 1).is_empty():
			return target
	return Vector2.INF


func exit() -> PlayerEntity:
	return leave(driver)


func leave(player: PlayerEntity, force := false) -> PlayerEntity:
	if not is_instance_valid(player) or player not in riders:
		return null
	var point := player.global_position if replica else _exit_point(player)
	if point == Vector2.INF:
		if not force:
			return null
		point = global_position
	var index := riders.find(player)
	riders[index] = null
	var saved: Array = _saved[player]
	_saved.erase(player)
	player.global_position = point
	player.collision_layer = saved[0]
	player.collision_mask = saved[1]
	player.lobby_invulnerable = saved[2]
	player.visible = saved[3]
	player.input_locked = saved[4]
	if index == 0:
		driver = null
		_current_speed = 0.0
		_steering = 0.0
		velocity = Vector2.ZERO
		driver_exited.emit(self, player)
		if not replica and not is_dead:
			_promote()
	_occupant.queue_redraw()
	return player


func _promote() -> void:
	for i in range(1, riders.size()):
		if is_instance_valid(riders[i]) and not riders[i].is_dead:
			driver = riders[i]
			riders[0] = driver
			riders[i] = null
			driver_entered.emit(self, driver)
			return


func _sync_riders() -> void:
	for player in riders:
		if is_instance_valid(player):
			player.global_position = global_position
			player.facing_direction = Vector2.from_angle(_art.heading * PI / 4.0)
			player.visible = false
	_occupant.queue_redraw()


func _physics_process(delta: float) -> void:
	if is_dead:
		return
	if replica:
		global_position = global_position.lerp(_network_target, minf(1.0, delta * 24.0))
		_sync_riders()
		return
	for i in riders.size():
		if not is_instance_valid(riders[i]):
			riders[i] = null
		elif riders[i].is_dead:
			leave(riders[i], true)
	if not is_instance_valid(driver):
		driver = null
		_promote()
	if _impact_flash > 0.0:
		_impact_flash = maxf(0.0, _impact_flash - delta)
		_art.modulate = Color.WHITE.lerp(Color(1.5, 0.55, 0.45), _impact_flash / 0.14)
	for id in _ram_cooldowns.keys():
		_ram_cooldowns[id] -= delta
		if _ram_cooldowns[id] <= 0.0:
			_ram_cooldowns.erase(id)
	if not is_instance_valid(driver):
		_contacts.clear()
		return
	var controls := Vector2.ZERO
	if driver.map_open:
		_current_speed = 0.0
	elif driver.is_remote_controlled:
		controls = driver.remote_move_vec
	else:
		var im := get_node_or_null("/root/InputManager")
		if im:
			controls = im.get_p1_move_vector() if driver.player_index == 1 else im.get_p2_move_vector()
	_drive(controls, delta)
	_sync_riders()
	_check_ram_targets()


func _drive(controls: Vector2, delta: float) -> void:
	# Restore full pedal travel when the input manager normalizes two keys.
	var pedal := clampf(-controls.y * 1.42, -1.0, 1.0)
	var steer := clampf(controls.x * 1.42, -1.0, 1.0)
	var braking := pedal * _current_speed < 0.0
	if is_zero_approx(pedal) or braking:
		_current_speed = move_toward(_current_speed, 0.0, (BRAKING if braking else ROLL_RESISTANCE) * delta)
	else:
		var limit := max_speed if pedal > 0.0 else REVERSE_LIMIT
		_current_speed = move_toward(_current_speed, pedal * limit, accel * delta)
	_steering = move_toward(_steering, steer, delta * (5.0 if is_zero_approx(steer) else 3.5))
	var speed_ratio := absf(_current_speed) / max_speed
	var wheel_angle := _steering * lerpf(0.68, 0.31, speed_ratio)
	var yaw := clampf(_current_speed * tan(wheel_angle) / WHEELBASE, -turn_speed, turn_speed)
	rotation += yaw * delta
	var forward := Vector2.from_angle(rotation)
	velocity = forward * _current_speed
	var before := global_position
	move_and_slide()
	var travel := global_position - before
	if get_slide_collision_count() > 0:
		_current_speed = velocity.dot(forward)
	_view.rotation = -rotation
	_art.drive(forward, travel.dot(forward) / DISPLAY_SCALE)
	if not branch_id.is_empty():
		_branch_fx.queue_redraw()


func _check_ram_targets() -> void:
	var query := PhysicsShapeQueryParameters2D.new()
	query.shape = _collision_shape.shape
	query.transform = _collision_shape.global_transform
	query.collision_mask = 4
	query.margin = 1.0
	var touching := {}
	for hit in get_world_2d().direct_space_state.intersect_shape(query, 64):
		var enemy := hit.collider as CreatureBase
		if not is_instance_valid(enemy) or enemy.is_dead or enemy is PlayerEntity:
			continue
		var id := enemy.get_instance_id()
		var local := to_local(enemy.global_position)
		var extents := (_collision_shape.shape as RectangleShape2D).size * 0.5
		var nearest := local.clamp(-extents, extents)
		var normal := (local - nearest).normalized().rotated(rotation)
		if normal.is_zero_approx():
			normal = velocity.normalized()
		var impact := maxf(0.0, (velocity - enemy.velocity).dot(normal))
		if _contacts.has(id):
			touching[id] = true
			continue
		if impact < ram_min_speed:
			continue
		touching[id] = true
		if apply_ram_to(enemy, normal, impact):
			_current_speed *= 0.88
			if is_dead:
				return
	_contacts = touching


func apply_ram_to(target: Node2D, dir: Vector2 = Vector2.ZERO, impact: float = 320.0) -> bool:
	if is_dead or not is_instance_valid(target) or target is PlayerEntity:
		return false
	var nid: int = target.get_instance_id()
	if _ram_cooldowns.has(nid):
		return false
	if not target.has_method("take_damage"):
		return false
	var push_dir := dir.normalized() if dir.length_squared() > 0.001 else Vector2.from_angle(rotation)
	var force := clampf(impact / max_speed, 0.0, 1.0)
	var damage := ram_damage * lerpf(0.08, 1.0, force)
	target.take_damage(damage, self, push_dir * ram_knockback * maxf(0.2, force))
	take_damage(lerpf(3.0, 16.0, force), target)
	_ram_cooldowns[nid] = ram_cooldown_sec
	return true


func take_damage(amount: float, _attacker: Node = null, _knockback: Vector2 = Vector2.ZERO, _source_type: String = "") -> void:
	if is_dead:
		return
	health = maxf(0.0, health - amount)
	_impact_flash = 0.14
	_bar.queue_redraw()
	if health <= 0.0:
		die()


func die() -> void:
	if is_dead:
		return
	is_dead = true
	health = 0.0
	_empty()
	destroyed.emit(self, global_position)
	if is_inside_tree():
		ExplosionHelper.detonate(self, global_position, 220.0, 110.0, self, 1, 0, true)
	queue_free()


func network_state() -> Array:
	var slots := PackedInt32Array()
	for p in riders:
		slots.append(p.player_index if is_instance_valid(p) else 0)
	return [get_instance_id(), global_position, rotation, _art.rolling_distance, health, slots, velocity]


func apply_replica(data: Array, world: Node) -> void:
	_network_target = data[1]
	if not _received or global_position.distance_to(_network_target) > 160.0:
		global_position = _network_target
	_received = true
	rotation = data[2]
	_view.rotation = -rotation
	_art.rolling_distance = data[3]
	_art.drive(Vector2.from_angle(rotation), 0.0)
	health = data[4]
	_bar.queue_redraw()
	velocity = data[6]
	for i in riders.size():
		if data[5][i] and not is_instance_valid(riders[i]):
			var p: PlayerEntity = world._get_player_by_index(data[5][i])
			if is_instance_valid(p):
				_seat(p, i)
	_sync_riders()


func _draw_limb(rig: Node, part: String, start: Vector2, end: Vector2, width: float) -> void:
	var sprite := rig.get_part(part) as Sprite2D
	if not sprite or not sprite.texture:
		return
	width *= RIDER_SCALE
	var axis := end - start
	_occupant.draw_set_transform(start, axis.angle() - PI * 0.5)
	_occupant.draw_texture_rect(sprite.texture, Rect2(-width * 0.5, -0.5, width, axis.length() + 1), false)
	_occupant.draw_set_transform(Vector2.ZERO)


func _draw_rider(i: int, center: Vector2) -> void:
	var actor := riders[i]
	if not is_instance_valid(actor) or not is_instance_valid(actor.visual_root):
		return
	var rig = actor.visual_root.get("_body_rig")
	if not rig or not rig.is_configured():
		return
	var head := rig.get_part("head") as Sprite2D
	var torso := rig.get_part("torso") as Sprite2D
	var forward := Vector2.from_angle(_art.heading * PI / 4.0)
	var across := forward.orthogonal() * Vector2(1,0.5)
	var reach := forward * Vector2(1,0.5)
	# Keep the pelvis on the cushion and the steering wheel fixed to the dashboard.
	var hips := center + Vector2(0, 17)
	var wheel := center + reach * 10 + Vector2(0, 12)
	center = hips - Vector2(0, 17 * RIDER_SCALE)
	if _art.heading in [0, 4]:
		center.x += 3.0 if SEATS[i].rotated(_art.heading * PI / 4.0).y < 0 else -2.0
	elif _art.heading == 2 and i >= 2:
		center.y += 3.0
	elif _art.heading == 6 and i < 2:
		center.y -= 2.0
	var shoulder := center + Vector2(0, 9 * RIDER_SCALE)
	for side: int in [-1, 1]:
		var suffix := "_left" if side < 0 else "_right"
		var hip := hips + across * side * 3.0
		var knee := hip + reach * 8 + Vector2.UP
		_draw_limb(rig, "shin" + suffix, knee, knee + Vector2(0, 6), 4.3)
		_draw_limb(rig, "thigh" + suffix, hip, knee, 5)
	if torso and torso.texture:
		var size := torso.texture.get_size()
		size *= 13.0 * RIDER_SCALE / maxf(size.x, size.y)
		_occupant.draw_texture_rect(torso.texture, Rect2(center + Vector2(0, 11 * RIDER_SCALE) - size * 0.5, size), false)
	if i == 0 and forward.y >= -0.1:
		_occupant.draw_arc(wheel, 4.4, 0, TAU, 12, Color("211e16"), 1.8)
	for side: int in [-1, 1]:
		if side * across.y < -0.1 or forward.y < -0.9:
			continue
		var suffix := "_left" if side < 0 else "_right"
		var arm := shoulder + across * side * 5.0 * RIDER_SCALE
		var elbow := arm + Vector2(0, 5 * RIDER_SCALE) + reach * 2
		var hand := hips + across * side * 4.0 + reach * 6 + Vector2.UP * 2
		if i == 0:
			hand = wheel + across * side * 4.0 + Vector2(0, side * _steering * 2)
		_draw_limb(rig, "upper_arm" + suffix, arm, elbow, 4.5)
		_draw_limb(rig, "forearm" + suffix, elbow, hand, 3.8)
		_draw_limb(rig, "hand" + suffix, hand - Vector2.UP * RIDER_SCALE, hand + Vector2.UP * RIDER_SCALE, 3.4)
	if head and head.texture:
		var size := head.texture.get_size()
		size *= 15.0 * RIDER_SCALE / maxf(size.x, size.y)
		_occupant.draw_texture_rect(head.texture, Rect2(center - size * 0.5, size), false)


func _draw_branch_fx() -> void:
	if branch_id.is_empty():
		return
	var forward := Vector2.from_angle(_art.heading * PI / 4.0)
	var reach := forward * Vector2(1.0, 0.52)
	var across := forward.orthogonal() * Vector2(1.0, 0.52)
	if branch_id == "a":
		# Spiky steel wedge bumper at the front of the jeep.
		var base_c := reach * 42.0 + Vector2(0, 6.0)
		var tip := base_c + reach * 19.0
		var left_pt := base_c - across * 24.0
		var right_pt := base_c + across * 24.0
		var wedge := PackedVector2Array([left_pt, tip, right_pt, base_c - reach * 4.0])
		_branch_fx.draw_colored_polygon(wedge, Color(0.28, 0.30, 0.32, 0.96))
		_branch_fx.draw_polyline(PackedVector2Array([left_pt, tip, right_pt]), Color(0.95, 0.52, 0.2, 0.95), 2.4, true)
		for t: float in [-0.65, -0.25, 0.25, 0.65]:
			var sp_base: Vector2 = base_c + across * (t * 22.0) + reach * ((1.0 - absf(t)) * 10.0)
			var sp_tip: Vector2 = sp_base + reach * 11.0
			_branch_fx.draw_line(sp_base, sp_tip, Color(0.86, 0.88, 0.9, 0.98), 2.4, true)
	elif branch_id == "b":
		# Armored gun shield on the rear turret mount.
		var turret_c := -reach * 10.0 + Vector2(0, -18.0)
		var p_l := turret_c - across * 16.0
		var p_r := turret_c + across * 16.0
		var p_tl := p_l + Vector2(0, -13.0) + reach * 5.0
		var p_tr := p_r + Vector2(0, -13.0) + reach * 5.0
		var shield := PackedVector2Array([p_l, p_tl, p_tr, p_r])
		_branch_fx.draw_colored_polygon(shield, Color(0.32, 0.38, 0.42, 0.95))
		_branch_fx.draw_polyline(PackedVector2Array([p_l, p_tl, p_tr, p_r, p_l]), Color(0.68, 0.82, 0.92, 0.95), 2.0, true)
		# Barrel slit & dual barrel tips.
		var slit_c := (p_tl + p_tr) * 0.5 + Vector2(0, 4.0)
		_branch_fx.draw_line(slit_c - across * 3.0, slit_c - across * 3.0 + reach * 14.0, Color(0.16, 0.18, 0.2, 0.95), 2.2, true)
		_branch_fx.draw_line(slit_c + across * 3.0, slit_c + across * 3.0 + reach * 14.0, Color(0.16, 0.18, 0.2, 0.95), 2.2, true)


func _draw_health() -> void:
	if health < max_health:
		var ratio := health / max_health
		_bar.draw_rect(Rect2(-26, -88, 52, 6), Color("211f19"))
		_bar.draw_rect(Rect2(-25, -87, 50 * ratio, 4), Color("96b562") if ratio > 0.35 else Color("de603d"))
