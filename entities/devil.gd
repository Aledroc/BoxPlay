class_name Devil
extends "res://entities/creature_base.gd"

## Devil enemy entity from Boxhead 2Play (CThing_Creature_Devil.as).
## Fast, ranged red demon: speed 0.04 (32 px/s), 1000 HP, 50 fireball damage, 160 px (5 cells) range, 1000 score.

signal attacked_target(target: Node2D, damage: float)
signal fireball_shot(fireball: Node2D)
signal attack_windup_started(direction: Vector2)
signal attack_interrupted()

const FIREBALL_SCENE = preload("res://weapons/fireball_projectile.tscn")

@export var attack_range: float = 160.0 # AS2 mAttackRange = 5 cells * 32 px = 160 px
@export var attack_cooldown: float = 0.65 # Cooldown between attacks (initial shoot_timer = 0.45 -> 0.2s first delay, AS2 mFireRateCount = 5)
@export var attack_windup_duration: float = 0.38 # AS2 State_Attack plays until frame 3 (~0.36-0.40s) before spawning fireball
@export var hit_stun_duration: float = 0.16 # Minimum knockback/hitstun duration (4 ticks at 25 TPS)
@export var post_stun_wait_duration: float = 0.12 # AS2 State_Sleep after State_BulletHit = 3 ticks / 25 TPS = 0.12s
@export var attack_damage: float = 32.0 # Rebalanced from AS2 50
@export var score_value: int = 1000 # AS2 mScore = 1000
@export var mass: float = 5.0 # AS2 mMass = 5
@export var target_refresh_interval: float = 0.2

# Compatibility getters/setters
var max_hp: float:
	get: return max_health
	set(val): max_health = val
var current_hp: float:
	get: return health
	set(val): health = val
var move_speed: float:
	get: return speed
	set(val): speed = val

@onready var nav_agent: NavigationAgent2D = get_node_or_null("NavigationAgent2D")
@onready var navigation_agent: NavigationAgent2D = nav_agent

var target_player: CharacterBody2D = null
var current_target: Node2D = null
var shoot_timer: float = 0.45 # AS2 mFireRateCount = 5 frames (0.2s) initial delay
var hit_stun_timer: float = 0.0
var post_stun_wait_timer: float = 0.0
var windup_timer: float = 0.0
var is_attacking: bool = false
var _pending_attack_dir: Vector2 = Vector2.ZERO
var _pending_attack_is_object: bool = false
var _pending_attack_target: Node2D = null
var path_refresh_timer: float = 0.0
var stuck_timer: float = 0.0
var _nudge_dir: Vector2 = Vector2.ZERO
var _nudge_timer: float = 0.0
var _los_query: PhysicsRayQueryParameters2D = null
var _proj_container: Node = null
var _sound_manager: Node = null
var _hit_sounds: Array = []


func _init() -> void:
	monster_id = "devil"
	armor_class = 0
	add_to_group("enemies")
	add_to_group("devils")


func _ready() -> void:
	max_health = 850.0
	health = 850.0
	speed = 32.0 # AS2 mSpeed = 0.04 cells/frame * 32 px/cell * 25 FPS = 32.0 px/s
	score_value = 1000
	super._ready()

	add_to_group("enemies")
	add_to_group("devils")

	if nav_agent:
		nav_agent.path_desired_distance = 12.0
		nav_agent.target_desired_distance = 36.0
	_sound_manager = get_node_or_null("/root/SoundManager")
	if _sound_manager:
		_hit_sounds = [
			_sound_manager.SOUND_ZOMBIE_AMBIENCE_1,
			_sound_manager.SOUND_ZOMBIE_AMBIENCE_2,
			_sound_manager.SOUND_ZOMBIE_AMBIENCE_3,
			_sound_manager.SOUND_ZOMBIE_AMBIENCE_4
		]


func _update_facing_visual() -> void:
	# Handled by VisualRoot (assets/characters/boxhead_visual.gd)
	pass


