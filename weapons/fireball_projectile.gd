class_name FireballProjectile
extends "res://weapons/projectile_base.gd"

const FLAME_JET_SCRIPT := preload("res://effects/flame_jet.gd")
const FLARE_GLOB_TEX: Texture2D = preload("res://assets/effects/flare_glob.svg")

@export var explosion_scene: PackedScene = preload("res://effects/explosion_fx.tscn")
## AS2 CThing_Shot_FireBall.as:151: when mDamageMultiply is true (Devil clearing obstacles),
## applies CThing_Affect_DevilAttack (10000) which only affects objects (barrels/walls), NOT players/creatures.
@export var object_breaker: bool = false
var scorches_vegetation:bool=false
var _reaction_timer:float=0.0
var _flight_light:LocalLight
@export var object_breaker_damage: float = 10000.0
var _tongue_poly: PackedVector2Array = PackedVector2Array([Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO])
@onready var _sprite: Sprite2D = get_node_or_null("VisualRoot/Sprite2D")


var flare_visual:=false
var blue_jet:=false

func _draw() -> void:
	if projectile_visual_id!="flamethrower_m2a1":return
	# Moving tongues overlap neighbouring shots. Never extend behind the
	# launch point or ahead of the simulated projectile.
	var length:=minf(distance_traveled,67.)
	if length<2.:return
	var tail:=Vector2(-length,0)
	var r:=minf(13.,2.+distance_traveled*.08)
	var fade:=1.-smoothstep(lifetime*.72,lifetime,current_lifetime)
	var palette:=FLAME_JET_SCRIPT.BLUE if blue_jet else FLAME_JET_SCRIPT.HOT
	for i in 4:
		var w:=r*(1.-i*.22)
		var sway:=sin(current_lifetime*28.+rotation*41.)*w*.4
		var point:=Vector2(-i*.04*length,sway)
		var ink:Color=palette[i+2]
		_tongue_poly[0] = tail
		_tongue_poly[1] = Vector2(-length * 0.45, -w * 0.58)
		_tongue_poly[2] = Vector2(-length * 0.24, -w + sway)
		_tongue_poly[3] = point
		_tongue_poly[4] = Vector2(-length * 0.32, w + sway)
		_tongue_poly[5] = Vector2(-length * 0.53, w * 0.38)
		draw_colored_polygon(_tongue_poly, Color(ink, fade * 0.87))


func _init() -> void:
	# AS2 CThing_Shot_FireBall.as: tSpeed = 0.15 cells/tick (120 px/s), accelerates * 1.02 per tick
	# Devil mAttackDamage = 50
	speed = 120.0
	damage = 50.0
	lifetime = 2.5
	knockback_strength = 240.0


func _ready() -> void:
	super._ready()
	if projectile_visual_id=="flamethrower_m2a1":
		if _sprite:
			_sprite.hide()
	_flight_light=LocalLight.attach(self,Color(1.0,.92,.54) if flare_visual else Color(1.0,.43,.13),95.0 if flare_visual else 65.0,.62)
	if flare_visual:
		if FLARE_GLOB_TEX and _sprite:_sprite.texture=FLARE_GLOB_TEX;_sprite.scale=Vector2.ONE*.22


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
	elif scorches_vegetation and target is CreatureBase:
		target.take_damage_info(DamageSystem.make_hit(damage,penetration,DamageSystem.TYPE_FIRE,source_owner,DamageSystem.ZONE_BODY,direction,Vector2.ZERO,true,&"burn"))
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
	if projectile_visual_id=="flamethrower_m2a1":queue_redraw()
	if scorches_vegetation and not get_meta("is_visual_only",false):
		_reaction_timer-=delta
		if _reaction_timer<=0:
			_reaction_timer=.12
			var room:=get_tree().get_first_node_in_group("environment_reactive_room")
			if room:
				room.call_deferred("react_vegetation",global_position,36.0,"fire")
	if _flight_light:_flight_light.energy=.58+sin(current_lifetime*21.0)*.10
	if _sprite:
		_sprite.rotation += delta * 12.0


func _spawn_hit_effect() -> void:
	_spawn_small_explosion()


func _spawn_hit_wall_effect() -> void:
	_spawn_small_explosion()


func _expire()->void:
	if flare_visual:_spawn_fallen_flare()
	super._expire()

func _spawn_fallen_flare()->void:
	if not is_inside_tree() or not get_parent():return
	var glow:=Node2D.new()
	get_parent().add_child(glow)
	glow.global_position=global_position
	var art:=Sprite2D.new()
	art.texture=load("res://assets/effects/flare_glob.svg") as Texture2D
	art.scale=Vector2.ONE*.23
	glow.add_child(art)
	LocalLight.attach(glow,Color(1.0,.87,.48),160,1.15)
	get_tree().create_timer(12.0).timeout.connect(func():if is_instance_valid(glow):glow.queue_free())

func _spawn_small_explosion() -> void:
	if flare_visual:_spawn_fallen_flare()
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
