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
var _ejection_pending:=false
const EJECTION_DELAY:=PlayerEntity.JEEP_EJECT_SECONDS+.10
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


const JeepSprite := preload("res://entities/vehicles/arcade_jeep_art.gd")
const ArcadeDrive := preload("res://entities/vehicles/arcade_jeep_feel.gd")
const GroundTrace := preload("res://entities/vehicles/jeep_ground_trace.gd")
const RoadLamp := preload("res://entities/vehicles/jeep_headlamp.gd")
const Wear := preload("res://entities/vehicles/jeep_wear_state.gd")
const RIDER_SCALE := 1.32
const DISPLAY_SCALE := 0.98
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
var _drive_feel:=ArcadeDrive.new()
var _surface_room:Node
var _surface_last:=Vector2(INF,INF)
var _surface_name:="grass"
var _visual_target:=Vector4.ZERO
var _wheel_target:=Vector4.ZERO
var _network_heading:=0.
var _network_odo:=0.
var _remote_odo:=0.
var _snapshot_age:=0.
var _has_motion_sample:=false
var _contacts := {}
var _impact_flash := 0.0
var headlights_on:=false
var _trace:=GroundTrace.new()
var _headlamp:=RoadLamp.new()
var _effect_surface:="grass"
var _wear:=Wear.new()
const RadioCatalog=preload("res://effects/field_music_catalog.gd")
var radio:=preload("res://effects/field_radio_audio.gd").new()
var _radio_change_ms:=-1000
var _radio_hint:=Label.new()
# Medical transport is a fictional inventory/seat variant; base vehicle
# artwork and controls remain intact. Reserved seat 3 cannot be boarded.
const MEDICAL_SEAT_ART=preload("res://assets/vehicles/medical_seat_views.svg")
const MEDICAL_BADGE=preload("res://assets/vehicles/medical_hood_badge.svg")
var medical_variant:=false
var medical_level:=0
var medical_branch:="a"
var medical_charges:=0
var medical_patient:=0 # visual row 1/2 for actual occupied civilian seat
var medical_owner_slot:=0
var medical_request_slot:=0
var medical_loading:=-1
var medical_patient_hp:=0
var _medical_badge:Sprite2D
func configure_medical(mods:Dictionary)->void:
	medical_variant=true;medical_level=clampi(int(mods.get("pack_level",0)),0,3);medical_branch=str(mods.get("branch_id","a"))
	medical_charges=3+int(medical_branch=="a" and medical_level>=1)
	if is_inside_tree():_update_medical_art()
func first_free_seat()->int:
	for j in (3 if medical_variant else riders.size()):
		if not is_instance_valid(riders[j]):return j
	return -1
func medical_drive_factor()->float:
	if not medical_variant:return 1.
	return lerpf(.85 if medical_branch=="b" and medical_level>=1 else .70,1.,clampf(health/maxf(1.,max_health),0.,1.))
func _update_medical_art()->void:
	if not medical_variant or not is_instance_valid(_art._front) or _art.turn_cell<0:return
	if not is_instance_valid(_medical_badge):
		_medical_badge=Sprite2D.new();_medical_badge.texture=MEDICAL_BADGE;_medical_badge.name="MedicalBadge";_art._front.add_child(_medical_badge)
	_medical_badge.position=_art.project_art_point(Vector2(24,0),40.)*2.
	var direction:=Vector2.from_angle(float(_art.turn_cell)*TAU/float(_art.TURN_VIEWS))
	_medical_badge.rotation=Vector2(direction.x,direction.y*.5).angle()
	_medical_badge.scale=Vector2(.44,.26)
	_occupant.queue_redraw()


func radio_action(player:PlayerEntity,next_track:bool)->bool:
	if replica or is_dead or player!=driver or not is_instance_valid(player) or player.is_dead or player.map_open:return false
	var now:=Time.get_ticks_msec()
	if now-_radio_change_ms<300:return false
	_radio_change_ms=now
	var id:=RadioCatalog.next(radio.track_id) if next_track or radio.track_id.is_empty() else ""
	radio.select(id)
	return true

