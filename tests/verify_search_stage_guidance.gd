extends Node
## Three end-to-end scenarios of ordinary fictional search documents.
const SCENE:=preload("res://world/missions/mission_world.tscn")
func _ready()->void:_run.call_deferred()
func status_matches(w:MissionWorld,obj:MissionObjective,expected:String,description_part:String,point:Vector2)->bool:
	w._update_station_markers();w._update_minimap(1.)
	var row:Dictionary=w._hud.station_rows[obj.index]
	var target:Vector2=w._objective_map_data(obj.index,obj).pos
	var ok:bool=row.status.text.contains(expected) and w._hud.active_desc_label.text.contains(description_part) and target.distance_to(point)<.1 and absf(float(row.bar.value)-obj.progress_ratio()*100.)<=.51
	print("SEARCH_GUIDE expected=",expected," row=",row.status.text," description=",w._hud.active_desc_label.text," target=",target," wanted=",point," progress=",row.bar.value," ok=",ok)
	return ok
func shot(world:MissionWorld,actor:PlayerEntity,name:String)->void:
	if not OS.get_cmdline_user_args().has("--capture"):return
	world.camera.global_position=actor.global_position;world.camera.reset_smoothing();world.camera.force_update_scroll();actor.reset_physics_interpolation()
	for i in 12:await get_tree().process_frame
	await RenderingServer.frame_post_draw;get_viewport().get_texture().get_image().save_png("/tmp/lotus-search/"+name+".png")

func _run()->void:
	var seed_value:=-1
	for seed in [777,3,4242,1,5,42,23,13,22,431]:
		if MissionGenerator.generate_summary(seed,2).stations.any(func(st):return st.objective.mode=="search"):seed_value=seed;break
	if seed_value<0:
		for seed in range(1,81):
			if MissionGenerator.generate_summary(seed,2).stations.any(func(st):return st.objective.mode=="search"):seed_value=seed;break
	if seed_value<0:get_tree().quit(1);return
	var world:=SCENE.instantiate() as MissionWorld
	world.mission_seed=seed_value;world.difficulty_index=2
	add_child(world);await get_tree().process_frame;await get_tree().process_frame
	world.set_process(false);world.set_physics_process(false);world._end_intro();world.phase="station"
	var obj:MissionObjective
	for task in world.objectives:
		if task.mode=="search":obj=task;break
	if obj==null:
		print("SEARCH_TERMINAL no objective");get_tree().quit(1);return
	var p:=world._get_local_player();p.set_physics_process(false)
	world._hud.set_insertion_hud_alpha(1.);world._hud.command_surface.set_reveal(1.)
	p.global_position=obj.zone;world._tick_station(0.0)
	p.global_position=obj.checkpoint;obj.tick(2.0)
	var wait_gate:bool=obj.stage==0 and obj.stage_time==0.0 and status_matches(world,obj,"Маяк [E]","настройка маяка",obj.checkpoint)
	var opened:=world._open_field_terminal(p)
	var panel:Control=world._field_terminal
	var target:Array=panel.puzzle.target
	var values:Array=panel.puzzle.values
	var first:=values.find(-1)
	panel.cursor=(int(target[first])+1)%4;panel.command("confirm")
	var wrong:bool=values[first]==-1
	panel.cursor=int(target[first]);panel.command("confirm")
	world._close_field_terminal();world._open_field_terminal(p)
	var saved:bool=int(panel.puzzle.values[first])==int(target[first])
	for i in values.size():
		if int(values[i])<0:panel.cursor=int(target[i]);panel.command("confirm")
	var a:bool=wait_gate and opened and wrong and saved and not panel.visible and not p.input_locked and world.search_guidance(obj,p).is_empty()
	p.global_position+=Vector2(100,100)
	obj.tick(4.)
	a=a and status_matches(world,obj,"Маяк 14с","можно отойти",obj.checkpoint)
	obj.tick(14.1)
	p.global_position=obj.checkpoint
	var second_gate:bool=status_matches(world,obj,"Сектора [E]","расшифровка секторов",obj.checkpoint)
	var second_open:=world._open_field_terminal(p)
	target=panel.puzzle.target;values=panel.puzzle.values
	var grid:bool=panel.puzzle.kind=="grid"
	panel._grid_select((int(target[0])+1)%25);panel.command("confirm")
	var grid_wrong:bool=values[0]==-1
	for v in target:
		panel._grid_select(int(v));panel.command("confirm")
	p.global_position+=Vector2(100,100);obj.tick(5.)
	var second_work:bool=status_matches(world,obj,"Сектора 13с","можно отойти",obj.checkpoint)
	obj.tick(13.1)
	var b:bool=second_gate and second_work and second_open and grid and grid_wrong and obj.stage==2 and obj.cargo.size()==int(obj.params.count) and obj.state.found==0 and not p.input_locked
	var boxes:=obj.cargo.duplicate()
	var guide:=world.search_guidance(obj,p)
	var exact_hidden:=true
	var distinct:=true
	var rings:=world._collect_objective_rings()
	for i in boxes.size():
		var item:Dictionary=boxes[i]
		var point:Vector2=item.box.global_position
		var sector:Vector2=item.sector_center
		distinct=distinct and world.is_spawn_pos_walkable(point) and world.archive_relay_reachable(obj.zone,point) and point.distance_to(sector)>1. and point.distance_to(sector)<MissionObjective.SEARCH_SECTOR_RADIUS
		for j in i:
			distinct=distinct and point.distance_to(boxes[j].box.global_position)>70.
		var coarse:=false
		for ring in rings:
			if Vector2(ring.x,ring.y).distance_to(point)<1.:exact_hidden=false
			if Vector2(ring.x,ring.y).distance_to(sector)<1. and is_equal_approx(ring.z,MissionObjective.SEARCH_SECTOR_RADIUS):coarse=true
		print("SEARCH_SITE ",i," actual=",point," sector=",sector," offset=",point.distance_to(sector)," walkable=",world.is_spawn_pos_walkable(point)," coarse=",coarse," neighbor_dist=",point.distance_to(boxes[0].box.global_position))
		distinct=distinct and coarse
	b=b and guide.area and guide.pins.size()==boxes.size() and exact_hidden and distinct and is_equal_approx(obj.progress_ratio(),.30)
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
	var receipt_status:bool=status_matches(world,obj,"Учёт [E]","разложите листы находок",obj.zone)
	world._update_search_prompt(p);world._update_dispatch_prompt(p)
	await shot(world,p,"receipt")
	world._open_field_terminal(p)
	var ledger:bool=panel.puzzle.kind=="pack"
	world._update_hud(1.)
	await shot(world,p,"archive-pack")
	for i in panel.puzzle.target.size():
		panel._pack_select(i);panel._pack_assign(int(panel.puzzle.target[i]))
	panel.command("confirm")
	obj.tick(.1)
	world._update_search_prompt(p)
	var c:bool=pending and receipt_status and ledger and obj.done and not panel.visible and not p.input_locked and not world._search_prompt.visible and obj.progress_ratio()==1.
	print("SEARCH_TERMINAL entry_resume=",a," sectors_and_process=",b," collect_and_ledger=",c," distinct=",distinct," hidden=",exact_hidden," found=",found," carry=",delivery_guide," prompt=",prompt," resume=",route_resumes)
	obj.cleanup();obj=null;world.queue_free();await get_tree().process_frame
	get_tree().quit(0 if a and b and c else 1)