func _physics_process(delta: float) -> void:
	if is_dead:
		return

	super._physics_process(delta)
	if is_emerging:return

	if _nudge_timer > 0.0:
		_nudge_timer = maxf(0.0, _nudge_timer - delta)

	path_refresh_timer -= delta
	if path_refresh_timer <= 0.0 or not is_instance_valid(target_player) or (target_player is CreatureBase and (target_player as CreatureBase).is_dead):
		path_refresh_timer = target_refresh_interval
		_update_target_player()

	# AS2 State_BulletHit: knocked back & stunned; shoot_timer does NOT advance and attacks cannot fire
	if hit_stun_timer > 0.0 or knockback_velocity.length_squared() > 25.0:
		if hit_stun_timer > 0.0:
			hit_stun_timer = maxf(0.0, hit_stun_timer - delta)
		velocity = knockback_velocity
		move_and_slide()
		velocity = Vector2.ZERO
		return

	# AS2 State_Sleep (3 ticks = 0.12s) after knockback finishes before resuming pursuit/attacks
	if post_stun_wait_timer > 0.0:
		post_stun_wait_timer = maxf(0.0, post_stun_wait_timer - delta)
		velocity = Vector2.ZERO
		return

	# AS2 State_Attack windup: stand still and play attack animation until frame 3 before spawning fireball
	if is_attacking:
		velocity = Vector2.ZERO
		windup_timer = maxf(0.0, windup_timer - delta)
		if windup_timer <= 0.0:
			_complete_attack_windup()
		return

	shoot_timer += delta

	var move_dir := Vector2.ZERO

	if target_player and is_instance_valid(target_player):
		var target_pos = target_player.global_position
		var dist_sq = global_position.distance_squared_to(target_pos)
		var to_target_dir := (target_pos - global_position).normalized()
		if to_target_dir == Vector2.ZERO:
			to_target_dir = facing_direction

		# AS2 State_Attack_Decision: range <= 5 cells, cooldown ready, clear line of sight, facing target
		if dist_sq <= attack_range * attack_range and shoot_timer >= attack_cooldown and _has_line_of_sight(target_pos):
			if facing_direction.dot(to_target_dir) >= 0.85:
				_start_attack_windup(to_target_dir, false, target_player)
				velocity = Vector2.ZERO
				return
			# Turn toward target before initiating attack windup (AS2 State_Turn)
			facing_direction = Vector2.from_angle(rotate_toward(facing_direction.angle(), to_target_dir.angle(), 12.0 * delta))
			velocity = Vector2.ZERO
			return

		if _nudge_timer > 0.0 and _nudge_dir != Vector2.ZERO:
			move_dir = _nudge_dir
		elif nav_agent and _is_nav_ready():
			nav_agent.target_position = target_pos
			if not nav_agent.is_navigation_finished():
				var next_pos = nav_agent.get_next_path_position()
				var diff = next_pos - global_position
				if diff.length_squared() > 4.0:
					move_dir = diff.normalized()
				elif dist_sq > 2500.0:
					move_dir = to_target_dir
			elif dist_sq > 2500.0:
				move_dir = to_target_dir
		elif dist_sq > 2500.0:
			move_dir = to_target_dir

		var aim_range := attack_range * 0.85
		var aim_dir = to_target_dir if (move_dir == Vector2.ZERO or dist_sq <= aim_range * aim_range) else move_dir
		if aim_dir != Vector2.ZERO:
			facing_direction = Vector2.from_angle(rotate_toward(facing_direction.angle(), aim_dir.angle(), 12.0 * delta))

		velocity = move_dir * speed * limb_mobility_mult() * terrain_mobility_mult() * get_status_speed_mult()
	else:
		roam_without_target(delta)
		return

	var pre_pos := global_position
	move_and_slide()

	# AS2 State_GotoPlayer: if blocked by an object (barrel/fake wall), wind up an object-breaker fireball
	var started_object_clear := false
	if shoot_timer >= attack_cooldown:
		for i in range(get_slide_collision_count()):
			var col := get_slide_collision(i)
			var collider := col.get_collider()
			if collider is Node2D and collider.is_in_group("barricades") and not bool(collider.get("is_destroyed")):
				var contact:Vector2=collider.barricade_contact_point(global_position)
				var wall_dir:Vector2=(contact-global_position).normalized()
				if not wall_dir.is_zero_approx():
					_start_attack_windup(wall_dir,false,collider)
					velocity=Vector2.ZERO
					started_object_clear=true
					break
			if collider and collider is Node and ((collider as Node).is_in_group("fake_walls") or (collider as Node).is_in_group("barrels")):
				var obj_dir := ((collider as Node2D).global_position - global_position).normalized()
				if obj_dir != Vector2.ZERO:
					_start_attack_windup(obj_dir, true, collider as Node2D)
					velocity = Vector2.ZERO
					started_object_clear = true
					break

	if not started_object_clear and move_dir != Vector2.ZERO:
		var min_move := speed * delta * 0.2
		if global_position.distance_squared_to(pre_pos) < min_move * min_move:
			stuck_timer += delta
			if stuck_timer >= 0.4:
				stuck_timer = 0.0
				if nav_agent and target_player and is_instance_valid(target_player):
					nav_agent.target_position = target_player.global_position
				var perp := Vector2(-move_dir.y, move_dir.x)
				if randi() % 2 == 0:
					perp = -perp
				_nudge_dir = (move_dir * 0.35 + perp * 0.9).normalized()
				_nudge_timer = 0.35
		else:
			stuck_timer = 0.0


