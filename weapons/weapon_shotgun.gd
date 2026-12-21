class_name WeaponShotgun
extends WeaponBase

# AS2 CThing_Weapon_Shotgun.as:
# mFireRate = 12 (0.48s), mTotalAmmo = 20, mDamage = 51, mRange = 7 cells (224 px)
# mWideShot = 0 -> 3 pellets (step 1.25 deg), mWideShot = 1 -> 5 pellets (step 2.5 deg), mWideShot = 2 -> 5 pellets (step 3.75 deg)
@export var spread_step_deg: float = 1.25


func _init() -> void:
	weapon_id = "shotgun"
	weapon_name = "Shotgun"
	damage = 51.0
	fire_rate = 12.0
	cooldown_time = 12.0 / LOGIC_FPS
	is_auto = false
	mag_size = 6
	mag_count = 6
	reload_time = 1.6
	max_ammo = 36
	ammo = 36
	range_px = 7.0 * CELL_SIZE_PX
	projectile_scene = preload("res://weapons/bullet.tscn")


func _spawn_projectiles(from_pos: Vector2, direction: Vector2) -> bool:
	if not projectile_scene:
		return false

	var base_angle := direction.angle()
	var step := spread_step_deg * float(wide_shot + 1)
	var pairs := 1 if wide_shot == 0 else 2
	var angles: Array[float] = [base_angle]
	for i in range(1, pairs + 1):
		var offset := deg_to_rad(step * float(i))
		angles.append(base_angle - offset)
		angles.append(base_angle + offset)

	for ang in angles:
		var pellet_dir := Vector2.from_angle(ang)
		var proj = projectile_scene.instantiate()
		if "damage" in proj:
			proj.damage = damage
		if "direction" in proj:
			proj.direction = pellet_dir
		if "max_range" in proj:
			proj.max_range = range_px
		proj.global_position = from_pos
		if "source_owner" in proj:
			proj.source_owner = weapon_owner
		if "speed" in proj:
			proj.speed = 650.0
		_add_projectile_to_world(proj)
	return true


func _play_fire_sound() -> void:
	if is_inside_tree() and has_node("/root/SoundManager"):
		var sm = get_node("/root/SoundManager")
		sm.play_sound("Weapon.ShotGun.Fire.wav", 0.9)
