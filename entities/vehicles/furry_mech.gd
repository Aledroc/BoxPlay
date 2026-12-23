class_name FurryMech
extends CharacterBody2D

## «Фурри-мех «Рысь»» — тяжёлая техника, которую вызывает стратагема «furry_mech».
##
## Игрок подходит к меху и садится в него (E), после этого:
##   * WASD/стрелки — движение меха, мышь — прицел;
##   * ЛКМ — основной ствол (M60 «Свинья»);
##   * ПКМ — второй ствол (M79 «Тампер», гранатомёт);
##   * E — выйти из меха.
##
## Пока игрок в мехе, корпус гасит 65% урона, а снаряды меха считаются
## выпущенными игроком, поэтому пули не задевают водителя.

signal driver_entered(mech: FurryMech, player: PlayerEntity)
signal driver_exited(mech: FurryMech, player: PlayerEntity)
signal destroyed(mech: FurryMech, pos: Vector2)
signal primary_fired()
signal secondary_fired()

const ExplosionHelper = preload("res://weapons/explosion_helper.gd")

@export var max_health: float = 620.0
@export var max_speed: float = 235.0
@export var accel: float = 380.0
@export var turn_speed: float = 7.0
@export var interact_radius: float = 86.0
## How much damage the driver takes inside the hull.
@export var driver_damage_mult: float = 0.35

var health: float = 620.0
var is_dead: bool = false
var driver: PlayerEntity = null
var aim_direction: Vector2 = Vector2.RIGHT

var _primary: WeaponBase = null
var _secondary: WeaponBase = null
var _collision_shape: CollisionShape2D = null


func _ready() -> void:
	health = max_health
	add_to_group("vehicles")
	if _collision_shape == null:
		var shape := RectangleShape2D.new()
		shape.size = Vector2(58.0, 44.0)
		_collision_shape = CollisionShape2D.new()
		_collision_shape.shape = shape
		add_child(_collision_shape)

	# Основной ствол: тяжёлый пулемёт ЛКМ.
	_primary = WeaponM60.new()
	_primary.max_ammo = WeaponBase.INFINITE_AMMO
	_primary.ammo = WeaponBase.INFINITE_AMMO
	_primary.cooldown_time = 0.12
	add_child(_primary)

	# Второй ствол: гранатомёт ПКМ.
	_secondary = WeaponM79.new()
	_secondary.damage = 110.0
	_secondary.max_ammo = WeaponBase.INFINITE_AMMO
	_secondary.ammo = WeaponBase.INFINITE_AMMO
	_secondary.cooldown_time = 1.1
	add_child(_secondary)

	queue_redraw()


func _unhandled_input(event: InputEvent) -> void:
	if is_dead:
		return
	if event is InputEventKey:
		var ke := event as InputEventKey
		if ke.pressed and not ke.echo and ke.keycode == KEY_E:
			if driver != null:
				exit()
			else:
				var nearest := _find_nearest_player()
				if nearest != null:
					enter(nearest)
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
	driver.global_position = global_position
	driver.set_meta("damage_taken_mult", driver_damage_mult)
	_set_driver_collision(player, false)
	# Снаряды меха не должны попадать в водителя.
	if _primary != null and is_instance_valid(_primary):
		_primary.weapon_owner = player
	if _secondary != null and is_instance_valid(_secondary):
		_secondary.weapon_owner = player
	driver_entered.emit(self, driver)
	queue_redraw()
	return true


func exit() -> PlayerEntity:
	if driver == null:
		return null
	var exited := driver
	driver = null
	if is_instance_valid(exited):
		exited.visible = true
		exited.input_locked = false
		exited.global_position = global_position + Vector2.from_angle(rotation + PI * 0.5) * 44.0
		if exited.has_meta("damage_taken_mult"):
			exited.remove_meta("damage_taken_mult")
		_set_driver_collision(exited, true)
	# Стволы снова принадлежат меху.
	if _primary != null and is_instance_valid(_primary):
		_primary.weapon_owner = self
	if _secondary != null and is_instance_valid(_secondary):
		_secondary.weapon_owner = self
	driver_exited.emit(self, exited)
	queue_redraw()
	return exited if is_instance_valid(exited) else null


func _set_driver_collision(player: PlayerEntity, enabled: bool) -> void:
	if player == null or not is_instance_valid(player):
		return
	var shape := player.get_node_or_null("CollisionShape2D") as CollisionShape2D
	if shape != null:
		shape.set_deferred("disabled", not enabled)


func _physics_process(delta: float) -> void:
	if is_dead:
		return

	# Погибший или удалённый водитель больше не держит мех.
	if driver != null and (not is_instance_valid(driver) or driver.is_dead):
		exit()

	var move_vec := Vector2.ZERO
	var aim := Vector2.ZERO
	if driver != null and is_instance_valid(driver) and not driver.is_dead:
		var im := get_node_or_null("/root/InputManager")
		if im != null:
			move_vec = im.get_p1_move_vector() if driver.player_index == 1 else im.get_p2_move_vector()
		if driver.player_index == 1:
			var to_mouse := get_global_mouse_position() - global_position
			if to_mouse.length_squared() > 9.0:
				aim = to_mouse.normalized()
		elif move_vec.length_squared() > 0.01:
			aim = move_vec.normalized()

	if aim.length_squared() > 0.01:
		aim_direction = aim
		rotation = lerp_angle(rotation, aim_direction.angle(), clampf(turn_speed * delta, 0.0, 1.0))

	var target_vel := Vector2.ZERO
	if move_vec.length_squared() > 0.01:
		target_vel = move_vec.normalized() * max_speed
	velocity = velocity.move_toward(target_vel, accel * delta)
	if is_inside_tree():
		move_and_slide()
	else:
		global_position += velocity * delta

	if driver != null and is_instance_valid(driver):
		driver.global_position = global_position
		_handle_firing()


