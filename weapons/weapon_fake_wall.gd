class_name WeaponFakeWall
extends WeaponBase

@export var deploy_distance: float = 24.0
var _block_query: PhysicsShapeQueryParameters2D = null
var _block_shape: RectangleShape2D = null


func _init() -> void:
	# AS2 CThing_Weapon_FakeWall.as: mFireRate = 1 (0.04s), mTotalAmmo = 5, mDamage = 100
	weapon_id = "fake_wall"
	weapon_name = "Wall"
	damage = 100.0
	fire_rate = 1.0
	cooldown_time = 1.0 / LOGIC_FPS
	is_auto = false
	max_ammo = 5
	ammo = 5
	projectile_scene = preload("res://objects/fake_wall.tscn")


func _spawn_projectiles(from_pos: Vector2, direction: Vector2) -> bool:
	if not projectile_scene:
		return false

	var spawn_pos := from_pos + direction.normalized() * deploy_distance
	if _is_cell_blocked(spawn_pos):
		return false

	var wall = projectile_scene.instantiate()
	wall.global_position = spawn_pos
	if "source_owner" in wall:
		wall.source_owner = weapon_owner

	_add_projectile_to_world(wall)
	return true


func _is_cell_blocked(pos: Vector2) -> bool:
	if not is_inside_tree() or not get_world_2d() or not get_world_2d().direct_space_state:
		return false
	if _block_query == null:
		_block_shape = RectangleShape2D.new()
		_block_shape.size = Vector2(20, 20)
		_block_query = PhysicsShapeQueryParameters2D.new()
		_block_query.shape = _block_shape
		_block_query.collision_mask = 1 # Walls / Barrels / FakeWalls
	_block_query.transform = Transform2D(0.0, pos)
	var hits := get_world_2d().direct_space_state.intersect_shape(_block_query, 4)
	return not hits.is_empty()


func _play_fire_sound() -> void:
	if is_inside_tree() and has_node("/root/SoundManager"):
		var sm = get_node("/root/SoundManager")
		sm.play_sound("Object.Barrel.Place.wav", 1.0)
