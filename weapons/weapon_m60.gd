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
	projectile_scene = load("res://weapons/bullet.tscn") as PackedScene


func _spawn_projectiles(from_pos: Vector2, direction: Vector2) -> bool:
	if not projectile_scene:
		return false

	var mult:float=weapon_owner.get_spread_multiplier() if is_instance_valid(weapon_owner) and weapon_owner.has_method("get_spread_multiplier") else 1.0
	var spread_deg := rad_to_deg(randf_range(-spread_angle,spread_angle)*mult)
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
		sm.play_sound("Weapon.UZI.Fire.wav", 0.9)
