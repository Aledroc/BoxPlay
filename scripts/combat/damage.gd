class_name DamageSystem
extends RefCounted

## Armor penetration, weakspot multipliers, and status effect constants/helpers (§23).

# Armor / Penetration classes (0..4)
const ARMOR_NONE: int = 0
const ARMOR_LIGHT: int = 1
const ARMOR_MEDIUM: int = 2
const ARMOR_HEAVY: int = 3
const ARMOR_FORTIFIED: int = 4

# Damage types
const TYPE_BALLISTIC: StringName = &"ballistic"
const TYPE_EXPLOSIVE: StringName = &"explosive"
const TYPE_FIRE: StringName = &"fire"
const TYPE_CHEMICAL: StringName = &"chemical"
const TYPE_MELEE: StringName = &"melee"

# Hit zones
const ZONE_BODY: StringName = &"body"
const ZONE_HEAD: StringName = &"head"
const ZONE_BACK: StringName = &"back"
const ZONE_BLISTER: StringName = &"blister"

# Hit outcomes
const OUTCOME_PENETRATE: StringName = &"penetrate"
const OUTCOME_STOP: StringName = &"stop"
const OUTCOME_GLANCING: StringName = &"glancing"
const OUTCOME_RICOCHET: StringName = &"ricochet"
const OUTCOME_BYPASS: StringName = &"bypass"

# Multipliers
const GLANCING_DAMAGE_MULT: float = 0.25
const HEADSHOT_DAMAGE_MULT: float = 1.5
const BACK_HIT_DOT_THRESHOLD: float = 0.35

# Status effects (§23.3)
const STATUS_BURN: StringName = &"burn"
const STATUS_STUN: StringName = &"stun"
const STATUS_SLOW: StringName = &"slow"
const STATUS_POISON: StringName = &"poison"

const BURN_DPS: float = 8.0
const BURN_DURATION: float = 4.0
const STUN_DURATION: float = 0.8
const SLOW_SPEED_MULT: float = 0.5
const SLOW_DURATION: float = 3.0
const POISON_DPS: float = 4.0
const POISON_DURATION: float = 4.0


static func make_hit(
	amount: float,
	penetration: int = 0,
	damage_type: StringName = TYPE_BALLISTIC,
	attacker: Node = null,
	hit_zone: StringName = &"",
	hit_direction: Vector2 = Vector2.ZERO,
	knockback_force: Vector2 = Vector2.ZERO,
	pierce: bool = false,
	status: StringName = &"",
	status_duration: float = -1.0
) -> Dictionary:
	return {
		"amount": amount,
		"penetration": penetration,
		"damage_type": damage_type,
		"attacker": attacker,
		"hit_zone": hit_zone,
		"hit_direction": hit_direction,
		"knockback_force": knockback_force,
		"pierce": pierce,
		"status": status,
		"status_duration": status_duration,
	}


static func get_default_status_duration(status_id: StringName) -> float:
	match status_id:
		STATUS_BURN:
			return BURN_DURATION
		STATUS_STUN:
			return STUN_DURATION
		STATUS_SLOW:
			return SLOW_DURATION
		STATUS_POISON:
			return POISON_DURATION
		_:
			return 0.0


static func ignores_armor(damage_type: StringName) -> bool:
	return damage_type == TYPE_FIRE or damage_type == TYPE_CHEMICAL


static func is_back_hit(facing_dir: Vector2, hit_direction: Vector2) -> bool:
	if facing_dir.length_squared() <= 0.0001 or hit_direction.length_squared() <= 0.0001:
		return false
	return facing_dir.normalized().dot(hit_direction.normalized()) > BACK_HIT_DOT_THRESHOLD


static func compute_ricochet_dir(hit_direction: Vector2, facing_dir: Vector2) -> Vector2:
	if hit_direction.length_squared() <= 0.0001:
		var base := facing_dir.normalized() if facing_dir.length_squared() > 0.0001 else Vector2.RIGHT
		return base.rotated(0.35).normalized()
	var incoming := hit_direction.normalized()
	var normal := facing_dir.normalized() if facing_dir.length_squared() > 0.0001 else -incoming
	var reflected := incoming.bounce(normal)
	if reflected.length_squared() <= 0.0001:
		return (-incoming).rotated(0.35).normalized()
	return reflected.normalized()


static func resolve_hit(
	raw_damage: float,
	penetration: int,
	effective_armor: int,
	damage_type: StringName = TYPE_BALLISTIC,
	hit_zone: StringName = ZONE_BODY,
	pierce: bool = false,
	hit_direction: Vector2 = Vector2.ZERO,
	facing_dir: Vector2 = Vector2.RIGHT
) -> Dictionary:
	var armor_clamped: int = clampi(effective_armor, ARMOR_NONE, ARMOR_FORTIFIED)
	var pen_clamped: int = clampi(penetration, ARMOR_NONE, ARMOR_FORTIFIED)

	var outcome: StringName = OUTCOME_STOP
	var damage_mult: float = 1.0
	var weakspot_mult: float = 1.0
	var ricochet: bool = false
	var pierced: bool = false
	var ricochet_dir: Vector2 = Vector2.ZERO

	if ignores_armor(damage_type):
		outcome = OUTCOME_BYPASS
		damage_mult = 1.0
	elif pen_clamped > armor_clamped:
		outcome = OUTCOME_PENETRATE
		damage_mult = 1.0
		pierced = pierce
	elif pen_clamped == armor_clamped:
		outcome = OUTCOME_STOP
		damage_mult = 1.0
	elif pen_clamped == armor_clamped - 1:
		outcome = OUTCOME_GLANCING
		damage_mult = GLANCING_DAMAGE_MULT
	else:
		outcome = OUTCOME_RICOCHET
		damage_mult = 0.0
		ricochet = true
		ricochet_dir = compute_ricochet_dir(hit_direction, facing_dir)

	if not ricochet and hit_zone == ZONE_HEAD:
		weakspot_mult = HEADSHOT_DAMAGE_MULT

	var final_damage: float = maxf(0.0, raw_damage) * damage_mult * weakspot_mult
	return {
		"outcome": outcome,
		"raw_damage": raw_damage,
		"final_damage": final_damage,
		"damage_mult": damage_mult,
		"weakspot_mult": weakspot_mult,
		"effective_armor": armor_clamped,
		"penetration": pen_clamped,
		"damage_type": damage_type,
		"hit_zone": hit_zone,
		"ricochet": ricochet,
		"ricochet_dir": ricochet_dir,
		"pierced": pierced,
		"blister_triggered": false,
	}
