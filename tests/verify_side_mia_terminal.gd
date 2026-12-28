extends Node
const INSPECT:=preload("res://tests/inspect_puzzle_driver.gd")
const AUDIT:=preload("res://tests/audit_puzzle_driver.gd")
const WORLD:=preload("res://world/missions/mission_world.tscn")
func _ready()->void:_run.call_deferred()
func frames(n:int=5)->void:
	for i in n:await get_tree().process_frame
func check_route(world:MissionWorld,idx:int,point:Vector2,status_part:String)->bool:
	world._update_minimap(1.)
	world._hud.command_surface.queue_redraw()
	await frames()
	var tracked:Dictionary=world._hud.tracked_side()
	var actor:=world._get_local_player()
	var distance:=roundi(actor.global_position.distance_to(point))
	var layout:Dictionary=world._hud.command_surface._last_layout
	var ok:bool=world._hud.tracked_side_index==idx and Vector2(tracked.get("pos",Vector2.INF)).distance_to(point)<.01 and str(tracked.get("status","")).contains(status_part)
	if not OS.has_feature("headless") and DisplayServer.get_name()!="headless":ok=ok and int(layout.get("navigation_distance",-10))==distance
	print("MIA_ROUTE stage=",world.side_jobs[idx].stage," target=",tracked.get("pos")," expected=",point," status=",tracked.get("status")," bearing_distance=",layout.get("navigation_distance")," expected_distance=",distance," ok=",ok)
	return ok
func capture(world:MissionWorld,filename:String,point:Vector2)->void:
	if not OS.get_cmdline_user_args().has("--capture"):return
	world.camera.global_position=point;world.camera.reset_smoothing();world.camera.force_update_scroll()
	await frames()
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("/tmp/lotus-mia/"+filename+".png")
func _run()->void:
	var seed_value:=-1
	for seed in [3,13,22,777,7,9,1,2]:
		if "side_mia" in MissionGenerator.generate_summary(seed,2).side_types:seed_value=seed
		if seed_value>=0:break
	if seed_value<0:get_tree().quit(1);return
	var world:=WORLD.instantiate() as MissionWorld
	world.mission_seed=seed_value;world.difficulty_index=2
	add_child(world);await get_tree().process_frame;await get_tree().process_frame
	world.set_process(false);world.set_physics_process(false);world._end_intro();world.phase="station"
	await get_tree().create_timer(.25).timeout
	await get_tree().physics_frame;await get_tree().physics_frame
	var job:RefCounted
	for j in world.side_jobs:
		if j.id=="side_mia":job=j;break
	if job==null:get_tree().quit(1);return
	var p:=world._get_local_player();p.set_physics_process(false)
	var idx:int=world.side_jobs.find(job)
	var hud=world._hud
	hud.set_insertion_hud_alpha(1.);hud.command_surface.set_reveal(1.)
	job.tick(.5)
	if not job.ready:get_tree().quit(1);return
	p.global_position=job.trace;job.tick(3.1)
	world._update_minimap(1.);hud.toggle_tactical_map();await frames()
	var map:Control=hud.tactical_map
	var event:=InputEventMouseButton.new();event.button_index=MOUSE_BUTTON_RIGHT;event.pressed=true
	event.position=job.pin()/map.map_size*map.size
	hud._on_map_gui_input(event);hud.toggle_tactical_map()
	var selected:bool=hud.tracked_side_index==idx and await check_route(world,idx,job.trace,"ОСМОТР")
	var gate:bool=is_zero_approx(job.elapsed) and not job.scout.visible
	if not INSPECT.open_e(world):get_tree().quit(1);return
	var panel:Control=world._field_terminal
	await frames()
	var scene:Control=panel._inspect_graph
	var table_fit:bool=Rect2(Vector2.ZERO,scene.size).encloses(scene._table_rect())
	var panel_fit:bool=Rect2(Vector2.ZERO,get_viewport().get_visible_rect().size).encloses(panel._panel.get_global_rect())
	print("MIA_STYLE table_fit=",table_fit," panel_fit=",panel_fit)
	await capture(world,"00-inspection",job.trace)
	var partial:bool=INSPECT.partial(panel,true) and not bool(job.state.get("mia_terminal_started",false))
	var retained:Array=panel.puzzle.values.duplicate()
	world._close_field_terminal();INSPECT.open_e(world)
	var saved:bool=panel.puzzle.values==retained
	await capture(world,"00-inspection-progress",job.trace)
	var inspection_done:bool=INSPECT.solve(panel,true)
	var a:bool=table_fit and panel_fit and gate and selected and partial and saved and inspection_done and job.state.mia_terminal_started and not p.input_locked
	p.global_position+=Vector2(120,120);job.tick(3.1)
	var found:bool=job.stage==1 and job.scout.visible and not job.done
	p.global_position=job.scout.global_position
	var before_claim:bool=await check_route(world,idx,job.scout.global_position,"ВЫЖИВШИЙ")
	await capture(world,"01-scout",job.scout.global_position)
	var peer:=world._spawn_player_for_slot(2);peer.set_physics_process(false);peer.global_position=job.scout.global_position
	var claimed:=world._claim_nearest_rescue(peer)
	job.tick(.1)
	var following:bool=await check_route(world,idx,job.meeting,"К ПУНКТУ")
	# Preserve separate world rings for the survivor and meeting ground.
	var rings:Array=job.rings()
	var rings_ok:bool=rings.size()==2 and Vector2(rings[0].x,rings[0].y).distance_to(job.scout.global_position)<.01 and Vector2(rings[1].x,rings[1].y).distance_to(job.meeting)<.01
	world.players.erase(peer);peer.queue_free();await get_tree().process_frame
	job.tick(.1)
	var lost:bool=job.follow_owner==0 and await check_route(world,idx,job.scout.global_position,"ВЫЖИВШИЙ")
	p.global_position=job.scout.global_position
	var reclaimed:bool=world._claim_nearest_rescue(p)
	job.tick(.1)
	var directed:bool=await check_route(world,idx,job.meeting,"К ПУНКТУ")
	await capture(world,"02-meeting",job.scout.global_position)
	var b:bool=found and before_claim and claimed and following and rings_ok and lost and reclaimed and directed
	# Controlled arrival, not a new navigation test.
	p.global_position=job.meeting;job.scout.global_position=job.meeting;job.tick(.1)
	var arrived:bool=job.stage==3 and not job.done and world._side_bonus()==0 and await check_route(world,idx,job.meeting,"ТАБЕЛЬ")
	await capture(world,"03-receipt",job.meeting)
	if not arrived:print("SIDE_MIA_TERMINAL arrival failed ",job.stage);get_tree().quit(1);return
	if not world._open_field_terminal(p):get_tree().quit(1);return
	panel.command("confirm")
	var audit_wrong:bool=panel.visible and not bool(job.state.get("mia_terminal_received",false))
	var audit_solved:bool=AUDIT.solve(panel)
	world._tick_side_objectives(.1)
	var bonus:int=world._side_bonus()
	world._tick_side_objectives(.1);world._update_minimap(1.)
	var c:bool=audit_wrong and audit_solved and arrived and job.done and bonus==job.bonus_xp and world._side_bonus()==bonus and job.sign.texture==job.DONE_SIGN and not p.input_locked and not world._finished and hud.tracked_side().is_empty()
	print("SIDE_MIA_TERMINAL entry_resume=",a," reveal_claim_and_arrival=",b," receipt=",c)
	world.queue_free();await get_tree().process_frame
	get_tree().quit(0 if a and b and c else 1)
