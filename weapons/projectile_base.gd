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

var direction: Vector2 = Vector2.RIGHT:
	set(val):
		if val.length_squared() > 0.001:
			direction = val.normalized()
			rotation = direction.angle()

var source_owner: Node2D = null
var current_lifetime: float = 0.0
var distance_traveled: float = 0.0
var has_hit: bool = false


var projectile_visual_id: String=""

func _ready() -> void:
	top_level = true
	body_entered.connect(_on_body_entered)
	area_entered.connect(_on_area_entered)
	rotation = direction.angle()


func _physics_process(delta: float) -> void:
	if has_hit:
		return

	var step_vec := direction * speed * delta
	if max_range > 0.0 and distance_traveled + step_vec.length() > max_range:
		var remaining := maxf(0.0, max_range - distance_traveled)
		step_vec = direction * remaining

	# Swept raycast so high-speed projectiles never tunnel through thin walls or enemies at 25 TPS
	if is_inside_tree() and get_world_2d() and get_world_2d().direct_space_state and step_vec.length_squared() > 0.001:
		var query := PhysicsRayQueryParameters2D.create(global_position, global_position + step_vec)
		query.collision_mask = collision_mask
		var excluded:Array[RID]=[]
		if is_instance_valid(source_owner) and source_owner is CollisionObject2D:excluded.append((source_owner as CollisionObject2D).get_rid())
		var launch_host:=_get_game_launch_host()
		if is_instance_valid(launch_host):excluded.append(launch_host.get_rid())
		for pierced in _pierced_targets:
			if is_instance_valid(pierced) and pierced is CollisionObject2D:
				excluded.append((pierced as CollisionObject2D).get_rid())
		query.exclude=excluded
		var space := get_world_2d().direct_space_state
		var hit := space.intersect_ray(query)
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
				hit=space.intersect_ray(query)
			# Bounded worst-case fallback for overlapping crowds: never strand
			# a projectile against an ignored movement body. Preserve walls
			# and players while exact limb areas are tested below.
			if not hit.is_empty() and _is_precise_game_target(hit.get("collider")):
				query.collision_mask=collision_mask&~4
				hit=space.intersect_ray(query)
			var q:=PhysicsRayQueryParameters2D.create(global_position,global_position+step_vec)
			q.collision_mask=LimbHitZone.HIT_LAYER
			q.collide_with_bodies=false
			q.collide_with_areas=true
			q.hit_from_inside=true
			var zone_excludes:Array[RID]=[]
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

	global_position += step_vec
	distance_traveled += step_vec.length()

	if max_range > 0.0 and distance_traveled >= max_range:
		_expire()
		return

	current_lifetime += delta
	if current_lifetime >= lifetime:
		_expire()


func _uses_precise_game_hits()->bool:
	return localized_hits and not bool(get_meta("is_visual_only",false))

func _is_precise_game_target(target:Variant)->bool:
	return target is CreatureBase and target.supports_limb_damage()

func _get_game_launch_host()->CollisionObject2D:
	if not has_meta("game_launch_host"):return null
	var ref:Variant=get_meta("game_launch_host")
	return ref.get_ref() as CollisionObject2D if ref is WeakRef else null


func _on_body_entered(body: Node2D) -> void:
	if has_hit:
		return
	if body == source_owner or body == _get_game_launch_host() or _pierced_targets.has(body):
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
	if has_hit:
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
	if _pierced_targets.has(target):
		return
	# AS2 State_BulletHit: knockback scales with damage (~240 px/s minimum)
	var kb_mag := maxf(knockback_strength, maxf(damage * 4.0, 240.0)) * maxf(0.0, knockback_mult)
	var kb = direction * kb_mag
	if localized_hits and target is CreatureBase and target.supports_limb_damage() and _hit_limb.is_empty():
		_hit_position=global_position
		var rig=target.visual_root.get("_body_rig")
		_hit_part=rig.part_at_world_point(_hit_position)
		_hit_limb=rig.limb_at_world_point(_hit_position)
	if target.has_method("take_damage"):
		if target is CreatureBase:
			var hit_info: Dictionary = DamageSystem.make_hit(
				damage,
				penetration,
				StringName(damage_type),
				source_owner,
				DamageSystem.ZONE_HEAD if _hit_limb=="head" else &"",
				direction,
				kb,
				penetration_bonus > 0,
				StringName(status_effect)
			)
			if not _hit_limb.is_empty():
				hit_info["limb_id"]=_hit_limb
				hit_info["part_id"]=_hit_part
				hit_info["hit_position"]=_hit_position
				hit_info["limb_impact_tier"]=game_impact_tier
			(target as CreatureBase).take_damage_info(hit_info)
		else:
			target.take_damage(damage, source_owner, kb)

	if burn_on_hit and is_instance_valid(target):
		if target.has_method("apply_status"):
			target.apply_status(DamageSystem.STATUS_BURN, -1.0, source_owner)
		elif target.has_method("apply_burn"):
			target.apply_burn(source_owner)
		elif target.has_method("ignite"):
			target.ignite(source_owner)
		_spawn_status_spark(Color(1.0, 0.52, 0.12, 0.95))

	if poison_on_hit and is_instance_valid(target):
		if target.has_method("apply_status"):
			target.apply_status(DamageSystem.STATUS_POISON, -1.0, source_owner)
		_spawn_status_spark(Color(0.38, 0.95, 0.28, 0.92))

	_pierced_targets.append(target)
	hit_target.emit(target, global_position)
	_spawn_hit_effect()
	if penetration_bonus > 0 and _pierced_targets.size() <= penetration_bonus:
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
	var pts := PackedVector2Array()
	for i in range(8):
		var ang := TAU * float(i) / 8.0
		var r := 7.0 if (i % 2) == 0 else 3.2
		pts.append(Vector2(cos(ang), sin(ang)) * r)
	poly.polygon = pts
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
