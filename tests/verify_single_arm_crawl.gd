extends Node2D
const IDS:=["zombie","runner","devil","screamer","spitter","swamper","bomber","tank"]
var failures:Array[String]=[]
var player:PlayerEntity
func check(ok:bool,msg:String)->void:
	if not ok and not failures.has(msg):failures.append(msg)
func frames(n:int)->void:
	for i in n:await get_tree().physics_frame
	await get_tree().process_frame
func spawn(id:String)->CreatureBase:
	var z:=load("res://entities/"+id+".tscn").instantiate() as CreatureBase;add_child(z)
	if z is ZombieEntity:z.is_emerging=false
	z.global_position=Vector2(400,300);z.facing_direction=Vector2.RIGHT;z.set_physics_process(false)
	player.global_position=z.global_position+Vector2(600,0)
	return z
func aim_line(z:CreatureBase,parts:Array[String])->Dictionary:
	var rig=z.visual_root._body_rig;var space:=get_world_2d().direct_space_state
	for part in parts:
		var zone:LimbHitZone=rig._zones[part];var dest:=zone.shape_node.global_position
		for i in 48:
			var start:=dest-Vector2.from_angle(TAU*float(i)/48.)*100.
			var q:=PhysicsRayQueryParameters2D.create(start,dest);q.collision_mask=32;q.collide_with_bodies=false;q.collide_with_areas=true
			var hit:=space.intersect_ray(q)
			if not hit.is_empty() and hit.collider is LimbHitZone and hit.collider.actor==z and hit.collider.limb_id==zone.limb_id:
				return {"start":start,"dest":dest,"part":part,"hit":hit.position}
	return {}
func shoot(z:CreatureBase,limb:String)->bool:
	var side:=limb.trim_prefix("arm_");var line:=aim_line(z,["hand_"+side,"forearm_"+side,"upper_arm_"+side])
	if line.is_empty():return false
	player.global_position=line.start;player.current_aim_direction=(Vector2(line.dest)-Vector2(line.start)).normalized();player.facing_direction=player.current_aim_direction;player.active_weapon.cooldown_timer=0.
	await frames(2)
	if not player.fire_active_weapon():return false
	var hp:=z.health
	for i in 32:
		await get_tree().physics_frame
		if z.health<hp:return true
	return false
func sever(z:CreatureBase,limb:String,part:String)->void:
	var zone:LimbHitZone=z.visual_root._body_rig._zones[part]
	var threshold:=maxf(14.,z.max_health*(.25 if limb.begins_with("arm_") else .30))
	z.take_localized_damage(threshold*1.06,player,Vector2.ZERO,limb,zone.shape_node.global_position,Vector2.LEFT,"bullet",true,part)
func _ready()->void:
	player=load("res://entities/player.tscn").instantiate() as PlayerEntity;add_child(player);player.set_physics_process(false);player.active_weapon.spread_angle=0.
	for id in IDS:
		for lost in ["left","right"]:
			var stay:="right" if lost=="left" else "left";var z:=spawn(id);var rig=z.visual_root._body_rig
			await frames(3);sever(z,"leg_left","thigh_left")
			z.knockback_velocity=Vector2.ZERO;z.hit_stun_timer=0.;z.set_physics_process(true);await frames(46)
			check(z.is_crawling() and rig._crawl_blend>.9 and rig._crawl_support_mode=="both" and not z.is_dead,id+" ordinary crawl before arm damage")
			z.set_physics_process(false);z.velocity=Vector2.ZERO;await frames(2)
			var lost_limb:String="arm_"+str(lost);var line:=aim_line(z,["hand_"+lost,"forearm_"+lost,"upper_arm_"+lost])
			check(not line.is_empty(),id+" "+lost+" crawling arm has actual hittable physics zone")
			if id=="zombie":
				for attempt in 3:
					if z.has_lost_limb(lost_limb):break
					check(await shoot(z,lost_limb),"real pistol hits actual crawling "+lost_limb)
			else:sever(z,lost_limb,"forearm_"+lost)
			check(z.has_lost_limb(lost_limb) and not z.is_dead,id+" surviving arm sever "+lost)
			check(not rig.get_part("hand_"+lost).is_visible_in_tree() and rig.get_part("hand_"+stay).is_visible_in_tree(),id+" correct visible hand "+stay)
			player.global_position=z.global_position+Vector2(600,0);z.knockback_velocity=Vector2.ZERO;z.hit_stun_timer=0.;z.set_physics_process(true)
			var start:=z.global_position;var plant:=false;var lift:=false
			for i in 106:
				await get_tree().physics_frame
				if rig._crawl_support_mode==stay and rig._single_crawl_blend>.9:
					plant=plant or rig._crawl_support_planted;lift=lift or not rig._crawl_support_planted
			check(rig._crawl_support_mode==stay and rig._single_crawl_blend>.9 and plant and lift,id+" real solo "+stay+" plant/recover cycle")
			check(z.global_position.distance_to(start)>1.0 and z.limb_mobility_mult()<.28 and not z.is_dead,id+" living limited crawl on one hand")
			z.set_physics_process(false);sever(z,"arm_"+stay,"forearm_"+stay);z.velocity=Vector2(1,0)
			for i in 8:rig.update_pose(0,Vector2.RIGHT,z.velocity,false,false,.05,Color.WHITE)
			check(z.has_lost_limb("arm_left") and z.has_lost_limb("arm_right") and z.limb_mobility_mult()<.05 and rig._crawl_support_mode=="body" and not z.is_dead,id+" both lost, limited torso crawl, still alive")
			var hp:float=z.health;z.take_localized_damage(hp+1000,player,Vector2.ZERO,"head",z.global_position,Vector2.RIGHT,"bullet",true,"head")
			check(z.is_dead,id+" no immortality after loss of limbs")
			z.queue_free();await get_tree().process_frame
	# Actual LAN snapshot path derives same one-arm support solely from new
	# limb mask and host velocity. Repeated state must not create more effects.
	var world:=WorldScene.new();var entities:=Node2D.new();entities.name="Entities";world.add_child(entities);add_child(world);world.set_physics_process(false);world.set_process(false)
	world._apply_world_snapshot({"en":[[77,"zombie",900.,300.,65.,8,1.,0.,12.,0.,1.,0.,900.,300.]]})
	var puppet=world._net_enemies.get(77)
	if is_instance_valid(puppet):
		var p_rig=puppet.visual_root._body_rig;var prev:=get_tree().get_nodes_in_group("detached_limbs").size()
		var entry:=[77,"zombie",901.,300.,48.,10,1.,0.,9.,0.,-1.,0.,900.,300.]
		world._apply_world_snapshot({"en":[entry]})
		for i in 12:p_rig.update_pose(0,Vector2.RIGHT,puppet.velocity,false,false,.05,Color.WHITE)
		check(puppet.has_lost_limb("arm_left") and p_rig._crawl_support_mode=="right" and p_rig._single_crawl_blend>.9,"actual LAN host mask derives mirrored single arm crawl")
		var once:=get_tree().get_nodes_in_group("detached_limbs").size();world._apply_world_snapshot({"en":[entry]})
		check(once==prev+1 and get_tree().get_nodes_in_group("detached_limbs").size()==once,"single arm LAN effect only once")
	else:check(false,"LAN enemy missing")
	for e in failures:push_error(e)
	if failures.is_empty():print("PASS: all eight live infected, both single-arm cycles, actual crawler arm pistol hits, very limited armless crawl and LAN mask")
	get_tree().quit(0 if failures.is_empty() else 1)
