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
const PRIMARY_ART:Texture2D=preload("res://assets/vehicles/mech_primary_v2.png")
const SECONDARY_ART:Texture2D=preload("res://assets/vehicles/mech_secondary_v2.png")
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
var branch_id: String = ""
var branch_accent: Color = Color.WHITE
var ammo_capacity_mult: float = 1.0
var _base_max_health: float = 620.0
var _base_max_speed: float = 235.0

var _primary: WeaponBase = null
var _secondary: WeaponBase = null
var _collision_shape: CollisionShape2D = null
var _primary_hand:Sprite2D
var _secondary_hand:Sprite2D
var _primary_muzzle:Marker2D
var _secondary_muzzle:Marker2D
var _primary_recoil:=0.0
var _secondary_recoil:=0.0
var _aim_target:=Vector2.ZERO
var _has_aim_target:=false
# Visual-only ground rig sampled from the approved vector hull. Rigid pieces
# retain original materials; no change to position, speed or collision.
const HULL_SIZE:=Vector2(759,880)
const HULL_RECT:=Rect2(-43,-86,86,100)
const UPPER_MASKS:=[
	[Vector2(203,431),Vector2(340,419),Vector2(380,466),Vector2(373,549),Vector2(347,597),Vector2(302,635),Vector2(219,654),Vector2(153,653),Vector2(120,618),Vector2(138,580),Vector2(175,551),Vector2(197,526),Vector2(199,475)],
	[Vector2(568,443),Vector2(651,443),Vector2(692,484),Vector2(682,543),Vector2(654,581),Vector2(621,618),Vector2(571,644),Vector2(506,652),Vector2(451,637),Vector2(448,601),Vector2(475,574),Vector2(511,551),Vector2(552,525)]]
const SHIN_MASKS:=[
	[Vector2(153,570),Vector2(201,557),Vector2(234,578),Vector2(257,615),Vector2(312,630),Vector2(347,658),Vector2(357,712),Vector2(358,749),Vector2(310,770),Vector2(222,777),Vector2(144,763),Vector2(115,738),Vector2(117,704),Vector2(137,674),Vector2(120,642),Vector2(118,612),Vector2(131,588)],
	[Vector2(480,564),Vector2(524,557),Vector2(557,579),Vector2(580,606),Vector2(630,620),Vector2(665,651),Vector2(681,707),Vector2(680,743),Vector2(624,762),Vector2(552,764),Vector2(474,749),Vector2(445,728),Vector2(453,686),Vector2(473,661),Vector2(448,641),Vector2(445,605),Vector2(456,580)]]
const FOOT_MASKS:=[
	[Vector2(79,732),Vector2(117,715),Vector2(162,712),Vector2(194,720),Vector2(231,710),Vector2(268,728),Vector2(324,728),Vector2(362,741),Vector2(418,773),Vector2(424,880),Vector2(79,880)],
	[Vector2(425,728),Vector2(466,709),Vector2(511,704),Vector2(550,710),Vector2(590,705),Vector2(627,722),Vector2(680,727),Vector2(737,766),Vector2(740,858),Vector2(425,858)]]
const TORSO_MASK:=[Vector2(0,0),Vector2(759,0),Vector2(759,449),Vector2(681,449),Vector2(680,512),Vector2(650,570),Vector2(616,585),Vector2(574,581),Vector2(551,551),Vector2(524,557),Vector2(501,573),Vector2(452,580),Vector2(360,580),Vector2(347,593),Vector2(307,600),Vector2(281,570),Vector2(248,545),Vector2(223,533),Vector2(194,541),Vector2(151,555),Vector2(0,560)]
const HIP_SRC:=[Vector2(283,501),Vector2(608,508)]
const KNEE_SRC:=[Vector2(174,625),Vector2(504,621)]
const ANKLE_SRC:=[Vector2(196,747),Vector2(528,731)]
const CONTACT_SRC:=[Vector2(253,846),Vector2(612,817)]
var _gait_phase:=0.0
var _gait_blend:=0.0
var _gait_direction:=Vector2.RIGHT
var _gait_body_shift:=Vector2.ZERO



# Client-only presentation: no vehicle simulation, interaction or damage.
var _replica_initialized:=false
var _replica_position:=Vector2.ZERO
var _replica_rotation:=0.0