func _update_radio()->void:
	var nm:=get_node_or_null("/root/NetworkManager")
	var local_slot:int=nm.get_local_player_index() if nm and nm.is_network_active() else 1
	var listener:PlayerEntity
	for actor in get_tree().get_nodes_in_group("players"):
		if actor is PlayerEntity and actor.player_index==local_slot and not actor.is_dead:
			listener=actor
			break
	var occupied:=is_instance_valid(listener) and listener in riders
	_radio_hint.visible=occupied and listener==driver and not listener.map_open
	if _radio_hint.visible:
		var im:=get_node_or_null("/root/InputManager")
		var toggle_key:String=im.get_control_key_label("jeep_radio_toggle") if im else "J"
		var next_key:String=im.get_control_key_label("jeep_radio_next") if im else "N"
		var hint_text:="%s  РАДИО  /  %s  СЛЕДУЮЩАЯ    ·    "%[toggle_key,next_key]+RadioCatalog.title(radio.track_id)
		if _radio_hint.text!=hint_text:_radio_hint.text=hint_text
	if not is_instance_valid(listener) or radio.track_id.is_empty():
		radio.set_audibility(0.,900.)
	elif occupied:
		radio.set_audibility(.42,6200.)
	else:
		var distance:=listener.global_position.distance_to(global_position)
		radio.set_audibility(.12*(1.-smoothstep(20.,195.,distance)),1150.)


func toggle_headlights(player:PlayerEntity)->bool:
	if replica or is_dead or player!=driver or not is_instance_valid(player) or player.is_dead or player.map_open:return false
	headlights_on=not headlights_on
	return true

func _update_headlamp(dt:float)->void:
	_headlamp.set_lens_states(_wear.lens)
	_headlamp.update_pose(Vector2.from_angle(rotation),float(_art.turn_cell)*TAU/float(_art.TURN_VIEWS),headlights_on,dt,_art._front.position,_art._front.rotation,_art._front.scale*2.)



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
	_art.set_wear(_wear)
	add_child(_trace)
	_view.add_child(_headlamp)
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
	add_child(radio)
	radio.track_ended.connect(func():
		if not replica:radio.select(RadioCatalog.next(radio.track_id)))
	var radio_overlay:=CanvasLayer.new()
	radio_overlay.layer=4
	add_child(radio_overlay)
	radio_overlay.add_child(_radio_hint)
	_radio_hint.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	_radio_hint.offset_left=-525.
	_radio_hint.offset_top=-95.
	_radio_hint.offset_right=-14.
	_radio_hint.offset_bottom=-65.
	_radio_hint.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
	_radio_hint.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	_radio_hint.add_theme_font_override("font",preload("res://assets/fonts/field/Oswald-Bold.ttf"))
	_radio_hint.add_theme_font_size_override("font_size",15)
	_radio_hint.add_theme_color_override("font_color",Color("#dec99b"))
	_radio_hint.add_theme_color_override("font_outline_color",Color("#101410"))
	_radio_hint.add_theme_constant_override("outline_size",4)
	_radio_hint.hide()
	if medical_variant:_update_medical_art()
	if not medical_variant and branch_id.is_empty() and not replica and UpgradeManager.get_level("jeep_m151", "stratagem") > 0:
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
	var radio_next:=event.is_action_pressed("jeep_radio_next")
	if (event.is_action_pressed("jeep_radio_toggle") or radio_next) and is_instance_valid(driver) and not driver.is_dead and not driver.map_open:
		if driver.player_index!=(nm.get_local_player_index() if online else 1):return
		if replica:nm.send_client_weapon_action("jeep_radio_next" if radio_next else "jeep_radio_toggle")
		else:radio_action(driver,radio_next)
		get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("jeep_headlights") and is_instance_valid(driver) and not driver.is_dead and not driver.map_open:
		if online:
			if driver.player_index!=nm.get_local_player_index():return
			if replica:nm.send_client_weapon_action("jeep_lights")
			else:toggle_headlights(driver)
		else:
			if driver.player_index!=1:return
			toggle_headlights(driver)
		get_viewport().set_input_as_handled();return
	if key==KEY_E and event.alt_pressed:return # modifier is a mission interaction, never dismount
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
		if d <= car.interact_radius and d < distance and car.first_free_seat()>=0:
			best = car
			distance = d
	return best


