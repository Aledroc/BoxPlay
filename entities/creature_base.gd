class_name CreatureBase
extends CharacterBody2D
const QA_PERF_2=preload("res://tests/crowd_profile_probe.gd")

signal health_changed(current_health: float, max_health: float)
signal damaged(amount: float, attacker: Node)
signal died(creature: CreatureBase)
signal armor_ricocheted(attacker: Node, penetration: int, effective_armor: int, ricochet_dir: Vector2)
signal armor_glanced(attacker: Node, raw_damage: float, final_damage: float, effective_armor: int)
signal status_applied(status_id: StringName, duration: float)
signal status_expired(status_id: StringName)
signal blister_exploded(attacker: Node, position: Vector2)
signal emerged_from_cover(creature: CreatureBase, source: String)
signal elite_applied(creature: CreatureBase)
signal elite_sample_dropped(creature: CreatureBase, drop_pos: Vector2, trophy_type: String)
signal limb_lost(creature: CreatureBase, limb_id: String, hit_pos: Vector2)

const ELITE_MIN_LEVEL: int = 6
const ELITE_SPAWN_CHANCE: float = 0.10
const ELITE_HP_MULT: float = 1.5
const ELITE_ARMOR_BONUS: int = 1
const ELITE_GLOW_COLOR: Color = Color(0.76, 0.28, 1.0, 0.75)
const ELITE_MODULATE_TINT: Color = Color(1.08, 0.84, 1.20, 1.0)
const MAX_CORPSES: int = 28
const BLOOD_SPLAT_SCENE: PackedScene = preload("res://effects/blood_splat.tscn")
const BLOOD_POOL_SCENE: PackedScene = preload("res://effects/blood_pool.tscn")
const HIT_FEEDBACK_BATCH=preload("res://effects/hit_feedback_batch.gd")

const ACTIVE_CORPSES_GROUP: String = "active_corpses"
static var _nm_cache_frame: int = -1
static var _cached_is_client: bool = false
static var _burn_grid_frame: int = -1
static var _burn_grid_enemy_count: int = -1
static var _burn_grid: Dictionary = {}
static var _splat_budget_frame: int = -1
static var _splat_budget_count: int = 0
static var _splat_severe_count: int = 0
static var _pool_budget_frame: int = -1
static var _pool_budget_count: int = 0
var _last_blood_splat_ms: int = -1000
var _last_wound_stream_ms:int=-1000

static func _is_network_client(ctx: Node) -> bool:
	var frame := Engine.get_process_frames()
	if frame != _nm_cache_frame:
		_nm_cache_frame = frame
		var nm := ctx.get_node_or_null("/root/NetworkManager") if ctx.is_inside_tree() else null
		_cached_is_client = nm != null and nm.is_client()
	return _cached_is_client

static func _get_burn_grid(tree: SceneTree) -> Dictionary:
	var frame := Engine.get_physics_frames()
	var count := tree.get_node_count_in_group("enemies")
	if frame != _burn_grid_frame or count != _burn_grid_enemy_count:
		_burn_grid_frame = frame
		_burn_grid_enemy_count = count
		var enemies := tree.get_nodes_in_group("enemies")
		_burn_grid.clear()
		for e in enemies:
			if e is CreatureBase and not e.is_dead and not e.is_burning():
				var cell := Vector2i((e.global_position / 48.0).floor())
				var bucket: Array = _burn_grid.get(cell, [])
				bucket.append(e)
				_burn_grid[cell] = bucket
	return _burn_grid

static var _cached_living_players_frame: int = -1
static var _cached_living_players_scene_id: int = 0
static var _cached_living_players_group_count: int = -1
static var _cached_living_players: Array = []

static func get_cached_living_players(tree: SceneTree) -> Array:
	if tree == null:
		return []
	var phys_frame := Engine.get_physics_frames()
	var scene_id := tree.current_scene.get_instance_id() if is_instance_valid(tree.current_scene) else 0
	var count := tree.get_node_count_in_group("players")
	if phys_frame != _cached_living_players_frame or scene_id != _cached_living_players_scene_id or count != _cached_living_players_group_count:
		_cached_living_players_frame = phys_frame
		_cached_living_players_scene_id = scene_id
		_cached_living_players_group_count = count
		var players_group := tree.get_nodes_in_group("players")
		_cached_living_players.clear()
		for p in players_group:
			if is_instance_valid(p) and p is Node2D and not bool(p.get("is_dead")):
				_cached_living_players.append(p)
	return _cached_living_players

static func _prune_and_register_corpse(corpse: CreatureBase) -> void:
	if not is_instance_valid(corpse) or bool(corpse.get_meta("network_visual_puppet", false)):
		return
	corpse.add_to_group(ACTIVE_CORPSES_GROUP)
	if not corpse.is_inside_tree():
		return
	var corpses := corpse.get_tree().get_nodes_in_group(ACTIVE_CORPSES_GROUP)
	var live_count := 0
	for c in corpses:
		if is_instance_valid(c) and not c.is_queued_for_deletion() and not bool(c.get_meta("network_visual_puppet", false)):
			live_count += 1
	var to_evict := live_count - MAX_CORPSES
	for c in corpses:
		if to_evict <= 0:
			break
		if c != corpse and is_instance_valid(c) and not c.is_queued_for_deletion() and not bool(c.get_meta("network_visual_puppet", false)):
			c.queue_free()
			to_evict -= 1

@export var monster_id: String = ""
@export var max_health: float = 100.0
@export var speed: float = 120.0
@export var acceleration: float = 1200.0
@export var friction: float = 1000.0
@export_range(0, 4) var armor_class: int = 0
@export var head_armor_class: int = -1
@export var back_armor_class: int = -1
@export var has_weak_back: bool = false
@export var has_glowing_blisters: bool = false
@export var emerge_duration: float = 1.22

