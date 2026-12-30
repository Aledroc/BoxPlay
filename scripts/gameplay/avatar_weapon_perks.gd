extends RefCounted
## Purely fictional avatar pacing and earned, context-sensitive catalogue bonuses.
static func earned(item:Variant,perk:String)->bool:
	return is_instance_valid(item) and perk in item.branch_perk_ids

static func movement_mult(actor:Variant,item:Variant)->float:
	var f:=1.0
	if actor.is_sprinting:
		if earned(item,"m1_carbine_a1"):f*=1.15
		if earned(item,"xm177_a1") and actor.avatar_fire_left>0.0 and actor.avatar_fire_item==item.weapon_id:f*=1.12
	# A brief game movement boost, not a teleport or bypass of terrain,
	# crouch, rescue/cargo constraints, vehicle, or existing stamina rules.
	if actor.avatar_dash_left>0.0 and not actor.is_crouching and not actor.carrying_cargo and not bool(actor.get_meta("in_deep_water",false)):
		f*=1.20
	return f

static func spread_mult(actor:Variant,item:Variant)->float:
	return 0.85 if actor.is_sprinting and earned(item,"m1_carbine_a1") else 1.0

static func _below_health(actor:Variant,threshold:float)->bool:
	return actor is PlayerEntity and not actor.is_dead and actor.max_health>0.0 and actor.health/actor.max_health<threshold

static func cooldown(item:Variant,actor:Variant)->float:
	var duration:float=item.cooldown_time
	if earned(item,"m14_b3") and _below_health(actor,0.40):duration/=1.4
	if earned(item,"m1911_a2") and _below_health(actor,0.35):duration/=1.5
	return maxf(.001,duration)

static func reload_duration(item:Variant,actor:Variant)->float:
	var duration:float=item.reload_time
	if earned(item,"m14_b3") and _below_health(actor,0.40):duration*=0.80
	if earned(item,"m1911_a2") and _below_health(actor,0.35):duration*=0.60
	if actor is PlayerEntity and not actor.is_dead and earned(item,"xm177_a2") and actor.avatar_reload_left>0.0 and actor.avatar_reload_item!=null and actor.avatar_reload_item.get_ref()==item:
		duration*=0.50
	return maxf(.05,duration*SmokeCloudEffect.medical_reload_factor(actor))
