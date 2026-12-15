class_name ZombieEntity
extends "res://entities/creature_base.gd"

signal attacked_target(target: Node2D, damage: float)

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
@export var attack_damage: float = 50.0
@export var attack_interval: float = 0.72
@export var attack_range: float = 36.0
@export var score_value: int = 100
@export var mass: float = 1.0
@export var target_refresh_interval: float = 0.2
@export var ambience_interval_min: float = 4.0
@export var ambience_interval_max: float = 12.0

var current_target: Node2D = null
var attack_timer: float = 0.0
var hit_stun_timer: float = 0.0
var _hit_stun_mult: float = 1.0
var path_refresh_timer: float = 0.0
var ambience_timer: float = 0.0
var stuck_timer: float = 0.0
var _nudge_dir: Vector2 = Vector2.ZERO
var _nudge_timer: float = 0.0

@onready var navigation_agent: NavigationAgent2D = get_node_or_null("NavigationAgent2D")


func _init() -> void:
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

	if navigation_agent:
		navigation_agent.path_desired_distance = 10.0
		navigation_agent.target_desired_distance = 24.0


func apply_variant(variant: String) -> void:
	var norm := variant.strip_edges().to_lower()
	if norm not in ["normal", "runner", "brute"]:
		norm = "normal"
	zombie_variant = norm
	_apply_variant_stats(norm)


func _apply_variant_stats(variant: String) -> void:
	var target_radius: float = 13.0
	match variant:
		"runner":
			speed = 30.0
			max_health = 60.0
			attack_damage = 30.0
			attack_interval = 0.55
			attack_range = 34.0
			mass = 0.7
			score_value = 150
			_hit_stun_mult = 1.0
			target_radius = 12.0
		"brute":
			speed = 16.0
			max_health = 350.0
			attack_damage = 65.0
			attack_interval = 1.05
			attack_range = 40.0
			mass = 3.0
			score_value = 300
			_hit_stun_mult = 0.6
			target_radius = 16.25
		_:
			speed = 16.0
			max_health = 100.0
			attack_damage = 50.0
			attack_interval = 0.72
			attack_range = 36.0
			mass = 1.0
			score_value = 100
			_hit_stun_mult = 1.0
			target_radius = 13.0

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
	if is_dead:
		return

	super._physics_process(delta)

	if attack_timer > 0.0:
		attack_timer = maxf(0.0, attack_timer - delta)
	if hit_stun_timer > 0.0:
		hit_stun_timer = maxf(0.0, hit_stun_timer - delta)
	if _nudge_timer > 0.0:
		_nudge_timer = maxf(0.0, _nudge_timer - delta)

	# Global zombie ambience is driven by SoundManager (matching AS2 CWorld.ProcessAmbience)

	path_refresh_timer -= delta
	if path_refresh_timer <= 0.0 or not is_instance_valid(current_target):
		path_refresh_timer = target_refresh_interval
		_find_nearest_target()
		_update_navigation_path()

	if hit_stun_timer > 0.0 or knockback_velocity.length_squared() > 25.0:
		# AS2 State_BulletHit: knocked back and briefly stunned before resuming pursuit
		velocity = knockback_velocity
		move_and_slide()
		velocity = Vector2.ZERO
		return

	_follow_path_and_move(delta)
	_check_melee_attack()


func _find_nearest_target() -> void:
	if not is_inside_tree():
		return
	var tree = get_tree()
	if not tree:
		return
	var players = tree.get_nodes_in_group("players")
	var closest: Node2D = null
	var min_dist_sq: float = INF

	for p in players:
		if p is CreatureBase and (p as CreatureBase).is_dead:
			continue
		var dist_sq = global_position.distance_squared_to(p.global_position)
		if dist_sq < min_dist_sq:
			min_dist_sq = dist_sq
			closest = p

	current_target = closest


func _update_navigation_path() -> void:
	if not navigation_agent:
		return
	if current_target and is_instance_valid(current_target):
		navigation_agent.target_position = current_target.global_position