var health: float = 100.0
var is_dead: bool = false
var is_emerging: bool = false
var emerge_timer: float = 0.0
var emerge_source: String = ""
var emerge_total:float=0.
var _emerge_shape_was_disabled:=false
var _emerge_shape_saved:=false
var is_elite: bool = false
var elite_sample_type: String = "dogtag"
var hazard_speed_mult: float = 1.0
const LIMB_BITS := {"head":1,"arm_left":2,"arm_right":4,"leg_left":8,"leg_right":16}
var trauma_state:Dictionary={}
var burn_exposure:=0.0

func sync_trauma(state:Dictionary,animate:bool,dir:Vector2)->void:
	if monster_id=="queen":
		trauma_state=state
		return
	if not supports_limb_damage():return
	var rig=visual_root.get("_body_rig")
	if rig and rig.has_method("apply_trauma"):
		trauma_state=state
		rig.apply_trauma(state,animate,dir)

var limb_mask:int=0
var limb_health:Dictionary={}
var _limb_rng:=RandomNumberGenerator.new()
func configure_limb_seed(seed_value:int)->void:
	_limb_rng.seed=seed_value

var last_limb_hit_direction:=Vector2.ZERO
var last_limb_hit_position:=Vector2.ZERO
var _localized_blood:bool=false
var stun_timer: float = 0.0
var active_statuses: Dictionary = {}
var facing_direction: Vector2 = Vector2.RIGHT:
	set(val):
		if val.length_squared() > 0.001:
			facing_direction = val.normalized()
			_update_facing_visual()

# Knockback handling
var knockback_velocity: Vector2 = Vector2.ZERO
var knockback_decay: float = 800.0

@onready var collision_shape: CollisionShape2D = get_node_or_null("CollisionShape2D")
@onready var visual_root: Node2D = get_node_or_null("VisualRoot")
@onready var animation_hook: Node2D = get_node_or_null("VisualRoot/AnimationHook")


func _ready() -> void:
	# Top-down 2.5D movement: treat all surfaces as walls so move_and_slide never snags on floor/ceiling classification
	motion_mode = CharacterBody2D.MOTION_MODE_FLOATING
	health = max_health
	configure_limb_seed(hash(monster_id+":"+str(name)))
	health_changed.emit(health, max_health)
	_update_facing_visual()
	# The baked navigation mesh treats the river as passable. Match its
	# physical movement for living foot creatures, never game vehicles.
	if is_in_group("enemies") and monster_id not in ["sov_tank","sov_air"]:
		for blocker in get_tree().get_nodes_in_group("wade_water_blocker"):
			if blocker is PhysicsBody2D:add_collision_exception_with(blocker)


static var _navigation_iteration_frame:=-1
static var _navigation_iterations:Dictionary={}
# NavigationServer getters are shared per map and physics frame, not
# repeatedly fetched by every living actor.
static func cached_navigation_iteration(map:RID)->int:
	if not map.is_valid():return 0
	var frame:=Engine.get_physics_frames()
	if frame!=_navigation_iteration_frame:
		_navigation_iteration_frame=frame;_navigation_iterations.clear()
	if not _navigation_iterations.has(map):_navigation_iterations[map]=NavigationServer2D.map_get_iteration_id(map)
	return int(_navigation_iterations[map])

func _physics_process(delta: float) -> void:
	var _qa_t:=QA_PERF_2.begin()
	_qa_original_creature_physics(delta)
	QA_PERF_2.end("creature_physics",_qa_t)

func _qa_original_creature_physics(delta: float) -> void:
	if is_dead:
		return
	delta = clampf(delta, 0.0, 0.1)

	if stun_timer > 0.0:
		stun_timer = maxf(0.0, stun_timer - delta)

	if is_emerging:
		emerge_timer=maxf(0.,emerge_timer-delta)
		if emerge_timer<=0.:_finish_emerge()
		else:
			velocity=Vector2.ZERO;knockback_velocity=Vector2.ZERO
			return

	_update_statuses(delta)

	# Handle knockback decay
	if knockback_velocity.length_squared() > 1.0:
		knockback_velocity = knockback_velocity.move_toward(Vector2.ZERO, knockback_decay * delta)
	else:
		knockback_velocity = Vector2.ZERO


# Infected do not freeze just because the last operative is waiting for
# reinforcement. A short, irregular local walk keeps the scene alive without
# selecting a corpse as a combat target or spawning extra enemies.
var _idle_roam_time:=0.0
var _idle_roam_dir:=Vector2.ZERO

func roam_without_target(delta:float)->void:
	_idle_roam_time-=delta
	if _idle_roam_time<=0. or _idle_roam_dir.is_zero_approx():
		_idle_roam_time=randf_range(1.3,3.8)
		_idle_roam_dir=Vector2.from_angle(facing_direction.angle()+randf_range(-PI*.8,PI*.8))
	facing_direction=Vector2.from_angle(rotate_toward(facing_direction.angle(),_idle_roam_dir.angle(),7.*delta))
	velocity=facing_direction*speed*.55*limb_mobility_mult()*terrain_mobility_mult()*get_status_speed_mult()
	move_and_slide()
	if get_slide_collision_count()>0:_idle_roam_time=0.

func should_skip_distant_ai(max_dist: float = 950.0) -> bool:
	if (Engine.get_physics_frames() + get_instance_id()) % 4 == 0:
		return false
	if not is_inside_tree():
		return false
	var max_dist_sq := max_dist * max_dist
	for p in get_cached_living_players(get_tree()):
		if is_instance_valid(p) and p is Node2D and not bool(p.get("is_dead")):
			if global_position.distance_squared_to(p.global_position) <= max_dist_sq:
				return false
	return true


