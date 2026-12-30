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
	spread_angle = deg_to_rad(2.0)
	range_px = 8.0 * CELL_SIZE_PX # AS2 mRange = 8 cells (256 px)
	projectile_scene = preload("res://weapons/bullet.tscn")


func _add_projectile_to_world(proj: Node2D) -> void:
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
	super._add_projectile_to_world(proj)


func _spawn_visual_flash(pos: Vector2, dir: Vector2) -> void:
	if tracer_color.a <= 0.01:
		super._spawn_visual_flash(pos, dir)
		return
	if not is_inside_tree() or not get_tree().current_scene or is_silent or external_visual_flash:
		return
	var root := get_tree().current_scene
	var fx := MuzzleFlashEffect.new()
	fx.weapon_type = "pistol"
	fx.set_tint(tracer_color)
	if weapon_owner is PlayerEntity:
		fx.follow_actor_visual(weapon_owner,weapon_id,weapon_owner.last_shot_dual_hand)
	root.add_child(fx)
	fx.global_position = pos
	fx.rotation = dir.angle()
	fx.sync_actor_visual()


func _play_fire_sound() -> void:
	if is_inside_tree() and has_node("/root/SoundManager"):
		var sm = get_node("/root/SoundManager")
		sm.play_sound("Weapon.Pistol.Fire.wav", 0.8)