func apply_network_visual(pos:Vector2,state:PackedFloat32Array,pilot:PlayerEntity)->void:
	if not has_meta("network_visual_puppet") or state.size()<7:return
	_replica_position=pos
	_replica_rotation=state[0]
	velocity=Vector2(state[1],state[2])
	health=clampf(state[3],0.,max_health)
	driver = pilot if is_instance_valid(pilot) else null
	var aim_vec := Vector2(state[5], state[6])
	if aim_vec.length_squared() > 0.0001:
		aim_direction = aim_vec.normalized()
	if not _replica_initialized or global_position.distance_to(pos)>140.:
		global_position=pos;global_rotation=_replica_rotation;_replica_initialized=true
		reset_physics_interpolation()
	queue_redraw()

func _process(delta:float)->void:
	if not has_meta("network_visual_puppet") or not _replica_initialized:return
	var before:=global_position
	var alpha:=1.-exp(-delta*22.)
	global_position=global_position.lerp(_replica_position,alpha)
	global_rotation=lerp_angle(global_rotation,_replica_rotation,alpha)
	GameGroundShadow.refresh_cast(_volume_sky_shadow)
	_update_ground_gait(delta,global_position-before)
	_update_mounts(delta)
	queue_redraw()


var _driver_had_damage_before:=false
var _driver_damage_before:Variant=null

var _volume_sky_shadow:Polygon2D
var _volume_light_occluder:LightOccluder2D

func _ready() -> void:
	_volume_sky_shadow=GameGroundShadow.volume_cast(self,"mech",Vector2(0,11),66.,78.)
	_volume_light_occluder=GameGroundShadow.body_occluder(self)
	GameGroundShadow.update_body_occluder(_volume_light_occluder,Vector2(0,11),66.,30.,GameGroundShadow.FLASHLIGHT_MASK,true)
	_base_max_health = max_health
	_base_max_speed = max_speed
	health = max_health
	add_to_group("vehicles")
	if _collision_shape == null:
		var shape := RectangleShape2D.new()
		shape.size = Vector2(58.0, 44.0)
		_collision_shape = CollisionShape2D.new()
		_collision_shape.shape = shape
		add_child(_collision_shape)
	if has_meta("network_visual_puppet"):
		_collision_shape.disabled=true
		collision_layer=0;collision_mask=0
		set_physics_process(false);set_process_unhandled_input(false)
	else:set_process(false)

	if not has_meta("network_visual_puppet"):
		# Основной ствол: тяжёлый пулемёт ЛКМ.
		_primary = WeaponM60.new()
		_primary.max_ammo = WeaponBase.INFINITE_AMMO
		_primary.ammo = WeaponBase.INFINITE_AMMO
		_primary.cooldown_time = 0.12
		_primary.external_visual_flash=true
		_primary.launch_host=self
		add_child(_primary)

		# Второй ствол: гранатомёт ПКМ.
		_secondary = WeaponM79.new()
		_secondary.damage = 110.0
		_secondary.max_ammo = WeaponBase.INFINITE_AMMO
		_secondary.ammo = WeaponBase.INFINITE_AMMO
		_secondary.cooldown_time = 1.1
		_secondary.external_visual_flash=true
		_secondary.launch_host=self
		add_child(_secondary)

	# Two independent visual game mounts; each follows the current aim,
	# owns a separate animated muzzle, and reacts only to its own shot.
	_primary_hand=_create_hand("PrimaryHand_MachineGun",PRIMARY_ART,54.0,1,Vector2(0.9101,0.6770))
	_secondary_hand=_create_hand("SecondaryHand_Launcher",SECONDARY_ART,37.0,-1,Vector2(.839,.633))
	_primary_muzzle=_primary_hand.get_node("Muzzle")
	_secondary_muzzle=_secondary_hand.get_node("Muzzle")
	_update_mounts(0.0)

	var engine:=VehicleAudio.new()
	engine.name="EngineLoop"
	engine.heavy=true
	add_child(engine)

	if branch_id.is_empty() and not has_meta("network_visual_puppet") and UpgradeManager.get_level("furry_mech", "stratagem") > 0:
		apply_branch_mods(UpgradeManager.get_stratagem_modifiers("furry_mech"))

	queue_redraw()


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
	max_speed = _base_max_speed
	ammo_capacity_mult = 1.0

	if branch_id == "a":
		# Assault Predator: +20% speed, +40% HP, orange claw/stripe accents.
		max_speed = _base_max_speed * 1.2
		max_health = _base_max_health * 1.4
	elif branch_id == "b":
		# Siege Arsenal: +50% ammo + Eject & Self-Destruct on destruction.
		ammo_capacity_mult = 1.5
		if _primary != null and is_instance_valid(_primary) and _primary.max_ammo > 0:
			_primary.max_ammo = roundi(float(_primary.max_ammo) * ammo_capacity_mult)
			_primary.ammo = _primary.max_ammo
		if _secondary != null and is_instance_valid(_secondary) and _secondary.max_ammo > 0:
			_secondary.max_ammo = roundi(float(_secondary.max_ammo) * ammo_capacity_mult)
			_secondary.ammo = _secondary.max_ammo

	health = max_health
	queue_redraw()