# Every LAN peer hears the world around its own operative (or the living
# actor actually being spectated), not around the nearest teammate.
static func _action_sound_listener(context:Node,source:Vector2,max_distance:float)->Node2D:
	if not is_instance_valid(context) or not context.is_inside_tree():return null
	var nm:=context.get_node_or_null("/root/NetworkManager")
	if nm and nm.is_network_active():
		var slot:int=nm.get_local_player_index()
		for actor in get_cached_living_players(context.get_tree()):
			if actor is PlayerEntity and actor.player_index==slot and not actor.is_dead:return actor
		var scene:=context.get_tree().current_scene
		if is_instance_valid(scene) and "spectator_target" in scene:
			var spectator:=scene.get("spectator_target") as PlayerEntity
			if is_instance_valid(spectator) and not spectator.is_dead:return spectator
		return null
	var listener:Node2D=null
	var best:=max_distance*max_distance
	for actor in get_cached_living_players(context.get_tree()):
		if not actor is Node2D or bool(actor.get("is_dead")):continue
		var d:=source.distance_squared_to(actor.global_position)
		if d<best:listener=actor;best=d
	return listener

static func play_confirmed_limb_sound(context:Node,pos:Vector2)->void:
	if not is_instance_valid(context) or not pos.is_finite():return
	var listener:=_action_sound_listener(context,pos,550.)
	var sm:=context.get_node_or_null("/root/SoundManager")
	if listener and sm:sm.play_sound_positional("Creature.Limb.Lost.wav",listener.global_position,pos,550.,.74)

# Only existing recorded attack cues are allowed in the confirmed event.
# Range/gain are the game's existing presentation values, not remote input.
const NETWORK_ACTION_SOUNDS:Dictionary={
	"Creature.Zombie.Attack.wav":Vector2(420.,.56),
	"Creature.Devil.Cast.wav":Vector2(500.,.63),
	"Creature.Screamer.Cast.wav":Vector2(700.,.82),
	"Creature.Spitter.Cast.wav":Vector2(520.,.73),
	"Creature.Acid.Cast.wav":Vector2(760.,.85),
}
static func play_confirmed_creature_action(context:Node,cue:String,pos:Vector2)->void:
	var settings:Vector2=NETWORK_ACTION_SOUNDS[cue] if NETWORK_ACTION_SOUNDS.has(cue) else InfectedVox.action_settings(cue)
	if not is_instance_valid(context) or settings==Vector2.ZERO or not pos.is_finite():return
	var listener:=_action_sound_listener(context,pos,settings.x)
	var sm:=context.get_node_or_null("/root/SoundManager")
	if listener and sm:sm.play_infected_positional(cue,listener.global_position,pos,settings.x,settings.y)

func play_action_sound(cue:String,max_distance:float=500.0,gain:float=.80)->void:
	if not is_inside_tree() or not has_node("/root/SoundManager"):return
	var listener:=_action_sound_listener(self,global_position,max_distance)
	var is_infected_action:=NETWORK_ACTION_SOUNDS.has(cue) or InfectedVox.is_attack(cue)
	if listener:
		var sm:=get_node("/root/SoundManager")
		if is_infected_action:sm.play_infected_positional(cue,listener.global_position,global_position,max_distance,gain)
		else:sm.play_sound_positional(cue,listener.global_position,global_position,max_distance,gain)
	# A creature's gameplay action is authoritative, but its listener is
	# individual. Send the actual position even when the host cannot hear.
	# Death/floor audio already has its own confirmed visual path.
	var nm:=get_node_or_null("/root/NetworkManager")
	if nm and nm.is_host() and is_infected_action:
		nm.send_world_event("creature_action_sound",{"cue":cue,"pos":global_position})

# Short local injury cues, per-actor cooldown and a fixed shared cap.
var _last_infected_reaction_msec: int = -100000
func play_infected_reaction(death:bool=false,source:Vector2=Vector2.INF)->void:
	if not is_inside_tree() or not is_in_group("enemies") or is_ground_emerging():return
	var now:=Time.get_ticks_msec()
	if now-_last_infected_reaction_msec<460:return
	_last_infected_reaction_msec=now
	var at:=source if source.is_finite() else global_position
	var listener:=_action_sound_listener(self,at,360.)
	if not is_instance_valid(listener):return
	var sm:=get_node_or_null("/root/SoundManager")
	if not sm:return
	sm.play_infected_positional(InfectedVox.hurt(self),listener.global_position,at,360.,.32 if death else .23,true)

func take_damage(amount: float, attacker: Node = null, knockback_force: Vector2 = Vector2.ZERO, _source_type: String = "") -> void:
	if is_dead or is_ground_emerging() or not is_finite(amount):
		return

	if not _game_light_damage_resolving:amount*=FlareLightEffect.allied_hit_multiplier(self,attacker)
	health = maxf(0.0, health - amount)
	health_changed.emit(health, max_health)
	damaged.emit(amount, attacker)

	if knockback_force != Vector2.ZERO and knockback_force.is_finite():
		apply_knockback(knockback_force)

	_play_hit_effect()
	if not _localized_blood:
		_spawn_blood_splat(knockback_force)

	if health <= 0.0:
		die()


func get_effective_armor(hit_zone: StringName, hit_direction: Vector2 = Vector2.ZERO) -> int:
	var zone: StringName = hit_zone
	if zone == &"":
		if (has_weak_back or back_armor_class >= 0) and DamageSystem.is_back_hit(facing_direction, hit_direction):
			zone = DamageSystem.ZONE_BACK
		else:
			zone = DamageSystem.ZONE_BODY

	match zone:
		DamageSystem.ZONE_HEAD:
			return head_armor_class if head_armor_class >= 0 else armor_class
		DamageSystem.ZONE_BACK:
			if back_armor_class >= 0:
				return back_armor_class
			if has_weak_back:
				return maxi(0, armor_class - 2)
			return armor_class
		DamageSystem.ZONE_BLISTER:
			return DamageSystem.ARMOR_NONE if has_glowing_blisters else armor_class
		_:
			return armor_class


