class_name WeaponFlamethrower
extends WeaponBase

## M2A1 Flamethrower (via equipment stratagem).
## Short-range cone of fast-decaying fireball projectiles.

@export var cone_spread_deg: float = 14.0
@export var pellets_per_tick: int = 2


func _init() -> void:
	weapon_id = "flamethrower_m2a1"
	weapon_name = "M2A1 Flamethrower"
	damage = 18.0
	fire_rate = 2.0 # 0.08s
	cooldown_time = 2.0 / LOGIC_FPS
	is_auto = true
	max_ammo = 180
	ammo = 180
	spread_angle = deg_to_rad(cone_spread_deg)
	range_px = 180.0
	projectile_scene = preload("res://weapons/fireball_projectile.tscn")


func _spawn_projectiles(from_pos: Vector2, direction: Vector2) -> bool:
	if not projectile_scene:
		return false

	var base_angle := direction.angle()
	for i in range(pellets_per_tick):
		var offset := deg_to_rad(randf_range(-cone_spread_deg, cone_spread_deg))
		var proj = projectile_scene.instantiate()
		if proj is FireballProjectile:
			proj.scorches_vegetation=true
		if "damage" in proj:
			proj.damage = damage
		if "direction" in proj:
			proj.direction = Vector2.from_angle(base_angle + offset)
		if "speed" in proj:
			proj.speed = 320.0
		if "lifetime" in proj:
			proj.lifetime = 0.45
		if "max_range" in proj:
			proj.max_range = range_px
		proj.global_position = from_pos
		if "source_owner" in proj:
			proj.source_owner = weapon_owner
		_add_projectile_to_world(proj)
	return true


func _play_fire_sound() -> void:
	if is_inside_tree() and has_node("/root/SoundManager"):
		var sm = get_node("/root/SoundManager")
		sm.play_sound("Weapon.flamethrower_m2a1.Fire.wav",0.51,.06)
