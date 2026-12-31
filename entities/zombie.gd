class_name ZombieEntity
extends "res://entities/creature_base.gd"
const QA_PERF_1=preload("res://tests/crowd_profile_probe.gd")

signal attacked_target(target: Node2D, damage: float)
signal alarm_started(zombie: Node2D)
signal alarm_triggered(zombie: Node2D, pos: Vector2)

# AS2 CThing_Creature_Zombie.as + CThing_Creature.as:
# mSpeed = 0.02 cells/frame * 32 px/cell * 25 FPS = 16.0 px/s
# mMaxLife = 100, mDamage = 50, mScore = 100, CThing_Creature.mMass = 1 (mHeight = 1.5)
@export_enum("normal", "runner", "brute") var zombie_variant: String = "normal":
	set(val):
		var norm := val.strip_edges().to_lower()
		if norm not in ["normal", "runner", "brute"]:
			norm = "normal"
		zombie_variant = norm
		if is_inside_tree():
			_apply_variant_stats(zombie_variant)
@export var attack_damage: float = 22.0
@export var attack_interval: float = 0.72
@export var attack_range: float = 36.0
@export var score_value: int = 100
@export var mass: float = 1.0
@export var target_refresh_interval: float = 0.35
@export var ambience_interval_min: float = 4.0
@export var ambience_interval_max: float = 12.0

const BASE_SPEED_NORMAL: float = 21.6
const BASE_SPEED_RUNNER: float = 38.88
const BASE_SPEED_BRUTE: float = 21.6

var _difficulty_hp_mult: float = 1.0
var _difficulty_speed_mult: float = 1.0
var _difficulty_damage_mult: float = 1.0

var current_target: Node2D = null
var attack_timer: float = 0.0
const MELEE_DRAW:=.18
var melee_draw_left:=0.0
var _draw_target:Node2D
# Once per physics frame across the crowd, rather than a vehicle-group
# walk for every individual enemy. The occupant remains a real actor.
static var _jeep_rider_frame:=-1
static var _jeep_rider_tree:=-1
static var _jeep_for_rider:Dictionary={}
var hit_stun_timer: float = 0.0
var _hit_stun_mult: float = 1.0
var path_refresh_timer: float = 0.0
var _last_nav_target_pos: Vector2 = Vector2(INF, INF)
var _nav_retry_left:=0.
var _nav_last_iteration:=0
var _nav_request_count:=0
var ambience_timer: float = 0.0
var stuck_timer: float = 0.0
var _nudge_dir: Vector2 = Vector2.ZERO
var _nudge_timer: float = 0.0

var is_patrolling: bool = false
var is_alarm_leader: bool = false
var patrol_waypoints: PackedVector2Array = PackedVector2Array()
var patrol_index: int = 0
var patrol_dir: int = 1
var patrol_detect_radius: float = 280.0
var patrol_speed_mult: float = 0.65
var alarm_state: String = "idle"
var alarm_delay: float = 2.5
var alarm_timer: float = 0.0
var patrol_group_id: int = -1

@onready var navigation_agent: NavigationAgent2D = get_node_or_null("NavigationAgent2D")


func _init() -> void:
	monster_id = "zombie"
	armor_class = 0
	head_armor_class = 0 # ordinary infected keep the agreed head bonus
	add_to_group("enemies")
	add_to_group("zombies")


func _ready() -> void:
	acceleration = 800.0
	friction = 700.0
	_apply_variant_stats(zombie_variant)
	super._ready()

	add_to_group("enemies")
	add_to_group("zombies")

	_reset_ambience_timer()
	path_refresh_timer = randf_range(0.0, target_refresh_interval)

	if navigation_agent:
		navigation_agent.path_desired_distance = 10.0
		navigation_agent.target_desired_distance = 24.0


func apply_variant(variant: String) -> void:
	var norm := variant.strip_edges().to_lower()
	if norm not in ["normal", "runner", "brute"]:
		norm = "normal"
	zombie_variant = norm
	_apply_variant_stats(norm)


