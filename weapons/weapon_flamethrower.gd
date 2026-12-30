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

	var is_napalm := branch_id == "a"
	var is_blue_flame := branch_id == "b"
	var flame_tint := tracer_color
	if is_blue_flame:
		flame_tint = Color(0.25, 0.78, 1.0, 1.0)
	elif is_napalm:
		flame_tint = Color(1.0, 0.28, 0.08, 1.0)

	var base_angle := direction.angle()
	var mult:float=weapon_owner.get_spread_multiplier() if is_instance_valid(weapon_owner) and weapon_owner.has_method("get_spread_multiplier") else 1.
	var arc:float=spread_angle*mult
	for i in range(pellets_per_tick):
		var offset:=randf_range(-arc,arc)
		var proj = projectile_scene.instantiate()
		if proj is FireballProjectile:
			proj.scorches_vegetation=true
			proj.localized_hits=true
			proj.projectile_visual_id=weapon_id
			proj.blue_jet=is_blue_flame
		if "damage" in proj:
			if is_blue_flame:
				proj.damage = damage * 1.35
			elif is_napalm:
				proj.damage = damage * 1.15
			else:
				proj.damage = damage
		if "direction" in proj:
			proj.direction = Vector2.from_angle(base_angle + offset)
		if "speed" in proj:
			proj.speed = 360.0 if is_napalm else 320.0
		if "lifetime" in proj:
			proj.lifetime = 0.62 if is_napalm else 0.45
		if "max_range" in proj:
			proj.max_range = range_px * 1.35 if is_napalm else range_px
		if "tracer_color" in proj and flame_tint.a > 0.01:
			proj.tracer_color = flame_tint
		if "burn_on_hit" in proj:
			proj.burn_on_hit = true
		if "poison_on_hit" in proj:
			proj.poison_on_hit = poison_on_hit
		if "knockback_mult" in proj:
			proj.knockback_mult = knockback_mult
		if "penetration_bonus" in proj:
			proj.penetration_bonus = penetration_bonus + (1 if is_blue_flame else 0)
		proj.global_position = from_pos
		if "source_owner" in proj:
			proj.source_owner = weapon_owner
		if flame_tint.a > 0.01:
			var spr := proj.get_node_or_null("VisualRoot/Sprite2D") as Sprite2D
			if spr:
				spr.modulate = Color(flame_tint.r, flame_tint.g, flame_tint.b, 1.0)
			else:
				proj.modulate = Color(flame_tint.r, flame_tint.g, flame_tint.b, 1.0)
		_add_projectile_to_world(proj)
		if is_blue_flame and "penetration" in proj:
			proj.penetration = clampi(maxi(penetration, 2) + 2, DamageSystem.ARMOR_NONE, DamageSystem.ARMOR_FORTIFIED)
		if flame_tint.a > 0.01 and proj is FireballProjectile and is_instance_valid(proj._flight_light):
			proj._flight_light.color = Color(flame_tint.r, flame_tint.g, flame_tint.b, 1.0)
	return true


func _spawn_visual_flash(pos: Vector2, dir: Vector2) -> void:
	var flash_tint := tracer_color
	if branch_id == "b":
		flash_tint = Color(0.25, 0.78, 1.0, 1.0)
	elif branch_id == "a":
		flash_tint = Color(1.0, 0.32, 0.08, 1.0)
	if flash_tint.a <= 0.01:
		super._spawn_visual_flash(pos, dir)
		return
	if not is_inside_tree() or not get_tree().current_scene or is_silent or external_visual_flash:
		return
	var root := get_tree().current_scene
	var fx := MuzzleFlashEffect.new()
	fx.weapon_type = "uzi"
	fx.set_tint(flash_tint)
	if weapon_owner is PlayerEntity:
		fx.follow_actor_visual(weapon_owner, weapon_id)
	root.add_child(fx)
	fx.global_position = pos
	fx.rotation = dir.angle()
	fx.sync_actor_visual()


func _play_fire_sound() -> void:
	if is_inside_tree() and has_node("/root/SoundManager"):
		var sm = get_node("/root/SoundManager")
		sm.play_sound("Weapon.flamethrower_m2a1.Fire.wav",0.51,.06)
