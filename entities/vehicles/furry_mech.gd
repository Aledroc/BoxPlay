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

const HULL_ART:Texture2D=preload("res://assets/vehicles/mech_hull.svg")
const FOREGROUND_ART:Texture2D=preload("res://assets/vehicles/mech_glass.svg")
const PRIMARY_ART:Texture2D=preload("res://assets/weapons/held_hd/m60.png")
const SECONDARY_ART:Texture2D=preload("res://assets/weapons/held_hd/m79_thumper.png")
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

	var engine:=VehicleAudio.new()
	engine.name="EngineLoop"
	engine.heavy=true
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
		queue_redraw()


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


# The approved hull has a real empty cockpit. The pilot atlas is the
# same selected character's existing independent head and torso.
var _pilot_cached_skin:=""
var _pilot_cached_parts:Dictionary={}
func get_pilot_skin_id()->String:
	return driver.get_resolved_skin_id() if is_instance_valid(driver) else ""
func _get_pilot_part(part:String)->Texture2D:
	if not is_instance_valid(driver) or not driver.visual_root:return null
	var rig=driver.visual_root.get("_body_rig")
	if not rig or not rig.is_configured():return null
	var skin:=get_pilot_skin_id()
	if skin!=_pilot_cached_skin:
		_pilot_cached_skin=skin
		_pilot_cached_parts.clear()
	if not _pilot_cached_parts.has(part):
		var view:Dictionary=rig._skin_data["directions"]["1"]
		var r:Array=view[part]["rect"]
		var tex:=AtlasTexture.new()
		tex.atlas=rig._atlas
		tex.region=Rect2(float(r[0]),float(r[1]),float(r[2]),float(r[3]))
		tex.filter_clip=true
		_pilot_cached_parts[part]=tex
	return _pilot_cached_parts[part] as Texture2D
func _get_pilot_texture()->Texture2D:
	return _get_pilot_part("head")
func _draw_fit(tex:Texture2D,area:Rect2,tint:Color=Color.WHITE)->void:
	if not tex:return
	var sf:=minf(area.size.x/tex.get_width(),area.size.y/tex.get_height())
	var sz:=tex.get_size()*sf
	draw_texture_rect(tex,Rect2(area.position+(area.size-sz)*.5,sz),false,tint)

func _draw() -> void:
	# Keep the isometric heavy silhouette upright while movement still uses
	# the existing physics heading. Side equipment is separate from hull/pilot.
	var fwd:=Vector2.from_angle(global_rotation)
	var flip:=1.0 if fwd.x>=0 else -1.0
	draw_set_transform(Vector2.ZERO,-global_rotation,Vector2(flip,1))
	var body_rect:=Rect2(-43,-86,86,100)
	_draw_fit(SECONDARY_ART,Rect2(-38,-54,34,17))
	if HULL_ART:draw_texture_rect(HULL_ART,body_rect,false)
	if is_instance_valid(driver):
		_draw_fit(_get_pilot_part("torso"),Rect2(2,-56,19,15),Color(.88,.93,.81))
		_draw_fit(_get_pilot_texture(),Rect2(4,-69,16,16),Color(.93,.97,.86))
	if FOREGROUND_ART:draw_texture_rect(FOREGROUND_ART,body_rect,false)
	_draw_fit(PRIMARY_ART,Rect2(20,-41,33,16))
	draw_set_transform(Vector2.ZERO,-global_rotation)
	if health < max_health:
		var ratio := clampf(health / maxf(max_health, 1.0), 0.0, 1.0)
		draw_rect(Rect2(-26, -91, 52, 5), Color(0.08, 0.09, 0.07, 0.85))
		draw_rect(Rect2(-26, -91, 52.0 * ratio, 5), Color(0.35, 0.85, 0.35, 1.0) if ratio > 0.35 else Color(0.95, 0.3, 0.25, 1.0))
