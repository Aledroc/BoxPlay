extends Node2D
const IDS:=["screamer","spitter","swamper","bomber","tank"]
var failures:Array[String]=[]
var actor:PlayerEntity
func check(ok:bool,msg:String)->void:
	if not ok:failures.append(msg)
func frames(n:int)->void:
	for i in n:await get_tree().physics_frame
	await get_tree().process_frame
func spawn(id:String)->ZombieEntity:
	var z:=load("res://entities/"+id+".tscn").instantiate() as ZombieEntity
	add_child(z);z.is_emerging=false;z.global_position=Vector2(100,300);actor.global_position=z.global_position+Vector2(550,0)
	return z
func _ready()->void:
	actor=load("res://entities/player.tscn").instantiate() as PlayerEntity;add_child(actor);actor.set_physics_process(false)
	var layouts:Dictionary={}
	for id in IDS:
		var z=spawn(id)
		var rig=z.visual_root._body_rig
		check(rig.uses_enemy_reference_pose() and rig.part_count()==15,"actual distinct opted-in "+id)
		layouts[rig._skin_data.layout_id]=true
		var start:Vector2=z.global_position
		await frames(46)
		check(z.global_position.distance_to(start)>3. and rig._strength>.2,"actual AI walk "+id)
		z.set_physics_process(false);z.facing_direction=Vector2.RIGHT;z.current_target=actor
		actor.global_position=z.global_position+Vector2(95,0)
		match id:
			"screamer":
				z.tick_scream(0.);z.visual_root._sync_visuals(.05)
				check(z.scream_state=="screaming" and rig._attack_stage=="scream" and rig._attack_blend>.1,"actual scream-specific pose")
			"spitter":
				z.facing_direction=Vector2.UP
				z.tick_spit(0.);z.visual_root._sync_visuals(.05)
				check(z.spit_state=="windup" and rig._attack_stage=="windup" and rig._attack_blend>.1 and rig._direction==0,"actual acid windup faces target instead of stale walking direction")
				z.tick_spit(z.spit_windup+.1);z.visual_root._sync_visuals(.05)
				check(z.spits_fired>0 and z.visual_root._attack_anim_timer>0. and rig._direction==0,"actual acid release signal triggers body motion and follows emitted direction")
			"swamper":
				actor.global_position=z.global_position+Vector2(28,0);z.perform_attack(actor);z.visual_root._sync_visuals(.05)
				check(rig._attack_blend>.1,"actual swamp melee pose")
				z.apply_grab(actor);z.visual_root._sync_visuals(.05)
				check(z.grabs_landed>0 and z.visual_root._attack_anim_timer>0.,"actual swamp grab signal triggers body motion")
				z.set_submerged(true);z.visual_root._sync_visuals(.05)
				check(not z.visual_root._actor_sky_shadow.visible,"submerged Swamper has no airborne shadow")
				z.set_submerged(false);z.visual_root._sync_visuals(.05)
				check(z.visual_root._actor_sky_shadow.visible,"emerged Swamper restores dynamic shadow")
			"bomber":
				z.start_fuse();z.visual_root._sync_visuals(.05)
				check(z.fuse_active and rig._attack_stage=="windup" and rig._attack_blend>.1,"actual fuse warning and charge pose")
			"tank":
				# A normal source may not carry optional explosive/fire flags.
				# Verify the existing armor behavior without a null bool error.
				var before:float=z.health
				z.take_damage(20.,actor)
				check(is_equal_approx(before-z.health,5.),"Tank ordinary damage source keeps established armor behavior")
				z.start_charge(Vector2.RIGHT);z.visual_root._sync_visuals(.05)
				check(z.is_charging and rig._attack_stage=="charge" and rig._attack_blend>.1,"actual charge-specific pose")
				check(absf((rig._bones["torso"] as Bone2D).rotation)>.06,"actual Tank braces torso in charge")
		z.queue_free();await get_tree().process_frame
		# Fresh actual actor for a surviving limb wound, so the bomber fuse or
		# tank charge from the previous test cannot falsify the crawl result.
		z=spawn(id);rig=z.visual_root._body_rig;z.set_physics_process(false)
		z.facing_direction=Vector2.RIGHT;z.visual_root._sync_visuals(.05)
		var zone:LimbHitZone=rig._zones["thigh_left"]
		var amount:=maxf(14.,z.max_health*.30)*1.10
		z.take_localized_damage(amount,actor,Vector2.ZERO,"leg_left",zone.shape_node.global_position,Vector2.LEFT,"bullet",true,"thigh_left")
		check(z.is_crawling() and not z.is_dead,"actual surviving leg sever "+id)
		if id=="tank":
			z.start_charge(Vector2.RIGHT);z.tick_charge(.05)
			check(not z.is_charging,"Legless tank must stay in crawling AI, not charge")
		z.knockback_velocity=Vector2.ZERO;z.hit_stun_timer=0.
		start=z.global_position;z.set_physics_process(true);await frames(60)
		check(z.global_position.distance_to(start)>2. and rig._crawl_blend>.9 and rig._crawl_phase>.01,"actual living crawl motion "+id)
		check(not rig.get_part("foot_left").is_visible_in_tree() and rig.get_part("foot_right").is_visible_in_tree(),"correct distal mask "+id)
		z.set_physics_process(false);z.queue_free();await get_tree().process_frame
	check(layouts.size()==IDS.size(),"all five share no anatomy layout ID")
	for e in failures:push_error(e)
	if failures.is_empty():print("PASS: live screamer, spitter, swamper, bomber and tank use five unique anatomies, actual special attacks and living crawl after leg sever")
	get_tree().quit(0 if failures.is_empty() else 1)
