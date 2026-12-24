class_name FakeWall
extends StaticBody2D

signal damaged(wall: FakeWall, amount: float)
signal destroyed(wall: FakeWall, pos: Vector2)

# AS2 CThing_Object_Wall.as: mMaxLife = mLife = 1000
@export var max_health: float = 1000.0

var health: float = 1000.0
var is_destroyed: bool = false
var source_owner: Node2D = null
var _owner_collision_grace: bool = false

@onready var collision_shape: CollisionShape2D = get_node_or_null("CollisionShape2D")
@onready var visual_root: Node2D = get_node_or_null("VisualRoot")


func _init() -> void:
	health = max_health


func _ready() -> void:
	health = max_health
	add_to_group("walls")
	add_to_group("objects")
	add_to_group("fake_walls")
	var art:=get_node_or_null("VisualRoot/Sprite2D") as Sprite2D
	if art and visual_root:GameGroundShadow.attach(visual_root,art,"sandbags",-2)

	if source_owner and is_instance_valid(source_owner) and global_position.distance_to(source_owner.global_position) < 28.0:
		add_collision_exception_with(source_owner)
		_owner_collision_grace = true


func _physics_process(_delta: float) -> void:
	if _owner_collision_grace:
		if not is_instance_valid(source_owner) or global_position.distance_to(source_owner.global_position) >= 30.0:
			if is_instance_valid(source_owner):
				remove_collision_exception_with(source_owner)
			_owner_collision_grace = false


func take_damage(amount: float, attacker: Node = null, _knockback: Vector2 = Vector2.ZERO) -> void:
	if is_destroyed:
		return

	if attacker is Node2D and source_owner == null:
		source_owner = attacker

	health = maxf(0.0, health - amount)
	damaged.emit(self, amount)

	_update_damage_visual()

	if health <= 0.0:
		destroy()


func destroy() -> void:
	if is_destroyed:
		return
	is_destroyed = true

	if collision_shape:
		collision_shape.set_deferred("disabled", true)

	destroyed.emit(self, global_position)

	queue_free()


func _update_damage_visual() -> void:
	if visual_root:
		var ratio = health / maxf(max_health, 1.0)
		visual_root.modulate = Color(1.0, ratio, ratio, 1.0)
