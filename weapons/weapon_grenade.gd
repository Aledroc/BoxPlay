class_name WeaponGrenade
extends WeaponBase


func _init() -> void:
	# AS2 CThing_Weapon_Grenade.as: mFireRate = 12 (0.48s), mTotalAmmo = 20, mDamage = 150, mRange = 6
	weapon_id = "grenade"
	weapon_name = "Grenade"
	damage = 150.0
	fire_rate = 12.0
	cooldown_time = 12.0 / LOGIC_FPS
	is_auto = false
	max_ammo = 20
	ammo = 20
	range_px = 6.0 * CELL_SIZE_PX
	projectile_scene = preload("res://weapons/grenade_projectile.tscn")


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
		sm.play_sound("CLICK.wav", 0.8)
