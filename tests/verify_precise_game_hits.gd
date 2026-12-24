extends Node2D
var failures:Array[String]=[]
var player:PlayerEntity
func check(ok:bool,msg:String)->void:
	if not ok:failures.append(msg)
func make_enemy(pos:Vector2)->CreatureBase:
	var z:=load("res://entities/zombie.tscn").instantiate() as CreatureBase
	add_child(z);z.position=pos;z.set_physics_process(false);z.facing_direction=Vector2.RIGHT
	z.configure_limb_seed(42)
	return z
func settle_frames(count:int=2)->void:
	for i in count:
		await get_tree().physics_frame
func aim_line(z:CreatureBase,part:String)->Dictionary:
	var rig=z.visual_root.get("_body_rig")
	var zone:LimbHitZone=rig._zones[part]
	var dest:=zone.shape_node.global_position
	var space:=get_world_2d().direct_space_state
	var selected:=Vector2.ZERO
	var best:=-INF
	for i in range(32):
		var start:=dest-Vector2.from_angle(TAU*float(i)/32.)*110.
		var q:=PhysicsRayQueryParameters2D.create(start,dest);q.collision_mask=32;q.collide_with_bodies=false;q.collide_with_areas=true
		var art:=space.intersect_ray(q)
		if art.is_empty() or not art.collider is LimbHitZone or art.collider.actor!=z or art.collider.limb_id!=zone.limb_id:continue
		var b:=PhysicsRayQueryParameters2D.create(start,dest);b.collision_mask=4
		var body:=space.intersect_ray(b)
		var diff:=0. if body.is_empty() else start.distance_to(art.position)-start.distance_to(body.position)
		if diff>best:best=diff;selected=start
	return {"start":selected,"dest":dest,"body_lead":best}
func shoot_line(line:Dictionary,z:CreatureBase)->bool:
	player.global_position=line.start
	player.current_aim_direction=(Vector2(line.dest)-Vector2(line.start)).normalized()
	player.facing_direction=player.current_aim_direction
	player.active_weapon.cooldown_timer=0.0
	if player.active_weapon.mag_ammo<=0:
		player.active_weapon.start_reload()
		player.active_weapon._physics_process(player.active_weapon.reload_time+0.1)
	var hp:=z.health
	await settle_frames(2)
	var fired:=player.fire_active_weapon()
	check(fired,"actual player weapon should fire")
	for i in 30:
		await get_tree().physics_frame
		if z.health<hp:return true
	return false