func apply_difficulty(diff: Dictionary) -> void:
	_difficulty_hp_mult = maxf(0.1, float(diff.get("hp_mult", 1.0)))
	_difficulty_speed_mult = maxf(0.1, float(diff.get("speed_mult", 1.0)))
	_difficulty_damage_mult = maxf(0.1, float(diff.get("damage_mult", 1.0)))
	_apply_variant_stats(zombie_variant)


func _apply_variant_stats(variant: String) -> void:
	var target_radius: float = 13.0
	match variant:
		"runner":
			speed = BASE_SPEED_RUNNER
			max_health = 55.0
			attack_damage = 16.0
			attack_interval = 0.55
			attack_range = 34.0
			mass = 0.7
			score_value = 150
			_hit_stun_mult = 1.0
			target_radius = 12.0
		"brute":
			speed = BASE_SPEED_BRUTE
			max_health = 320.0
			attack_damage = 40.0
			attack_interval = 1.05
			attack_range = 40.0
			mass = 3.0
			score_value = 300
			_hit_stun_mult = 0.6
			target_radius = 16.25
		_:
			speed = BASE_SPEED_NORMAL
			max_health = 90.0
			attack_damage = 22.0
			attack_interval = 0.72
			attack_range = 36.0
			mass = 1.0
			score_value = 100
			_hit_stun_mult = 1.0
			target_radius = 13.0

	speed *= _difficulty_speed_mult
	max_health *= _difficulty_hp_mult
	attack_damage *= _difficulty_damage_mult
	health = max_health
	health_changed.emit(health, max_health)

	if collision_shape and collision_shape.shape is CircleShape2D:
		var circle := collision_shape.shape as CircleShape2D
		if not is_equal_approx(circle.radius, target_radius):
			if not circle.resource_local_to_scene:
				circle = circle.duplicate() as CircleShape2D
				circle.resource_local_to_scene = true
				collision_shape.shape = circle
			circle.radius = target_radius

	if visual_root and visual_root.has_method("set_zombie_variant"):
		visual_root.set_zombie_variant(variant)


func _update_facing_visual() -> void:
	# Handled by VisualRoot (assets/characters/boxhead_visual.gd)
	pass


func _physics_process(delta: float) -> void:
	var _qa_t:=QA_PERF_1.begin()
	_qa_original_zombie_physics(delta)
	QA_PERF_1.end("zombie_physics",_qa_t)

func _qa_original_zombie_physics(delta: float) -> void:
	if is_dead:
		return

	super._physics_process(delta)

	if is_emerging:
		velocity = Vector2.ZERO
		_qa_measured_move()
		return

	if attack_timer > 0.0:
		attack_timer = maxf(0.0, attack_timer - delta)
	if hit_stun_timer > 0.0:
		hit_stun_timer = maxf(0.0, hit_stun_timer - delta)
	if _nudge_timer > 0.0:
		_nudge_timer = maxf(0.0, _nudge_timer - delta)

	# Global zombie ambience is driven by SoundManager (matching AS2 CWorld.ProcessAmbience)

	_nav_retry_left=maxf(0.,_nav_retry_left-delta)
	path_refresh_timer -= delta
	if path_refresh_timer <= 0.0 or (is_instance_valid(current_target) and (_target_is_dead(current_target) or SmokeCloudEffect.is_medical_covered(current_target))):
		_find_nearest_target()
		var refresh_interval := target_refresh_interval
		if is_instance_valid(current_target):
			var td_sq := global_position.distance_squared_to(current_target.global_position)
			if td_sq > 1210000.0:
				refresh_interval = 1.4
			elif td_sq > 810000.0:
				refresh_interval = maxf(target_refresh_interval, 0.85)
		path_refresh_timer = refresh_interval + randf_range(0.0, 0.12)
		_update_navigation_path()

	if is_stunned():cancel_melee_draw()
	if hit_stun_timer > 0.0 or is_stunned() or knockback_velocity.length_squared() > 25.0:
		# AS2 State_BulletHit: knocked back and briefly stunned before resuming pursuit
		velocity = knockback_velocity
		_qa_measured_move()
		velocity = Vector2.ZERO
		return

	if melee_draw_left>0.:
		velocity=Vector2.ZERO
		melee_draw_left=maxf(0.,melee_draw_left-delta)
		if melee_draw_left<=0.:
			if _melee_target_valid(_draw_target) and _target_distance_squared(_draw_target)<=attack_range*attack_range:
				perform_attack(_draw_target)
				attack_timer=maxf(.1,attack_interval-MELEE_DRAW)
			else:
				attack_timer=.16
			_draw_target=null
		return

	if _tick_patrol_and_alarm(delta):
		return

	if not is_instance_valid(current_target):
		cancel_melee_draw()
		roam_without_target(delta)
		return

	if is_instance_valid(current_target):
		var d_sq := global_position.distance_squared_to(current_target.global_position)
		if d_sq > 810000.0:
			if ((Engine.get_physics_frames() + get_instance_id()) & 3) != 0:
				return
			delta *= 4.0
		elif d_sq > 722500.0:
			if ((Engine.get_physics_frames() + get_instance_id()) & 1) == 1:
				return
			delta *= 2.0

	_follow_path_and_move(delta)
	_check_melee_attack()