func _create_hand(name_value:String,tex:Texture2D,display_width:float,depth:int,opening_uv:Vector2)->Sprite2D:
	var hand:=Sprite2D.new();hand.name=name_value;hand.texture=tex;hand.centered=false
	var size:=tex.get_size();hand.offset=Vector2(-size.x*.16,-size.y*.5)
	hand.scale=Vector2.ONE*display_width/size.x;hand.z_index=depth;add_child(hand)
	var muzzle:=Marker2D.new();muzzle.name="Muzzle";muzzle.position=Vector2(size.x*(opening_uv.x-.16),size.y*(opening_uv.y-.5));muzzle.set_meta("opening_y",muzzle.position.y);hand.add_child(muzzle)
	return hand

func _update_mounts(delta:float)->void:
	if not is_instance_valid(_primary_hand) or not is_instance_valid(_secondary_hand):return
	_primary_recoil=move_toward(_primary_recoil,0.0,delta*34.0)
	_secondary_recoil=move_toward(_secondary_recoil,0.0,delta*22.0)
	var f:=aim_direction.normalized() if aim_direction.length_squared()>.01 else Vector2.RIGHT
	var facing_sign:=1.0 if f.x>=0 else -1.0
	# The hull's isometric drawing stays upright; use screen-space mount
	# sockets on its two hands instead of rotating the image into the ground.
	_primary_hand.global_position=global_position+Vector2(-30.0*facing_sign,-34.0)+_gait_body_shift-f*_primary_recoil
	_secondary_hand.global_position=global_position+Vector2(32.0*facing_sign,-44.0)+_gait_body_shift-f*_secondary_recoil
	for mount in [_primary_hand,_secondary_hand]:
		mount.global_rotation=f.angle();mount.flip_v=facing_sign<0
	_primary_muzzle.position.y=float(_primary_muzzle.get_meta("opening_y"))*facing_sign
	_secondary_muzzle.position.y=float(_secondary_muzzle.get_meta("opening_y"))*facing_sign

func _slot_flash(socket:Marker2D,direction:Vector2,heavy:bool)->void:
	if not is_inside_tree() or not is_instance_valid(socket):return
	var flash:=MuzzleFlashEffect.new();flash.weapon_type="shotgun" if heavy else "uzi"
	flash.mount_aligned=true;flash.duration=.15 if heavy else .095
	# Explicitly parent to the same moving marker used by this slot. Cancel
	# the source sprite's texture-pixel scale, but preserve translation and
	# rotation inheritance throughout recoil, aim changes and locomotion.
	socket.add_child(flash);flash.position=Vector2.ZERO
	flash.global_rotation=direction.angle();flash.global_scale=Vector2.ONE

func _slot_direction(muzzle:Vector2)->Vector2:
	if _has_aim_target and _aim_target.distance_squared_to(muzzle)>9.0:return (_aim_target-muzzle).normalized()
	return aim_direction.normalized() if aim_direction.length_squared()>.01 else Vector2.RIGHT


# Both peers choose the closest visible vehicle for their OWN operative;
# only the authoritative host performs the actual seat change.
static func nearest_for(player:PlayerEntity)->FurryMech:
	if not is_instance_valid(player) or not player.is_inside_tree() or player.is_dead:return null
	var best:FurryMech=null
	var best_distance:=INF
	for node in player.get_tree().get_nodes_in_group("vehicles"):
		if not node is FurryMech or node.is_dead or node.is_queued_for_deletion():continue
		if node.driver==player:return node
		if is_instance_valid(node.driver) or player.input_locked or player.map_open or player.carrying_cargo or player.is_diving or player.stratagem_input_active or player.stratagem_holding:continue
		var distance:float=node.global_position.distance_to(player.global_position)
		if distance<=node.interact_radius and distance<best_distance:
			best=node;best_distance=distance
	return best

