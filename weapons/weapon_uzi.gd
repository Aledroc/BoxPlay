class_name WeaponUZI
extends WeaponBase

@export var max_inaccuracy_deg: float = 0.0 # AS2 CThing_Weapon_UZI fires straight along tAngle


func _init() -> void:
	weapon_id = "uzi"
	weapon_name = "UZI"
	damage = 35.0
	fire_rate = 4.0 # 4 frames at 25 FPS = 0.16s
	cooldown_time = 4.0 / LOGIC_FPS
	is_auto = true
	mag_size = 30
	mag_count = 9
	reload_time = 1.4
	max_ammo = 270
	ammo = 270
	range_px = 8.0 * CELL_SIZE_PX # AS2 mRange = 8 cells (256 px)
	projectile_scene = preload("res://weapons/bullet.tscn")


func _spawn_projectiles(from_pos: Vector2, direction: Vector2) -> bool:
	if not projectile_scene:
		return false

	var spread_deg = randf_range(-max_inaccuracy_deg, max_inaccuracy_deg)
	var final_angle = direction.angle() + deg_to_rad(spread_deg)
	var final_dir = Vector2.from_angle(final_angle)

	var proj = projectile_scene.instantiate()
	if "damage" in proj:
		proj.damage = damage
	if "direction" in proj:
		proj.direction = final_dir
	if "max_range" in proj:
		proj.max_range = range_px
	proj.global_position = from_pos
	if "source_owner" in proj:
		proj.source_owner = weapon_owner
	if "speed" in proj:
		proj.speed = 750.0

	_add_projectile_to_world(proj)
	return true


func _play_fire_sound() -> void:
	if is_inside_tree() and has_node("/root/SoundManager"):
		var sm = get_node("/root/SoundManager")
		sm.play_sound("Weapon.UZI.Fire.wav", 0.7)