func _is_nav_ready() -> bool:
	if not navigation_agent or not is_inside_tree():
		return false
	var nav_map := navigation_agent.get_navigation_map()
	if not nav_map.is_valid():
		return false
	return NavigationServer2D.map_get_iteration_id(nav_map) > 0


func _follow_path_and_move(delta: float) -> void:
	var move_dir := Vector2.ZERO

	if current_target and is_instance_valid(current_target):
		var target_pos = current_target.global_position
		var dist = global_position.distance_to(target_pos)

		if dist <= attack_range * 0.85:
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
		velocity = move_dir * speed
	else:
		velocity = Vector2.ZERO

	var pre_pos := global_position
	move_and_slide()

	# Check if blocked by a FakeWall or stuck against obstacle/doorway
	var attacked_obstacle := false
	for i in range(get_slide_collision_count()):
		var col := get_slide_collision(i)
		var collider := col.get_collider()
		if collider and collider is Node and (collider as Node).is_in_group("fake_walls"):
			if attack_timer <= 0.0 and collider.has_method("take_damage"):
				perform_attack(collider as Node2D)
				attacked_obstacle = true
				break

	if not attacked_obstacle and move_dir != Vector2.ZERO:
		var moved_dist := global_position.distance_to(pre_pos)
		if moved_dist < speed * delta * 0.2:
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


func _check_melee_attack() -> void:
	if attack_timer > 0.0:
		return
	if not current_target or not is_instance_valid(current_target):
		return

	var dist = global_position.distance_to(current_target.global_position)
	if dist <= attack_range:
		perform_attack(current_target)


func perform_attack(target: Node2D) -> void:
	attack_timer = attack_interval

	var to_target := target.global_position - global_position
	if to_target.length_squared() > 0.001:
		facing_direction = to_target.normalized()

	if target.has_method("take_damage"):
		# AS2 State_ZombieHit: mDelta = max(dmg/5 / 32, 0.3) cells/tick -> ~240 px/s
		var knock_dir = facing_direction * 240.0
		target.take_damage(attack_damage, self, knock_dir)

	attacked_target.emit(target, attack_damage)


func take_damage(amount: float, attacker: Node = null, knockback_force: Vector2 = Vector2.ZERO) -> void:
	var scaled_kb := knockback_force / maxf(mass, 0.5)
	super.take_damage(amount, attacker, scaled_kb)
	if not is_dead:
		hit_stun_timer = 0.12 * _hit_stun_mult
		# AS2 CThing_Creature_Zombie.as:72 -> Creature_Zombie_Hit_(1..4)_wav = Creature.Zombie.Ambience.1..4.wav (base vol 0.4)
		_play_ambience_sound()


func die() -> void:
	if is_dead:
		return
	if is_inside_tree() and has_node("/root/SoundManager"):
		var sm = get_node("/root/SoundManager")
		# AS2 CThing_Creature_Zombie.as:73 + CThing_Creature.as:353,366
		_play_ambience_sound()
		var floor_pitch := 1.0
		if zombie_variant == "runner":
			floor_pitch = 1.25
		elif zombie_variant == "brute":
			floor_pitch = 0.7
		sm.play_sound(sm.SOUND_CREATURE_HIT_FLOOR, 1.0, 0.0, floor_pitch)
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
	if not is_inside_tree() or not has_node("/root/SoundManager"):
		return
	var sm = get_node("/root/SoundManager")
	var sounds = [
		sm.SOUND_ZOMBIE_AMBIENCE_1,
		sm.SOUND_ZOMBIE_AMBIENCE_2,
		sm.SOUND_ZOMBIE_AMBIENCE_3,
		sm.SOUND_ZOMBIE_AMBIENCE_4
	]
	var pick = sounds[randi() % sounds.size()]
	if sm.has_method("play_zombie_sound"):
		sm.play_zombie_sound(pick, zombie_variant, 1.0)
	else:
		sm.play_sound(pick, 1.0)


func _reset_ambience_timer() -> void:
	ambience_timer = randf_range(ambience_interval_min, ambience_interval_max)