func _ready()->void:
	player=load("res://entities/player.tscn").instantiate() as PlayerEntity
	add_child(player);player.set_physics_process(false);player.active_weapon.spread_angle=0.0
	var z:=make_enemy(Vector2(400,300))
	# Fixed stream with first roll above the maximum light-leg chance.
	var probe:=RandomNumberGenerator.new()
	var seed_value:=42
	probe.seed=seed_value
	while probe.randf()<=.30:
		seed_value+=1
		probe.seed=seed_value
	z.configure_limb_seed(seed_value)
	await settle_frames(3)
	var line:=aim_line(z,"shin_left")
	check(Vector2(line.start)!=Vector2.ZERO and float(line.body_lead)>0.0,"known regression case: broad movement body in front of actual leg")
	var hit:=await shoot_line(line,z)
	check(hit and is_equal_approx(z.health,100.-.65*player.active_weapon.damage) and z.limb_health.has("leg_left"),"real first pistol hit contributes to selected leg integrity, not torso")
	var detached_before:=get_tree().get_nodes_in_group("detached_limbs").size()
	hit=await shoot_line(aim_line(z,"shin_left"),z)
	var rig=z.visual_root.get("_body_rig")
	check(hit and z.has_lost_limb("leg_left") and z.is_crawling() and not z.is_dead,"second real leg hit detaches and survives")
	check(not rig.get_part("thigh_left").is_visible_in_tree() and not rig.get_part("foot_left").is_visible_in_tree() and rig.get_part("foot_right").is_visible_in_tree(),"correct whole leg branch hidden")
	var detached:=get_tree().get_nodes_in_group("detached_limbs")
	check(detached.size()==detached_before+1,"actual projectile creates detached sprite")
	if detached.size()>detached_before:
		var flying:=detached.back() as DetachedLimbEffect
		check(flying.get_child_count()>=3 and flying.travel.dot(player.current_aim_direction)>60.0,"whole detached leg flies along incoming attack direction")
	var blood:=get_tree().get_nodes_in_group("active_blood_splats")
	check(not blood.is_empty() and bool(blood.back().get("intense_splat")) and int(blood.back().get("particle_count"))>=24,"visible enhanced stylized blood effect at sever")
	player.global_position=z.global_position+Vector2(185,0)
	z.knockback_velocity=Vector2.ZERO;z.set("hit_stun_timer",0.0);z.set_physics_process(true)
	var start:=z.global_position
	await settle_frames(30)
	var crawl_phase:float=rig._crawl_phase
	await settle_frames(20)
	check(z.is_crawling() and z.global_position.distance_to(start)>5.0 and rig._crawl_blend>.9 and absf(rig._crawl_phase-crawl_phase)>.02,"living infected actually crawls towards player with moving limbs")
	check(z.velocity.length()<=z.speed*.37+.1,"crawl mobility reduced")
	z.set_physics_process(false)
	z.queue_free();await get_tree().process_frame
	var head_target:=make_enemy(Vector2(400,300))
	await settle_frames(3)
	hit=await shoot_line(aim_line(head_target,"head"),head_target)
	check(hit and is_equal_approx(head_target.health,100.-player.active_weapon.damage*DamageSystem.HEADSHOT_DAMAGE_MULT) and not head_target.is_dead and not head_target.has_lost_limb("head"),"ordinary real head hit gives moderate bonus without execution")
	hit=await shoot_line(aim_line(head_target,"head"),head_target)
	check(hit and is_equal_approx(head_target.health,100.-2.*player.active_weapon.damage*DamageSystem.HEADSHOT_DAMAGE_MULT) and not head_target.is_dead,"second standard head hit may still leave HP")
	hit=await shoot_line(aim_line(head_target,"head"),head_target)
	check(hit and head_target.is_dead and head_target.has_lost_limb("head"),"lethal real head damage kills by remaining HP")
	head_target.queue_free();await get_tree().process_frame
	# Verify body-vs-head count for both the legacy starter and the catalog
	# sidearm using actual player fire and anatomically localized hits.
	for id in ["pistol","m1911"]:
		if player.active_weapon.weapon_id!=id:
			var item:=player.equip_weapon_by_id(id)
			check(item!=null,"catalog starter usable")
			player.select_weapon_index(player.weapons.find(item))
			item.spread_angle=0.
		var counts:Dictionary={}
		for part in ["head","torso"]:
			var target:=make_enemy(Vector2(400,300))
			await settle_frames(3)
			var hits:=0
			while not target.is_dead and hits<8:
				hit=await shoot_line(aim_line(target,part),target)
				check(hit,"actual "+id+" "+part+" hit")
				hits+=1
			counts[part]=hits
			target.queue_free();await get_tree().process_frame
		check(counts.head>=3 and counts.head<=4 and counts.torso>counts.head,"starter game balance "+id+" "+str(counts))
		print("STARTER_PROFILE %s head=%d torso=%d"%[id,counts.head,counts.torso])
	var blocked:=make_enemy(Vector2(400,300))
	await settle_frames(3)
	line=aim_line(blocked,"head")
	var wall:=StaticBody2D.new();wall.collision_layer=1;wall.position=Vector2(line.start).lerp(Vector2(line.dest),.55)
	var cs:=CollisionShape2D.new();var sh:=RectangleShape2D.new();sh.size=Vector2(12.,80.);cs.shape=sh;wall.rotation=(Vector2(line.dest)-Vector2(line.start)).angle();wall.add_child(cs);add_child(wall)
	await settle_frames(2)
	hit=await shoot_line(line,blocked)
	check(not hit and is_equal_approx(blocked.health,100.),"wall in front of actual anatomical target still blocks")
	wall.queue_free()
	var before_rep:=get_tree().get_nodes_in_group("detached_limbs").size()
	blocked.apply_limb_mask(8,true,Vector2.RIGHT,blocked.global_position)
	check(blocked.has_lost_limb("leg_left") and is_equal_approx(blocked.health,100.),"remote mask changes visuals without applying damage a second time")
	check(get_tree().get_nodes_in_group("detached_limbs").size()==before_rep+1,"new remote limb mask spawns visual once")
	blocked.apply_limb_mask(8,true,Vector2.RIGHT,blocked.global_position)
	check(get_tree().get_nodes_in_group("detached_limbs").size()==before_rep+1,"repeated remote snapshot doesn't duplicate effects")
	# Exercise the real world snapshot path, not only the mask helper.
	var world:=WorldScene.new()
	var net_entities:=Node2D.new();net_entities.name="Entities";world.add_child(net_entities)
	add_child(world);world.set_physics_process(false);world.set_process(false)
	var old_entry:=[77,"zombie",860.0,300.0,100.0,0,1.0,0.0]
	world._apply_world_snapshot({"en":[old_entry]})
	var puppet=world._net_enemies.get(77)
	check(is_instance_valid(puppet) and not puppet.is_crawling(),"old snapshot still spawns actor")
	if is_instance_valid(puppet):
		var lost_before:=get_tree().get_nodes_in_group("detached_limbs").size()
		var new_entry:=[77,"zombie",861.0,300.0,65.0,8,1.0,0.0,18.0,0.0,1.0,0.0,860.0,302.0]
		world._apply_world_snapshot({"en":[new_entry]})
		check(puppet.is_crawling() and puppet.velocity==Vector2(18,0) and is_equal_approx(puppet.health,65.),"actual LAN snapshot applies host crawl velocity and health")
		check(get_tree().get_nodes_in_group("detached_limbs").size()==lost_before+1,"actual LAN snapshot one new detached visual")
		world._apply_world_snapshot({"en":[new_entry]})
		check(get_tree().get_nodes_in_group("detached_limbs").size()==lost_before+1,"actual repeated snapshot does not replay art")
	for m in failures:push_error(m)
	if failures.is_empty():print("PASS: real player pistol, exact limb behind broad body, two hits detach, live crawling, three head hits by HP, wall blocking, one-time LAN mask visual")
	get_tree().quit(0 if failures.is_empty() else 1)
