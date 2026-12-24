extends Node2D
var failures:Array[String]=[]
var mission:MissionWorld
var actor:PlayerEntity
var lamp:ChestFlashlight
var cam:Camera2D
var root_prop:Node2D
var ground:Vector2
func check(ok:bool,msg:String)->void:
	if not ok:failures.append(msg)
func frames(n:int)->void:
	for i in n:await get_tree().process_frame
func darker_pixels(clear:Image,shadowed:Image)->int:
	var count:=0
	var min_x:=roundi(clear.get_width()*.16);var max_x:=roundi(clear.get_width()*.86)
	var min_y:=roundi(clear.get_height()*.28);var max_y:=roundi(clear.get_height()*.80)
	for y in range(min_y,max_y,3):
		for x in range(min_x,max_x,3):
			var a:=clear.get_pixel(x,y);var b:=shadowed.get_pixel(x,y)
			if a.r-b.r>.035 and a.g-b.g>.035:count+=1
	return count
func _ready()->void:
	mission=load("res://world/missions/mission_world.tscn").instantiate() as MissionWorld
	mission.mission_seed=777;mission.difficulty_index=1;add_child(mission)
	mission.set_process(false);mission.set_physics_process(false)
	if mission.hazards:mission.hazards.set_process(false);mission.hazards.set_physics_process(false)
	if mission._hud:mission._hud.hide()
	if mission.hud:mission.hud.hide()
	if mission._heli:mission._heli.hide()
	if mission.camera:mission.camera.enabled=false
	var center:=mission.landing_pos+Vector2(35,0)
	root_prop=mission.spawn_prop("artillery",center,{})
	var occ:=root_prop.get_node("GroundLightOccluder") as LightOccluder2D
	var sum:=Vector2.ZERO
	for q in occ.occluder.polygon:sum+=q
	ground=occ.to_global(sum/occ.occluder.polygon.size())
	actor=mission.players[0];actor.skin_id="boxhead";actor.set_physics_process(false);actor.use_mouse_aim=false
	lamp=actor.get_node("ChestFlashlight") as ChestFlashlight
	check(lamp.lamp.shadow_enabled and (lamp.lamp.shadow_item_cull_mask&1)!=0 and (lamp.lamp.shadow_item_cull_mask&occ.occluder_light_mask)!=0,"native shadow masks include both receivers and actual environment occluder")
	check((actor.visual_root._actor_light_occluder.occluder_light_mask&GameGroundShadow.player_light_bit(actor.player_index))==0,"own chest light does not occlude itself")
	check(occ.occluder.polygon.size()>=3,"actual object has a valid ground silhouette")
	if DisplayServer.get_name()=="headless":
		if failures.is_empty():print("PASS: native flashlight setup and self-occlusion mask; live pixel comparison requires a rendering display")
	else:
		cam=Camera2D.new();cam.enabled=true;cam.zoom=Vector2.ONE*2.35;cam.position=center+Vector2(0,5);add_child(cam)
		mission.current_room.set_day_night(450.)
		for side in [-1.,1.]:
			actor.global_position=ground+Vector2(side*110,13);actor.reset_physics_interpolation()
			actor.current_aim_direction=(ground-(actor.global_position+Vector2(0,-12))).normalized()
			actor.facing_direction=actor.current_aim_direction
			lamp.lamp.shadow_enabled=false
			await frames(24);await RenderingServer.frame_post_draw
			var clear:=get_viewport().get_texture().get_image()
			lamp.lamp.shadow_enabled=true
			await frames(12);await RenderingServer.frame_post_draw
			var shadowed:=get_viewport().get_texture().get_image()
			var n:=darker_pixels(clear,shadowed)
			check(n>500,"real pixels behind the object must lose flashlight illumination from side "+str(side)+", measured "+str(n))
			print("FLASHLIGHT ACTUAL RENDER side=",side," samples darker=",n)
		if failures.is_empty():print("PASS: native flashlight occlusion changes actual rendered pixels for left and right aim")
	for e in failures:push_error(e)
	get_tree().quit(0 if failures.is_empty() else 1)
