class_name WeaponM60
extends WeaponBase

## M60 "Pig" heavy machine gun (via equipment stratagem).
## High capacity belt (100 rounds), auto fire, slight spread.

@export var max_inaccuracy_deg: float = 3.5


func _init() -> void:
	weapon_id = "m60"
	weapon_name = "M60"
	weapon_category=WeaponData.CAT_HEAVY
	penetration=int(WeaponData.get_weapon(weapon_id).get("penetration",0))
	damage = 42.0
	fire_rate = 3.0 # 3 frames at 25 FPS = 0.12s
	cooldown_time = 3.0 / LOGIC_FPS
	is_auto = true
	max_ammo = 150
	ammo = 150
	spread_angle = deg_to_rad(max_inaccuracy_deg)
	range_px = 10.0 * CELL_SIZE_PX
	projectile_scene = preload("res://weapons/bullet.tscn")


func _spawn_projectiles(from_pos: Vector2, direction: Vector2) -> bool:
	if not projectile_scene:
		return false

	var spread_deg := randf_range(-max_inaccuracy_deg, max_inaccuracy_deg)
	var final_dir := Vector2.from_angle(direction.angle() + deg_to_rad(spread_deg))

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
		proj.speed = 820.0

	_add_projectile_to_world(proj)
	return true


func _play_fire_sound() -> void:
	if is_inside_tree() and has_node("/root/SoundManager"):
		var sm = get_node("/root/SoundManager")
		sm.play_sound("Weapon.UZI.Fire.wav", 0.9)
