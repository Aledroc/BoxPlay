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
	mag_count = 9
	reload_time = 1.6
	max_ammo = 54
	ammo = 54
	range_px = 7.0 * CELL_SIZE_PX
	# The mission and projectile scripts refer back to the weapon factory;
	# preloading here can retain an empty cyclic PackedScene. Resolve only
	# once the catalogue item is actually constructed at runtime.
	projectile_scene = load("res://weapons/bullet.tscn") as PackedScene


func _spawn_projectiles(from_pos: Vector2, direction: Vector2) -> bool:
	if not projectile_scene or not projectile_scene.can_instantiate():
		projectile_scene=ResourceLoader.load("res://weapons/bullet.tscn","PackedScene",ResourceLoader.CACHE_MODE_IGNORE) as PackedScene
	if not projectile_scene or not projectile_scene.can_instantiate():return false

	var mult:float=weapon_owner.get_spread_multiplier() if is_instance_valid(weapon_owner) and weapon_owner.has_method("get_spread_multiplier") else 1.0
	var base_angle := direction.angle()+deg_to_rad(randf_range(-spread_step_deg,spread_step_deg)*mult)
	var is_catapult := branch_id == "a" and weapon_id == "tunnel_rat"
	var is_dragons_breath := branch_id == "a" and (weapon_id == "ithaca_37" or weapon_id == "shotgun")
	var is_tungsten_slug := branch_id == "c" and (weapon_id == "ithaca_37" or weapon_id == "shotgun")

	if is_catapult and is_instance_valid(weapon_owner):
		var recoil_dir := -direction.normalized()
		if weapon_owner.has_method("apply_knockback"):
			weapon_owner.apply_knockback(recoil_dir * 260.0)
		elif "velocity" in weapon_owner:
			weapon_owner.velocity += recoil_dir * 260.0

	var angles: Array[float] = []
	if is_tungsten_slug:
		var tight_offset := deg_to_rad(randf_range(-0.35, 0.35))
		angles.append(base_angle + tight_offset)
	else:
		var step := spread_step_deg * float(wide_shot + 1)*mult
		var pairs := 1 if wide_shot == 0 else 2
		angles.append(base_angle)
		for i in range(1, pairs + 1):
			var offset := deg_to_rad(step * float(i))
			angles.append(base_angle - offset)
			angles.append(base_angle + offset)

	var eff_tracer := tracer_color
	if is_dragons_breath and eff_tracer.a <= 0.01:
		eff_tracer = Color(1.0, 0.52, 0.12, 1.0)
	elif is_tungsten_slug and eff_tracer.a <= 0.01:
		eff_tracer = Color(0.55, 0.85, 1.0, 1.0)

	for ang in angles:
		var pellet_dir := Vector2.from_angle(ang)
		var proj = projectile_scene.instantiate()
		if not is_instance_valid(proj):return false
		if "damage" in proj:
			proj.damage = damage * 3.5 if is_tungsten_slug else damage
		if "direction" in proj:
			proj.direction = pellet_dir
		if "max_range" in proj:
			proj.max_range = range_px * 1.8 if is_tungsten_slug else range_px
		proj.global_position = from_pos
		if "source_owner" in proj:
			proj.source_owner = weapon_owner
		if "speed" in proj:
			proj.speed = 920.0 if is_tungsten_slug else 650.0
		if "tracer_color" in proj and eff_tracer.a > 0.01:
			proj.tracer_color = eff_tracer
		if "burn_on_hit" in proj:
			proj.burn_on_hit = burn_on_hit or is_dragons_breath
		if "poison_on_hit" in proj:
			proj.poison_on_hit = poison_on_hit
		if "knockback_mult" in proj:
			proj.knockback_mult = knockback_mult * (1.35 if is_tungsten_slug else 1.0)
		if "penetration_bonus" in proj:
			proj.penetration_bonus = penetration_bonus + (2 if is_tungsten_slug else 0)
		_add_projectile_to_world(proj)
		if is_tungsten_slug and "penetration" in proj:
			proj.penetration = clampi(penetration + 2, DamageSystem.ARMOR_NONE, DamageSystem.ARMOR_FORTIFIED)
	return true


func _spawn_visual_flash(pos: Vector2, dir: Vector2) -> void:
	var flash_tint := tracer_color
	if branch_id == "a" and (weapon_id == "ithaca_37" or weapon_id == "shotgun"):
		flash_tint = Color(1.0, 0.52, 0.12, 1.0) if flash_tint.a <= 0.01 else flash_tint
	elif branch_id == "c" and (weapon_id == "ithaca_37" or weapon_id == "shotgun"):
		flash_tint = Color(0.55, 0.85, 1.0, 1.0) if flash_tint.a <= 0.01 else flash_tint
	if flash_tint.a <= 0.01:
		super._spawn_visual_flash(pos, dir)
		return
	if not is_inside_tree() or not get_tree().current_scene or is_silent or external_visual_flash:
		return
	var root := get_tree().current_scene
	var fx := MuzzleFlashEffect.new()
	fx.weapon_type = "shotgun"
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
		sm.play_sound("Weapon.ShotGun.Fire.wav", 0.9)
