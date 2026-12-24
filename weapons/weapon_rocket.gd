class_name WeaponRocket
extends WeaponBase


func _init() -> void:
	# AS2 CThing_Weapon_Rocket.as: mFireRate = 12 (0.48s), mTotalAmmo = 20, mDamage = 250
	weapon_id = "rocket"
	weapon_name = "Rocket"
	damage = 250.0
	fire_rate = 12.0
	cooldown_time = 12.0 / LOGIC_FPS
	is_auto = false
	mag_size = 4
	mag_count = 6
	reload_time = 2.2
	max_ammo = 24
	ammo = 24
	projectile_scene = preload("res://weapons/rocket_projectile.tscn")


func _spawn_projectiles(from_pos: Vector2, direction: Vector2) -> bool:
	if not projectile_scene:
		return false

	var proj = projectile_scene.instantiate()
	if "damage" in proj:
		proj.damage = damage
	if "direction" in proj:
		proj.direction = direction.normalized()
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
		sm.play_sound("Weapon.Rocket.Fire.wav", 1.0)
