extends "res://tests/verify_hero_boot_visibility.gd"
# Dense aim/facing vs movement samples, including first frames after art
# changes and stops. Visual transforms only; no item action is executed.
func run()->void:
	var actor:=preload("res://entities/player.tscn").instantiate() as PlayerEntity
	actor.skin_id="leon";actor.use_mouse_aim=false;actor.position=Vector2(640,360)
	add_child(actor);actor.set_physics_process(false);actor.visual_root.set_process(false)
	var art:=MissionWorld._make_weapon("m16a1");actor.equip_weapon(art);actor.select_weapon_index(actor.weapons.find(art))
	var vis=actor.visual_root
	var rig:Node2D=vis._body_rig
	var capture:=OS.get_cmdline_user_args().has("--capture")
	if capture:
		var camera:=Camera2D.new();camera.position=actor.position+Vector2(0,-17)
		camera.zoom=Vector2.ONE*4.;add_child(camera);camera.force_update_scroll()
	var least:=1.0;var worst_case:Array=[]
	var low:=0
	for mode in ["walk","run","crouch"]:
		actor.is_crouching=mode=="crouch";actor.is_sprinting=mode=="run"
		var speed:=64. if mode=="crouch" else 192. if mode=="run" else 128.
		for d in 24:
			var facing:=Vector2.from_angle(float(d)*TAU/24.)
			for move in 8:
				actor.facing_direction=facing
				actor.velocity=Vector2.from_angle(float(move)*TAU/8.)*speed
				for f in 7:
					vis._sync_visuals(.035)
					if capture:
						if mode=="crouch" and d==0 and move==3 and f==1:
							for i in 3:await get_tree().process_frame
							await RenderingServer.frame_post_draw
							var tag:="before" if OS.get_cmdline_user_args().has("--before") else "after"
							get_viewport().get_texture().get_image().save_png("/tmp/bl-r124/transition_"+tag+".png")
							print("TRANSITION_CAPTURE ",tag," left=",fraction(rig,"foot_left")," right=",fraction(rig,"foot_right"))
							get_tree().quit();return
						continue
					for side in ["left","right"]:
						var ratio:=fraction(rig,"foot_"+side)
						count+=1
						if ratio<least:
							least=ratio;worst_case=[mode,d,move,f,side,_last_occluders.duplicate()]
							if ratio<.35:print("NEW_LOW ",least," ",worst_case)
						if ratio<.40:low+=1
				# Check the actual gait settling frames, not only stable idle.
				actor.velocity=Vector2.ZERO
				for f in 4:
					vis._sync_visuals(.035)
					if capture:continue
					for side in ["left","right"]:
						var ratio:=fraction(rig,"foot_"+side)
						count+=1
						if ratio<least:
							least=ratio;worst_case=["stop_"+mode,d,move,f,side,_last_occluders.duplicate()]
							if ratio<.35:print("NEW_LOW ",least," ",worst_case)
						if ratio<.40:low+=1
	print("TRANSITIONS count=",count," min=",least," worst=",worst_case," below40=",low)
	get_tree().quit(0 if low==0 else 1)