func toggle_seat(player: PlayerEntity) -> void:
	if player in riders:
		leave(player)
	elif global_position.distance_to(player.global_position) <= interact_radius:
		enter(player)


func enter(player: PlayerEntity) -> bool:
	if is_dead or not is_instance_valid(player) or player.is_dead or first_free_seat()<0:
		return false
	if player.input_locked or player.map_open or player.carrying_cargo or player.is_diving or player.jeep_eject_active:
		return false
	_seat(player, first_free_seat())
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


func _exit_point(player: PlayerEntity,emergency:bool=false) -> Vector2:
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
	var exits:Array[Vector2]=[Vector2(x,side*46),Vector2(x,-side*46),Vector2(31,-46),Vector2(31,46),Vector2(-69,0),Vector2(69,0)]
	# A longer visual leap when space permits, with the original safe
	# exit candidates retained for tight places. Ordinary E is unchanged.
	if emergency:
		exits.push_front(Vector2(x,side*62))
		exits.push_front(Vector2(x*1.35,side*76))
	for offset in exits:
		var target := global_position + Vector2(offset).rotated(rotation)
		query.transform = Transform2D(0.0, target)
		if space.intersect_shape(query, 1).is_empty():
			return target
	return Vector2.INF


func exit() -> PlayerEntity:
	return leave(driver)


func leave(player: PlayerEntity, force := false, emergency:bool=false) -> PlayerEntity:
	if not is_instance_valid(player) or player not in riders:
		return null
	var point := player.global_position if replica else _exit_point(player,emergency)
	if point == Vector2.INF:
		if not force:
			return null
		point = global_position
	var index := riders.find(player)
	riders[index] = null
	var saved: Array = _saved.get(player, [])
	_saved.erase(player)
	player.global_position = point
	if saved.size() >= 5:
		player.collision_layer = saved[0]
		player.collision_mask = saved[1]
		player.lobby_invulnerable = saved[2]
		player.visible = saved[3]
		player.input_locked = saved[4]
	player.remote_move_vec = Vector2.ZERO
	player.remote_fire = false
	player.remote_fire_alt = false
	player.remote_run = false
	player.move_velocity = Vector2.ZERO
	player.velocity = Vector2.ZERO
	player.knockback_velocity = Vector2.ZERO
	player.is_sprinting = false
	player.reset_physics_interpolation()
	if index == 0:
		driver = null
		_current_speed = 0.0
		_steering = 0.0
		_drive_feel.reset()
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
	if medical_variant:_update_medical_art()
	for player in riders:
		if is_instance_valid(player):
			player.global_position = global_position
			player.facing_direction = Vector2.from_angle(_art.heading * PI / 4.0)
			player.visible = false
	_occupant.queue_redraw()


