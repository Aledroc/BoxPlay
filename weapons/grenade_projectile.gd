class_name GrenadeProjectile
extends Area2D

const ExplosionHelper = preload("res://weapons/explosion_helper.gd")
const SMOKE_CLOUD_SCENE: PackedScene = preload("res://effects/smoke_cloud.tscn")

signal exploded(grenade: GrenadeProjectile, pos: Vector2)

# AS2 CThing_Shot_Grenade.as:
# mLife = 60 ticks (2.4s at 25 FPS), mDamage = 150, explosion_radius = 2.25 cells = 72 px
@export var speed: float = 350.0
@export var friction: float = 160.0
@export var damage: float = 150.0
@export var explosion_radius: float = 72.0
@export var fuse_time: float = 2.4
@export var bounce_sound_cooldown: float = 0.1

var direction: Vector2 = Vector2.RIGHT
var velocity: Vector2 = Vector2.ZERO
var current_timer: float = 0.0
var is_exploded: bool = false
var source_owner: Node2D = null
var last_bounce_time: float = -1.0
var bigger_bang: int = 0
var cluster_explode: int = 0
var catalog_id: String=""
var branch_id: String = ""
var branch_snapshot_locked:=false
var game_effect_context:Dictionary={}
var configured_radius:=0.0
var game_effect_time_mult:=1.0
# Optional point selected on the 2D game map. Travel is an arcade animation,
# not a ballistic model. A solid obstacle cancels the destination.
var game_cursor_destination:=Vector2(INF,INF)
var _cursor_travel_speed:=0.0
var game_hand_arc:=false
var _cursor_initial_distance:=0.
var _cursor_arc_height:=0.
var _ray_query: PhysicsRayQueryParameters2D = PhysicsRayQueryParameters2D.new()
var _excluded_rids: Array[RID] = []

func set_game_cursor_destination(point:Vector2,origin:Vector2,max_distance:float)->void:
	if not point.is_finite():return
	game_cursor_destination=origin+(point-origin).limit_length(maxf(0.,max_distance))


@onready var visual_root: Node2D = get_node_or_null("VisualRoot")
@onready var collision_shape: CollisionShape2D = get_node_or_null("CollisionShape2D")


func _ready() -> void:
	top_level = true
	velocity = direction.normalized() * speed
	if game_cursor_destination.is_finite():
		var remaining:=global_position.distance_to(game_cursor_destination)
		_cursor_initial_distance=remaining
		_cursor_arc_height=clampf(remaining*.24,8.,48.)
		# Complete the short in-game travel animation before the cosmetic fuse.
		_cursor_travel_speed=maxf(speed,remaining/maxf(.1,fuse_time*.7))
	# The four throwable game items use the same authored facet art seen in
	# the inventory. Preserve the silhouette at a consistent display height;
	# the scale is purely cosmetic and does not change the collision shape.
	var art_id:=catalog_id
	if art_id in ["","grenade"]:art_id="m26"
	if art_id in ["m26","m18_smoke","m34_wp","dynamite"]:
		var art:=load("res://assets/weapons/held_hd/"+art_id+".png") as Texture2D
		var spr:=get_node_or_null("VisualRoot/Sprite2D") as Sprite2D
		if art and spr:
			spr.texture=art
			spr.scale=Vector2.ONE*.20
	var eff_branch := _resolve_branch_id()
	if not eff_branch.is_empty():
		var spr := get_node_or_null("VisualRoot/Sprite2D") as Sprite2D
		if spr:
			if catalog_id == "m18_smoke" and eff_branch == "a":
				spr.modulate = Color(0.55, 1.0, 0.62, 1.0)
			elif catalog_id == "m18_smoke" and eff_branch == "b":
				spr.modulate = Color(0.95, 0.95, 0.42, 1.0)
			elif catalog_id == "m26" and eff_branch == "a":
				spr.modulate = Color(1.0, 0.72, 0.45, 1.0)
	explosion_radius=configured_radius if configured_radius>0 else ExplosionHelper.compute_radius(damage)
	body_entered.connect(_on_body_entered)
	area_entered.connect(_on_area_entered)


