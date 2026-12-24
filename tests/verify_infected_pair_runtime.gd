extends Node2D
var failures:Array[String]=[]
var actor:PlayerEntity
func check(ok:bool,msg:String)->void:
	if not ok:failures.append(msg)
func frames(n:int)->void:
	for i in n:await get_tree().physics_frame
	await get_tree().process_frame
func _ready()->void:
	actor=load("res://entities/player.tscn").instantiate() as PlayerEntity;add_child(actor);actor.set_physics_process(false)
	var layouts:Dictionary={}
	for id in ["runner","devil"]:
		var z:=load("res://entities/"+id+".tscn").instantiate() as CreatureBase
		add_child(z);z.global_position=Vector2(100,300);actor.global_position=z.global_position+Vector2(350,0)
		z.max_health=300.;z.health=300.
		if z is ZombieEntity:z.is_emerging=false
		var rig=z.visual_root._body_rig
		check(rig.uses_enemy_reference_pose() and rig.part_count()==15,"actual unique opt-in "+id)
		layouts[rig._skin_data.layout_id]=true
		var start:=z.global_position
		await frames(36)
		check(z.global_position.distance_to(start)>5. and rig._strength>.25,"actual AI pursuit and foot gait "+id)
		z.set_physics_process(false)
		# Use the actual attack state / signal, rather than a standalone animation.
		if z is Devil:
			z._start_attack_windup(Vector2.RIGHT,false,actor)
			z.visual_root._sync_visuals(.05)
			check(rig._attack_stage=="windup","Devil actual fireball windup pose")
			z.is_attacking=false;z.windup_timer=0.
		elif z is ZombieEntity:
			actor.global_position=z.global_position+Vector2(30,0)
			z.perform_attack(actor);z.visual_root._sync_visuals(.05)
			check(rig._attack_blend>.1,"Runner actual melee attack pose")
		actor.global_position=z.global_position+Vector2(350,0)
		z.facing_direction=Vector2.RIGHT;z.visual_root._sync_visuals(.05)
		var zone:LimbHitZone=rig._zones["thigh_left"]
		z.take_localized_damage(132.,actor,Vector2.ZERO,"leg_left",zone.shape_node.global_position,Vector2.LEFT,"bullet",true,"thigh_left")
		check(z.is_crawling() and not z.is_dead,"actual surviving leg sever "+id)
		z.knockback_velocity=Vector2.ZERO;z.set("hit_stun_timer",0.)
		if z is Devil:z.post_stun_wait_timer=0.;z.is_attacking=false
		start=z.global_position;z.set_physics_process(true);await frames(52)
		check(z.global_position.distance_to(start)>3. and rig._crawl_blend>.9 and rig._crawl_phase>.01,"actual AI crawl displacement "+id)
		check(not rig.get_part("foot_left").is_visible_in_tree() and rig.get_part("foot_right").is_visible_in_tree(),"correct sever mask "+id)
		z.queue_free();await get_tree().process_frame
	check(layouts.size()==2,"distinct runner and Devil anatomy identifiers")
	for e in failures:push_error(e)
	if failures.is_empty():print("PASS: actual runner/Devil unique art, real pursuit, special/melee attack states and living crawling movement")
	get_tree().quit(0 if failures.is_empty() else 1)