func _physics_process(delta: float) -> void:
	_update_radio()
	if is_dead:
		return
	if _impact_flash > 0.0:
		_impact_flash = maxf(0.0, _impact_flash - delta)
		_art.modulate = Color.WHITE.lerp(Color(1.5, 0.55, 0.45), _impact_flash / 0.14)
	if replica:
		if _received:
			var prior:=global_position
			_snapshot_age=minf(.25,_snapshot_age+delta)
			# Predict the rendered pose by at most one snapshot; the host
			# still owns the transform, the wheels, the seats and all input.
			var ahead:=minf(_snapshot_age,.085) if velocity.length()>3. else 0.
			var target:=_network_target+velocity*ahead
			global_position=global_position.lerp(target,1.-exp(-delta*25.))
			if velocity.length()<.05 and global_position.distance_to(target)<.09:global_position=target
			rotation=lerp_angle(rotation,_network_heading,1.-exp(-delta*22.))
			_view.rotation=-rotation
			var forward:=Vector2.from_angle(rotation)
			if _has_motion_sample:
				var odometer:=_network_odo+velocity.dot(Vector2.from_angle(_network_heading))*ahead/DISPLAY_SCALE
				var next:=lerpf(_remote_odo,odometer,1.-exp(-delta*26.))
				if absf(next-odometer)<.035 and ahead==0.:next=odometer
				_art.drive(forward,next-_remote_odo);_remote_odo=next
			else:_art.drive(forward,0.)
			_art.set_body_pose(_art.body_pose.lerp(_visual_target,1.-exp(-delta*23.)), _art.wheel_offsets.lerp(_wheel_target,1.-exp(-delta*23.)))
			_steering=_art.body_pose.x
			_trace.sample(prior,global_position,rotation,_effect_surface)
		_update_headlamp(delta);_sync_riders()
		return
	for i in riders.size():
		if riders[i] != null and not is_instance_valid(riders[i]):
			_saved.erase(riders[i])
			riders[i] = null
		elif riders[i] != null and riders[i].is_dead:
			leave(riders[i], true)
	if not is_instance_valid(driver):
		if driver != null:
			_saved.erase(driver)
		driver = null
		_current_speed = 0.0
		_steering = 0.0
		_drive_feel.reset()
		velocity = Vector2.ZERO
		_promote()
	for id in _ram_cooldowns.keys():
		_ram_cooldowns[id] -= delta
		if _ram_cooldowns[id] <= 0.0:
			_ram_cooldowns.erase(id)
	if not is_instance_valid(driver):
		_wear.age(delta);_art.refresh_wear()
		_update_headlamp(delta)
		_drive_feel.settle(delta)
		_art.set_body_pose(Vector4(0.,_drive_feel.pitch,_drive_feel.roll,_drive_feel.lift),_drive_feel.contacts)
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


func _sample_surface()->void:
	if _surface_last.is_finite() and global_position.distance_squared_to(_surface_last)<32.*32.:return
	_surface_last=global_position
	if not is_instance_valid(_surface_room):
		var n:Node=get_parent()
		while n:
			if n.has_method("footstep_surface_at"):_surface_room=n;break
			if "current_room" in n:
				var room=n.get("current_room")
				if is_instance_valid(room) and room.has_method("footstep_surface_at"):_surface_room=room;break
			n=n.get_parent()
	if not is_instance_valid(_surface_room):return
	_surface_name=str(_surface_room.call("footstep_surface_at",global_position))
	var biome:=str(_surface_room.call("get_biome_at",global_position)) if _surface_room.has_method("get_biome_at") else ""
	var rocky:=biome in ["rocks","rocky","rock","dry_highlands"]
	_effect_surface=_surface_name
	if _surface_name=="grass" and biome=="swamp":_effect_surface="mud"
	elif _surface_name=="gravel" and biome=="shore":_effect_surface="sand"
	elif _surface_name=="gravel" and rocky:_effect_surface="rock"
	_drive_feel.set_surface(_surface_name if rocky else _effect_surface,rocky)

func _drive(controls: Vector2, delta: float) -> void:
	_sample_surface()
	_drive_feel.speed=_current_speed
	velocity=_drive_feel.drive(controls,delta,max_speed*medical_drive_factor(),accel,turn_speed,rotation,velocity)
	_current_speed=_drive_feel.speed;_steering=_drive_feel.steering
	rotation+=_drive_feel.yaw_rate*delta
	var forward:=Vector2.from_angle(rotation)
	var before:=global_position
	move_and_slide()
	var travel:=global_position-before
	if get_slide_collision_count()>0:_current_speed=velocity.dot(forward)
	_drive_feel.speed=_current_speed
	var signed_distance:=travel.dot(forward)/DISPLAY_SCALE
	_drive_feel.sample_ground(global_position,rotation,JeepSprite.AXLES,DISPLAY_SCALE,_surface_room,delta)
	_view.rotation=-rotation
	_art.drive(forward,signed_distance)
	_art.set_body_pose(Vector4(_steering,_drive_feel.pitch,_drive_feel.roll,_drive_feel.lift),_drive_feel.contacts)
	_trace.sample(before,global_position,rotation,_effect_surface)
	_wear.travel(travel.length(),_effect_surface);_wear.age(delta);_art.refresh_wear()
	_update_headlamp(delta)
	if not branch_id.is_empty():_branch_fx.queue_redraw()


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