# The typed game hit has already accounted for armor when it reaches HP.
var _resolved_game_armor_hit:=false
var _game_light_damage_resolving:=false
func take_damage_info(info: Dictionary) -> Dictionary:
	if is_dead or is_ground_emerging():
		return {
			"outcome": DamageSystem.OUTCOME_STOP,
			"final_damage": 0.0,
			"ricochet": false,
			"pierced": false,
			"blister_triggered": false,
		}

	var raw_damage: float = float(info.get("amount", 0.0))
	var penetration: int = int(info.get("penetration", DamageSystem.ARMOR_NONE))
	var damage_type: StringName = StringName(info.get("damage_type", DamageSystem.TYPE_BALLISTIC))
	var attacker: Node = info.get("attacker", null) as Node
	raw_damage*=FlareLightEffect.allied_hit_multiplier(self,attacker)
	var hit_zone: StringName = StringName(info.get("hit_zone", &""))
	var hit_direction: Vector2 = info.get("hit_direction", Vector2.ZERO)
	var knockback_force: Vector2 = info.get("knockback_force", Vector2.ZERO)
	var pierce: bool = bool(info.get("pierce", false))
	var status: StringName = StringName(info.get("status", &""))
	var status_duration: float = float(info.get("status_duration", -1.0))

	if hit_zone == &"":
		if (has_weak_back or back_armor_class >= 0) and DamageSystem.is_back_hit(facing_direction, hit_direction):
			hit_zone = DamageSystem.ZONE_BACK
		else:
			hit_zone = DamageSystem.ZONE_BODY

	var effective_armor: int = get_effective_armor(hit_zone, hit_direction)
	# The game's bomber is resistant, not a fully immune opponent. Preserve
	# its configured armor and the special tank/queen rules; an otherwise
	# rejected ordinary virtual hit on the bomber is a reduced glancing hit.
	if monster_id=="bomber" and damage_type==DamageSystem.TYPE_BALLISTIC:
		effective_armor=mini(effective_armor,clampi(penetration,0,DamageSystem.ARMOR_FORTIFIED)+1)
	var result: Dictionary = DamageSystem.resolve_hit(
		raw_damage,
		penetration,
		effective_armor,
		damage_type,
		hit_zone,
		pierce,
		hit_direction,
		facing_direction
	)

	if bool(result.get("ricochet", false)):
		armor_ricocheted.emit(attacker, penetration, effective_armor, result.get("ricochet_dir", Vector2.ZERO))
		return result

	var final_damage: float = float(result.get("final_damage", 0.0))
	if StringName(result.get("outcome", &"")) == DamageSystem.OUTCOME_GLANCING:
		armor_glanced.emit(attacker, raw_damage, final_damage, effective_armor)

	if final_damage > 0.0:
		var previous:=_resolved_game_armor_hit
		_resolved_game_armor_hit=true
		var previous_light:=_game_light_damage_resolving
		_game_light_damage_resolving=true
		var limb := str(info.get("limb_id",""))
		if not limb.is_empty() and supports_limb_damage() and damage_type==DamageSystem.TYPE_BALLISTIC:
			result["final_damage"]=take_localized_damage(final_damage,attacker,knockback_force,limb,info.get("hit_position",global_position),hit_direction,String(damage_type),StringName(result.get("outcome",&""))!=DamageSystem.OUTCOME_GLANCING,str(info.get("part_id","")),int(info.get("limb_impact_tier",-1)))
		else:
			take_damage(final_damage, attacker, knockback_force, String(damage_type))
		_game_light_damage_resolving=previous_light

	if hit_zone == DamageSystem.ZONE_BLISTER and has_glowing_blisters:
		result["blister_triggered"] = true
		blister_exploded.emit(attacker, global_position)

	if status != &"" and not is_dead:
		apply_status(status, status_duration, attacker)

	return result


func supports_limb_damage()->bool:
	if is_in_group("players") or monster_id=="queen" or not visual_root:
		return false
	var rig=visual_root.get("_body_rig")
	return rig!=null and rig.is_configured() and not rig._zones.is_empty()
func has_lost_limb(limb:String)->bool:
	return (limb_mask & int(LIMB_BITS.get(limb,0)))!=0
func is_crawling()->bool:
	return has_lost_limb("leg_left") or has_lost_limb("leg_right")
func terrain_mobility_mult()->float:
	return float(get_meta("terrain_move_mult",1.0))
func limb_mobility_mult()->float:
	var legs:=int(has_lost_limb("leg_left"))+int(has_lost_limb("leg_right"))
	if legs==0:
		return 1.0
	var arms:=int(has_lost_limb("arm_left"))+int(has_lost_limb("arm_right"))
	# Both arms support ordinary crawl. One arm still pulls the creature
	# along, while torso-only crawling is a very limited slow drag.
	return (.36 if legs==1 else .23)*(1.0 if arms==0 else .62 if arms==1 else .12)
func limb_melee_mult()->float:
	var arms:=int(has_lost_limb("arm_left"))+int(has_lost_limb("arm_right"))
	return 1.0 if arms==0 else .62 if arms==1 else .30

