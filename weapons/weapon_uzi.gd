class_name WeaponUZI
extends WeaponBase

@export var max_inaccuracy_deg: float = 4.0 # Arcade dispersion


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
	spread_angle = deg_to_rad(max_inaccuracy_deg)
	range_px = 8.0 * CELL_SIZE_PX # AS2 mRange = 8 cells (256 px)
	set_game_action_scene("res://weapons/bullet.tscn")


func _spawn_projectiles(from_pos: Vector2, direction: Vector2) -> bool:
	if not _ensure_game_action_scene():
		return false

	var mult:float=weapon_owner.get_spread_multiplier() if is_instance_valid(weapon_owner) and weapon_owner.has_method("get_spread_multiplier") else 1.0
	var spread_deg = rad_to_deg(randf_range(-spread_angle,spread_angle)*mult)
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
	if "tracer_color" in proj and tracer_color.a > 0.01:
		proj.tracer_color = tracer_color
	if "burn_on_hit" in proj:
		proj.burn_on_hit = burn_on_hit
	if "poison_on_hit" in proj:
		proj.poison_on_hit = poison_on_hit
	if "knockback_mult" in proj:
		proj.knockback_mult = knockback_mult
	if "penetration_bonus" in proj:
		proj.penetration_bonus = penetration_bonus

	_add_projectile_to_world(proj)
	return true


func _spawn_visual_flash(pos: Vector2, dir: Vector2) -> void:
	if tracer_color.a <= 0.01:
		super._spawn_visual_flash(pos, dir)
		return
	if not is_inside_tree() or not get_tree().current_scene or is_silent or external_visual_flash:
		return
	var root := get_tree().current_scene
	var fx := MuzzleFlashEffect.new()
	fx.weapon_type = "uzi"
	fx.set_tint(tracer_color)
	if weapon_owner is PlayerEntity:
		fx.follow_actor_visual(weapon_owner, weapon_id)
	root.add_child(fx)
	fx.global_position = pos
	fx.rotation = dir.angle()
	fx.sync_actor_visual()


func _play_fire_sound() -> void:
	if is_inside_tree() and has_node("/root/SoundManager"):
		var sm = get_node("/root/SoundManager")
		sm.play_sound("Weapon.UZI.Fire.wav", 0.7)
