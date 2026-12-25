class_name GrenadeProjectile
extends Area2D

const ExplosionHelper = preload("res://weapons/explosion_helper.gd")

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
var configured_radius:=0.0
var game_effect_time_mult:=1.0

@onready var visual_root: Node2D = get_node_or_null("VisualRoot")
@onready var collision_shape: CollisionShape2D = get_node_or_null("CollisionShape2D")


func _ready() -> void:
	top_level = true
	velocity = direction.normalized() * speed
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
	explosion_radius=configured_radius if configured_radius>0 else ExplosionHelper.compute_radius(damage)
	body_entered.connect(_on_body_entered)
	area_entered.connect(_on_area_entered)


func _physics_process(delta: float) -> void:
	if is_exploded:
		return

	if velocity.length() > 0.0:
		velocity = velocity.move_toward(Vector2.ZERO, friction * delta)

	var step_vec := velocity * delta
	if is_inside_tree() and get_world_2d() and get_world_2d().direct_space_state and step_vec.length_squared() > 0.001:
		var query := PhysicsRayQueryParameters2D.create(global_position, global_position + step_vec)
		query.collision_mask = 1 # Bounce off walls/objects
		var excluded:Array[RID]=[]
		if is_instance_valid(source_owner) and source_owner is CollisionObject2D:excluded.append((source_owner as CollisionObject2D).get_rid())
		var launch_host:=_get_game_launch_host()
		if is_instance_valid(launch_host):excluded.append(launch_host.get_rid())
		query.exclude=excluded
		var hit := get_world_2d().direct_space_state.intersect_ray(query)
		if not hit.is_empty():
			var normal: Vector2 = hit.get("normal", -velocity.normalized())
			global_position = hit.position + normal * 2.0
			_bounce_with_normal(normal)
		else:
			global_position += step_vec
	else:
		global_position += step_vec

	if visual_root:
		visual_root.rotation += velocity.length() * 0.03 * delta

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


func explode() -> void:
	if is_exploded:
		return
	is_exploded = true

	if collision_shape:
		collision_shape.set_deferred("disabled", true)

	exploded.emit(self, global_position)
	explosion_radius=configured_radius if configured_radius>0 else ExplosionHelper.compute_radius(damage)
	if catalog_id=="m18_smoke":
		# Smoke grenade is non-damaging. Its persistent game effect uses
		# an existing smoke texture and the documented 12-second duration.
		var cloud:=load("res://effects/smoke_cloud.tscn").instantiate() as Node2D
		if cloud and get_parent():
			if cloud is SmokeCloudEffect:
				cloud.duration=12.0*game_effect_time_mult
				cloud.start_scale=.50
				cloud.end_scale=explosion_radius*2.0/134.0
				cloud.hold_fraction=.72
				cloud.infected_disorientation=true
			get_parent().add_child(cloud)
			cloud.global_position=global_position
		queue_free()
		return
	if catalog_id=="m34_wp":
		var fire:=EnvironmentFire.new()
		fire.fire_size=explosion_radius*.30
		fire.burn_duration=8.0*game_effect_time_mult
		if get_parent():
			get_parent().add_child(fire)
			fire.global_position=global_position
		var room:=get_tree().get_first_node_in_group("environment_reactive_room")
		if room:room.call_deferred("react_vegetation",global_position,explosion_radius,"fire")
	ExplosionHelper.detonate(
		self,
		global_position,
		damage,
		explosion_radius,
		source_owner,
		bigger_bang,
		cluster_explode,
		true
	)

	queue_free()