func toggle_pilot(player:PlayerEntity)->bool:
	if has_meta("network_visual_puppet"):return false
	if driver==player:return is_instance_valid(exit())
	return enter(player)


func enter(player: PlayerEntity) -> bool:
	if has_meta("network_visual_puppet"):return false
	if is_dead or is_instance_valid(driver) or not is_instance_valid(player) or player.is_dead:
		return false
	if player.input_locked or player.map_open or player.carrying_cargo or player.is_diving or player.stratagem_input_active or player.stratagem_holding or player.global_position.distance_to(global_position)>interact_radius:return false
	driver = player
	_driver_had_damage_before=driver.has_meta("damage_taken_mult")
	_driver_damage_before=driver.get_meta("damage_taken_mult") if _driver_had_damage_before else null
	driver.visible = false
	driver.input_locked = true
	driver.move_velocity=Vector2.ZERO;driver.velocity=Vector2.ZERO;driver.knockback_velocity=Vector2.ZERO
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
	_has_aim_target=false
	if is_instance_valid(exited):
		exited.visible = true
		exited.input_locked = false
		exited.global_position = global_position + Vector2.from_angle(rotation + PI * 0.5) * 44.0
		if _driver_had_damage_before:exited.set_meta("damage_taken_mult",_driver_damage_before)
		elif exited.has_meta("damage_taken_mult"):exited.remove_meta("damage_taken_mult")
		exited.remote_move_vec=Vector2.ZERO;exited.remote_fire=false;exited.remote_fire_alt=false
		exited.remote_run=false;exited.move_velocity=Vector2.ZERO;exited.velocity=Vector2.ZERO;exited.knockback_velocity=Vector2.ZERO
		exited.is_sprinting=false;exited.reset_physics_interpolation()
		_set_driver_collision(exited, not exited.is_dead)
	# Стволы снова принадлежат меху.
	if _primary != null and is_instance_valid(_primary):
		_primary.weapon_owner = self
	if _secondary != null and is_instance_valid(_secondary):
		_secondary.weapon_owner = self
	driver_exited.emit(self, exited)
	queue_redraw()
	return exited if is_instance_valid(exited) else null


func _exit_tree() -> void:
	if not has_meta("network_visual_puppet") and is_instance_valid(driver):
		exit()


func _set_driver_collision(player: PlayerEntity, enabled: bool) -> void:
	if player == null or not is_instance_valid(player):
		return
	var shape := player.get_node_or_null("CollisionShape2D") as CollisionShape2D
	if shape != null:
		shape.set_deferred("disabled", not enabled)


func _physics_process(delta: float) -> void:
	GameGroundShadow.refresh_cast(_volume_sky_shadow)
	if is_dead:
		return

	# Погибший или удалённый водитель больше не держит мех.
	if driver != null and (not is_instance_valid(driver) or driver.is_dead):
		exit()

	var move_vec := Vector2.ZERO
	var aim := Vector2.ZERO
	if is_instance_valid(driver) and not driver.is_dead and not driver.map_open and not driver.is_stunned():
		if driver.is_remote_controlled:
			move_vec=driver.remote_move_vec
			aim=driver.remote_aim_vec
			if aim.length_squared()>.01:_aim_target=global_position+aim*1800.;_has_aim_target=true
		else:
			var im := get_node_or_null("/root/InputManager")
			if im != null:move_vec = im.get_p1_move_vector() if driver.player_index == 1 else im.get_p2_move_vector()
			if driver.player_index == 1:
				_aim_target=get_global_mouse_position();_has_aim_target=true
				var to_mouse := _aim_target - global_position
				if to_mouse.length_squared() > 9.0:aim = to_mouse.normalized()
			elif move_vec.length_squared() > 0.01:
				aim = move_vec.normalized();_aim_target=global_position+aim*1800.;_has_aim_target=true

	if aim.length_squared() > 0.01:
		aim_direction = aim
		rotation = lerp_angle(rotation, aim_direction.angle(), clampf(turn_speed * delta, 0.0, 1.0))

	var target_vel := Vector2.ZERO
	if move_vec.length_squared() > 0.01:
		target_vel = move_vec.normalized() * max_speed
	velocity = velocity.move_toward(target_vel, accel * delta)
	var before_move:=global_position
	if is_inside_tree():
		move_and_slide()
	else:
		global_position += velocity * delta
	_update_ground_gait(delta,global_position-before_move)
	_update_mounts(delta)
	if driver != null and is_instance_valid(driver):
		driver.global_position = global_position
		_handle_firing()
		queue_redraw()


