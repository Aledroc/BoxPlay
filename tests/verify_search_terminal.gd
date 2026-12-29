extends Node
const RESTORE:=preload("res://tests/restore_puzzle_driver.gd")
const BEARING:=preload("res://tests/search_bearing_driver.gd")
## Three end-to-end scenarios of ordinary fictional search documents.
const SCENE:=preload("res://world/missions/mission_world.tscn")
func _ready()->void:_run.call_deferred()
func shot(world:MissionWorld,actor:PlayerEntity,name:String)->void:
	if not OS.get_cmdline_user_args().has("--capture"):return
	world.camera.global_position=actor.global_position;world.camera.reset_smoothing();world.camera.force_update_scroll();actor.reset_physics_interpolation()
	for i in 12:await get_tree().process_frame
	await RenderingServer.frame_post_draw;get_viewport().get_texture().get_image().save_png("/tmp/lotus-fixes/search-"+name+".png")

func _run()->void:
	var seed_value:=-1
	for level in [2,5,8]:
		var found:=false
		for seed in range(1,81):
			if not MissionGenerator.generate_summary(seed,level).stations.any(func(st):return st.objective.mode=="search"):continue
			var plan:=MissionGenerator.generate(seed,level)
			for station in plan.stations:
				if station.objective.mode!="search":continue
				var site:Dictionary=plan.mission_sites.get(station.index,{})
				if site.is_empty():continue
				found=site.parts.size()==2 and float(site.parts[0].width)>=180. and float(site.parts[1].width)>=149. and site.stage_points.size()==2 and site.border_count==0 and site.access_path.size()>=2
				print("SEARCH_RELAY_PLAN seed=",seed," level=",level," ok=",found)
				if found and level==2:seed_value=seed
				if found:break
			if found:break
		if not found:get_tree().quit(1);return
	if seed_value<0:get_tree().quit(1);return
	var world:=SCENE.instantiate() as MissionWorld
	world.mission_seed=seed_value;world.difficulty_index=2;add_child(world)
	var begin:=Time.get_ticks_msec()
	while world.phase=="landing" and Time.get_ticks_msec()-begin<55000:await get_tree().process_frame
	world.set_process(false);world.set_physics_process(false)
	var obj:MissionObjective
	for task in world.objectives:
		if task.mode=="search":obj=task;break
	if obj==null:
		print("SEARCH_TERMINAL no objective");get_tree().quit(1);return
	var p:=world._get_local_player();p.set_physics_process(false)
	p.global_position=obj.zone;world._tick_station(0.0)
	var site:Dictionary=world.plan.mission_sites.get(obj.index,{})
	var nav:RID=world.current_room.nav_region.get_navigation_map()
	var route_ok:bool=not site.is_empty() and obj._stage_points==site.stage_points and site.parts.all(func(part):return not world.is_spawn_pos_walkable(part.pos,0.))
	for point in site.get("stage_points",[]):
		var path:=NavigationServer2D.map_get_path(nav,world.landing_pos,point,true)
		route_ok=route_ok and world.is_spawn_pos_walkable(point) and path.size()>1 and Vector2(path[-1]).distance_to(point)<3.
	print("SEARCH_RELAY_ROUTE ok=",route_ok)
	if not route_ok:get_tree().quit(1);return
	world.station_index=obj.index;world._hud.clear_messages();world._hud.set_insertion_hud_alpha(1.);world._hud.command_surface.set_reveal(1.);world._update_hud(1.);world._update_minimap(1.)
	if OS.get_cmdline_user_args().has("--capture"):
		world.camera.zoom=Vector2(1.08,1.08)
		p.global_position=obj.zone+Vector2(18,30)
		world.camera.global_position=Vector2(site.compound_bounds.get_center())+Vector2(0,-25);world.camera.reset_smoothing();world.camera.force_update_scroll()
		for i in 12:await get_tree().process_frame
		await RenderingServer.frame_post_draw;get_viewport().get_texture().get_image().save_png("/tmp/bl-search/capture.png")
	p.global_position=obj.checkpoint;obj.tick(2.0)
	var wait_gate:=obj.stage==0 and obj.stage_time==0.0
	var opened:=RESTORE.open_e(world)
	var panel:Control=world._field_terminal
	panel.command("confirm")
	var wrong:bool=panel.visible and not bool(obj.state.get("search_terminal_running",false))
	var partial:bool=RESTORE.partial(panel)
	var retained:Array=panel.puzzle.values.duplicate()
	world._close_field_terminal();RESTORE.open_e(world)
	var saved:bool=panel.puzzle.values==retained
	var restored:bool=RESTORE.solve(panel)
	var a:bool=wait_gate and opened and wrong and partial and saved and restored and not panel.visible and not p.input_locked and world.search_guidance(obj,p).is_empty()
	p.global_position+=Vector2(100,100)
	obj.tick(18.1)
	p.global_position=obj.checkpoint
	var second_open:=world._open_field_terminal(p)
	if not second_open:get_tree().quit(1);return
	var record:Array=obj.state.search_bearing_records.duplicate()
	var hidden:bool=obj.cargo.is_empty() and obj.state.search_record_centers.size()==int(obj.params.count)
	for box in obj._main_cargo_boxes:hidden=hidden and is_instance_valid(box) and not box.visible
	var actual:bool=panel.puzzle.kind=="search_bearings" and panel.puzzle.source==record and record.size()==int(obj.params.count)*2
	var correct:=BEARING.answer(record,0)
	panel._bearing_direction((int(correct/5)+1)%9);panel._bearing_band(correct%5);panel.command("confirm")
	var wrong_sector:bool=panel.puzzle.values[0]==-1
	var first_mark:bool=BEARING.mark(panel,0)
	world._close_field_terminal();world._open_field_terminal(p)
	var saved_sector:bool=panel.puzzle.values[0]==correct
	var solved_sectors:=BEARING.solve(panel)
	# A deliberately invalid hidden point stands for a changed obstruction.
	# The actual resolved coarse record must be updated before entering search.
	obj._main_cargo_boxes[0].global_position=Vector2(-1000.,-1000.)
	p.global_position+=Vector2(100,100);obj.tick(18.1)
	var reissued:bool=obj.stage==1 and not obj.state.search_terminal_running and obj.field_terminal_offer().get("target",[])!=record
	if not reissued:
		print("SEARCH_RECHECK failed stage=",obj.stage," running=",obj.state.search_terminal_running)
		get_tree().quit(1);return
	record=obj.state.search_bearing_records.duplicate()
	p.global_position=obj.checkpoint
	var reopened:=world._open_field_terminal(p)
	var resolved:bool=reopened and panel.puzzle.source==record and BEARING.solve(panel)
	p.global_position+=Vector2(100,100);obj.tick(18.1)
	var b:bool=second_open and actual and hidden and wrong_sector and first_mark and saved_sector and solved_sectors and reissued and resolved and obj.stage==2 and obj.cargo.size()==int(obj.params.count) and obj.state.found==0 and not p.input_locked
	var boxes:=obj.cargo.duplicate()
	var find_art:Array=[]
	for item in boxes:
		var path:String=item.box.texture.resource_path
		if path not in find_art:find_art.append(path)
	b=b and find_art.size()==mini(boxes.size(),3) and find_art.all(func(path):return MissionObjective.SEARCH_RECORD.is_find(path))
	var guide:=world.search_guidance(obj,p)
	var exact_hidden:=true
	var distinct:=true
	var actual_centers:Array=[]
	var rings:=world._collect_objective_rings()
	for i in boxes.size():
		var item:Dictionary=boxes[i]
		var point:Vector2=item.box.global_position
		var sector:Vector2=item.sector_center
		actual_centers.append(sector)
		distinct=distinct and world.is_spawn_pos_walkable(point) and world.archive_relay_reachable(obj.zone,point) and point.distance_to(sector)>1. and point.distance_to(sector)<MissionObjective.SEARCH_SECTOR_RADIUS
		for j in i:
			distinct=distinct and point.distance_to(boxes[j].box.global_position)>70.
		var coarse:=false
		for ring in rings:
			if Vector2(ring.x,ring.y).distance_to(point)<1.:exact_hidden=false
			if Vector2(ring.x,ring.y).distance_to(sector)<1. and is_equal_approx(ring.z,MissionObjective.SEARCH_SECTOR_RADIUS):coarse=true
		print("SEARCH_SITE ",i," actual=",point," sector=",sector," offset=",point.distance_to(sector)," walkable=",world.is_spawn_pos_walkable(point)," coarse=",coarse," neighbor_dist=",point.distance_to(boxes[0].box.global_position))
		distinct=distinct and coarse
	b=b and MissionObjective.SEARCH_RECORD.encode(actual_centers,obj.zone)==record and guide.area and guide.pins.size()==boxes.size() and exact_hidden and distinct and is_equal_approx(obj.progress_ratio(),.30)
	world._hud.set_insertion_hud_alpha(1.);world._update_minimap(1.);world._update_station_markers()
	world._hud.toggle_tactical_map()
	await shot(world,p,"sectors")
	world._hud.toggle_tactical_map()
	var first_item:Dictionary=boxes[0]
	p.global_position=first_item.sector_center;obj.tick(.1)
	var found:bool=first_item.revealed and obj.state.found==1 and not p.carrying_cargo
	p.global_position=first_item.box.global_position;obj.tick(.1)
	var carried:=world.search_guidance(obj,p)
	var delivery_guide:bool=p.carrying_cargo and carried.carrying and Vector2(carried.target).is_equal_approx(obj.dropoff)
	p.global_position=obj.dropoff+Vector2(70,0);world._update_search_prompt(p);world._update_minimap(1.);world._update_station_markers()
	var prompt:bool=world._search_prompt!=null and world._search_prompt.visible and world._search_prompt.text.contains("СДАЙТЕ")
	await shot(world,p,"carry")
	p.global_position=obj.dropoff;obj.tick(.1)
	var resumed:=world.search_guidance(obj,p)
	var route_resumes:bool=not p.carrying_cargo and int(obj.state.delivered)==1 and not bool(resumed.carrying) and Vector2(resumed.target).distance_to(obj.dropoff)>1.
	for i in range(1,boxes.size()):
		var item:Dictionary=boxes[i]
		p.global_position=item.box.global_position;obj.tick(.1);obj.tick(.1)
		p.global_position=obj.dropoff;obj.tick(.1)
	var pending:bool=found and delivery_guide and prompt and route_resumes and obj.cargo.is_empty() and not obj.done and int(obj.state.delivered)==int(obj.params.count) and is_equal_approx(obj.progress_ratio(),.95)
	p.global_position=obj.zone
	world._open_field_terminal(p)
	var ledger:bool=panel.puzzle.kind=="search_inventory" and panel.puzzle.target==obj.state.search_received_ids and MissionObjective.SEARCH_RECORD.receipt_valid(panel.puzzle.target,int(obj.params.count))
	await shot(world,p,"archive-pack")
	panel.command("confirm")
	obj.tick(.1)
	world._update_search_prompt(p)
	var c:bool=pending and ledger and obj.done and not panel.visible and not p.input_locked and not world._search_prompt.visible and obj.progress_ratio()==1.
	print("SEARCH_TERMINAL entry_resume=",a," sectors_and_process=",b," collect_and_ledger=",c," distinct=",distinct," hidden=",exact_hidden," found=",found," carry=",delivery_guide," prompt=",prompt," resume=",route_resumes)
	obj.cleanup();obj=null;world.queue_free();await get_tree().process_frame
	get_tree().quit(0 if a and b and c else 1)
