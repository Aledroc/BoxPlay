class_name WeaponFakeWall
extends WeaponBase

@export var deploy_distance: float = 24.0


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
	var query := PhysicsShapeQueryParameters2D.new()
	var rect := RectangleShape2D.new()
	rect.size = Vector2(20, 20)
	query.shape = rect
	query.transform = Transform2D(0.0, pos)
	query.collision_mask = 1 # Walls / Barrels / FakeWalls
	var hits := get_world_2d().direct_space_state.intersect_shape(query, 4)
	return not hits.is_empty()


func _play_fire_sound() -> void:
	if is_inside_tree() and has_node("/root/SoundManager"):
		var sm = get_node("/root/SoundManager")
		sm.play_sound("Object.Barrel.Place.wav", 1.0)