func _handle_firing() -> void:
	if not is_instance_valid(driver) or driver.is_dead or driver.map_open or driver.is_stunned():return
	var im := get_node_or_null("/root/InputManager")
	if im == null:return
	var want_primary := false
	var want_secondary := false
	if driver.is_remote_controlled:
		want_primary=driver.remote_fire;want_secondary=driver.remote_fire_alt
	elif driver.player_index == 1:
		want_primary = im.is_p1_firing(false) or im.is_p1_firing(true)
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
	_update_mounts(0.0)
	var muzzle:=_muzzle_primary()
	var shot_dir:=_slot_direction(muzzle)
	var ok := _primary.fire(muzzle, shot_dir)
	if ok:
		_primary_recoil=3.0
		_slot_flash(_primary_muzzle,shot_dir,false)
		primary_fired.emit()
		_send_visual_feedback(0,_primary,muzzle,shot_dir)
	return ok


## ПКМ: гранатомёт меха.
func fire_secondary() -> bool:
	if _secondary == null or not is_instance_valid(_secondary):
		return false
	_update_mounts(0.0)
	var muzzle:=_muzzle_secondary()
	var shot_dir:=_slot_direction(muzzle)
	var ok := _secondary.fire(muzzle, shot_dir)
	if ok:
		_secondary_recoil=7.0
		_slot_flash(_secondary_muzzle,shot_dir,true)
		secondary_fired.emit()
		_send_visual_feedback(1,_secondary,muzzle,shot_dir)
	return ok


# Only confirmed GAME events are distributed. Replicas never call the
# weapon simulation; they replay its already-existing graphical/audio cues.
func _send_visual_feedback(slot:int,item:WeaponBase,pos:Vector2,direction:Vector2)->void:
	var nm:=get_node_or_null("/root/NetworkManager")
	var world:=get_tree().current_scene as WorldScene if is_inside_tree() else null
	if not nm or not nm.is_host() or not is_instance_valid(world):return
	if not has_meta("net_id"):world._refresh_net_registry()
	if not has_meta("net_id"):return
	var payload:=item.network_shot_feedback(pos,direction,0,0)
	payload["vehicle"]=int(get_meta("net_id"));payload["mount"]=slot
	world.broadcast_mech_visual("mech_visual_feedback",payload)

func replay_visual_feedback(payload:Dictionary)->void:
	if not has_meta("network_visual_puppet"):return
	var direction:=Vector2(payload.get("dir",aim_direction)).normalized()
	if int(payload.get("mount",0))==0:
		_primary_recoil=3.0;_slot_flash(_primary_muzzle,direction,false)
	else:
		_secondary_recoil=7.0;_slot_flash(_secondary_muzzle,direction,true)

func _muzzle_primary() -> Vector2:
	return _primary_muzzle.global_position if is_instance_valid(_primary_muzzle) else global_position

func _muzzle_secondary() -> Vector2:
	return _secondary_muzzle.global_position if is_instance_valid(_secondary_muzzle) else global_position


func take_damage(amount: float, _attacker: Node = null, _knockback_force: Vector2 = Vector2.ZERO, _source_type: String = "") -> void:
	if has_meta("network_visual_puppet"):return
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
	var eject_pilot: PlayerEntity = driver
	var eject_back_dir: Vector2 = -aim_direction.normalized() if aim_direction.length_squared() > 0.01 else Vector2.LEFT
	if driver != null:
		exit()
	destroyed.emit(self, global_position)
	if branch_id == "b":
		# Siege Arsenal: safely eject pilot backward and detonate a big self-destruct explosion.
		var prev_invuln: bool = false
		if is_instance_valid(eject_pilot):
			eject_pilot.global_position = global_position + eject_back_dir * 130.0
			prev_invuln = eject_pilot.lobby_invulnerable
			eject_pilot.lobby_invulnerable = true
			if "spawn_invulnerability_timer" in eject_pilot:
				eject_pilot.spawn_invulnerability_timer = maxf(float(eject_pilot.spawn_invulnerability_timer), 1.5)
		if is_inside_tree():
			ExplosionHelper.detonate(self, global_position, 420.0, 240.0, self, 2, 1, true)
		if is_instance_valid(eject_pilot):
			eject_pilot.lobby_invulnerable = prev_invuln
	else:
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

