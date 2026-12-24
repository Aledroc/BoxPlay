class_name WeaponPistol
extends WeaponBase


func _init() -> void:
	weapon_id = "pistol"
	weapon_name = "Pistol"
	damage = 24.0
	fire_rate = 8.0 # 8 frames at 25 FPS = 0.32s
	cooldown_time = 8.0 / LOGIC_FPS
	is_auto = false
	mag_size = 12
	mag_count = 12
	reload_time = 1.1
	max_ammo = 144
	ammo = 144
	range_px = 8.0 * CELL_SIZE_PX # AS2 mRange = 8 cells (256 px)
	projectile_scene = preload("res://weapons/bullet.tscn")


func _play_fire_sound() -> void:
	if is_inside_tree() and has_node("/root/SoundManager"):
		var sm = get_node("/root/SoundManager")
		sm.play_sound("Weapon.Pistol.Fire.wav", 0.8)