static func get_cached_players(tree: SceneTree) -> Array:
	return CreatureBase.get_cached_living_players(tree)

static func _occupied_jeep_for(actor:Node2D,tree:SceneTree)->Node2D:
	if not is_instance_valid(actor) or tree==null:return null
	var f:=Engine.get_physics_frames();var tid:=tree.get_instance_id()
	if f!=_jeep_rider_frame or tid!=_jeep_rider_tree:
		_jeep_rider_frame=f;_jeep_rider_tree=tid;_jeep_for_rider.clear()
		for vehicle in tree.get_nodes_in_group("vehicles"):
			if not vehicle.has_method("creature_contact_point") or bool(vehicle.get("is_dead")) or bool(vehicle.get("replica")):continue
			for rider in vehicle.get("riders"):
				if is_instance_valid(rider) and not rider.is_dead:_jeep_for_rider[rider.get_instance_id()]=vehicle
	var car:Variant=_jeep_for_rider.get(actor.get_instance_id())
	return car if is_instance_valid(car) and not bool(car.get("is_dead")) and actor in car.get("riders") else null

func _target_is_dead(target:Node2D)->bool:
	return (target is CreatureBase and target.is_dead) or (target.has_method("creature_contact_point") and bool(target.get("is_dead"))) or (target.is_in_group("barricades") and bool(target.get("is_destroyed")))

func _target_position(target:Node2D)->Vector2:
	if target.is_in_group("barricades") and target.has_method("barricade_contact_point"):
		return target.call("barricade_contact_point",global_position)
	return target.call("creature_contact_point",global_position) if target.has_method("creature_contact_point") else target.global_position

func _target_distance_squared(target:Node2D)->float:
	return global_position.distance_squared_to(_target_position(target))

func _melee_target_valid(target:Node2D)->bool:
	if not is_instance_valid(target) or _target_is_dead(target) or not target.has_method("take_damage") or SmokeCloudEffect.is_medical_covered(target):return false
	# A player who boarded during windup is no longer an exposed target.
	return not (target.is_in_group("players") and is_instance_valid(_occupied_jeep_for(target,get_tree())))

func _find_nearest_target() -> void:
	if not is_inside_tree():
		return
	var tree = get_tree()
	if not tree:
		return
	var closest: Node2D = null
	var min_dist_sq: float = INF

	for p in get_cached_players(tree):
		if not is_instance_valid(p):
			continue
		if p is CreatureBase and (p as CreatureBase).is_dead:
			continue
		var vehicle:=_occupied_jeep_for(p,tree)
		if not is_instance_valid(vehicle) and SmokeCloudEffect.is_medical_covered(p):continue
		var candidate:Node2D=vehicle if is_instance_valid(vehicle) else p
		var dist_sq:=_target_distance_squared(candidate)
		if dist_sq < min_dist_sq:
			min_dist_sq = dist_sq
			closest = candidate

	# Fictional diversion only: a nearby living player always takes precedence.
	var lure:Variant=get_meta("operation_lure_target") if has_meta("operation_lure_target") else null
	if is_instance_valid(lure) and lure.get_meta("operation_lure_active",false) and (lure.get_meta("operation_signal_decoy",false) or min_dist_sq>64.*64.):
		current_target=lure
	else:
		current_target = closest


