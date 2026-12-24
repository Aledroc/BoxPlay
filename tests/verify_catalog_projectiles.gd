extends Node2D
const EXPECTED:Dictionary={"m26":"GrenadeProjectile","m18_smoke":"GrenadeProjectile","m34_wp":"GrenadeProjectile","dynamite":"GrenadeProjectile","blooper_m79":"GrenadeProjectile","m79_thumper":"GrenadeProjectile","m67_recoilless":"RocketProjectile","m72_law":"RocketProjectile","flamethrower_m2a1":"FireballProjectile","flare_gun":"FireballProjectile","claymore":"ProximityMine"}
func _ready()->void:
	var errors:Array[String]=[]
	for id in EXPECTED:
		var w:=WeaponData.create_weapon_instance(id)
		add_child(w)
		var p:=w.projectile_scene.instantiate()
		if p.get_script().get_global_name()!=EXPECTED[id]:errors.append("Wrong actual projectile/effect class for "+id)
		p.free()
		if not w.fire(Vector2(50,50),Vector2.RIGHT):errors.append("Actual item fire failed: "+id)
		w.queue_free()
	var smoke:=load("res://weapons/grenade_projectile.tscn").instantiate() as GrenadeProjectile
	smoke.catalog_id="m18_smoke";smoke.configured_radius=140.0;smoke.damage=0.0
	add_child(smoke);smoke.explode()
	var found:=false
	for ch in get_children():
		if ch is SmokeCloudEffect and ch.duration>=12.0:found=true
	if not found:errors.append("Smoke grenade must leave a durable non-damaging cloud")
	for e in errors:push_error(e)
	if errors.is_empty():print("PASS: eleven nonstandard actual game items use their own grenade, rocket, mine or fire effect instead of generic bullet")
	get_tree().quit(0 if errors.is_empty() else 1)
