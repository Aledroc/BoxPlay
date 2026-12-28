extends Node2D
var failures:Array[String]=[]
var actor:PlayerEntity
func check(ok:bool,msg:String)->void:
	if not ok:failures.append(msg)
func wait_frames(count:int)->void:
	for i in count:
		await get_tree().physics_frame
	await get_tree().process_frame
func _ready()->void:
	actor=load("res://entities/player.tscn").instantiate() as PlayerEntity;actor.skin_id="boxhead";actor.use_mouse_aim=false;add_child(actor)
	var gun:=actor.equip_weapon_by_id("m16a1");actor.select_weapon_index(actor.weapons.find(gun))
	var vis=actor.visual_root;var rig=vis._body_rig
	var skeleton_id:int=rig._skeleton.get_instance_id()
	var bones:Dictionary={}
	for p in rig.ORDER:bones[p]=rig._bones[p].get_instance_id()
	var shared_layout:Dictionary=JSON.parse_string(FileAccess.get_file_as_string("res://assets/characters/skeletons/hero_shared_layout.json"))
	var atlases:Dictionary={}
	for sid in rig.REFERENCE_SKINS+["chief","deadpool"]:
		actor.skin_id=sid;actor.stamina=actor.max_stamina;vis._sync_visuals(.05)
		var shared:bool=sid in rig.REFERENCE_SKINS
		check(rig.uses_held_pose() and rig.part_count()==15 and (not shared or rig._skin_data.get("layout_id","")==shared_layout.layout_id),"live hero uses full 15-part presentation: "+sid)
		check(rig._skeleton.get_instance_id()==skeleton_id,"same Skeleton2D instance: "+sid)
		for p in rig.ORDER:
			check(rig._bones[p].get_instance_id()==bones[p],"same anatomical bone: "+sid+"/"+p)
		if shared:
			for d in shared_layout.directions:
				for p in shared_layout.directions[d]:
					check(rig._skin_data.directions[d][p].joint==shared_layout.directions[d][p],"fixed anatomical layout "+sid+"/"+d+"/"+p)
		Input.action_press("p1_move_up");await wait_frames(16)
		check(rig._direction==6 and rig._locomotion_mode=="walk","live back gait: "+sid)
		var rear:Rect2=rig.get_part("head").texture.region
		var rear_torso:Rect2=rig.get_part("torso").texture.region
		check(vis._weapon_sprite.z_index<rig.get_part("torso").z_index,"back item behind torso: "+sid)
		atlases[sid]=rig.get_part("head").texture.atlas.resource_path
		Input.action_release("p1_move_up");Input.action_press("p1_move_down");await wait_frames(18)
		check(rig._direction==2 and rig.get_part("head").texture.region!=rear and rig.get_part("torso").texture.region!=rear_torso,"independent front/back head and torso art: "+sid)
		Input.action_press("p1_sprint");await wait_frames(22)
		check(rig._locomotion_mode=="run" and is_equal_approx(actor.velocity.length(),192.),"live run: "+sid)
		check(rig.held_visual_pose().visible and float(rig.held_visual_pose().grip_error)<2.,"two palms attached: "+sid)
		Input.action_release("p1_sprint");Input.action_release("p1_move_down")
		await wait_frames(7);check(rig._settling,"live stop begins: "+sid)
		await wait_frames(25);check(not rig._settling and rig._strength<.01,"live stop settles: "+sid)
		Input.action_press("p1_crouch");await wait_frames(1);Input.action_release("p1_crouch");await wait_frames(15)
		Input.action_press("p1_move_right");await wait_frames(18)
		check(actor.is_crouching and rig._locomotion_mode=="crouch" and is_equal_approx(actor.velocity.length(),64.),"live crouch movement: "+sid)
		for p in rig.ORDER:
			check(rig.get_part(p).scale.is_equal_approx(Vector2(.5,.5)),"rigid artwork scale: "+sid+"/"+p)
		Input.action_release("p1_move_right")
		Input.action_press("p1_crouch");await wait_frames(1);Input.action_release("p1_crouch");await wait_frames(25)
	var distinct:Dictionary={}
	for sid in atlases:distinct[atlases[sid]]=true
	check(distinct.size()==atlases.size(),"each skin has independent texture atlas")
	actor.skin_id="chief";vis._sync_visuals(.05)
	check(not rig.uses_reference_pose() and rig.uses_held_pose() and rig._skeleton.get_instance_id()==skeleton_id,"older hero retains native atlas plus shared held presentation")
	for e in failures:push_error(e)
	if failures.is_empty():print("PASS: all live opted-in independently authored skins reuse the same 15 anatomical bones, front/back art, run/crouch/stop, held sprite and exact pivots")
	get_tree().quit(0 if failures.is_empty() else 1)