func take_localized_damage(amount:float,attacker:Node,knockback:Vector2,limb:String,hit_position:Vector2,hit_direction:Vector2,source_type:String="bullet",penetrated:bool=true,hit_part:String="",impact_tier:int=-1)->float:
	if is_dead or amount<=0:
		return 0.0
	if not supports_limb_damage():
		take_damage(amount,attacker,knockback,source_type)
		return amount
	var rig=visual_root.get("_body_rig")
	var resolved:=limb if LIMB_BITS.has(limb) else "torso"
	var hit_amount:=amount
	var deep:=false
	var severed:=false
	if resolved=="head":
		# The head is a weak spot, not an unconditional execution. Ballistic
		# callers provide their regular weak-spot/armor-adjusted amount.
		severed=penetrated and hit_amount>=health and not has_lost_limb("head")
	elif resolved!="torso" and penetrated and not has_lost_limb(resolved):
		# Limb integrity and actor HP are intentionally not the same pool.
		# Focused shots can disable locomotion before killing the creature;
		# continued hits still reduce HP and eventually kill it.
		# Scripted effects/tests without a weapon tier retain their explicit
		# deterministic damage threshold. All actual game projectile paths
		# supply a class, and use the enemy's individual local integrity.
		var threshold:=maxf(14.0,max_health*(.25 if resolved.begins_with("arm_") else .30)) if impact_tier<0 else LimbImpactBalance.threshold(monster_id,resolved,max_health)
		var remaining:=float(limb_health.get(resolved,threshold))-amount
		deep=remaining<threshold*.45
		limb_health[resolved]=maxf(-threshold*.61,remaining)
		if impact_tier<0:
			severed=remaining<=0.
		else:
			var progress:=1.-remaining/threshold
			var chance:=LimbImpactBalance.chance(monster_id,resolved,impact_tier,progress)
			severed=chance>=1.0 or _limb_rng.randf()<chance
		hit_amount=amount*.65
	if penetrated and rig.has_method("record_hit"):
		var part:=hit_part if not hit_part.is_empty() else resolved
		if part.begins_with("arm_"):part="forearm_"+part.trim_prefix("arm_")
		if part.begins_with("leg_"):part="thigh_"+part.trim_prefix("leg_")
		var state:=trauma_state.duplicate()
		if resolved=="head" and severed and state.has("head"):state["burst"]=1
		rig.record_hit(state,part,hit_position,deep,amount/maxf(1.,max_health))
		var art:Sprite2D=rig.get_part(part)
		if not severed and art and art.texture and art.is_visible_in_tree() and is_inside_tree() and Time.get_ticks_msec()-_last_wound_stream_ms>=155 and get_tree().get_node_count_in_group("blood_streams") < 12:
			_last_wound_stream_ms=Time.get_ticks_msec()
			var stream:=preload("res://effects/blood_stream.gd").new()
			var rect:=art.get_rect()
			var pos:=art.to_local(hit_position).clamp(rect.position,rect.end)
			stream.anchor=art
			stream.actor=self
			stream.local_cut=pos.lerp(rect.get_center(),.22)
			stream.direction=hit_direction.normalized()
			var open:=int(state.get(part,0))>>16>=2
			stream.duration=.61 if open else .26
			stream.speed=68. if open else 47.
			stream.volume=4.8 if open else 1.65
			stream.thickness=2.2 if open else 1.4
			get_parent().add_child(stream)
		last_limb_hit_direction=hit_direction
		sync_trauma(state,true,hit_direction)
	if severed:
		if resolved.begins_with("leg_") and not is_crawling():
			stun_timer=maxf(stun_timer,.46)
			if has_method("cancel_melee_draw"):call("cancel_melee_draw")
		limb_mask|=int(LIMB_BITS.get(resolved,0))
		last_limb_hit_direction=hit_direction
		last_limb_hit_position=hit_position
		rig.detach_limb(resolved,hit_direction)
		limb_lost.emit(self,resolved,hit_position)
		play_confirmed_limb_sound(self,global_position)
		# One reliable confirmed sound, even if the actor dies before its next
		# replica snapshot. Mask replication still owns the visual parts only.
		var nm:=get_node_or_null("/root/NetworkManager") if is_inside_tree() else null
		if nm and nm.is_host():nm.send_world_event("creature_limb_sound",{"pos":global_position})
	elif not rig.has_method("record_hit"):
		rig.add_impact_mark(hit_part if not hit_part.is_empty() else resolved,hit_position)
	rig.set_crawling(is_crawling())
	_localized_blood=true
	take_damage(hit_amount,attacker,knockback,source_type)
	_localized_blood=false
	_spawn_localized_blood(hit_position,hit_direction,hit_amount,severed)
	return hit_amount

func apply_limb_mask(value:int, replicate_effects:bool=false, hit_direction:Vector2=Vector2.ZERO, hit_position:Vector2=Vector2.ZERO)->void:
	var new_bits:=(value&31)&~limb_mask
	limb_mask=value&31
	if not supports_limb_damage():
		return
	var rig=visual_root.get("_body_rig")
	for limb in LIMB_BITS:
		if replicate_effects and (new_bits&int(LIMB_BITS[limb]))!=0:
			rig.detach_limb(limb,hit_direction)
			_spawn_localized_blood(hit_position if hit_position!=Vector2.ZERO else global_position,hit_direction,25.0,true)
		rig.set_part_visible(limb,not has_lost_limb(limb))
	rig.set_crawling(is_crawling())

func blood_ground()->Vector2:
	if is_instance_valid(visual_root):
		var anchor:=visual_root.get_node_or_null("GroundContactAnchor") as Node2D
		if anchor:return anchor.global_position
	return global_position

func _spawn_localized_blood(pos:Vector2,dir:Vector2,amount:float,severed:bool)->void:
	if not is_inside_tree() or not get_parent():
		return
	if not _admit_visual_splat(severed):return
	var splat:=BLOOD_SPLAT_SCENE.instantiate() as Node2D
	splat.set("origin_offset",Vector2.ZERO)
	splat.victim=self
	splat.floor_point=blood_ground()
	splat.set("particle_count",clampi(roundi(amount*.20)+(24 if severed else 12),14,44))
	splat.set("max_speed",260.0 if severed else 185.0)
	splat.set("lifetime",.62 if severed else .43)
	splat.set("intense_splat",severed)
	splat.init_splat(dir,Color(.61,.07,.08,.97))
	splat.global_position=pos
	get_parent().add_child(splat)
	splat.global_position=pos

func is_ground_emerging()->bool:
	return is_emerging and emerge_source in ["ground","water","nest"]

func ground_emerge_progress()->float:
	return clampf(1.-emerge_timer/maxf(.001,emerge_total),0.,1.) if is_ground_emerging() else 1.

