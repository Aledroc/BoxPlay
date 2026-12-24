extends Node2D
var failures:Array[String]=[]
func check(ok:bool,msg:String)->void:
	if not ok:failures.append(msg)
func frames(n:int)->void:
	for i in n:await get_tree().physics_frame
	await get_tree().process_frame
func _ready()->void:
	var player:=load("res://entities/player.tscn").instantiate() as PlayerEntity;add_child(player);player.set_physics_process(false);player.global_position=Vector2(185,0)
	var z:=load("res://entities/zombie.tscn").instantiate() as ZombieEntity;add_child(z);z.is_emerging=false
	var rig=z.visual_root._body_rig
	check(rig.uses_enemy_reference_pose() and rig.part_count()==15 and rig._skin_data.layout_id=="infected_soldier_unique_v2","actual ordinary infected opts into own 15-piece reference anatomy")
	check(rig._skin_data.layout_id!="hero_reference_single_v2","not a shared player skeleton")
	var ids:Dictionary={}
	for p in rig.ORDER:ids[p]=rig._bones[p].get_instance_id()
	await frames(24)
	check(z.global_position.x>5 and rig._locomotion_mode=="walk","actual pursuit moves and animates")
	player.global_position=z.global_position+Vector2(2,-120)
	await frames(35)
	check(rig._direction==6 or rig._direction==7,"actual turn to upward/rear view")
	var rear:Rect2=rig.get_part("head").texture.region
	player.global_position=z.global_position+Vector2(0,120)
	await frames(35)
	check((rig._direction==2 or rig._direction==1) and rig.get_part("head").texture.region!=rear,"independent front and rear head art without resetting skeleton")
	for p in rig.ORDER:check(rig._bones[p].get_instance_id()==ids[p],"same unique bone after movements")
	var initial:=Color(.80,.91,.72,1.)
	z.visual_root.modulate=initial
	z._play_hit_effect()
	await frames(3)
	z._play_hit_effect()
	await frames(15)
	check(z.visual_root.modulate.is_equal_approx(initial),"rapid repeated flash restores original creature color")
	z.set_physics_process(false);z.facing_direction=Vector2.RIGHT;z.visual_root._sync_visuals(.05)
	var zone:LimbHitZone=rig._zones["shin_left"]
	z.take_localized_damage(26.,player,Vector2.ZERO,"leg_left",zone.shape_node.global_position,Vector2.LEFT,"bullet",true,"shin_left")
	z.take_localized_damage(26.,player,Vector2.ZERO,"leg_left",zone.shape_node.global_position,Vector2.LEFT,"bullet",true,"shin_left")
	check(z.is_crawling() and not z.is_dead and z.has_lost_limb("leg_left"),"actual limb sever remains alive")
	z.knockback_velocity=Vector2.ZERO;z.hit_stun_timer=0.;player.global_position=z.global_position+Vector2(200,0)
	var start:=z.global_position;z.set_physics_process(true);await frames(40)
	check(z.global_position.distance_to(start)>5 and rig._crawl_blend>.9 and rig._crawl_phase>0.01,"actual AI crawl follows player after damage")
	check(not rig.get_part("foot_left").is_visible_in_tree() and rig.get_part("foot_right").is_visible_in_tree(),"detached branch hides only matching pieces")
	var dying:=load("res://entities/zombie.tscn").instantiate() as ZombieEntity;add_child(dying);dying.set_physics_process(false)
	var dying_rig=dying.visual_root._body_rig
	dying.take_damage(dying.max_health+1.,player,Vector2.ZERO,"test")
	await frames(9)
	check(dying.is_dead and dying_rig.visible and not dying.visual_root.char_sprite.visible and dying_rig._death_progress>0.,"undamaged lethal body uses the new independent death rig, not old texture")
	var other=load("res://entities/runner.tscn").instantiate();add_child(other);other.set_physics_process(false)
	check(other.visual_root._body_rig.uses_enemy_reference_pose() and other.visual_root._body_rig._skin_data.layout_id!=rig._skin_data.layout_id,"runner now keeps its own different anatomy, never the ordinary infected rig")
	for e in failures:push_error(e)
	if failures.is_empty():print("PASS: live unique infected art and directional pursuit, preserved damage/crawl, two-hit tint restores original color, different runner anatomy")
	get_tree().quit(0 if failures.is_empty() else 1)