func _physics_process(delta: float) -> void:
	if is_exploded:
		return

	if velocity.length_squared() > 0.0:
		velocity = velocity.move_toward(Vector2.ZERO, friction * delta)

	var step_vec := velocity * delta
	if game_cursor_destination.is_finite():
		var destination_delta:=game_cursor_destination-global_position
		step_vec=destination_delta.limit_length(_cursor_travel_speed*delta)
		velocity=step_vec/delta if delta>0. else Vector2.ZERO
	var world_2d := get_world_2d() if is_inside_tree() else null
	var space := world_2d.direct_space_state if world_2d else null
	if space and step_vec.length_squared() > 0.001:
		_ray_query.from = global_position
		_ray_query.to = global_position + step_vec
		_ray_query.collision_mask = 1 # Bounce off walls/objects
		_excluded_rids.clear()
		if is_instance_valid(source_owner) and source_owner is CollisionObject2D:_excluded_rids.append((source_owner as CollisionObject2D).get_rid())
		var launch_host:=_get_game_launch_host()
		if is_instance_valid(launch_host):_excluded_rids.append(launch_host.get_rid())
		_ray_query.exclude=_excluded_rids
		var hit := space.intersect_ray(_ray_query)
		if not hit.is_empty():
			var normal: Vector2 = hit.get("normal", -velocity.normalized())
			global_position = hit.position + normal * 2.0
			_bounce_with_normal(normal)
		else:
			global_position += step_vec
	else:
		global_position += step_vec

	if visual_root:
		if velocity.length_squared() > 0.0001:
			visual_root.rotation += velocity.length() * 0.03 * delta
		# Decorative sprite-only lift, leaving gameplay collisions on the map.
		if game_hand_arc and game_cursor_destination.is_finite():
			var progress:=1.-global_position.distance_to(game_cursor_destination)/maxf(1.,_cursor_initial_distance)
			visual_root.position.y=-sin(PI*clampf(progress,0.,1.))*_cursor_arc_height
		else:
			visual_root.position.y=0.

	current_timer += delta
	if current_timer >= fuse_time:
		explode()


func _get_game_launch_host()->CollisionObject2D:
	if not has_meta("game_launch_host"):return null
	var ref:Variant=get_meta("game_launch_host")
	return ref.get_ref() as CollisionObject2D if ref is WeakRef else null


func _on_body_entered(body: Node2D) -> void:
	if is_exploded or body == source_owner or body == _get_game_launch_host() or body.is_in_group("enemies"):
		return
	# Infected bodies never reflect the thrown game item; solid terrain and
	# other existing contact rules remain unchanged.
	var normal := (global_position - body.global_position).normalized()
	if normal == Vector2.ZERO:
		normal = -velocity.normalized()
	_bounce_with_normal(normal)


func _on_area_entered(_area: Area2D) -> void:
	pass


func _bounce_with_normal(normal: Vector2) -> void:
	game_cursor_destination=Vector2(INF,INF)
	if normal != Vector2.ZERO:
		velocity = velocity.bounce(normal) * 0.5
	else:
		velocity = -velocity * 0.5
	if velocity.length() < 25.0:
		velocity = Vector2.ZERO
	_play_bounce_sound()


func _play_bounce_sound() -> void:
	if velocity.length() < 30.0:
		return
	var now = Time.get_ticks_msec() / 1000.0
	if now - last_bounce_time < bounce_sound_cooldown:
		return
	last_bounce_time = now

	if is_inside_tree() and has_node("/root/SoundManager"):
		var sm = get_node("/root/SoundManager")
		sm.play_sound("Shot.Grenade.Bounce.wav", 0.6)


func _resolve_branch_id() -> String:
	if branch_snapshot_locked or not branch_id.is_empty():
		return branch_id
	if not is_instance_valid(source_owner):
		return ""
	var op_g = source_owner.get("operation_grenade")
	if op_g is WeaponBase and op_g.weapon_id == catalog_id and not op_g.branch_id.is_empty():
		branch_id = op_g.branch_id
		return branch_id
	var act = source_owner.get("active_weapon")
	if act is WeaponBase and act.weapon_id == catalog_id and not act.branch_id.is_empty():
		branch_id = act.branch_id
		return branch_id
	var ws = source_owner.get("weapons")
	if ws is Array:
		for w in ws:
			if w is WeaponBase and w.weapon_id == catalog_id and not w.branch_id.is_empty():
				branch_id = w.branch_id
				return branch_id
	return ""


