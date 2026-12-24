extends Node2D
var errors:Array[String]=[]
func check(ok:bool,msg:String)->void:
	if not ok: errors.append(msg)
func _ready()->void:
	var data=JSON.parse_string(FileAccess.get_file_as_string("res://assets/characters/skeletons/index.json"))
	check(int(data.version)>=4,"Expected eight-direction high-density source metadata")
	for skin in data.skins:
		var skin_data:Dictionary=data.skins[skin]
		var seen:Dictionary={}
		check(int(skin_data.pixel_scale)==2,"Expected half-scale high-density artwork: "+skin)
		for d in range(8):
			var pose:Dictionary=skin_data.directions[str(d)]
			check(pose.size()==15,"Missing independent part on "+skin+" direction "+str(d))
			for part in pose:
				if part not in ["torso","pelvis","head"]:
					check(pose[part].has("independent_rect") and pose[part].has("independent_hit_polygon"),"Complete independently drawn limb missing: "+skin+" "+part)
			if bool(skin_data.get("full_surface_art",false)):
				check(pose.torso.has("independent_rect") and pose.pelvis.has("independent_rect"),"Missing independently drawn complete torso/pelvis: "+skin)
			else:
				check(pose.torso.has("hidden_rect") and pose.pelvis.has("hidden_rect"),"Missing complete occluded body surfaces: "+skin)
			var key:=str(pose.head.rect)
			check(not seen.has(key),"Reused head artwork for different directions: "+skin)
			seen[key]=true
	var player=load("res://entities/player.tscn").instantiate()
	player.skin_id="boxhead"
	add_child(player)
	player.set_physics_process(false)
	var visual=player.visual_root
	var rig=visual._body_rig
	for d in range(8):
		var f:=Vector2.from_angle(d*PI*.25)
		rig.update_pose(d,f,Vector2.ZERO,false,false,.05,Color.WHITE)
		check(rig._direction==d,"Visible head and body should turn to exact octant")
		for side in ["left","right"]:
			check(absf(rig._bones["shin_"+side].rotation)<.25,"Standing knee should be extended, not squatting")
			check(rig.get_part("foot_"+side).scale.is_equal_approx(Vector2(.5,.5)),"Independent foot retains native scale")
		check(not rig._hidden_parts["torso"].visible,"Exact idle should hide occluded torso art when unarmed")
		for frame in range(32):
			rig.update_pose(d,f,f*52.0,false,false,.035,Color.WHITE)
			if bool(rig._skin_data.get("full_surface_art",false)):
				check(not rig._hidden_parts["torso"].visible and not rig._hidden_parts["pelvis"].visible,"Complete torso and pelvis must not draw duplicate occlusion art")
			else:
				check(rig._hidden_parts["torso"].visible and rig._hidden_parts["pelvis"].visible,"Movement must fill occluded torso and hips")
			for part in rig.ORDER:
				check(rig.get_part(part).scale.is_equal_approx(Vector2(.5,.5)),"Rigid walking part stretched: "+part)
		for frame in range(10):rig.update_pose(d,f,Vector2.ZERO,false,false,.05,Color.WHITE)
	# Verify the existing C and Shift controls drive separate continuous poses.
	var f:=Vector2(1,1).normalized()
	for frame in range(18):rig.update_pose(1,f,f*128,false,false,.035,Color.WHITE)
	check(rig._locomotion_mode=="walk","Ordinary movement should use walk cycle")
	player.is_sprinting=true
	visual._sync_visuals(.05)
	for frame in range(18):rig.update_pose(1,f,f*192,false,false,.035,Color.WHITE)
	check(rig._locomotion_mode=="run" and rig._run_blend>.9,"Shift sprint needs distinct run cycle")
	player.is_sprinting=false
	visual._sync_visuals(.05)
	rig.update_pose(1,f,Vector2.ZERO,false,false,.035,Color.WHITE)
	check(rig._settling and rig._strength>0.0,"Releasing movement must begin a stop animation")
	var prev_strength:float=rig._strength
	rig.update_pose(1,f,Vector2.ZERO,false,false,.035,Color.WHITE)
	check(rig._strength<prev_strength and rig._strength>0.0,"Stop should decelerate continuously")
	rig.update_pose(1,f,f*128,false,false,.035,Color.WHITE)
	check(not rig._settling and rig._strength>0.0,"Resume should continue existing animation")
	for frame in range(15):rig.update_pose(1,f,Vector2.ZERO,false,false,.035,Color.WHITE)
	check(rig._locomotion_mode=="idle" and rig._strength<.01 and not rig._settling,"Stop resolves into relaxed idle")
	player.set_crouching(true)
	visual._sync_visuals(.25)
	for frame in range(12):rig.update_pose(1,f,f*64,false,false,.035,Color.WHITE)
	check(rig._locomotion_mode=="crouch" and rig._crouch>.9,"C toggle must create crouch walk posture")
	player.set_crouching(false)
	visual._sync_visuals(.25)
	check(rig._crouch<.1,"C toggle exits crouch with a transition")
	for e in errors:push_error(e)
	if errors.is_empty():print("PASS: all skins have 8 different directional heads and 15 independent double-density parts; extended standing knees and rigid walk across 8 directions")
	get_tree().quit(0 if errors.is_empty() else 1)
