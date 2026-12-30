class_name ProjectileBase
extends Area2D

signal hit_target(target: Node2D, hit_pos: Vector2)
signal hit_wall(wall: Node2D, hit_pos: Vector2)

@export var speed: float = 600.0
@export var damage: float = 25.0
@export var lifetime: float = 1.5
@export var max_range: float = 0.0 # If > 0, expires after traveling max_range pixels
@export var knockback_strength: float = 240.0
@export var source_type: String = "bullet"
@export var penetration: int = 0
@export var damage_type: String = "ballistic"
@export var status_effect: String = ""
@export var localized_hits:bool=false
@export var tracer_color: Color = Color.TRANSPARENT
@export var burn_on_hit: bool = false
@export var poison_on_hit: bool = false
@export var knockback_mult: float = 1.0
@export var penetration_bonus: int = 0
var game_impact_tier:int=LimbImpactBalance.LIGHT
var _hit_limb:String=""
var _hit_part:String=""
var _hit_position:Vector2=Vector2.ZERO
var _pierced_targets: Array[Node2D] = []
var _ray_query: PhysicsRayQueryParameters2D = PhysicsRayQueryParameters2D.new()
var _zone_query: PhysicsRayQueryParameters2D = PhysicsRayQueryParameters2D.new()
var _excluded_rids: Array[RID] = []
var _zone_excluded_rids: Array[RID] = []
var _nm: Node = null

static var _status_spark_pts: PackedVector2Array = _build_status_spark_pts()

static func _build_status_spark_pts() -> PackedVector2Array:
	var pts := PackedVector2Array()
	pts.resize(8)
	for i in range(8):
		var ang := TAU * float(i) / 8.0
		var r := 7.0 if (i % 2) == 0 else 3.2
		pts[i] = Vector2(cos(ang), sin(ang)) * r
	return pts

var direction: Vector2 = Vector2.RIGHT:
	set(val):
		if val.length_squared() > 0.001:
			direction = val.normalized()
			rotation = direction.angle()

var source_owner: Node2D = null
var rewind_sec: float = -1.0
var current_lifetime: float = 0.0
var distance_traveled: float = 0.0
var has_hit: bool = false


var projectile_visual_id: String=""
var game_effect_context:Dictionary={}
var game_perk_resolved:Callable=Callable()
var game_pierce_targets:int=0 # 0 preserves the original game projectile rule.

func _ready() -> void:
	top_level = true
	_nm = get_node_or_null("/root/NetworkManager")
	body_entered.connect(_on_body_entered)
	area_entered.connect(_on_area_entered)
	rotation = direction.angle()