# The game creature closes to the outside of the illustrated hull rather
# than the invisible seated avatar at its center.
func creature_contact_point(from:Vector2)->Vector2:
	if not is_instance_valid(_collision_shape) or not _collision_shape.shape is RectangleShape2D:return global_position
	var extents:=(_collision_shape.shape as RectangleShape2D).size*.5
	var local:=_collision_shape.to_local(from)
	return _collision_shape.to_global(local.clamp(-extents,extents))

func take_damage(amount: float, _attacker: Node = null, _knockback: Vector2 = Vector2.ZERO, _source_type: String = "") -> void:
	if is_dead:
		return
	health = maxf(0.0, health - amount)
	if is_instance_valid(_attacker) and _attacker is Node2D:
		var cosmetic_point:=to_local((_attacker as Node2D).global_position)
		_wear.cosmetic_contact(cosmetic_point,_attacker is CreatureBase and not (_attacker is PlayerEntity))
		_art.refresh_wear()
	_impact_flash = 0.14
	_bar.queue_redraw()
	if health <= 0.0:
		die()


func die() -> void:
	if is_dead:return
	is_dead=true
	health=0.0
	# Release real riders using the existing collision-safe leave path.
	# Hold the wreck briefly so the actual characters can visibly jump.
	var exits:Array=[]
	for i in riders.size():
		var p:=riders[i]
		if not is_instance_valid(p):continue
		var origin:=_occupant.to_global(_art.rider_anchor(i))+Vector2(0,8.)
		leave(p,true,true)
		if p.is_dead:continue
		var point:=p.global_position
		var direction:Vector2=global_position.direction_to(point)
		if direction.is_zero_approx():direction=Vector2(0,-1. if i%2==0 else 1.).rotated(rotation)
		if p.begin_jeep_eject(origin,point,direction):
			exits.append({"slot":p.player_index,"origin":origin,"point":point,"dir":direction})
	velocity=Vector2.ZERO;_current_speed=0.;headlights_on=false
	_update_headlamp(.5)
	_ejection_pending=not exits.is_empty() and is_inside_tree()
	destroyed.emit(self, global_position)
	if _ejection_pending:
		var nm:=get_node_or_null("/root/NetworkManager")
		if nm and nm.is_network_active() and nm.is_host():nm.send_world_event("jeep_emergency_exit",{"id":get_instance_id(),"exits":exits})
		_art.modulate=Color(1.13,.77,.56)
		get_tree().create_timer(EJECTION_DELAY).timeout.connect(_finish_wreck)
	else:_finish_wreck()

func ejection_pending()->bool:return _ejection_pending

func apply_emergency_exit_visual(exits:Array,world:Node)->void:
	if not replica or _ejection_pending:return
	_ejection_pending=true;is_dead=true;health=0.;headlights_on=false
	_art.modulate=Color(1.13,.77,.56);velocity=Vector2.ZERO
	_update_headlamp(.5)
	_empty()
	for entry in exits:
		if not entry is Dictionary:continue
		var p:PlayerEntity=world._get_player_by_index(int(entry.get("slot",0)))
		if is_instance_valid(p) and not p.is_dead:
			p.begin_jeep_eject(entry.get("origin",p.global_position),entry.get("point",p.global_position),entry.get("dir",Vector2.RIGHT))

func _finish_wreck()->void:
	if not is_inside_tree() or is_queued_for_deletion():return
	_ejection_pending=false
	# Preserve the existing game blast and civilian release logic.
	ExplosionHelper.detonate(self, global_position, 220.0, 110.0, self, 0 if medical_variant else 1, 0, true)
	queue_free()