func start_emerge(source:String="ground",duration:float=-1.)->void:
	if is_dead or is_emerging:return
	emerge_source=source
	emerge_total=maxf(0.,duration if duration>0. else emerge_duration)
	emerge_timer=emerge_total
	is_emerging=emerge_timer>0.
	if not is_emerging:return
	velocity=Vector2.ZERO;knockback_velocity=Vector2.ZERO
	if is_ground_emerging():
		# A buried actor cannot block movement or receive damage through a
		# hidden limb hit zone. Its native proportions never change.
		if collision_shape:
			_emerge_shape_was_disabled=collision_shape.disabled;_emerge_shape_saved=true
			collision_shape.set_deferred("disabled",true)
		if visual_root and visual_root.has_method("begin_ground_emergence"):
			visual_root.begin_ground_emergence()
	else:
		if visual_root:
			visual_root.scale=Vector2(.85,.2);visual_root.modulate.a=.15
			var tween:=create_tween().set_parallel(true)
			tween.tween_property(visual_root,"scale",Vector2.ONE,emerge_timer)
			tween.tween_property(visual_root,"modulate:a",1.,emerge_timer)

func _finish_emerge()->void:
	var ground:=is_ground_emerging()
	is_emerging=false;emerge_timer=0.
	if ground:
		if _emerge_shape_saved and collision_shape and not is_dead:collision_shape.set_deferred("disabled",_emerge_shape_was_disabled)
		_emerge_shape_saved=false
		if visual_root and visual_root.has_method("end_ground_emergence"):visual_root.end_ground_emergence()
	elif visual_root:
		visual_root.scale=Vector2.ONE;visual_root.modulate.a=1.
	if not is_dead and not bool(get_meta("network_visual_puppet",false)):emerged_from_cover.emit(self,emerge_source)

# Only a confirmed presentation pose sets this state on a replica. A
# normal streamed-in enemy never plays a new birth sequence.
func apply_replica_ground_emerge(fraction:float,source:String="ground")->void:
	if not bool(get_meta("network_visual_puppet",false)) or is_dead:return
	if fraction<=0.:
		if is_ground_emerging():_finish_emerge()
		return
	if not is_ground_emerging():
		emerge_source=source;emerge_total=emerge_duration;is_emerging=true
		emerge_timer=clampf(fraction,0.,1.)*emerge_total
		if collision_shape:
			_emerge_shape_was_disabled=collision_shape.disabled;_emerge_shape_saved=true
			collision_shape.set_deferred("disabled",true)
		if visual_root and visual_root.has_method("begin_ground_emergence"):visual_root.begin_ground_emergence()
	emerge_timer=clampf(fraction,0.,1.)*emerge_total

func tick_replica_ground_emerge(delta:float)->void:
	if bool(get_meta("network_visual_puppet",false)) and is_ground_emerging():
		emerge_timer=maxf(0.,emerge_timer-delta)
		if emerge_timer<=0.:_finish_emerge()


func apply_knockback(force: Vector2) -> void:
	if not force.is_finite():
		return
	knockback_velocity += force


func apply_stun(duration: float) -> void:
	if is_dead:
		return
	stun_timer = maxf(stun_timer, maxf(0.0, duration))


func is_stunned() -> bool:
	return stun_timer > 0.0


func apply_status(status_id: StringName, duration: float = -1.0, attacker: Node = null, ignition_part:String="") -> void:
	if is_dead or is_ground_emerging() or status_id == &"":
		return
	var dur: float = duration if duration > 0.0 else DamageSystem.get_default_status_duration(status_id)
	if dur <= 0.0:
		return
	var prev: Dictionary = active_statuses.get(status_id, {})
	var prev_time: float = float(prev.get("time_left", 0.0))
	active_statuses[status_id] = {
		"time_left": maxf(prev_time, dur),
		"attacker": attacker,
	}
	if status_id == DamageSystem.STATUS_STUN:
		stun_timer = maxf(stun_timer, dur)
	if status_id==DamageSystem.STATUS_BURN and is_in_group("enemies") and prev.is_empty():
		_burn_trail_timer=float(absi(get_instance_id())%7)/60.0
		preload("res://effects/actor_burn.gd").attach(self,0.,ignition_part)
	status_applied.emit(status_id, dur)


func has_status(status_id: StringName) -> bool:
	return active_statuses.has(status_id)


func clear_status(status_id: StringName) -> void:
	if not active_statuses.has(status_id):
		return
	active_statuses.erase(status_id)
	if status_id == DamageSystem.STATUS_STUN:
		stun_timer = 0.0
	status_expired.emit(status_id)


# Fictional infected react differently to the game mist. No damage or
# permanent state, and overlapping clouds do not multiply the modifier.
var mist_expiry_frame:int=0
var _burn_trail_timer:float=0.0
const MIST_MOBILITY={"zombie":.60,"runner":.75,"devil":.80,"screamer":.65,"spitter":.70,"swamper":.85,"bomber":.70,"tank":.90,"queen":.95}
func get_status_speed_mult() -> float:
	var slow:=DamageSystem.SLOW_SPEED_MULT if active_statuses.has(DamageSystem.STATUS_SLOW) else 1.0
	if mist_expiry_frame>Engine.get_physics_frames():
		slow=minf(slow,float(MIST_MOBILITY.get(monster_id,1.0)))
	return slow


func is_burning() -> bool:
	return active_statuses.has(DamageSystem.STATUS_BURN)


func is_poisoned() -> bool:
	return active_statuses.has(DamageSystem.STATUS_POISON)


func _update_statuses(delta: float) -> void:
	var _qa_t:=QA_PERF_2.begin()
	_qa_original_status(delta)
	QA_PERF_2.end("status",_qa_t)