func _update_navigation_path() -> void:
	if not navigation_agent:
		return
	if current_target and is_instance_valid(current_target):
		var target_pos := _target_position(current_target)
		var iteration:=CreatureBase.cached_navigation_iteration(navigation_agent.get_navigation_map())
		if iteration<=0:return
		var moved:=target_pos.distance_squared_to(_last_nav_target_pos)>576.
		var map_changed:=iteration!=_nav_last_iteration
		if global_position.distance_squared_to(target_pos)<pow(attack_range*.85,2.) and not map_changed:return
		if moved or map_changed or (_nav_retry_left<=0. and navigation_agent.is_navigation_finished()):
			_last_nav_target_pos=target_pos;_nav_last_iteration=iteration
			_nav_retry_left=.65 if moved or map_changed else 1.15
			_nav_request_count+=1
			navigation_agent.target_position=target_pos


func _is_nav_ready() -> bool:
	if not navigation_agent or not is_inside_tree():
		return false
	var nav_map := navigation_agent.get_navigation_map()
	if not nav_map.is_valid():
		return false
	return CreatureBase.cached_navigation_iteration(nav_map) > 0


func setup_patrol(
	waypoints: PackedVector2Array,
	start_idx: int = 0,
	leader: bool = false,
	group_id: int = -1,
	detect_radius: float = 280.0,
	delay: float = 2.5
) -> void:
	patrol_waypoints = waypoints
	if waypoints.is_empty():
		patrol_index = 0
	else:
		patrol_index = clampi(start_idx, 0, waypoints.size() - 1)
	patrol_dir = 1
	is_alarm_leader = leader
	patrol_group_id = group_id
	patrol_detect_radius = detect_radius
	alarm_delay = delay
	alarm_state = "idle"
	alarm_timer = 0.0
	is_patrolling = true


func alert_patrol(propagate: bool = true) -> void:
	is_patrolling = false
	if is_alarm_leader and alarm_state == "idle" and not is_dead:
		alarm_state = "calling"
		alarm_timer = alarm_delay
		alarm_started.emit(self)
	if propagate and patrol_group_id >= 0 and is_inside_tree():
		var tree := get_tree()
		if tree:
			for z in tree.get_nodes_in_group("zombies"):
				if z != self and z is ZombieEntity:
					var ze := z as ZombieEntity
					if ze.patrol_group_id == patrol_group_id and ze.is_patrolling:
						ze.alert_patrol(false)


func has_signal_decoy()->bool:
	var marker:Variant=get_meta("operation_lure_target") if has_meta("operation_lure_target") else null
	return is_instance_valid(marker) and bool(marker.get_meta("operation_signal_decoy",false)) and bool(marker.get_meta("operation_lure_active",false))

