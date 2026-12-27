extends Node2D
const MONSTERS := ["zombie","runner","devil","screamer","spitter","swamper","bomber","tank"]
const PARTS := {"arm_left":"forearm_left","arm_right":"forearm_right","leg_left":"thigh_left","leg_right":"thigh_right"}
var failures:Array[String]=[]
func check(ok:bool,what:String)->void:
	if not ok:failures.append(what)
func spawn(kind:String)->CreatureBase:
	var z:=load("res://entities/"+kind+".tscn").instantiate() as CreatureBase
	z.position=Vector2(250,250)
	add_child(z)
	z.max_health=300
	z.health=300
	z.set_physics_process(false)
	return z
func _ready()->void:
	for kind in MONSTERS:
		for limb:String in PARTS:
			var z:=spawn(kind)
			await get_tree().physics_frame
			var rig=z.visual_root.get("_body_rig")
			check(rig!=null and rig.is_configured() and rig.part_count()==15,kind+": complete rig")
			if not rig or not rig.is_configured():
				z.queue_free()
				continue
			var f:=Vector2(1,1).normalized()
			rig.update_pose(1,f,Vector2.ZERO,false,false,.016,Color.WHITE)
			var zone:=rig._zones[PARTS[limb]] as LimbHitZone
			var n:=get_tree().get_nodes_in_group("detached_limbs").size()
			var amount:=100.0 if limb.begins_with("arm_") else 132.0
			var pos:=zone.shape_node.global_position
			z.take_localized_damage(amount,null,Vector2.ZERO,limb,pos,Vector2.RIGHT,"bullet",true,PARTS[limb])
			check(z.has_lost_limb(limb) and not rig.get_part(PARTS[limb]).is_visible_in_tree(),kind+": detached "+limb)
			var distal:="hand_"+limb.trim_prefix("arm_") if limb.begins_with("arm_") else "foot_"+limb.trim_prefix("leg_")
			check(not rig.get_part(distal).is_visible_in_tree(),kind+": whole distal branch hidden "+limb)
			var parts:=get_tree().get_nodes_in_group("detached_limbs")
			check(parts.size()==n+1,kind+": actual flying limb node "+limb)
			if parts.size()>n:
				var lost:=parts.back() as DetachedLimbEffect
				check(lost.get_child_count()>=3 and lost.travel.x>0,kind+": flying limb art and direction "+limb)
				lost.queue_free()
			check(z.health<300 and not z.is_dead,kind+": limb hit costs health but nonlethal "+limb)
			if limb.begins_with("leg_"):
				check(z.is_crawling() and z.limb_mobility_mult()<.5,kind+": crawl mobility "+limb)
				for i in 15:rig.update_pose(1,f,f*22,false,false,.05,Color.WHITE)
				var before:float=rig._crawl_phase
				for i in 12:rig.update_pose(1,f,f*22,false,false,.05,Color.WHITE)
				check(rig._crawl_blend>.9 and absf(rig._crawl_phase-before)>.01,kind+": active crawling animation")
			z.queue_free()
			await get_tree().process_frame
		var headshot:=spawn(kind)
		await get_tree().physics_frame
		var r=headshot.visual_root.get("_body_rig")
		if r and r.is_configured():
			var head:=r._zones["head"] as LimbHitZone
			headshot.take_localized_damage(2.0,null,Vector2.ZERO,"head",head.shape_node.global_position,Vector2.RIGHT,"bullet",true,"head")
			check(not headshot.is_dead and not headshot.has_lost_limb("head") and headshot.health<300.0,kind+": weak head hit must not auto-kill")
			headshot.take_localized_damage(400.0,null,Vector2.ZERO,"head",head.shape_node.global_position,Vector2.RIGHT,"bullet",true,"head")
			check(headshot.is_dead and headshot.has_lost_limb("head"),kind+": lethal damage still kills")
		headshot.queue_free()
		await get_tree().process_frame
	for msg in failures:push_error(msg)
	var subject:=spawn("zombie") as ZombieEntity
	await get_tree().physics_frame
	var body=subject.visual_root._body_rig
	body.update_pose(2,Vector2.DOWN,Vector2.ZERO,false,false,.016,Color.WHITE)
	var face:Sprite2D=body.get_part("head")
	var chin:=face.to_global(face.get_rect().position+face.get_rect().size*Vector2(.5,.82))
	subject.take_localized_damage(40,null,Vector2.ZERO,"head",chin,Vector2.RIGHT)
	check(subject.trauma_state.has("jaw") and not subject.is_dead,"jaw without execution")
	var arm:Sprite2D=body.get_part("forearm_left")
	for depth in [1,2]:
		subject.take_localized_damage(12,null,Vector2.ZERO,"arm_left",arm.to_global(arm.get_rect().get_center()),Vector2.RIGHT)
		check(int(subject.trauma_state.get("forearm_left",0))>>16==depth,"progressive wound")
	subject.apply_status(DamageSystem.STATUS_BURN,3.)
	subject._update_statuses(.35)
	subject.clear_status(DamageSystem.STATUS_BURN)
	check(subject.trauma_state.get("burn",0)==1,"persistent scorch")
	subject.melee_draw_left=.1
	subject.take_localized_damage(110,null,Vector2.ZERO,"leg_left",subject.global_position,Vector2.RIGHT)
	check(subject.is_stunned() and subject.melee_draw_left==0.,"leg loss cancels windup")
	subject.take_localized_damage(400,null,Vector2.ZERO,"head",chin,Vector2.RIGHT)
	check(subject.trauma_state.has("burst"),"repeat lethal head impact")
	subject.queue_free()
	if failures.is_empty():print("PASS: all eight actual monster scenes, 32 independent hand/foot branch severings, directed detached sprite effects, crawl and eight nonlethal weak head hits and subsequent lethal damage")
	get_tree().quit(0 if failures.is_empty() else 1)
