class_name WeaponM79
extends WeaponBase

## M79 "Thumper" grenade launcher (via equipment stratagem).
## Single-shot explosive grenade with fast launch and short fuse.


func _init() -> void:
	weapon_id = "m79"
	weapon_name = "M79"
	damage = 180.0
	fire_rate = 30.0 # 1.2s reload between shots
	cooldown_time = 1.2
	is_auto = false
	max_ammo = 15
	ammo = 15
	range_px = 10.0 * CELL_SIZE_PX
	projectile_scene = preload("res://weapons/grenade_projectile.tscn")


func _spawn_projectiles(from_pos: Vector2, direction: Vector2) -> bool:
	if not projectile_scene:
		return false

	var proj = projectile_scene.instantiate()
	if "damage" in proj:
		proj.damage = damage
	if "direction" in proj:
		proj.direction = direction.normalized()
	if "speed" in proj:
		proj.speed = 520.0
	if "fuse_time" in proj:
		proj.fuse_time = 0.75
	if "bigger_bang" in proj:
		proj.bigger_bang = bigger_bang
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
		sm.play_sound("Weapon.ShotGun.Fire.wav", 0.9)
