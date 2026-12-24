extends Node2D
var failures:Array[String]=[]
func check(ok:bool,msg:String)->void:
	if not ok:failures.append(msg)
func frames(n:int)->void:
	for i in n:await get_tree().physics_frame
	await get_tree().process_frame
func _ready()->void:
	var actor:=load("res://entities/player.tscn").instantiate() as PlayerEntity;add_child(actor);actor.set_physics_process(false);actor.global_position=Vector2(100,0)
	var devil:=load("res://entities/devil.tscn").instantiate() as Devil;add_child(devil);devil.global_position=Vector2(100,360);devil.facing_direction=Vector2.UP
	var rig=devil.visual_root._body_rig
	await frames(24)
	check(rig._direction==6 and rig._locomotion_mode=="walk","actual upward pursuit uses back gait")
	var rear_left:Rect2=rig.get_part("foot_left").texture.region
	var rear_right:Rect2=rig.get_part("foot_right").texture.region
	var initial_phase:float=rig._phase
	var x_min:=INF
	for i in 26:
		await frames(1)
		var left:Vector2=rig._bones["foot_left"].global_position
		var right:Vector2=rig._bones["foot_right"].global_position
		x_min=minf(x_min,right.x-left.x)
		check(rig.get_part("shin_left").scale.is_equal_approx(Vector2(.5,.5)) and rig.get_part("shin_right").scale.is_equal_approx(Vector2(.5,.5)),"rigid independent legs, no scaling")
	check(x_min>3.0 and rig._phase!=initial_phase,"upward foot lanes stay separate while phase advances")
	devil.set_physics_process(false);devil.facing_direction=Vector2.DOWN;devil.visual_root._sync_visuals(.05)
	check(rig.get_part("foot_left").texture.region!=rear_left and rig.get_part("foot_right").texture.region!=rear_right,"rear heels are independent art, not sideways soles")
	for e in failures:push_error(e)
	if failures.is_empty():print("PASS: live Devil N/back pursuit with independently painted rear heels, separated rigid feet and continuous gait; min lane gap=",x_min)
	get_tree().quit(0 if failures.is_empty() else 1)