func _attach_smoke_branch_aura(cloud: Node2D, eff_branch: String, aura_radius: float) -> void:
	if eff_branch != "a" and eff_branch != "b":
		return
	var owner_ref := source_owner
	var tick_timer := Timer.new()
	tick_timer.wait_time = 0.5
	tick_timer.one_shot = false
	tick_timer.autostart = true
	tick_timer.timeout.connect(func():
		if not is_instance_valid(cloud) or not cloud.is_inside_tree():
			return
		var nm := cloud.get_node_or_null("/root/NetworkManager")
		if nm and nm.is_client():
			return
		var tree := cloud.get_tree()
		if tree == null:
			return
		var r_sq := aura_radius * aura_radius
		if eff_branch == "a":
			for p in tree.get_nodes_in_group("players"):
				if not (p is Node2D) or not is_instance_valid(p) or bool(p.get("is_dead")):
					continue
				if cloud.global_position.distance_squared_to((p as Node2D).global_position) <= r_sq:
					if p.has_method("heal"):
						p.heal(4.0)
		elif eff_branch == "b":
			for e in tree.get_nodes_in_group("enemies"):
				if not (e is CreatureBase) or not is_instance_valid(e) or e.is_dead or e.get_meta("network_visual_puppet", false):
					continue
				if cloud.global_position.distance_squared_to(e.global_position) <= r_sq:
					var att: Node = owner_ref if is_instance_valid(owner_ref) else null
					e.take_damage_info(DamageSystem.make_hit(8.0, 0, DamageSystem.TYPE_CHEMICAL, att, DamageSystem.ZONE_BODY, Vector2.ZERO, Vector2.ZERO, false, DamageSystem.STATUS_SLOW, 1.2))
					e.apply_status(DamageSystem.STATUS_SLOW, 1.2, att)
	)
	cloud.add_child(tick_timer)


func explode() -> void:
	if is_exploded:
		return
	is_exploded = true

	if collision_shape:
		collision_shape.set_deferred("disabled", true)

	exploded.emit(self, global_position)
	var eff_branch := _resolve_branch_id()
	explosion_radius=configured_radius if configured_radius>0 else ExplosionHelper.compute_radius(damage)
	if catalog_id=="m18_smoke":
		# Smoke grenade is non-damaging. Its persistent game effect uses
		# an existing smoke texture and the documented 12-second duration.
		var cloud:=SMOKE_CLOUD_SCENE.instantiate() as Node2D
		if cloud and get_parent():
			if cloud is SmokeCloudEffect:
				cloud.duration=12.0*game_effect_time_mult
				cloud.start_scale=.50
				cloud.end_scale=explosion_radius*2.0/134.0
				cloud.hold_fraction=.72
				cloud.infected_disorientation=true
			if eff_branch == "a":
				cloud.modulate = Color(0.35, 0.95, 0.45, 1.0)
			elif eff_branch == "b":
				cloud.modulate = Color(0.85, 0.92, 0.25, 1.0)
			var upgrade_color:Color=game_effect_context.get("smoke_color",Color.TRANSPARENT)
			if upgrade_color.a>0.:cloud.modulate=upgrade_color
			get_parent().add_child(cloud)
			cloud.global_position=global_position
			_attach_smoke_branch_aura(cloud, eff_branch, explosion_radius)
		queue_free()
		return
	if catalog_id=="m34_wp":
		var fire:=EnvironmentFire.new()
		fire.fire_size=explosion_radius*.30
		fire.burn_duration=8.0*game_effect_time_mult
		if get_parent():
			get_parent().add_child(fire)
			fire.global_position=global_position
		var nm := get_node_or_null("/root/NetworkManager")
		if (nm == null or not nm.is_client()) and is_inside_tree() and get_tree() != null:
			var room:=get_tree().get_first_node_in_group("environment_reactive_room")
			if room:room.call_deferred("react_vegetation",global_position,explosion_radius,"fire")
	if catalog_id == "m26" and eff_branch == "a":
		cluster_explode = maxi(cluster_explode, 1)
	ExplosionHelper.detonate(
		self,
		global_position,
		damage,
		explosion_radius,
		source_owner if is_instance_valid(source_owner) else null,
		bigger_bang,
		cluster_explode,
		true,
		game_effect_context
	)

	queue_free()
