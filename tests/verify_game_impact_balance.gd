extends Node2D
var failures:Array[String]=[]
func check(ok:bool,msg:String)->void:
	if not ok:failures.append(msg)
func make_enemy(kind:String,pos:Vector2,container:Node2D)->CreatureBase:
	var actor:=load("res://entities/%s.tscn"%kind).instantiate() as CreatureBase
	container.add_child(actor)
	actor.global_position=pos
	actor.set_physics_process(false)
	return actor
func make_world()->WorldScene:
	var world:=WorldScene.new()
	var entities:=Node2D.new();entities.name="Entities";world.add_child(entities)
	add_child(world);world.set_process(false);world.set_physics_process(false)
	return world
func _ready()->void:
	var types:Array[String]=["zombie","runner","devil","screamer","spitter","swamper","bomber","tank"]
	var rng:=RandomNumberGenerator.new();rng.seed=9071
	# All 48 game chances, two local pools, monotonic class, accumulation,
	# seeded sample distribution and a ceiling on repeated focused hits.
	for kind in types:
		for limb in ["arm_left","leg_left"]:
			var prior:float=-1.
			for tier in [LimbImpactBalance.LIGHT,LimbImpactBalance.MEDIUM,LimbImpactBalance.HEAVY]:
				var p:=LimbImpactBalance.chance(kind,limb,tier,1.0)
				check(p>prior,"strict class difference "+kind+" "+limb)
				check(LimbImpactBalance.chance(kind,limb,tier,0.)==0.,"no damage cannot detach")
				check(LimbImpactBalance.chance(kind,limb,tier,.65)<p and LimbImpactBalance.chance(kind,limb,tier,1.6)==1.,"accumulates and guarantees at cap")
				var successes:=0
				for i in 2000:
					if rng.randf()<p:successes+=1
				check(absf(float(successes)/2000.-p)<.055,"seeded sample agrees with profile")
				prior=p
			check(LimbImpactBalance.threshold(kind,limb,100.0)>0.,"integrity positive")
	# Actual damage path, each type separately; matching seeds produce
	# matching local states, and a focused game hit is bounded.
	var host:=make_world()
	var serial:=0
	for kind in types:
		serial+=1
		var actor:=make_enemy(kind,Vector2(350*serial,250),host.entities)
		var other:=make_enemy(kind,Vector2(350*serial,500),self)
		actor.configure_limb_seed(919+serial);other.configure_limb_seed(919+serial)
		var threshold:=LimbImpactBalance.threshold(kind,"leg_left",actor.max_health)
		for i in 4:
			if actor.has_lost_limb("leg_left"):break
			actor.take_localized_damage(threshold*.41,null,Vector2.ZERO,"leg_left",actor.global_position,Vector2.RIGHT,"bullet",true,"shin_left",LimbImpactBalance.LIGHT)
			other.take_localized_damage(threshold*.41,null,Vector2.ZERO,"leg_left",other.global_position,Vector2.RIGHT,"bullet",true,"shin_left",LimbImpactBalance.LIGHT)
			check(actor.limb_mask==other.limb_mask and is_equal_approx(actor.health,other.health) and actor.limb_health==other.limb_health,"repeatable real localized hit "+kind)
		check(actor.has_lost_limb("leg_left") and actor.is_crawling() and not actor.is_dead,"bounded damage leaves live crawler "+kind)
		actor.velocity=Vector2(11.,0.)
		other.queue_free()
	# The real host registry must preserve each specialist, not collapse
	# inherited ZombieEntity subclasses to the default skin/rig.
	var snapshot:=host._build_world_snapshot()
	var client:=make_world()
	client._apply_world_snapshot(snapshot)
	check(snapshot.en.size()==8 and client._net_enemies.size()==8,"all eight specialist types transmitted as creatures")
	var seen:Dictionary={}
	for id in client._net_enemies:
		var puppet:CreatureBase=client._net_enemies[id]
		seen[puppet.monster_id]=true
		check(puppet.is_crawling() and puppet.velocity==Vector2(11,0) and puppet.has_lost_limb("leg_left"),"host-authoritative crawl mask type "+puppet.monster_id)
		check(puppet.visual_root._body_rig.is_configured(),"correct actual puppet rig")
	for kind in types:check(seen.has(kind),"remote actual specialist "+kind)
	# Current catalog reserve data and actual reload/UI state.
	for id in WeaponData.get_all_ids():
		var entry:=WeaponData.get_weapon(id)
		var weapon:=WeaponData.create_weapon_instance(id)
		add_child(weapon)
		if int(entry.mag_count)>0:
			check(weapon.ammo==weapon.mag_size*weapon.mag_count and weapon.magazines_left==weapon.mag_count-1,"finite reserve consistent")
		else:
			check(weapon.ammo==WeaponBase.INFINITE_AMMO and weapon.magazines_left==-1,"infinite game item preserved")
		weapon.queue_free()
	for id in ["pistol","uzi","shotgun","railgun","rocket"]:
		var w:=MissionWorld._make_weapon(id);add_child(w)
		check(w.magazines_left==w.mag_count-1 and w.ammo==w.mag_size*w.mag_count and w.mag_size>0,"legacy game magazine consistent")
		w.queue_free()
	# Verify the actual lightweight/medium/heavy item launch snapshots its
	# fictional class on the projectile, rather than looking at a later item.
	for item_id in ["m1911","m16a1","m60"]:
		var w:=WeaponData.create_weapon_instance(item_id)
		add_child(w)
		var expected:=LimbImpactBalance.weapon_tier(w.weapon_id,w.weapon_category)
		var prior:Dictionary={}
		for child in get_children():
			if child is ProjectileBase:prior[child.get_instance_id()]=true
		check(w.fire(Vector2(-1000,-1000),Vector2.RIGHT),"actual categorized game item fires")
		var found:=false
		for child in get_children():
			if child is ProjectileBase and not prior.has(child.get_instance_id()):
				found=true
				check(child.game_impact_tier==expected,"actual launched game projectile retained tier")
				child.queue_free()
		check(found,"actual game projectile created")
		w.queue_free()
	var hud=load("res://ui/hud.tscn").instantiate();add_child(hud)
	hud.set_magazine_status(2,8,11,false)
	check("[11]" in hud.mag_status_label.text,"HUD displays current reserve count")
	hud.set_magazine_status(0,8,10,true)
	check("RELOADING" in hud.mag_status_label.text,"HUD displays reload")
	for failure in failures:push_error(failure)
	if failures.is_empty():print("PASS: 48 fictional limb probabilities, seeded bounded real damage for all 8 types, actual host specialist masks/rigs and reserve consistency/UI.")
	get_tree().quit(0 if failures.is_empty() else 1)
