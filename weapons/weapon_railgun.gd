class_name WeaponRailgun
extends WeaponBase

@export var beam_length: float = 320.0 # AS2 mRange = 10 cells * 32 px = 320 px
@export var beam_duration: float = 0.08 # AS2 mLife = 2 frames at 25 FPS = 0.08s
@export var beam_color: Color = Color(0.6, 0.6, 1.0, 0.75) # AS2 10053375 (#9999FF)

var _wall_query: PhysicsRayQueryParameters2D = PhysicsRayQueryParameters2D.new()
var _seg_shape: SegmentShape2D = SegmentShape2D.new()
var _shape_query: PhysicsShapeQueryParameters2D = PhysicsShapeQueryParameters2D.new()
var _local_query: PhysicsRayQueryParameters2D = PhysicsRayQueryParameters2D.new()
var _excluded_rids: Array[RID] = []
var _area_excludes: Array[RID] = []


func _init() -> void:
	# AS2 CThing_Weapon_Railgun.as: mFireRate = 5 (0.20s), mTotalAmmo = 15, mDamage = 100, mRange = 10 cells
	weapon_id = "railgun"
	weapon_name = "Railgun"
	damage = 100.0
	fire_rate = 5.0
	cooldown_time = 5.0 / LOGIC_FPS
	is_auto = false
	mag_size = 5
	mag_count = 8
	reload_time = 1.8
	max_ammo = 40
	ammo = 40
	range_px = 10.0 * CELL_SIZE_PX


func apply_as2_upgrades(props: Dictionary) -> void:
	super.apply_as2_upgrades(props)
	beam_length = range_px


func _spawn_projectiles(from_pos: Vector2, direction: Vector2) -> bool:
	var dir := direction.normalized()
	var effective_len := range_px if range_px > 0.0 else beam_length
	var end_pos := from_pos + dir * effective_len

	var hit_targets: Array[Node2D] = []
	var hit_set: Dictionary = {}
	var localized:Dictionary={}

	if is_inside_tree() and get_world_2d() and get_world_2d().direct_space_state:
		var space_state := get_world_2d().direct_space_state

		# AS2 CThing_Shot_Railgun: Collide_Line(..., true) stops ONLY at solid room walls, not barrels/fake walls
		_excluded_rids.clear()
		if weapon_owner is CollisionObject2D:
			_excluded_rids.append((weapon_owner as CollisionObject2D).get_rid())

		_wall_query.collision_mask = 1
		var search_start := from_pos
		for _iter in range(16):
			_wall_query.from = search_start
			_wall_query.to = end_pos
			_wall_query.exclude = _excluded_rids
			var wall_hit := space_state.intersect_ray(_wall_query)
			if wall_hit.is_empty():
				break
			var col = wall_hit.get("collider")
			if col is Node and ((col as Node).is_in_group("barrels") or (col as Node).is_in_group("fake_walls")):
				if col is CollisionObject2D:
					_excluded_rids.append((col as CollisionObject2D).get_rid())
				search_start = wall_hit.position + dir * 2.0
				continue
			end_pos = wall_hit.position
			break

		_seg_shape.a = from_pos
		_seg_shape.b = end_pos
		_shape_query.shape = _seg_shape
		_shape_query.collision_mask = 7 # Walls/Objects + Players + Enemies

		# The in-game penetrating beam now also intersects actual anatomical
		# hurtboxes, stopping at the same room wall as the beam itself.
		_area_excludes.clear()
		_local_query.from = from_pos
		_local_query.to = end_pos
		_local_query.collision_mask = LimbHitZone.HIT_LAYER
		_local_query.collide_with_bodies = false
		_local_query.collide_with_areas = true
		_local_query.hit_from_inside = true
		for iteration in range(96):
			_local_query.exclude = _area_excludes
			var local_hit := space_state.intersect_ray(_local_query)
			if local_hit.is_empty():break
			var zone:=local_hit.get("collider") as LimbHitZone
			if not zone:break
			_area_excludes.append(zone.get_rid())
			if zone._enabled and is_instance_valid(zone.actor) and zone.actor!=weapon_owner and not bool(zone.actor.get("is_dead")) and not localized.has(zone.actor):
				localized[zone.actor]={"limb":zone.limb_id,"part":zone.part_id,"position":local_hit.position}
				if not hit_set.has(zone.actor):
					hit_set[zone.actor] = true
					hit_targets.append(zone.actor)
		var results := space_state.intersect_shape(_shape_query, 64)
		for res in results:
			var collider = res.get("collider")
			if collider is CreatureBase and collider.supports_limb_damage() and not localized.has(collider):continue
			if collider and collider != weapon_owner and collider.has_method("take_damage") and not hit_set.has(collider):
				hit_set[collider] = true
				hit_targets.append(collider)

	if is_inside_tree() and get_tree():
		const GROUPS: Array[String] = ["players", "enemies", "zombies", "devils", "barrels", "objects", "fake_walls"]
		for grp in GROUPS:
			for node in get_tree().get_nodes_in_group(grp):
				if node is Node2D and node != weapon_owner and not hit_set.has(node) and is_instance_valid(node):
					if node is CreatureBase and node.supports_limb_damage() and not localized.has(node):continue
					if _distance_sq_to_segment(node.global_position, from_pos, end_pos) <= 400.0:
						hit_set[node] = true
						hit_targets.append(node)

	for target in hit_targets:
		if is_instance_valid(target) and target.has_method("take_damage"):
			var kb := dir * maxf(damage * 4.0, 240.0) * maxf(0.0, knockback_mult)
			if target is CreatureBase:
				if localized.has(target) and target.supports_limb_damage():
					var h:Dictionary=localized[target]
					var localized_amount:=damage*DamageSystem.HEADSHOT_DAMAGE_MULT if str(h.limb)=="head" else damage
					target.take_localized_damage(localized_amount,weapon_owner,kb,str(h.limb),Vector2(h.position),dir,"bullet",true,str(h.part),LimbImpactBalance.HEAVY)
				else:target.take_damage(damage, weapon_owner, kb, "bullet")
				if burn_on_hit and not target.is_dead:
					target.apply_status(DamageSystem.STATUS_BURN, -1.0, weapon_owner)
				if poison_on_hit and not target.is_dead:
					target.apply_status(DamageSystem.STATUS_POISON, -1.0, weapon_owner)
			else:
				target.take_damage(damage, weapon_owner, kb)

	_create_beam_effect(from_pos, end_pos)
	return true