func _qa_original_status(delta: float) -> void:
	if active_statuses.is_empty():
		return
	var expired: Array[StringName] = []
	for key in active_statuses:
		var status_id: StringName = StringName(key)
		var entry: Dictionary = active_statuses[key]
		var time_left: float = float(entry.get("time_left", 0.0)) - delta
		var dot_damage: float = 0.0
		if status_id == DamageSystem.STATUS_BURN:
			dot_damage = DamageSystem.BURN_DPS * delta
			if not is_dead and not get_meta("network_visual_puppet",false) and (monster_id=="queen" or supports_limb_damage()):
				burn_exposure+=delta
				var stage:=int(burn_exposure>=.25)+int(burn_exposure>=1.15)+int(burn_exposure>=2.4)
				if stage>int(trauma_state.get("burn",0)):
					var state:=trauma_state.duplicate()
					state["burn"]=stage
					sync_trauma(state,false,Vector2.ZERO)
			if not is_dead and not get_meta("network_visual_puppet", false):
				if not _is_network_client(self):
					_burn_trail_timer -= delta
					if _burn_trail_timer <= 0.0:
						_burn_trail_timer = 0.65
						if is_inside_tree():
							var tree := get_tree()
							var room := tree.get_first_node_in_group("environment_reactive_room")
							if is_instance_valid(room) and room.has_method("react_vegetation"):
								room.react_vegetation(global_position, 36.0, "fire", false)
							if is_in_group("enemies"):
								var grid := _get_burn_grid(tree)
								var base_cell := Vector2i((global_position / 48.0).floor())
								for ox in range(-1, 2):
									for oy in range(-1, 2):
										var bucket = grid.get(base_cell + Vector2i(ox, oy))
										if bucket == null:
											continue
										for e in bucket:
											if e is CreatureBase and e != self and not e.is_dead and not e.is_burning():
												if global_position.distance_squared_to(e.global_position) <= 34.0 * 34.0:
													e.apply_status(DamageSystem.STATUS_BURN, 3.0, self)
								for p in get_cached_living_players(tree):
									if p is CreatureBase and not p.is_dead:
										if global_position.distance_squared_to(p.global_position) <= 32.0 * 32.0:
											p.apply_status(DamageSystem.STATUS_BURN, 3.5, self)
		elif status_id == DamageSystem.STATUS_POISON:
			dot_damage = DamageSystem.POISON_DPS * delta
		if dot_damage > 0.0 and not is_dead:
			health = maxf(0.0, health - dot_damage)
			health_changed.emit(health, max_health)
			if health <= 0.0:
				die()
				return
		if time_left <= 0.0:
			expired.append(status_id)
		else:
			entry["time_left"] = time_left
			active_statuses[key] = entry
	for status_id in expired:
		clear_status(status_id)


func heal(amount: float) -> void:
	if is_dead:
		return
	if is_poisoned():
		return
	health = minf(max_health, health + amount)
	health_changed.emit(health, max_health)


func die() -> void:
	if is_dead:
		return
	_kill_hit_flash_tween()
	is_dead = true
	if is_emerging:_finish_emerge()
	health = 0.0
	velocity = Vector2.ZERO
	knockback_velocity = Vector2.ZERO
	active_statuses.clear()
	stun_timer = 0.0
	if monster_id != "" and is_inside_tree() and has_node("/root/SaveData"):
		get_node("/root/SaveData").record_monster_kill(monster_id)
	
	if collision_shape:
		collision_shape.set_deferred("disabled", true)
	var nav := get_node_or_null("NavigationAgent2D") as NavigationAgent2D
	if nav:
		nav.set_process(false)
		nav.set_physics_process(false)
	set_physics_process(false)
	_prune_and_register_corpse(self)

	died.emit(self)
	_spawn_blood_pool()
	if is_elite:
		_drop_elite_sample()
	_play_death_animation()


# Only visual LAN replicas enter this path. Calling die() here would write
# local progress, drop loot and run enemy-specific host gameplay again.
func apply_replica_death_visual(fresh_snapshot:bool=false)->void:
	if not bool(get_meta("network_visual_puppet",false)) or is_dead:return
	_kill_hit_flash_tween()
	is_dead=true;health=0.;velocity=Vector2.ZERO;knockback_velocity=Vector2.ZERO
	active_statuses.clear();stun_timer=0.
	if is_emerging:_finish_emerge()
	if collision_shape:collision_shape.set_deferred("disabled",true)
	var nav:=get_node_or_null("NavigationAgent2D") as NavigationAgent2D
	if nav:nav.set_process(false);nav.set_physics_process(false)
	set_physics_process(false)
	if is_instance_valid(visual_root):
		var rig=visual_root.get("_body_rig")
		if is_instance_valid(rig) and rig.is_configured():
			rig.disable_hit_zones()
			if fresh_snapshot:rig.update_death_pose(.25,facing_direction)
		# The server owns corpse removal. The local visual only plays the
		# existing fall, then fades; there is never a second kill or drop.
		if is_inside_tree():
			var tween:=create_tween()
			if tween:
				tween.tween_interval(1.)
				tween.tween_property(visual_root,"modulate:a",0.,.6)
	if not fresh_snapshot:
		_spawn_blood_pool()
		play_infected_reaction(true)
		play_action_sound("Creature.HitFloor.wav",440.,.45)

func apply_elite() -> void:
	if is_elite:
		return
	is_elite = true
	add_to_group("elites")
	max_health = max_health * ELITE_HP_MULT
	health = max_health
	health_changed.emit(health, max_health)
	armor_class = mini(DamageSystem.ARMOR_FORTIFIED, armor_class + ELITE_ARMOR_BONUS)
	if head_armor_class >= 0:
		head_armor_class = mini(DamageSystem.ARMOR_FORTIFIED, head_armor_class + ELITE_ARMOR_BONUS)
	if back_armor_class >= 0:
		back_armor_class = mini(DamageSystem.ARMOR_FORTIFIED, back_armor_class + ELITE_ARMOR_BONUS)
	_ensure_elite_glow()
	elite_applied.emit(self)


