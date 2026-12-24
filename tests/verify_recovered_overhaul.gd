extends Node2D
var errors:Array[String]=[]
func check(ok:bool,msg:String)->void:
	if not ok:
		errors.append(msg)
func _ready()->void:
	var z:=load("res://entities/zombie.tscn").instantiate() as CreatureBase
	z.position=Vector2(220,220)
	add_child(z)
	z.max_health=150
	z.health=150
	z.set_physics_process(false)
	await get_tree().physics_frame
	await get_tree().physics_frame
	var rig=z.visual_root.get("_body_rig")
	check(rig!=null and rig.is_configured(),"Zombie requires actual skeletal rig")
	if not rig or not rig.is_configured():
		get_tree().quit(1)
		return
	check(rig.part_count()==15,"Independent hands and feet must complete 15 attachments")
	check(rig.get_part("hand_left")!=null and rig.get_part("foot_right")!=null,"Missing wrist or ankle art")
	var sw:=0
	for i in range(100):
		var g:=GaitMotion.sample(float(i)/100.0,12,5)
		if g.z>.5:
			sw+=1
	check(sw==36,"Swing phase must match the existing 64% support duty (36% swing)")
	check(absf(GaitMotion.sample(0,12,5).x-12)<.01,"Heel contact must begin forward")
	check(GaitMotion.sample(.8,12,5).y>4,"Swing must lift")
	rig.update_pose(1,Vector2(1,1).normalized(),Vector2(50,50),false,false,.05,Color.WHITE)
	var arm:=rig._zones["forearm_left"] as LimbHitZone
	z.take_localized_damage(51,null,Vector2.ZERO,"arm_left",arm.shape_node.global_position,Vector2.RIGHT)
	check(z.has_lost_limb("arm_left"),"Arm damage must detach the actual limb branch")
	check(not rig.get_part("hand_left").is_visible_in_tree() and rig.get_part("hand_right").is_visible_in_tree(),"Whole articulated arm must hide independently")
	var leg:=rig._zones["thigh_right"] as LimbHitZone
	z.take_localized_damage(64,null,Vector2.ZERO,"leg_right",leg.shape_node.global_position,Vector2.LEFT)
	check(z.is_crawling() and z.limb_mobility_mult()<.5 and z.health>0,"Leg loss must crawl and not make immortal")
	await get_tree().physics_frame
	var head:=rig._zones["head"] as LimbHitZone
	var hp:=head.shape_node.global_position
	var shot:=load("res://weapons/bullet.tscn").instantiate() as ProjectileBase
	shot.position=hp-Vector2(70,0)
	shot.direction=Vector2.RIGHT
	shot.damage=10
	shot.speed=3600
	add_child(shot)
	var hp_before:=z.health
	for i in 12:
		await get_tree().physics_frame
		if z.health<hp_before:break
	check(not z.is_dead and not z.has_lost_limb("head") and z.health<hp_before,"Actual weak headshot should hurt but not force death")
	await get_tree().physics_frame
	var finish:=load("res://weapons/bullet.tscn").instantiate() as ProjectileBase
	finish.position=head.shape_node.global_position-Vector2(70,0)
	finish.direction=Vector2.RIGHT;finish.damage=300;finish.speed=3600
	add_child(finish)
	for i in 12:
		await get_tree().physics_frame
		if z.is_dead:break
	check(z.is_dead and z.has_lost_limb("head"),"Actual head hit exceeding remaining HP must kill")
	check(DayNightCycle.darkness_at(0)==0 and DayNightCycle.darkness_at(300)==1 and DayNightCycle.darkness_at(600)==0,"5+5 minute lighting period")
	check(DayNightCycle.darkness_at(288)>.1 and DayNightCycle.darkness_at(288)<.9,"Twilight must be smooth")
	var rng:=RandomNumberGenerator.new()
	rng.seed=1234
	for i in range(100):
		for mod in MissionModifiers.roll_for_station(10,rng):
			check(str(mod.get("id",""))!="night_op","Night must not roll as station modifier")
	for f in ["jungle","swamp","bird","nightjar","insects","campfire"]:
		check(ResourceLoader.exists("res://assets/sounds/ambient/"+f+".ogg"),"Missing licensed sound "+f)
	for e in errors:
		push_error(e)
	if errors.is_empty():
		print("PASS: fixed-length 15-part rig, gait, actual hit zones, severing, crawling, headshot, 5/5 day/night and licensed sound resources")
	get_tree().quit(0 if errors.is_empty() else 1)