func _distance_sq_to_segment(p: Vector2, a: Vector2, b: Vector2) -> float:
	var ab := b - a
	var len_sq := ab.length_squared()
	if len_sq == 0.0:
		return p.distance_squared_to(a)
	var t := clampf((p - a).dot(ab) / len_sq, 0.0, 1.0)
	var projection := a + t * ab
	return p.distance_squared_to(projection)


func _create_beam_effect(start_pos: Vector2, end_pos: Vector2) -> void:
	var line := Line2D.new()
	line.top_level = true
	line.default_color = tracer_color if tracer_color.a > 0.01 else beam_color
	line.width = 3.0
	line.points = PackedVector2Array([start_pos, end_pos])
	_add_projectile_to_world(line)

	var timer := Timer.new()
	timer.wait_time = beam_duration
	timer.one_shot = true
	timer.autostart = true
	timer.timeout.connect(func():
		line.queue_free()
		timer.queue_free()
	)
	line.add_child(timer)


func _spawn_visual_flash(pos: Vector2, dir: Vector2) -> void:
	if tracer_color.a <= 0.01:
		super._spawn_visual_flash(pos, dir)
		return
	if not is_inside_tree() or not get_tree().current_scene or is_silent or external_visual_flash:
		return
	var root := get_tree().current_scene
	var fx := MuzzleFlashEffect.new()
	fx.weapon_type = "railgun"
	fx.set_tint(tracer_color)
	if weapon_owner is PlayerEntity:
		fx.follow_actor_visual(weapon_owner, weapon_id)
	root.add_child(fx)
	fx.global_position = pos
	fx.rotation = dir.angle()
	fx.sync_actor_visual()


func _play_fire_sound() -> void:
	if is_inside_tree() and has_node("/root/SoundManager"):
		var sm = get_node("/root/SoundManager")
		sm.play_sound("Weapon.Railgun.Fire.wav", 1.0)