func _physics_process(delta: float) -> void:
	if has_hit:
		return

	var step_len := speed * delta
	if max_range > 0.0 and distance_traveled + step_len > max_range:
		step_len = maxf(0.0, max_range - distance_traveled)
	var step_vec := direction * step_len

	# Swept raycast so high-speed projectiles never tunnel through thin walls or enemies at 25 TPS
	var world_2d := get_world_2d() if is_inside_tree() else null
	var space := world_2d.direct_space_state if world_2d else null
	if space and step_len > 0.001:
		var query := _ray_query
		query.from = global_position
		query.to = global_position + step_vec
		query.collision_mask = collision_mask
		var excluded := _excluded_rids
		excluded.clear()
		if is_instance_valid(source_owner) and source_owner is CollisionObject2D:excluded.append((source_owner as CollisionObject2D).get_rid())
		var launch_host:=_get_game_launch_host()
		if is_instance_valid(launch_host):excluded.append(launch_host.get_rid())
		for pierced in _pierced_targets:
			if is_instance_valid(pierced) and pierced is CollisionObject2D:
				excluded.append((pierced as CollisionObject2D).get_rid())
		query.exclude=excluded
		var hit := _game_body_ray(space,query,excluded)
		if _uses_precise_game_hits():
			# The broad body circle exists for pathfinding/movement. A bullet
			# must reach the visible articulated art, not stop at empty space
			# inside that circle before a later physics step can reach a leg.
			for _i in range(24):
				if hit.is_empty():break
				var broad = hit.get("collider")
				if not _is_precise_game_target(broad):break
				excluded.append((broad as CollisionObject2D).get_rid())
				query.exclude=excluded
				hit=_game_body_ray(space,query,excluded)
			# Bounded worst-case fallback for overlapping crowds: never strand
			# a projectile against an ignored movement body. Preserve walls
			# and players while exact limb areas are tested below.
			if not hit.is_empty() and _is_precise_game_target(hit.get("collider")):
				query.collision_mask=collision_mask&~4
				hit=_game_body_ray(space,query,excluded)
			var q := _zone_query
			q.from = global_position
			q.to = global_position + step_vec
			q.collision_mask=LimbHitZone.HIT_LAYER
			q.collide_with_bodies=false
			q.collide_with_areas=true
			q.hit_from_inside=true
			var zone_excludes := _zone_excluded_rids
			zone_excludes.clear()
			for _i in range(24):
				q.exclude=zone_excludes
				var h:=space.intersect_ray(q)
				if h.is_empty():break
				var zone:=h.get("collider") as LimbHitZone
				if not zone:break
				if not zone._enabled or not is_instance_valid(zone.actor) or zone.actor==source_owner or bool(zone.actor.get("is_dead")) or _pierced_targets.has(zone.actor):
					zone_excludes.append(zone.get_rid())
					continue
				var lp:Vector2=h.get("position",global_position)
				var d:=INF if hit.is_empty() else global_position.distance_squared_to(hit.position)
				# A wall, other non-articulated body or player still blocks
				# the shot before the precise enemy surface.
				if global_position.distance_squared_to(lp)<=d:
					var prev_pos := global_position
					_hit_limb=zone.limb_id
					_hit_part=zone.part_id
					_hit_position=lp
					global_position=lp
					_apply_damage_to_target(zone.actor)
					if has_hit:
						return
					_hit_limb=""
					_hit_part=""
					_hit_position=Vector2.ZERO
					global_position=prev_pos
					zone_excludes.append(zone.get_rid())
					continue
				break
		if not hit.is_empty():
			var prev_pos := global_position
			global_position = hit.position
			var col = hit.get("collider")
			if col is Node2D:
				_on_body_entered(col as Node2D)
				if has_hit:
					return
			global_position = prev_pos
		else:
			var eff_rewind := _get_effective_rewind_sec()
			if eff_rewind > 0.0 and _try_lag_comp_hit(global_position, global_position + step_vec, eff_rewind):
				return

	global_position += step_vec
	distance_traveled += step_len

	if max_range > 0.0 and distance_traveled >= max_range:
		_expire()
		return

	current_lifetime += delta
	if current_lifetime >= lifetime:
		_expire()


# The low sandbag wall still blocks bodies. A localized game projectile
# passes above it, including on replicas, without consuming penetration.
# Once a wall is met, exclude every sandbag RID for this swept segment.
func _game_body_ray(space:PhysicsDirectSpaceState2D,query:PhysicsRayQueryParameters2D,excluded:Array[RID])->Dictionary:
	var hit:=space.intersect_ray(query)
	if not hit.is_empty() and _passes_low_barricade(hit.get("collider")):
		for node in get_tree().get_nodes_in_group("barricades"):
			if is_instance_valid(node) and node is CollisionObject2D:
				excluded.append(node.get_rid())
		query.exclude=excluded
		hit=space.intersect_ray(query)
	return hit

func _passes_low_barricade(body:Variant)->bool:
	return localized_hits and is_instance_valid(body) and body is Node and body.is_in_group("barricades")

func _uses_precise_game_hits()->bool:
	return localized_hits and not bool(get_meta("is_visual_only",false))

func _is_precise_game_target(target:Variant)->bool:
	return target is CreatureBase and target.supports_limb_damage()

func _get_game_launch_host()->CollisionObject2D:
	if not has_meta("game_launch_host"):return null
	var ref:Variant=get_meta("game_launch_host")
	return ref.get_ref() as CollisionObject2D if ref is WeakRef else null


func _get_effective_rewind_sec() -> float:
	if not is_instance_valid(source_owner):
		return 0.0
	if not ("is_remote_controlled" in source_owner) or source_owner.get("is_remote_controlled") != true:
		return 0.0
	if rewind_sec >= 0.0:
		return clampf(rewind_sec, 0.0, 0.20)
	if source_owner.has_meta("rewind_sec"):
		return clampf(float(source_owner.get_meta("rewind_sec")), 0.0, 0.20)
	if "rewind_sec" in source_owner:
		return clampf(float(source_owner.get("rewind_sec")), 0.0, 0.20)
	if "rtt_sec" in source_owner:
		return clampf(float(source_owner.get("rtt_sec")) * 0.5, 0.0, 0.20)
	return 0.0