func _src(p:Vector2)->Vector2:
	return HULL_RECT.position+p/HULL_SIZE*HULL_RECT.size


func _update_ground_gait(delta:float,travel:Vector2)->void:
	var moving:=travel.length()>0.025
	_gait_blend=move_toward(_gait_blend,1.0 if moving else 0.0,delta*(5.0 if moving else 3.8))
	if moving:
		var direction:=travel.normalized()
		_gait_direction=_gait_direction.lerp(direction,minf(1.,delta*12.)).normalized()
		if _gait_direction.length_squared()<.01:_gait_direction=direction
		var cycle_length:=lerpf(37.,53.,absf(_gait_direction.x))
		_gait_phase=fposmod(_gait_phase+travel.length()/cycle_length,1.)
	_gait_body_shift=Vector2(0.,2.8+cos(_gait_phase*TAU*2.)*.7)*_gait_blend
	if _gait_blend<.001:_gait_body_shift=Vector2.ZERO
	queue_redraw()


func _leg_pose(i:int,flip:float)->Dictionary:
	var hip_rest:=_src(HIP_SRC[i]);var knee_rest:=_src(KNEE_SRC[i]);var ankle_rest:=_src(ANKLE_SRC[i])
	var phase:=fposmod(_gait_phase+float(i)*.5,1.0)
	var local_dir:=Vector2(_gait_direction.x*flip,_gait_direction.y)
	var reach:=lerpf(8.0,15.0,absf(local_dir.x))
	var sliding:=lerpf(reach,-reach,phase/.58) if phase<.58 else lerpf(-reach,reach,smoothstep(.58,1.,phase))
	var height:=0.0 if phase<.58 else sin(PI*(phase-.58)/.42)*6.5
	var ground_delta:=local_dir*sliding*_gait_blend
	var ground_ankle:=ankle_rest+ground_delta
	var ankle:=ground_ankle-Vector2(0.,height*_gait_blend)
	var hip:=hip_rest+_gait_body_shift
	var l1:=hip_rest.distance_to(knee_rest);var l2:=knee_rest.distance_to(ankle_rest)
	var delta:=ankle-hip
	var d:=clampf(delta.length(),absf(l1-l2)+.01,l1+l2-.02)
	var n:=delta.normalized()
	if n.length_squared()<.001:n=Vector2.DOWN
	ankle=hip+n*d
	var along:float=(l1*l1-l2*l2+d*d)/(2.*d)
	var perp:=sqrt(maxf(0.,l1*l1-along*along))
	var side:=signf((ankle_rest-hip_rest).cross(knee_rest-hip_rest))
	var knee:=hip+n*along+Vector2(-n.y,n.x)*perp*side
	var upper_ang:float=(knee-hip).angle()-(knee_rest-hip_rest).angle()
	var lower_ang:float=(ankle-knee).angle()-(ankle_rest-knee_rest).angle()
	return {"hip":hip,"knee":knee,"ankle":ankle,"upper_ang":upper_ang,"lower_ang":lower_ang,"contact":_src(CONTACT_SRC[i])+(ankle-ankle_rest)+Vector2(0.,height*_gait_blend),"lift":height*_gait_blend}


func _draw_rigid_region(mask:Array,source_pivot:Vector2,target:Vector2,angle:float)->void:
	var points:=PackedVector2Array();var uv:=PackedVector2Array()
	var p0:=_src(source_pivot)
	for v in mask:
		var raw:Vector2=v
		points.append(target+(_src(raw)-p0).rotated(angle));uv.append(raw/HULL_SIZE)
	draw_polygon(points,PackedColorArray([Color.WHITE]),uv,HULL_ART)


func _draw_ground_oval(center:Vector2,extents:Vector2,col:Color)->void:
	var points:=PackedVector2Array()
	for i in range(20):points.append(center+Vector2.from_angle(float(i)*TAU/20.)*extents)
	draw_colored_polygon(points,col)