func _is_nav_ready() -> bool:
	if not nav_agent or not is_inside_tree():
		return false
	var nav_map := nav_agent.get_navigation_map()
	if not nav_map.is_valid():
		return false
	return NavigationServer2D.map_get_iteration_id(nav_map) > 0


func _has_line_of_sight(target_pos: Vector2) -> bool:
	if not is_inside_tree() or not get_world_2d() or not get_world_2d().direct_space_state:
		return true
	var space_state := get_world_2d().direct_space_state
	if _los_query == null:
		_los_query = PhysicsRayQueryParameters2D.create(global_position, target_pos)
		_los_query.collision_mask = 1 # Static walls / objects
		_los_query.exclude = [get_rid()]
	else:
		_los_query.from = global_position
		_los_query.to = target_pos
	var hit := space_state.intersect_ray(_los_query)
	return hit.is_empty()


func _update_facing(dir: Vector2) -> void:
	if dir.length_squared() > 0.001:
		facing_direction = dir.normalized()


func _start_attack_windup(dir: Vector2, is_object: bool, target_node: Node2D = null) -> void:
	if dir.length_squared() > 0.001:
		facing_direction = dir.normalized()
	is_attacking = true
	windup_timer = attack_windup_duration
	_pending_attack_dir = facing_direction
	_pending_attack_is_object = is_object
	_pending_attack_target = target_node
	if visual_root and "_attack_anim_timer" in visual_root:
		visual_root.set("_attack_anim_timer", attack_windup_duration + 0.15)
	play_action_sound("Creature.Devil.Cast.wav",500,.63)
	attack_windup_started.emit(facing_direction)


func _cancel_attack_windup() -> void:
	if is_attacking:
		is_attacking = false
		windup_timer = 0.0
		_pending_attack_dir = Vector2.ZERO
		_pending_attack_is_object = false
		_pending_attack_target = null
		if visual_root and "_attack_anim_timer" in visual_root:
			visual_root.set("_attack_anim_timer", 0.0)
		attack_interrupted.emit()


func _complete_attack_windup() -> void:
	var is_obj := _pending_attack_is_object
	var fire_dir := _pending_attack_dir if _pending_attack_dir != Vector2.ZERO else facing_direction
	var tgt := _pending_attack_target
	is_attacking = false
	windup_timer = 0.0
	_pending_attack_dir = Vector2.ZERO
	_pending_attack_is_object = false
	_pending_attack_target = null
	shoot_timer = 0.0

	if is_obj:
		_shoot_fireball_in_dir(fire_dir, attack_damage, true)
	elif is_instance_valid(tgt) and not (tgt is CreatureBase and (tgt as CreatureBase).is_dead):
		_shoot_fireball_in_dir(fire_dir, attack_damage, false)
		attacked_target.emit(tgt, attack_damage)