func _try_lag_comp_hit(from_pos: Vector2, to_pos: Vector2, eff_rewind: float) -> bool:
	if not is_inside_tree() or bool(get_meta("is_visual_only", false)):
		return false
	if _nm != null and _nm.is_client():
		return false
	var world := get_tree().current_scene
	if world == null or not world.has_method("get_rewound_enemy_pos"):
		return false
	var best_enemy: Node2D = null
	var best_pos: Vector2 = Vector2.ZERO
	var best_dist_sq: float = INF
	for node in get_tree().get_nodes_in_group("enemies"):
		if not (node is Node2D):
			continue
		var enemy := node as Node2D
		if not is_instance_valid(enemy) or enemy == source_owner or _pierced_targets.has(enemy):
			continue
		if bool(enemy.get_meta("network_visual_puppet", false)):
			continue
		if ("is_dead" in enemy) and enemy.get("is_dead") == true:
			continue
		var enemy_id: Variant = enemy.get("network_id") if ("network_id" in enemy) else enemy.get_instance_id()
		var rewound: Variant = world.call("get_rewound_enemy_pos", enemy_id, eff_rewind)
		if typeof(rewound) != TYPE_VECTOR2:
			continue
		var rewound_pos: Vector2 = rewound
		if not rewound_pos.is_finite():
			continue
		var radius := _get_enemy_lag_comp_radius(enemy)
		var closest := Geometry2D.get_closest_point_to_segment(rewound_pos, from_pos, to_pos)
		if closest.distance_squared_to(rewound_pos) <= radius * radius:
			var dist_sq := from_pos.distance_squared_to(closest)
			if dist_sq < best_dist_sq:
				best_dist_sq = dist_sq
				best_enemy = enemy
				best_pos = closest
	if best_enemy != null:
		var prev_pos := global_position
		global_position = best_pos
		_hit_position = best_pos
		_apply_damage_to_target(best_enemy)
		if has_hit:
			return true
		global_position = prev_pos
	return false


func _get_enemy_lag_comp_radius(enemy: Node2D) -> float:
	var shape_node := enemy.get_node_or_null("CollisionShape2D") as CollisionShape2D
	if shape_node and shape_node.shape is CircleShape2D:
		return maxf(8.0, (shape_node.shape as CircleShape2D).radius)
	return 20.0


func _on_body_entered(body: Node2D) -> void:
	if has_hit or not is_instance_valid(body):
		return
	if body == source_owner or body == _get_game_launch_host() or _pierced_targets.has(body) or _passes_low_barricade(body):
		return
	if get_meta("is_visual_only", false):
		has_hit = true
		queue_free()
		return

	if _uses_precise_game_hits() and _is_precise_game_target(body):
		return # swept art-area query owns this collision
	if body is CreatureBase:
		_apply_damage_to_target(body)
		return

	if body.has_method("take_damage"):
		_apply_damage_to_target(body)
		return

	_on_hit_wall(body)


func _on_area_entered(area: Area2D) -> void:
	if has_hit or not is_instance_valid(area):
		return
	if area == source_owner or area.get_parent() == source_owner or area.get_parent() == _get_game_launch_host():
		return
	if _pierced_targets.has(area) or (area.get_parent() is Node2D and _pierced_targets.has(area.get_parent() as Node2D)):
		return

	if get_meta("is_visual_only",false):
		has_hit=true
		queue_free()
		return
	if area.has_method("take_damage"):
		_apply_damage_to_target(area)
	elif area.get_parent() and area.get_parent().has_method("take_damage"):
		if _uses_precise_game_hits() and _is_precise_game_target(area.get_parent()):return
		_apply_damage_to_target(area.get_parent())