func _draw() -> void:
	var flip:=1.0 if Vector2.from_angle(global_rotation).x>=0 else -1.0
	draw_set_transform(Vector2.ZERO,-global_rotation,Vector2(flip,1))
	var poses:=[_leg_pose(0,flip),_leg_pose(1,flip)]
	_draw_ground_oval(Vector2(12.*flip,13.),Vector2(38.,13.),Color(.10,.12,.07,.17))
	_draw_ground_oval(Vector2(4.*flip,10.),Vector2(31.,10.),Color(.085,.10,.045,.15))
	for i in [1,0]:
		var pose:Dictionary=poses[i]
		var strength:=1.-minf(.65,float(pose.lift)*.1)
		_draw_ground_oval(Vector2(pose.contact)+Vector2(3.*flip,2.),Vector2(16.5,5.2),Color(.06,.075,.035,.28*strength))
		_draw_ground_oval(Vector2(pose.contact),Vector2(12.,3.2),Color(.045,.065,.025,.21*strength))
	if _gait_blend<=.001:draw_texture_rect(HULL_ART,HULL_RECT,false)
	else:
		for i in [1,0]:
			var pose:Dictionary=poses[i]
			_draw_rigid_region(FOOT_MASKS[i],ANKLE_SRC[i],pose.ankle,0.)
			_draw_rigid_region(UPPER_MASKS[i],HIP_SRC[i],pose.hip,pose.upper_ang)
			_draw_rigid_region(SHIN_MASKS[i],KNEE_SRC[i],pose.knee,pose.lower_ang)
		_draw_rigid_region(TORSO_MASK,Vector2.ZERO,_src(Vector2.ZERO)+_gait_body_shift,0.)
	var shift:=_gait_body_shift
	if is_instance_valid(driver):
		_draw_fit(_get_pilot_part("torso"),Rect2(Vector2(2,-56)+shift,Vector2(19,15)),Color(.88,.93,.81))
		_draw_fit(_get_pilot_texture(),Rect2(Vector2(4,-69)+shift,Vector2(16,16)),Color(.93,.97,.86))
	if FOREGROUND_ART:draw_texture_rect(FOREGROUND_ART,Rect2(HULL_RECT.position+shift,HULL_RECT.size),false)

	if branch_id == "a":
		# Assault Predator: orange war-paint claw stripes & titanium claw prongs.
		var stripe_col := Color(1.0, 0.55, 0.1, 0.92)
		for k in range(3):
			var oy: float = -48.0 + float(k) * 6.5
			draw_line(Vector2(-20, oy) + shift, Vector2(-6, oy - 7.0) + shift, stripe_col, 2.8, true)
			draw_line(Vector2(18, oy) + shift, Vector2(28, oy - 5.0) + shift, stripe_col, 2.4, true)
		# Forward claw prongs near chassis base.
		for k in range(3):
			var cx: float = 18.0 + float(k) * 5.0
			draw_line(Vector2(cx, -18.0) + shift, Vector2(cx + 8.0, -10.0) + shift, Color(0.95, 0.72, 0.3, 0.95), 2.2, true)
	elif branch_id == "b":
		# Siege Arsenal: extended cyan-trimmed ammo pods & emergency eject beacon.
		var cyan := Color(0.45, 0.85, 1.0, 0.92)
		draw_rect(Rect2(Vector2(-32, -52) + shift, Vector2(10, 18)), Color(0.22, 0.28, 0.32, 0.95))
		draw_rect(Rect2(Vector2(-32, -52) + shift, Vector2(10, 18)), cyan, false, 1.8)
		draw_circle(Vector2(-27, -56) + shift, 3.2, Color(1.0, 0.25, 0.2, 0.95))

	draw_set_transform(Vector2.ZERO,-global_rotation)
	if health < max_health:
		var ratio := clampf(health / maxf(max_health, 1.0), 0.0, 1.0)
		draw_rect(Rect2(-26, -91, 52, 5), Color(0.08, 0.09, 0.07, 0.85))
		draw_rect(Rect2(-26, -91, 52.0 * ratio, 5), Color(0.35, 0.85, 0.35, 1.0) if ratio > 0.35 else Color(0.95, 0.3, 0.25, 1.0))