func network_state() -> Array:
	var slots := PackedInt32Array()
	for p in riders:
		slots.append(p.player_index if is_instance_valid(p) else 0)
	var data:Array=[get_instance_id(), global_position, rotation, _art.rolling_distance, health, slots, velocity,
		_art.signed_odometer, _art.body_pose,headlights_on,_trace.surface_code(_effect_surface),_wear.snapshot(),_art.wheel_offsets,radio.track_id,radio.age]
	if medical_variant:data.append(PackedInt32Array([medical_level,int(medical_branch=="b"),medical_charges,medical_patient,medical_owner_slot,medical_request_slot,medical_loading,medical_patient_hp]))
	return data


func apply_replica(data: Array, world: Node) -> void:
	if data.size() < 7 or _ejection_pending:
		return
	_network_target = data[1]
	if data.size()>14:radio.sync(str(data[13]),float(data[14]))
	if data.size()>15 and data[15] is PackedInt32Array and data[15].size()==8:
		var med:PackedInt32Array=data[15];medical_variant=true;medical_level=med[0];medical_branch="b" if med[1] else "a";medical_charges=med[2];medical_patient=med[3];medical_owner_slot=med[4];medical_request_slot=med[5];medical_loading=med[6];medical_patient_hp=med[7]
	var snap:=not _received or global_position.distance_to(_network_target)>160.
	_network_heading=float(data[2]);_snapshot_age=0.
	if snap:
		global_position=_network_target;rotation=_network_heading;_view.rotation=-rotation
	_received=true
	_wheel_target=data[12] if data.size()>12 and data[12] is Vector4 else Vector4.ZERO
	_has_motion_sample=data.size()>=9 and data[8] is Vector4
	if data.size()>=11:
		headlights_on=bool(data[9]);_effect_surface=_trace.surface_name(int(data[10]))
	if data.size()>=12 and data[11] is PackedFloat32Array:
		_wear.apply_snapshot(data[11]);_art.refresh_wear()
	if _has_motion_sample:
		_network_odo=float(data[7]);_visual_target=data[8]
		if snap:
			_art.rolling_distance=float(data[3]);_remote_odo=_network_odo
			_art.set_body_pose(_visual_target,_wheel_target)
	else:
		rotation=_network_heading;_view.rotation=-rotation
		_art.rolling_distance=float(data[3]);_visual_target=Vector4.ZERO
	_art.drive(Vector2.from_angle(rotation),0.)
	if float(data[4])<health-.01 and float(data[4])>0.:_impact_flash=.14
	health = data[4]
	is_dead=health<=0.
	_bar.queue_redraw()
	velocity = data[6]
	var seat_slots: PackedInt32Array = data[5]
	for i in riders.size():
		var slot: int = seat_slots[i] if i < seat_slots.size() else 0
		if is_instance_valid(riders[i]) and riders[i].player_index != slot:
			leave(riders[i], true)
		if slot != 0 and not is_instance_valid(riders[i]) and is_instance_valid(world) and world.has_method("_get_player_by_index"):
			var p: PlayerEntity = world._get_player_by_index(slot)
			if is_instance_valid(p):
				_seat(p, i)
	_sync_riders()


# Read-only seated illustration cache. The operative's live hidden rig may
# be a frame behind its vehicle orientation; do not use that mutable texture.
# Fetch the complete head/torso/limb set for this exact painted cabin frame.
var _cab_art_cache:Dictionary={}
func _rider_texture(rig:Node,part:String)->Texture2D:
	var direction:=_art.heading
	var pose:Dictionary=rig._skin_data["directions"].get(str(direction),{})
	var info:Dictionary=pose.get(part,{})
	if info.is_empty():return null
	var independent:=info.has("independent_rect")
	var rc:Array=info["independent_rect"] if independent else info["rect"]
	var atlas:Texture2D=rig._limb_atlas if independent and rig._limb_atlas!=null else rig._atlas
	if not atlas:return null
	var key:="%s:%d:%s:%s"%[atlas.resource_path,direction,part,str(rc)]
	if not _cab_art_cache.has(key):
		if _cab_art_cache.size()>384:_cab_art_cache.clear()
		var texture:=AtlasTexture.new();texture.atlas=atlas
		texture.region=Rect2(float(rc[0]),float(rc[1]),float(rc[2]),float(rc[3]));texture.filter_clip=true
		_cab_art_cache[key]=texture
	return _cab_art_cache[key] as Texture2D

