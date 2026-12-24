class_name FireballProjectile
extends "res://weapons/projectile_base.gd"

@export var explosion_scene: PackedScene = preload("res://effects/explosion_fx.tscn")
## AS2 CThing_Shot_FireBall.as:151: when mDamageMultiply is true (Devil clearing obstacles),
## applies CThing_Affect_DevilAttack (10000) which only affects objects (barrels/walls), NOT players/creatures.
@export var object_breaker: bool = false
var scorches_vegetation:bool=false
var _reaction_timer:float=0.0
var _flight_light:LocalLight
@export var object_breaker_damage: float = 10000.0


func _init() -> void:
	# AS2 CThing_Shot_FireBall.as: tSpeed = 0.15 cells/tick (120 px/s), accelerates * 1.02 per tick
	# Devil mAttackDamage = 50
	speed = 120.0
	damage = 50.0
	lifetime = 2.5
	knockback_strength = 240.0


func _ready() -> void:
	super._ready()
	_flight_light=LocalLight.attach(self,Color(1.0,.43,.13),65.0,.62)


func _apply_damage_to_target(target: Node2D) -> void:
	has_hit = true
	var is_destructible_object := (
		target.is_in_group("objects")
		or target.is_in_group("barrels")
		or target.is_in_group("fake_walls")
	)

	if object_breaker:
		if is_destructible_object and target.has_method("take_damage"):
			target.take_damage(object_breaker_damage, source_owner, Vector2.ZERO)
	else:
		# AS2 State_BulletHit: knockback scales with damage (~240 px/s minimum)
		var kb_mag := maxf(knockback_strength, maxf(damage * 4.0, 240.0))
		var kb := direction * kb_mag
		if target.has_method("take_damage"):
			target.take_damage(damage, source_owner, kb)

	hit_target.emit(target, global_position)
	_spawn_hit_effect()
	queue_free()


func _physics_process(delta: float) -> void:
	if not has_hit:
		speed *= pow(1.02, delta * 25.0)
	super._physics_process(delta)
	if scorches_vegetation and not get_meta("is_visual_only",false):
		_reaction_timer-=delta
		if _reaction_timer<=0:
			_reaction_timer=.12
			var room:=get_tree().get_first_node_in_group("environment_reactive_room")
			if room:
				room.call_deferred("react_vegetation",global_position,36.0,"fire")
	if _flight_light:_flight_light.energy=.58+sin(current_lifetime*21.0)*.10
	var spr = get_node_or_null("VisualRoot/Sprite2D")
	if spr:
		spr.rotation += delta * 12.0


func _spawn_hit_effect() -> void:
	_spawn_small_explosion()


func _spawn_hit_wall_effect() -> void:
	_spawn_small_explosion()


func _spawn_small_explosion() -> void:
	if explosion_scene and is_inside_tree():
		var fx = explosion_scene.instantiate() as ExplosionFX
		if fx:
			fx.max_radius = 28.0
			fx.duration = 0.35
			fx.particle_count = 14
			fx.global_position = global_position
			var parent_node = get_parent()
			if parent_node:
				parent_node.add_child(fx)
			else:
				get_tree().root.add_child(fx)
