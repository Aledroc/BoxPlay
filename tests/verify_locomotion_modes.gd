extends Node2D
var errors:Array[String]=[]
func check(ok:bool,msg:String)->void:
	if not ok:errors.append(msg)
func _ready()->void:
	var p=load("res://entities/player.tscn").instantiate()
	p.skin_id="boxhead"
	add_child(p)
	p.set_physics_process(false)
	var vis=p.visual_root;var rig=vis._body_rig
	var f:=Vector2(1,1).normalized()
	check(rig.is_configured(),"Runtime rig must be present")
	for frame in range(18):rig.update_pose(1,f,f*128,false,false,.035,Color.WHITE)
	check(rig._locomotion_mode=="walk","Ordinary movement uses walk")
	p.is_sprinting=true;vis._sync_visuals(.05)
	for frame in range(18):rig.update_pose(1,f,f*192,false,false,.035,Color.WHITE)
	check(rig._locomotion_mode=="run" and rig._run_blend>.9,"Shift causes distinct run cycle")
	p.is_sprinting=false;vis._sync_visuals(.05)
	rig.update_pose(1,f,Vector2.ZERO,false,false,.035,Color.WHITE)
	check(rig._settling and rig._strength>0.0,"Release finishes the current stride")
	var before:float=rig._strength
	rig.update_pose(1,f,Vector2.ZERO,false,false,.035,Color.WHITE)
	check(rig._strength<before and rig._strength>0.0,"Stop transition must be continuous")
	rig.update_pose(1,f,f*128,false,false,.035,Color.WHITE)
	check(not rig._settling and rig._strength>0.0,"Resuming must not reset cycle")
	for frame in range(15):rig.update_pose(1,f,Vector2.ZERO,false,false,.035,Color.WHITE)
	check(rig._locomotion_mode=="idle" and rig._strength<.01 and not rig._settling,"Stop resolves into relaxed idle")
	p.set_crouching(true);vis._sync_visuals(.25)
	for frame in range(12):rig.update_pose(1,f,f*64,false,false,.035,Color.WHITE)
	check(rig._locomotion_mode=="crouch" and rig._crouch>.9,"C toggle drives crouching gait")
	p.set_crouching(false);vis._sync_visuals(.25)
	check(rig._crouch<.1,"C toggle smoothly exits crouch")
	for e in errors:push_error(e)
	if errors.is_empty():print("PASS: walk, Shift sprint, C crouch, finish step, idle, resume without phase reset")
	get_tree().quit(0 if errors.is_empty() else 1)
