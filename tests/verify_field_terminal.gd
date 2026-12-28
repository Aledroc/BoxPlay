extends Node
## Three scenarios on actual generated fictional training panels.
const SCENE:=preload("res://world/missions/mission_world.tscn")
func _ready()->void:_run.call_deferred()
func _run()->void:
	var seed_value:=-1
	for level in [2,5,8]:
		var found:=false
		for seed in range(1,81):
			if not MissionGenerator.generate_summary(seed,level).stations.any(func(st):return st.objective.mode=="defuse"):continue
			var plan:=MissionGenerator.generate(seed,level)
			for st in plan.stations:
				if st.objective.mode!="defuse":continue
				var site:Dictionary=plan.mission_sites.get(st.index,{})
				if site.is_empty():continue
				found=site.stage_points.size()==3 and site.parts.size()==3 and float(site.parts[1].width)>=194. and float(site.parts[2].width)>=149. and site.border_count==0 and site.access_path.size()>=2
				print("TRAINING_SITE_PLAN seed=",seed," level=",level," ok=",found)
				if found and level==2:seed_value=seed
				if found:break
			if found:break
		if not found:get_tree().quit(1);return
	var world:=SCENE.instantiate() as MissionWorld
	world.mission_seed=seed_value;world.difficulty_index=2
	add_child(world)
	var deadline:=Time.get_ticks_msec()+30000
	while world.phase!="station" and Time.get_ticks_msec()<deadline:await get_tree().process_frame
	if world.phase!="station":get_tree().quit(1);return
	world.set_process(false);world.set_physics_process(false)
	var obj:MissionObjective
	for task in world.objectives:
		if task.mode=="defuse":obj=task;break
	if obj==null:
		print("TERMINAL no training mission");get_tree().quit(1);return
	var p:=world._get_local_player();p.set_physics_process(false)
	p.global_position=obj.zone;world._tick_station(0.0)
	var site:Dictionary=world.plan.mission_sites.get(obj.index,{})
	var nav:RID=world.current_room.nav_region.get_navigation_map()
	var route_ok:bool=not site.is_empty() and obj._stage_points==site.stage_points and site.parts.all(func(part):return not world.is_spawn_pos_walkable(part.pos,0.))
	for point in site.get("stage_points",[]):
		var path:=NavigationServer2D.map_get_path(nav,world.landing_pos,point,true)
		route_ok=route_ok and world.is_spawn_pos_walkable(point) and path.size()>1 and Vector2(path[-1]).distance_to(point)<3.
	print("TRAINING_SITE_ROUTE ok=",route_ok)
	if not route_ok:get_tree().quit(1);return
	p.global_position=obj.cargo[0].box.global_position;obj.tick(.1)
	p.global_position=obj.dropoff;obj.tick(.1)
	var board_position:Vector2=obj.state.training_terminal_pos
	if world._terminal_map_caption(obj.field_terminal_offer())!="СИМВОЛЫ":get_tree().quit(1);return
	world.station_index=obj.index;world._hud.clear_messages();world._hud.set_insertion_hud_alpha(1.);world._hud.command_surface.set_reveal(1.);world._update_hud(1.);world._update_minimap(1.)
	if OS.get_cmdline_user_args().has("--capture"):
		world.camera.zoom=Vector2(.94,.94)
		p.global_position=board_position+Vector2(12,30)
		world.camera.global_position=Vector2(site.compound_bounds.get_center())+Vector2(0,-25);world.camera.reset_smoothing();world.camera.force_update_scroll()
		world._markers.queue_redraw()
		for i in 12:await get_tree().process_frame
		await RenderingServer.frame_post_draw;get_viewport().get_texture().get_image().save_png("/tmp/bl-training/capture.png")
	p.global_position=board_position+Vector2(120,120)
	var remote_blocked:=not world._open_field_terminal(p)
	p.global_position=board_position
	var opened:=world._open_field_terminal(p)
	var panel:Control=world._field_terminal
	var a:=remote_blocked and opened and p.input_locked and panel.visible and not bool(obj.state.training_terminal_running)
	# A wrong choice cannot progress; correct first symbol persists on exit.
	var target:Array=panel.puzzle.target
	panel.cursor=(int(target[0])+1)%4;panel.command("confirm")
	var wrong:bool=panel.puzzle.values==[-1,-1,-1]
	panel.cursor=int(target[0]);panel.command("confirm")
	world._close_field_terminal()
	var exit_ok:bool=not p.input_locked and not panel.visible and panel.puzzle.values[0]==target[0]
	world._open_field_terminal(p)
	var b:bool=wrong and exit_ok and panel.puzzle.values[0]==target[0]
	for i in [1,2]:panel.cursor=int(target[i]);panel.command("confirm")
	var solved_first:=not panel.visible and not p.input_locked and bool(obj.state.training_terminal_running)
	p.global_position=board_position+Vector2(120,120);obj.tick(7.0)
	var working:bool=obj.stage==1 and obj.state.training_step==1
	obj.tick(11.1)
	var second:bool=obj.stage==2 and not obj.state.training_terminal_running
	p.global_position=obj.state.training_terminal_pos;world._open_field_terminal(p)
	var rotating:bool=panel.puzzle.kind=="rotate" and world._terminal_map_caption(obj.field_terminal_offer())=="ПОВОРОТЫ"
	for i in 3:
		panel.cursor=i
		while int(panel.puzzle.values[i])!=int(panel.puzzle.target[i]):panel.command("up")
	panel.command("confirm")
	p.global_position+=Vector2(120,120);obj.tick(18.1)
	var c:bool=solved_first and working and second and rotating and obj.stage==3 and not obj.done and not panel.visible and not p.input_locked
	print("FIELD_TERMINAL open=",a," wrong_exit_resume=",b," both_panels_process=",c)
	obj.cleanup();obj=null;world.queue_free();await get_tree().process_frame
	get_tree().quit(0 if a and b and c else 1)