func _tick_patrol_and_alarm(delta: float) -> bool:
	if alarm_state == "calling":
		alarm_timer -= delta
		if alarm_timer <= 0.0:
			alarm_state = "triggered"
			alarm_triggered.emit(self, global_position)
	if not is_patrolling or has_signal_decoy():
		return false
	if current_target and is_instance_valid(current_target):
		if global_position.distance_squared_to(current_target.global_position) <= patrol_detect_radius * patrol_detect_radius:
			alert_patrol(true)
			return false
	if patrol_waypoints.size() >= 2:
		var wp := patrol_waypoints[patrol_index]
		var to_wp := wp - global_position
		if to_wp.length() <= 28.0:
			patrol_index += patrol_dir
			if patrol_index >= patrol_waypoints.size():
				patrol_dir = -1
				patrol_index = maxi(0, patrol_waypoints.size() - 2)
			elif patrol_index < 0:
				patrol_dir = 1
				patrol_index = mini(1, patrol_waypoints.size() - 1)
			wp = patrol_waypoints[patrol_index]
			to_wp = wp - global_position
		if to_wp.length_squared() > 1.0:
			var move_dir := to_wp.normalized()
			if _nudge_timer > 0.0 and _nudge_dir != Vector2.ZERO:
				move_dir = _nudge_dir
			facing_direction = Vector2.from_angle(rotate_toward(facing_direction.angle(), move_dir.angle(), 10.0 * delta))
			velocity = move_dir * (speed * patrol_speed_mult * hazard_speed_mult * limb_mobility_mult() * terrain_mobility_mult() * get_status_speed_mult())
			var pre_pos := global_position
			_qa_measured_move()
			var moved_dist := global_position.distance_to(pre_pos)
			if moved_dist < speed * patrol_speed_mult * delta * 0.2:
				stuck_timer += delta
				if stuck_timer >= 0.4:
					stuck_timer = 0.0
					var perp := Vector2(-move_dir.y, move_dir.x)
					if randi() % 2 == 0:
						perp = -perp
					_nudge_dir = (move_dir * 0.35 + perp * 0.9).normalized()
					_nudge_timer = 0.45
			else:
				stuck_timer = 0.0
		else:
			velocity = Vector2.ZERO
	else:
		velocity = Vector2.ZERO
	return true


func _follow_path_and_move(delta: float) -> void:
	var _qa_t:=QA_PERF_1.begin()
	_qa_original_zombie_follow(delta)
	QA_PERF_1.end("zombie_follow",_qa_t)

func _qa_original_zombie_follow(delta: float) -> void:
	var move_dir := Vector2.ZERO

	if current_target and is_instance_valid(current_target):
		var target_pos = _target_position(current_target)
		var dist_sq := global_position.distance_squared_to(target_pos)
		var stop_dist := attack_range * 0.85

		if dist_sq <= stop_dist * stop_dist:
			# Stop right inside melee range to swing
			move_dir = Vector2.ZERO
		elif _nudge_timer > 0.0 and _nudge_dir != Vector2.ZERO:
			move_dir = _nudge_dir
		elif _is_nav_ready() and not navigation_agent.is_navigation_finished():
			var next_path_pos = navigation_agent.get_next_path_position()
			var diff = next_path_pos - global_position
			if diff.length_squared() > 4.0:
				move_dir = diff.normalized()
			else:
				move_dir = (target_pos - global_position).normalized()
		else:
			move_dir = (target_pos - global_position).normalized()

		var target_dir = move_dir if move_dir != Vector2.ZERO else (target_pos - global_position).normalized()
		if target_dir != Vector2.ZERO:
			var cur_angle = facing_direction.angle()
			var tgt_angle = target_dir.angle()
			var new_angle = rotate_toward(cur_angle, tgt_angle, 14.0 * delta)
			facing_direction = Vector2.from_angle(new_angle)

	if move_dir != Vector2.ZERO:
		velocity = move_dir * (speed * hazard_speed_mult * limb_mobility_mult() * terrain_mobility_mult() * get_status_speed_mult())
	else:
		velocity = Vector2.ZERO

	var pre_pos := global_position
	_qa_measured_move()

	# Check if blocked by a FakeWall or stuck against obstacle/doorway
	var attacked_obstacle := false
	for i in range(get_slide_collision_count()):
		var col := get_slide_collision(i)
		var collider := col.get_collider()
		if collider is Node2D and collider.has_method("creature_contact_point") and not bool(collider.get("is_dead")) and attack_timer<=0. and _target_distance_squared(collider)<=attack_range*attack_range:
			# Even an empty jeep can block the way. Start the same timed
			# melee animation, never cause damage on touch.
			_draw_target=collider;melee_draw_left=MELEE_DRAW
			velocity=Vector2.ZERO;attacked_obstacle=true
			break
		if collider is Node2D and collider.is_in_group("barricades") and _melee_target_valid(collider) and attack_timer<=0. and _target_distance_squared(collider)<=attack_range*attack_range:
			_draw_target=collider;melee_draw_left=MELEE_DRAW
			velocity=Vector2.ZERO;attacked_obstacle=true
			break
		if collider and collider is Node and (collider as Node).is_in_group("fake_walls"):
			if attack_timer <= 0.0 and collider.has_method("take_damage"):
				perform_attack(collider as Node2D)
				attacked_obstacle = true
				break

	if not attacked_obstacle and move_dir != Vector2.ZERO:
		var min_move := speed * delta * 0.2
		var moved_sq := global_position.distance_squared_to(pre_pos)
		if moved_sq < min_move * min_move:
			stuck_timer += delta
			if stuck_timer >= 0.4:
				stuck_timer = 0.0
				_update_navigation_path()
				var perp := Vector2(-move_dir.y, move_dir.x)
				if randi() % 2 == 0:
					perp = -perp
				_nudge_dir = (move_dir * 0.35 + perp * 0.9).normalized()
				_nudge_timer = 0.35
		else:
			stuck_timer = 0.0


