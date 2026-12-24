class_name Barrel
extends StaticBody2D

const ExplosionHelper = preload("res://weapons/explosion_helper.gd")

signal exploded(barrel: Barrel, pos: Vector2)
signal damaged(barrel: Barrel, amount: float)

@export var max_health: float = 1.0 # AS2 CThing_Object_Barrel: mLife = 1
@export var damage: float = 100.0 # Room barrel = 100, Player-placed barrel = 150
@export var explosion_radius: float = 64.0 # AS2: 2 + max(damage - 100, 0) * 0.005 cells

var health: float = 1.0
var is_exploded: bool = false
var visual_replica:=false
var source_owner: Node2D = null
var bigger_bang: int = 0
var cluster_explode: int = 0
var _owner_collision_grace: bool = false

@onready var collision_shape: CollisionShape2D = get_node_or_null("CollisionShape2D")
@onready var visual_root: Node2D = get_node_or_null("VisualRoot")


func _init() -> void:
	health = max_health


func _ready() -> void:
	health = max_health
	explosion_radius = ExplosionHelper.compute_radius(damage)
	add_to_group("objects")
	add_to_group("barrels")
	var art:=get_node_or_null("VisualRoot/Sprite2D") as Sprite2D
	if art and visual_root:GameGroundShadow.attach(visual_root,art,"barrel",-2)

	if source_owner and is_instance_valid(source_owner) and global_position.distance_to(source_owner.global_position) < 26.0:
		add_collision_exception_with(source_owner)
		_owner_collision_grace = true


func _physics_process(_delta: float) -> void:
	if _owner_collision_grace:
		if not is_instance_valid(source_owner) or global_position.distance_to(source_owner.global_position) >= 28.0:
			if is_instance_valid(source_owner):
				remove_collision_exception_with(source_owner)
			_owner_collision_grace = false


func take_damage(amount: float, attacker: Node = null, _knockback: Vector2 = Vector2.ZERO) -> void:
	if visual_replica or is_exploded:
		return

	if attacker is Node2D and source_owner == null:
		source_owner = attacker

	health = maxf(0.0, health - amount)
	damaged.emit(self, amount)

	if health <= 0.0:
		explode()


func explode() -> void:
	if visual_replica or is_exploded:
		return
	is_exploded = true

	if collision_shape:
		collision_shape.set_deferred("disabled", true)

	_sync_object_upgrades()
	explosion_radius = ExplosionHelper.compute_radius(damage)
	exploded.emit(self, global_position)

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


func _sync_object_upgrades() -> void:
	if not is_inside_tree() or not get_tree() or not get_tree().current_scene:
		return
	var scene := get_tree().current_scene
	if "upgrade_manager" in scene and scene.upgrade_manager and is_instance_valid(scene.upgrade_manager):
		var props: Dictionary = scene.upgrade_manager.get_object_upgrades("barrel")
		if props.get("BiggerBang", false):
			bigger_bang = maxi(bigger_bang, 2)
		elif props.get("BigBang", false):
			bigger_bang = maxi(bigger_bang, 1)
		if props.get("ClusterExplode", false):
			cluster_explode = maxi(cluster_explode, 1)