func _ensure_elite_glow() -> void:
	var host: Node2D = visual_root if visual_root != null else self
	if host.get_node_or_null("EliteGlow") == null:
		var glow := Polygon2D.new()
		glow.name = "EliteGlow"
		var pts := PackedVector2Array()
		var segs: int = 16
		var radius: float = 22.0
		for i in range(segs):
			var ang: float = TAU * float(i) / float(segs)
			pts.append(Vector2(cos(ang), sin(ang)) * radius)
		glow.polygon = pts
		glow.color = ELITE_GLOW_COLOR
		glow.z_index = -1
		host.add_child(glow)
	if visual_root != null:
		var prev_a: float = visual_root.modulate.a
		visual_root.modulate = Color(ELITE_MODULATE_TINT.r, ELITE_MODULATE_TINT.g, ELITE_MODULATE_TINT.b, prev_a)


func _drop_elite_sample() -> Node:
	elite_sample_dropped.emit(self, global_position, elite_sample_type)
	if not is_inside_tree():
		return null
	var cur: Node = get_parent()
	while cur != null:
		if cur.has_method("spawn_trophy"):
			return cur.call("spawn_trophy", elite_sample_type, global_position) as Node
		cur = cur.get_parent()
	var tree := get_tree()
	if tree != null and tree.current_scene != null and tree.current_scene.has_method("spawn_trophy"):
		return tree.current_scene.call("spawn_trophy", elite_sample_type, global_position) as Node
	var trophy := TrophyPickup.new()
	trophy.trophy_type = elite_sample_type
	trophy.trophy_id = "elite_drop_%d" % get_instance_id()
	trophy.global_position = global_position
	var parent_node: Node = get_parent()
	if parent_node != null:
		parent_node.add_child(trophy)
	elif tree != null:
		tree.root.add_child(trophy)
	return trophy


func _update_facing_visual() -> void:
	if visual_root:
		visual_root.rotation = facing_direction.angle()


var _hit_feedback_batch:Node

# Kept for the existing death/respawn hooks; it now cancels the shared
# presentation pulse and restores the original colour immediately.
func _kill_hit_flash_tween() -> void:
	if is_instance_valid(_hit_feedback_batch) and is_instance_valid(visual_root):
		_hit_feedback_batch.cancel(visual_root)

func _play_hit_effect() -> void:
	if not is_instance_valid(visual_root) or not is_inside_tree() or not visual_root.is_visible_in_tree():return
	var parent:=get_parent()
	if not is_instance_valid(parent):return
	if not is_instance_valid(_hit_feedback_batch) or _hit_feedback_batch.get_parent()!=parent:
		_hit_feedback_batch=parent.get_node_or_null("HitFeedbackBatch")
		if not is_instance_valid(_hit_feedback_batch):
			_hit_feedback_batch=HIT_FEEDBACK_BATCH.new()
			_hit_feedback_batch.name="HitFeedbackBatch"
			parent.add_child(_hit_feedback_batch)
	_hit_feedback_batch.kick(visual_root)

# Admit distinct visible events before allocating a scene. Several impacts
# on one actor share a short presentation window; severe visual events
# have a bounded separate reserve. Actual wounds/HP remain independent.
func _admit_visual_splat(severe:bool)->bool:
	if not is_inside_tree():return false
	var now:=Time.get_ticks_msec()
	if not severe and now-_last_blood_splat_ms<85:return false
	var frame:=Engine.get_process_frames()
	if frame!=_splat_budget_frame:
		_splat_budget_frame=frame
		_splat_budget_count=0
		_splat_severe_count=0
	var live:=get_tree().get_node_count_in_group("active_blood_splats")
	if severe:
		if _splat_severe_count>=4 or live>=BloodSplatEffect.MAX_ACTIVE_SPLATS:return false
		_splat_severe_count+=1
	else:
		if _splat_budget_count>=8 or live>=BloodSplatEffect.MAX_ACTIVE_SPLATS-4:return false
		_splat_budget_count+=1
	_last_blood_splat_ms=now
	return true


func _play_death_animation() -> void:
	# Animation hook for death
	if visual_root and is_inside_tree():
		var tree = get_tree()
		if tree:
			var tween = tree.create_tween()
			if tween:
				tween.tween_property(visual_root, "modulate:a", 0.0, 0.5)
				tween.tween_callback(queue_free)
				return
	queue_free()


func _spawn_blood_splat(force_dir: Vector2 = Vector2.ZERO) -> void:
	if not is_inside_tree():
		return
	if not _admit_visual_splat(false):return
	var splat_scene = BLOOD_SPLAT_SCENE
	if not splat_scene:
		return
	var splat = splat_scene.instantiate()
	if not splat:
		return
	splat.victim=self
	splat.floor_point=blood_ground()
	splat.global_position = global_position
	if splat.has_method("init_splat"):
		splat.init_splat(force_dir)
	var parent_node = get_parent()
	if parent_node:
		parent_node.add_child(splat)
	else:
		get_tree().root.add_child(splat)


func _spawn_blood_pool() -> void:
	if not is_inside_tree():
		return
	var landing:=blood_ground()
	for existing in get_tree().get_nodes_in_group("spreading_pools"):
		if existing is BloodPoolEffect and not existing.is_queued_for_deletion() and not existing.is_fading:
			if existing.global_position.distance_squared_to(landing) <= 38.0 * 38.0:
				existing.deposit(landing, 1.4)
				return
	var frame := Engine.get_process_frames()
	if frame != _pool_budget_frame:
		_pool_budget_frame = frame
		_pool_budget_count = 0
	if _pool_budget_count >= 4:
		return
	_pool_budget_count += 1
	var pool_scene = BLOOD_POOL_SCENE
	if not pool_scene:
		return
	var pool = pool_scene.instantiate()
	if not pool:
		return
	pool.max_radius=clampf(15.+sqrt(max_health)*.55,17.,41.)
	pool.release_delay=.28
	var parent_node = get_parent()
	if parent_node:
		parent_node.add_child(pool)
		pool.global_position=landing
	else:
		get_tree().root.add_child(pool)
