class_name WeaponMine
extends WeaponBase

@export var deploy_distance: float = 16.0


func _init() -> void:
	# AS2 CThing_Weapon_Mine.as: mFireRate = 1 (0.04s), mTotalAmmo = 10, mDamage = 100
	weapon_id = "mine"
	weapon_name = "Mine"
	damage = 100.0
	fire_rate = 1.0
	cooldown_time = 1.0 / LOGIC_FPS
	is_auto = false
	max_ammo = 10
	ammo = 10
	projectile_scene = preload("res://objects/mine.tscn")


func _spawn_projectiles(from_pos: Vector2, direction: Vector2) -> bool:
	if not projectile_scene:
		return false

	var spawn_pos := from_pos + direction.normalized() * deploy_distance
	var mine = projectile_scene.instantiate()
	mine.global_position = spawn_pos
	if "damage" in mine:
		mine.damage = damage
		mine.explosion_radius = 64.0 + maxf(damage - 100.0, 0.0) * 0.005 * CELL_SIZE_PX
	if "bigger_bang" in mine:
		mine.bigger_bang = bigger_bang
	if "cluster_explode" in mine:
		mine.cluster_explode = cluster_explode
	if "source_owner" in mine:
		mine.source_owner = weapon_owner

	_add_projectile_to_world(mine)
	return true


func _play_fire_sound() -> void:
	if is_inside_tree() and has_node("/root/SoundManager"):
		var sm = get_node("/root/SoundManager")
		sm.play_sound("Weapon.Mine.Place.wav", 1.0)
