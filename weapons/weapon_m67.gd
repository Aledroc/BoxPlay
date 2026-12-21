class_name WeaponM67
extends WeaponBase

## M67 recoilless rifle (via equipment stratagem).
## Heavy armor-piercing explosive rocket, long reload.


func _init() -> void:
	weapon_id = "m67"
	weapon_name = "M67"
	damage = 400.0
	fire_rate = 50.0 # 2.0s reload
	cooldown_time = 2.0
	is_auto = false
	max_ammo = 6
	ammo = 6
	range_px = 16.0 * CELL_SIZE_PX
	projectile_scene = preload("res://weapons/rocket_projectile.tscn")


func _spawn_projectiles(from_pos: Vector2, direction: Vector2) -> bool:
	if not projectile_scene:
		return false

	var proj = projectile_scene.instantiate()
	if "damage" in proj:
		proj.damage = damage
	if "direction" in proj:
		proj.direction = direction.normalized()
	if "speed" in proj:
		proj.speed = 600.0
	if "bigger_bang" in proj:
		proj.bigger_bang = maxi(bigger_bang, 1)
	if "cluster_explode" in proj:
		proj.cluster_explode = cluster_explode
	proj.global_position = from_pos
	if "source_owner" in proj:
		proj.source_owner = weapon_owner

	_add_projectile_to_world(proj)
	return true


func _play_fire_sound() -> void:
	if is_inside_tree() and has_node("/root/SoundManager"):
		var sm = get_node("/root/SoundManager")
		sm.play_sound("Weapon.Rocket.Fire.wav", 1.0)