func _apply_damage_to_target(target: Node2D) -> void:
	if has_hit or _pierced_targets.has(target) or not is_instance_valid(target):
		return
	if bool(target.get_meta("network_visual_puppet", false)):
		return
	# AS2 State_BulletHit: knockback scales with damage (~240 px/s minimum)
	var kb_mag := maxf(knockback_strength, maxf(damage * 4.0, 240.0)) * maxf(0.0, knockback_mult)
	var kb = direction * kb_mag
	var safe_owner: Node2D = source_owner if is_instance_valid(source_owner) else null
	if localized_hits and target is CreatureBase and target.supports_limb_damage() and _hit_limb.is_empty():
		_hit_position=global_position
		if is_instance_valid(target.visual_root):
			var rig=target.visual_root.get("_body_rig")
			if rig != null:
				_hit_part=rig.part_at_world_point(_hit_position)
				_hit_limb=rig.limb_at_world_point(_hit_position)
	var perk_hp_before:float=0.0
	if game_perk_resolved.is_valid() and target is CreatureBase and not target.is_dead:perk_hp_before=target.health
	if target.has_method("take_damage"):
		if target is CreatureBase:
			var hit_info: Dictionary = DamageSystem.make_hit(
				damage,
				penetration,
				StringName(damage_type),
				safe_owner,
				DamageSystem.ZONE_HEAD if _hit_limb=="head" else &"",
				direction,
				kb,
				(game_pierce_targets>1 if game_pierce_targets>0 else penetration_bonus>0),
				StringName(status_effect)
			)
			if not _hit_limb.is_empty():
				hit_info["limb_id"]=_hit_limb
				hit_info["part_id"]=_hit_part
				hit_info["hit_position"]=_hit_position
				hit_info["limb_impact_tier"]=game_impact_tier
			(target as CreatureBase).take_damage_info(hit_info)
		else:
			target.take_damage(damage, safe_owner, kb)

	if perk_hp_before>0.0 and is_instance_valid(target):game_perk_resolved.call(target,perk_hp_before)

	if burn_on_hit and is_instance_valid(target):
		if target is CreatureBase:
			target.apply_status(DamageSystem.STATUS_BURN,-1.,safe_owner,_hit_part)
		elif target.has_method("apply_status"):
			target.apply_status(DamageSystem.STATUS_BURN, -1.0, safe_owner)
		elif target.has_method("apply_burn"):
			target.apply_burn(safe_owner)
		elif target.has_method("ignite"):
			target.ignite(safe_owner)
		_spawn_status_spark(Color(1.0, 0.52, 0.12, 0.95))

	if poison_on_hit and is_instance_valid(target):
		if target.has_method("apply_status"):
			target.apply_status(DamageSystem.STATUS_POISON, -1.0, safe_owner)
		_spawn_status_spark(Color(0.38, 0.95, 0.28, 0.92))

	_pierced_targets.append(target)
	hit_target.emit(target, global_position)
	_spawn_hit_effect()
	if (_pierced_targets.size()<game_pierce_targets if game_pierce_targets>0 else penetration_bonus>0 and _pierced_targets.size()<=penetration_bonus):
		return
	has_hit = true
	queue_free()


func _spawn_status_spark(spark_color: Color) -> void:
	if not is_inside_tree() or not get_parent():
		return
	var fx := Node2D.new()
	fx.top_level = true
	fx.z_as_relative = false
	fx.z_index = 9
	fx.global_position = global_position
	var poly := Polygon2D.new()
	poly.polygon = _status_spark_pts
	poly.color = spark_color
	fx.add_child(poly)
	get_parent().add_child(fx)
	var tween := fx.create_tween()
	if tween:
		tween.set_parallel(true)
		tween.tween_property(fx, "scale", Vector2(1.9, 1.9), 0.18)
		tween.tween_property(poly, "color:a", 0.0, 0.18)
		tween.chain().tween_callback(fx.queue_free)
	else:
		fx.queue_free()


func _on_hit_wall(wall: Node2D) -> void:
	has_hit = true
	hit_wall.emit(wall, global_position)
	_spawn_hit_wall_effect()
	queue_free()


func _spawn_hit_effect() -> void:
	pass


func _spawn_hit_wall_effect() -> void:
	if is_inside_tree() and has_node("/root/SoundManager"):
		var sm = get_node("/root/SoundManager")
		var hit_snds = [
			"Shot.HitWall.1.wav",
			"Shot.HitWall.2.wav",
			"Shot.HitWall.3.wav"
		]
		sm.play_sound(hit_snds[randi() % hit_snds.size()], 0.5)


func _expire() -> void:
	queue_free()
