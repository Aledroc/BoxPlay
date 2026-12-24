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
	var weapon:=actor.equip_weapon_by_id("m16a1")
	check(weapon!=null,"existing game item can be equipped")
	actor.select_weapon_index(actor.weapons.find(weapon))
	var vis=actor.visual_root
	var rig=vis._body_rig
	check(rig.has_method("uses_reference_pose") and rig.uses_reference_pose() and rig.part_count()==15,"actual runtime uses first shared reference hero")
	var skeleton_id:int=rig._skeleton.get_instance_id()
	var bones:Dictionary={}
	for p in rig.ORDER:bones[p]=rig._bones[p].get_instance_id()
	Input.action_press("p1_move_right");Input.action_press("p1_move_down")
	await wait_frames(22)
	check(is_equal_approx(actor.velocity.length(),128.) and rig._locomotion_mode=="walk","actual local walk speed and cycle")
	Input.action_press("p1_sprint")
	await wait_frames(24)
	check(actor.is_sprinting and is_equal_approx(actor.velocity.length(),192.) and rig._locomotion_mode=="run" and rig._run_blend>.9,"actual Shift run and separate gait")
	check(rig.held_visual_pose().visible and vis._weapon_sprite.visible and vis._weapon_sprite.get_parent()==vis and float(rig.held_visual_pose().grip_error)<2.0,"separate in-game weapon sprite with two palm attachments while running")
	Input.action_release("p1_sprint");Input.action_release("p1_move_right");Input.action_release("p1_move_down")
	await wait_frames(7)
	check(rig._settling,"real stop starts seamless transfer")
	await wait_frames(25)
	check(not rig._settling and rig._strength<.01 and rig._locomotion_mode=="idle","real stop settles to idle")
	Input.action_press("p1_crouch");await wait_frames(1);Input.action_release("p1_crouch")
	await wait_frames(15)
	check(actor.is_crouching and rig._crouch>.9,"actual C enters crouch")
	Input.action_press("p1_move_right");Input.action_press("p1_move_down");await wait_frames(20)
	check(is_equal_approx(actor.velocity.length(),64.) and rig._locomotion_mode=="crouch","actual crouched movement speed and distinct pose")
	check(rig.held_visual_pose().visible and float(rig.held_visual_pose().grip_error)<2.0,"separate item remains attached in crouch")
	Input.action_release("p1_move_right");Input.action_release("p1_move_down")
	Input.action_press("p1_crouch");await wait_frames(1);Input.action_release("p1_crouch")
	await wait_frames(20)
	check(not actor.is_crouching and rig._crouch<.1,"actual C exits crouch")
	Input.action_press("p1_move_up");await wait_frames(16)
	check(rig._direction==6,"actual upward direction uses back")
	check(vis._weapon_sprite.z_index<rig.get_part("torso").z_index and rig.get_part("hand_left").z_index<rig.get_part("torso").z_index and rig.get_part("hand_right").z_index<rig.get_part("torso").z_index,"Back view hides held art and fists behind the torso")
	var rear:Rect2=rig.get_part("head").texture.region
	Input.action_release("p1_move_up");Input.action_press("p1_move_down");await wait_frames(20)
	check(rig._direction==2 and rig.get_part("head").texture.region!=rear,"actual down uses independent front art, not back")
	Input.action_release("p1_move_down");await wait_frames(25)
	check(rig._skeleton.get_instance_id()==skeleton_id,"same runtime Skeleton2D after all postures")
	for p in rig.ORDER:
		check(rig._bones[p].get_instance_id()==bones[p] and rig.get_part(p).scale.is_equal_approx(Vector2(.5,.5)),"same, rigid un-stretched bone and artwork: "+p)
	check(is_equal_approx(vis.position.y,0.),"no second legacy up/down lift")
	# Equip another existing hero without replacing the actual skeleton; its
	# legacy geometry is unchanged until that skin receives approved art.
	actor.skin_id="boykisser";vis._sync_visuals(.05)
	check(not rig.uses_reference_pose() and rig._skeleton.get_instance_id()==skeleton_id,"existing other skin remains on old art in the same rig")
	actor.skin_id="boxhead";vis._sync_visuals(.05)
	check(rig.uses_reference_pose() and rig._skeleton.get_instance_id()==skeleton_id,"return to approved skin reuses same skeleton")
	for e in failures:push_error(e)
	if failures.is_empty():print("PASS: live Boxhead shared reference rig, S/N art, separate weapon attachment, Shift run 192, C crouch 64, stop, unchanged other hero skin and same skeleton")
	get_tree().quit(0 if failures.is_empty() else 1)