func cancel_melee_draw()->void:
	melee_draw_left=0.
	_draw_target=null

func _check_melee_attack() -> void:
	if attack_timer > 0.0 or melee_draw_left>0.:
		return
	if not _melee_target_valid(current_target):return
	if _target_distance_squared(current_target)<=attack_range*attack_range:
		_draw_target=current_target
		melee_draw_left=MELEE_DRAW


func perform_attack(target: Node2D) -> void:
	attack_timer = attack_interval

	var to_target := _target_position(target)-global_position
	if to_target.is_zero_approx():to_target=target.global_position-global_position
	if to_target.length_squared() > 0.001:
		facing_direction = to_target.normalized()

	var amount:=attack_damage*limb_melee_mult()
	if target.has_method("creature_contact_point"):
		# Fictional chassis durability; ordinary blows are less effective
		# than the heavy infected's blows. Player balance is unchanged.
		amount*=.85 if zombie_variant=="brute" or monster_id=="tank" else .60
	if target.has_method("take_damage"):
		var knock_dir = facing_direction * 240.0
		target.take_damage(amount, self, knock_dir)

	play_action_sound(InfectedVox.attack(self),420,.56)
	attacked_target.emit(target, amount)


func take_damage(amount: float, attacker: Node = null, knockback_force: Vector2 = Vector2.ZERO, _source_type: String = "") -> void:
	var previous_hp:=health
	var scaled_kb := knockback_force / maxf(mass, 0.5)
	super.take_damage(amount, attacker, scaled_kb)
	if not is_dead:
		if is_patrolling:
			alert_patrol(true)
		hit_stun_timer = 0.12 * _hit_stun_mult
		if health<previous_hp-.01:play_infected_reaction()


func die() -> void:
	if is_dead:
		return
	if alarm_state == "calling":
		alarm_state = "cancelled"
	play_infected_reaction(true)
	play_action_sound("Creature.HitFloor.wav",440.,.45)
	super.die()


func _play_death_animation() -> void:
	# Allow boxhead_visual.gd dying_N -> dead_N animation to play before fading out (~2s in AS2)
	if visual_root:
		var tree = get_tree()
		if tree:
			var tween = tree.create_tween()
			if tween:
				tween.tween_interval(1.0)
				tween.tween_property(visual_root, "modulate:a", 0.0, 0.6)
				tween.tween_callback(queue_free)
				return
	queue_free()


func _play_ambience_sound() -> void:
	play_infected_reaction()

func _reset_ambience_timer() -> void:
	ambience_timer = randf_range(ambience_interval_min, ambience_interval_max)

func _qa_measured_move()->bool:
	var _qa_t:=QA_PERF_1.begin()
	var result:=move_and_slide()
	QA_PERF_1.end("zombie_move_and_slide",_qa_t)
	return result
