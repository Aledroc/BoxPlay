extends "res://tests/verify_hero_boot_visibility.gd"
var lobby:LobbyWorld
var failures:=0
func check(ok:bool,label:String)->void:
	if not ok:failures+=1;print("LOBBY_FAIL ",label)
func effective_z(item:CanvasItem)->int:
	var z:=item.z_index
	if item.z_as_relative and item.get_parent() is CanvasItem:return z+effective_z(item.get_parent())
	return z
func run()->void:
	var nm:=get_node("/root/NetworkManager")
	nm.local_player_skin="leon"
	lobby=preload("res://world/lobby_world.tscn").instantiate() as LobbyWorld
	add_child(lobby)
	for i in 12:await get_tree().process_frame
	var p:=lobby._get_local_player()
	p.skin_id="leon";p.set_physics_process(false)
	var vis=p.visual_root
	var cam:=get_viewport().get_camera_2d()
	if cam:cam.zoom=Vector2(3.0,3.0);cam.global_position=p.global_position+Vector2(0,-12.);cam.force_update_scroll()
	vis.set_process(false)
	var least:=1.0
	var floor_art:=lobby.current_room.get_node("CampGround/GroundIllustration") as Sprite2D
	var capture:=DisplayServer.get_name()!="headless" and OS.get_cmdline_user_args().has("--capture")
	for id in ["shotgun","grenade"]:
		for i in p.weapons.size():
			if p.weapons[i].weapon_id==id:p.select_weapon_index(i);break
		assert(p.active_weapon.weapon_id==id)
		for d in 8:
			p.facing_direction=Vector2.from_angle(d*PI/4.)
			p.velocity=Vector2.ZERO
			for i in 20:vis._sync_visuals(.035)
			var rig:Node2D=vis._body_rig
			var a:=fraction(rig,"foot_left");var b:=fraction(rig,"foot_right")
			least=minf(least,minf(a,b))
			for part in ["foot_left","foot_right","shin_left","shin_right"]:
				check(effective_z(rig.get_part(part))>effective_z(floor_art),id+" world ground below "+part+" "+str(d))
			if id=="grenade":
				var extent:Vector2=vis._weapon_sprite.get_rect().size*vis._weapon_sprite.scale
				check(extent.x<=8. and extent.y<=9.1 and vis._weapon_sprite.visible,"compact illustrated handheld item")
			print("LOBBY_POSE ",id," d=",d," feet=",a,",",b," held=",vis._weapon_sprite.get_rect().size*vis._weapon_sprite.scale," ankle=",rig._bones.foot_left.global_position,",",rig._bones.foot_right.global_position)
			if d in [0,1,7] and capture:
				await get_tree().process_frame;await RenderingServer.frame_post_draw
				get_viewport().get_texture().get_image().save_png("/tmp/lobby_%s_%d.png"%[id,d])
	var screen:=lobby._loadout_screen
	screen.set_mission_info({"name":"Поросль","difficulty_title":"Сержант","seed":777,"difficulty":1})
	screen.open_loadout({1:{"name":"Aledroc","ready":true}},1)
	for i in 15:await get_tree().process_frame
	var rect:=screen._content.get_global_rect()
	var card:Dictionary=screen._cards[0]
	var gap:float=card.confirm.get_global_rect().position.y-card.stratagems[0].button.get_global_rect().end.y
	print("LOBBY_BOARD size=",screen.size," board=",rect," gap=",gap," min=",screen._margin.get_combined_minimum_size())
	check(gap<=18. and rect.size.y<=screen.size.y*.91,"content-height board, no giant spacer")
	check(least>.40,"rest pose both feet have opaque visible pixels")
	if capture:
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("/tmp/lobby_loadout.png")
	print("LOBBY_POSE_PANEL_RESULT failures=",failures)
	get_tree().quit(1 if failures else 0)
