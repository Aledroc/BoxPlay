extends Node2D
const IDS:=["zombie","runner","devil","screamer","spitter","swamper","bomber","tank"]
var failures:Array[String]=[]
func check(ok:bool,msg:String)->void:
	if not ok and not failures.has(msg):failures.append(msg)
func frames(n:int)->void:
	for i in n:await get_tree().physics_frame
	await get_tree().process_frame
func _ready()->void:
	var target:=load("res://entities/player.tscn").instantiate() as PlayerEntity;add_child(target);target.set_physics_process(false)
	for id in IDS:
		var enemy:=load("res://entities/"+id+".tscn").instantiate() as CreatureBase;add_child(enemy)
		if enemy is ZombieEntity:enemy.is_emerging=false
		enemy.global_position=Vector2(200,640);target.global_position=Vector2(200,200);enemy.facing_direction=Vector2.UP
		var rig=enemy.visual_root._body_rig
		await frames(24)
		var min_gap:=INF;var phase:float=rig._phase
		for i in 28:
			await frames(1)
			check(rig._direction==6 and rig._strength>.4,"actual upward pursuit "+id)
			var torso:Vector2=rig._bones["torso"].global_position
			for side in ["left","right"]:
				var shoulder:Bone2D=rig._bones["upper_arm_"+side];var elbow:Bone2D=rig._bones["forearm_"+side];var wrist:Bone2D=rig._bones["hand_"+side]
				check(elbow.get_parent()==shoulder and wrist.get_parent()==elbow,"continuous independent joints "+id+" "+side)
				for p in ["upper_arm_","forearm_","hand_"]:
					var art:Sprite2D=rig.get_part(p+side)
					check(art.is_visible_in_tree() and art.z_index==4 and art.scale.is_equal_approx(Vector2(.5,.5)),"complete rigid rear arm "+id+" "+p+side)
				check(wrist.global_position.x<torso.x if side=="left" else wrist.global_position.x>torso.x,"rear wrist stays on its own side "+id+" "+side)
				check(elbow.global_position.x<torso.x if side=="left" else elbow.global_position.x>torso.x,"rear elbow stays on its own side "+id+" "+side)
			min_gap=minf(min_gap,float(rig._bones["hand_right"].global_position.x-rig._bones["hand_left"].global_position.x))
		check(min_gap>3. and rig._phase!=phase,"rear arms keep separate lanes through continuous movement "+id)
		enemy.set_physics_process(false);enemy.velocity=Vector2.ZERO;enemy.visual_root._sync_visuals(.05)
		for i in 14:enemy.visual_root._sync_visuals(.05)
		check(rig.get_part("hand_right").z_index==4 and rig.get_part("upper_arm_right").z_index==4,"rear idle retains whole right arm "+id)
		enemy.facing_direction=Vector2.RIGHT;enemy.visual_root._sync_visuals(.05)
		check(rig._direction==0 and rig.get_part("hand_right").z_index==-1,"profile keeps far-side depth "+id)
		print(id," rear minimum wrist gap=",min_gap)
		enemy.queue_free();await get_tree().process_frame
	for e in failures:push_error(e)
	if failures.is_empty():print("PASS: all eight actual infected use full rigid rear arms and preserve profile depths after natural stop")
	get_tree().quit(0 if failures.is_empty() else 1)