func _handle_firing() -> void:
	if driver == null or not is_instance_valid(driver):
		return
	var im := get_node_or_null("/root/InputManager")
	if im == null:
		return
	var want_primary := false
	var want_secondary := false
	if driver.player_index == 1:
		want_primary = im.is_p1_firing(false)
		want_secondary = im.is_p1_fire_alt()
	else:
		want_primary = im.is_p2_firing()
		want_secondary = Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT)
	if want_primary:
		fire_primary()
	if want_secondary:
		fire_secondary()


## ЛКМ: основной пулемёт меха.
func fire_primary() -> bool:
	if _primary == null or not is_instance_valid(_primary):
		return false
	var ok := _primary.fire(_muzzle_primary(), aim_direction)
	if ok:
		primary_fired.emit()
	return ok


## ПКМ: гранатомёт меха.
func fire_secondary() -> bool:
	if _secondary == null or not is_instance_valid(_secondary):
		return false
	var ok := _secondary.fire(_muzzle_secondary(), aim_direction)
	if ok:
		secondary_fired.emit()
	return ok


func _muzzle_primary() -> Vector2:
	var fwd := Vector2.from_angle(rotation)
	var side := Vector2(-fwd.y, fwd.x)
	return global_position + fwd * 44.0 + side * -17.0


func _muzzle_secondary() -> Vector2:
	var fwd := Vector2.from_angle(rotation)
	var side := Vector2(-fwd.y, fwd.x)
	return global_position + fwd * 38.0 + side * 17.0


func take_damage(amount: float, _attacker: Node = null, _knockback_force: Vector2 = Vector2.ZERO, _source_type: String = "") -> void:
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
		ExplosionHelper.detonate(self, global_position, 260.0, 140.0, self, 1, 0, true)
	queue_free()


func _draw() -> void:
	var steel := Color(0.36, 0.39, 0.36)
	var steel_dark := Color(0.21, 0.23, 0.21)
	var steel_light := Color(0.53, 0.57, 0.51)
	var olive := Color(0.34, 0.39, 0.25)
	var glow := Color(0.55, 0.95, 0.45)
	var cable := Color(0.15, 0.15, 0.14)

	# Гусеницы
	draw_rect(Rect2(-26, -22, 52, 10), steel_dark)
	draw_rect(Rect2(-26, 12, 52, 10), steel_dark)
	for i in range(6):
		var x := -24.0 + float(i) * 9.0
		draw_rect(Rect2(x, -21.0, 3.0, 8.0), Color(0.31, 0.33, 0.29))
		draw_rect(Rect2(x, 13.0, 3.0, 8.0), Color(0.31, 0.33, 0.29))

	# Корпус
	draw_rect(Rect2(-22, -13, 42, 26), olive)
	draw_rect(Rect2(-22, -13, 42, 26), steel_dark, false, 2.0)
	draw_rect(Rect2(-10, -10, 18, 20), steel)

	# Кабина-морда с кошачьими ушами
	draw_rect(Rect2(14, -10, 15, 20), steel_light)
	draw_colored_polygon(PackedVector2Array([Vector2(13, -9), Vector2(17, -25), Vector2(23, -9)]), steel_light)
	draw_colored_polygon(PackedVector2Array([Vector2(22, -9), Vector2(26, -25), Vector2(31, -9)]), steel_light)
	draw_rect(Rect2(19, -5, 3, 3), glow)
	draw_rect(Rect2(24, -5, 3, 3), glow)
	draw_rect(Rect2(27, -3, 4, 6), Color(0.20, 0.16, 0.14))

	# Основной ствол (ЛКМ) и гранатомёт (ПКМ)
	draw_rect(Rect2(0, -22, 38, 9), steel)
	draw_rect(Rect2(0, -22, 38, 9), steel_dark, false, 2.0)
	draw_rect(Rect2(34, -23, 10, 11), steel_light)
	draw_rect(Rect2(-2, 13, 32, 9), steel)
	draw_rect(Rect2(-2, 13, 32, 9), steel_dark, false, 2.0)
	draw_rect(Rect2(26, 12, 11, 11), steel_light)

	# Хвост-кабель
	draw_line(Vector2(-22, 2), Vector2(-36, 10), cable, 3.0)
	draw_rect(Rect2(-40, 8, 7, 7), steel_dark)

	# Полоска здоровья, когда мех повреждён
	if health < max_health:
		var ratio := clampf(health / maxf(max_health, 1.0), 0.0, 1.0)
		draw_rect(Rect2(-26, -34, 52, 5), Color(0.08, 0.09, 0.07, 0.85))
		draw_rect(Rect2(-26, -34, 52.0 * ratio, 5), Color(0.35, 0.85, 0.35, 1.0) if ratio > 0.35 else Color(0.95, 0.3, 0.25, 1.0))