func _draw_limb(rig: Node, part: String, start: Vector2, end: Vector2, width: float) -> void:
	var tex:=_rider_texture(rig,part)
	if not tex:
		return
	width *= RIDER_SCALE
	var axis := end - start
	_occupant.draw_set_transform(start, axis.angle() - PI * 0.5)
	_occupant.draw_texture_rect(tex, Rect2(-width * 0.5, -0.5, width, axis.length() + 1), false)
	_occupant.draw_set_transform(Vector2.ZERO)


func _draw_rider(i: int, center: Vector2) -> void:
	if medical_variant and i==3:
		var row:=clampi(medical_patient,0,2)
		var heading_cell:=posmod(roundi(float(_art.turn_cell)*8./float(_art.TURN_VIEWS)),8)
		var cell:=Rect2(Vector2(heading_cell,row)*64.,Vector2(64.,64.))
		_occupant.draw_texture_rect_region(MEDICAL_SEAT_ART,Rect2(center-Vector2(20.,26.25),Vector2(40.,40.)),cell)
		return
	var actor := riders[i]
	if not is_instance_valid(actor) or not is_instance_valid(actor.visual_root):
		return
	var rig = actor.visual_root.get("_body_rig")
	if not rig or not rig.is_configured():
		return
	var head := _rider_texture(rig,"head")
	var torso := _rider_texture(rig,"torso")
	var forward := Vector2.from_angle(float(_art.turn_cell)*TAU/float(_art.TURN_VIEWS))
	var across := forward.orthogonal() * Vector2(1,0.5)
	var reach := forward * Vector2(1,0.5)
	# The cabin emits the actual cushion projection at z=30. Every other
	# seated joint is drawn relative to this same pelvis point. The
	# dashboard steering wheel is the projection of its cabin location.
	var hips:=center
	var seat:Vector2=SEATS[i]
	var wheel:=_art.project_art_point(Vector2(6.,seat.y),43.)
	var axial:=smoothstep(.60,1.,absf(forward.y))
	var seated_height:=lerpf(21.3,18.3,axial)
	center=hips-Vector2(0.,seated_height)+reach*.75
	var shoulder := center + Vector2(0, 9 * RIDER_SCALE)
	for side: int in [-1, 1]:
		var suffix := "_left" if side < 0 else "_right"
		var hip := hips + across * side * 3.0
		var knee := hip + reach * 8.5 + Vector2(0.,1.4)
		_draw_limb(rig, "shin" + suffix, knee, knee + reach*1.5 + Vector2(0, 4.4), 4.3)
		_draw_limb(rig, "thigh" + suffix, hip, knee, 5)
	if torso:
		var size := torso.get_size()
		size *= 13.0 * RIDER_SCALE / maxf(size.x, size.y)
		size.y*=lerpf(1.,.86,axial)
		_occupant.draw_texture_rect(torso, Rect2(center + Vector2(0, lerpf(11.*RIDER_SCALE,10.8,axial)) - size * 0.5, size), false)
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
	if head:
		var size := head.get_size()
		size *= 15.0 * RIDER_SCALE / maxf(size.x, size.y)
		_occupant.draw_texture_rect(head, Rect2(center - size * 0.5, size), false)


func _draw_branch_fx() -> void:
	if branch_id.is_empty():
		return
	var forward := Vector2.from_angle(float(_art.turn_cell)*TAU/float(_art.TURN_VIEWS))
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