func _shoot_fireball() -> void:
	if not target_player or not is_instance_valid(target_player):
		return
	var dir = (target_player.global_position - global_position).normalized()
	if dir == Vector2.ZERO:
		dir = facing_direction
	_shoot_fireball_in_dir(dir, attack_damage, false)
	attacked_target.emit(target_player, attack_damage)


func _shoot_fireball_in_dir(dir: Vector2, fb_damage: float, is_object_breaker: bool = false) -> void:
	facing_direction = dir.normalized()

	var fireball = FIREBALL_SCENE.instantiate()
	if fireball:
		fireball.global_position = global_position + facing_direction * 20.0
		fireball.direction = facing_direction
		fireball.source_owner = self
		fireball.damage = fb_damage
		if "object_breaker" in fireball:
			fireball.object_breaker = is_object_breaker

		var tree = get_tree() if is_inside_tree() else null
		if not is_instance_valid(_proj_container) and tree and tree.current_scene:
			_proj_container = tree.current_scene.get_node_or_null("Projectiles")

		if is_instance_valid(_proj_container):
			_proj_container.add_child(fireball)
		elif get_parent():
			get_parent().add_child(fireball)
		elif tree and tree.root:
			tree.root.add_child(fireball)

		fireball_shot.emit(fireball)
	elif not is_object_breaker and target_player and is_instance_valid(target_player) and target_player.has_method("take_damage"):
		target_player.take_damage(fb_damage, self, facing_direction * 150.0)


func _update_target_player() -> void:
	if not is_inside_tree():
		return
	var tree = get_tree()
	if not tree:
		return
	var players = CreatureBase.get_cached_living_players(tree)
	var closest_dist_sq = INF
	target_player = null
	current_target = null
	for p in players:
		if p is CharacterBody2D:
			var d_sq = global_position.distance_squared_to((p as Node2D).global_position)
			if d_sq < closest_dist_sq:
				closest_dist_sq = d_sq
				target_player = p
				current_target = p


func take_damage(amount: float, attacker: Node = null, knockback_force: Vector2 = Vector2.ZERO, _source_type: String = "") -> void:
	# AS2 mMass = 5 reduces knockback velocity
	var scaled_kb := knockback_force / maxf(mass, 1.0)
	super.take_damage(amount, attacker, scaled_kb)
	if not is_dead:
		var was_attacking := is_attacking
		_cancel_attack_windup()
		hit_stun_timer = maxf(hit_stun_timer, hit_stun_duration)
		post_stun_wait_timer = post_stun_wait_duration
		if was_attacking:
			shoot_timer = minf(shoot_timer, maxf(0.0, attack_cooldown - 0.25))
		# AS2 CThing_Creature_Devil.as:95 -> Creature_Zombie_Hit_(1..4)_wav = Creature.Zombie.Ambience.1..4.wav (base vol 0.4)
		_play_hit_sound()


func die() -> void:
	if is_dead:
		return
	_cancel_attack_windup()
	var sm := _get_sound_manager()
	if sm:
		# AS2 CThing_Creature_Devil.as:96 + CThing_Creature.as:353,366
		_play_hit_sound()
		if "SOUND_CREATURE_HIT_FLOOR" in sm:
			sm.play_sound(sm.SOUND_CREATURE_HIT_FLOOR, 1.0)
	super.die()


func _get_sound_manager() -> Node:
	if not is_instance_valid(_sound_manager) and is_inside_tree():
		_sound_manager = get_node_or_null("/root/SoundManager")
		if _sound_manager and _hit_sounds.is_empty():
			_hit_sounds = [
				_sound_manager.SOUND_ZOMBIE_AMBIENCE_1,
				_sound_manager.SOUND_ZOMBIE_AMBIENCE_2,
				_sound_manager.SOUND_ZOMBIE_AMBIENCE_3,
				_sound_manager.SOUND_ZOMBIE_AMBIENCE_4
			]
	return _sound_manager


func _play_hit_sound() -> void:
	var sm := _get_sound_manager()
	if not sm or _hit_sounds.is_empty():
		return
	sm.play_sound(_hit_sounds[randi() % _hit_sounds.size()], 1.0)


func _play_death_animation() -> void:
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
