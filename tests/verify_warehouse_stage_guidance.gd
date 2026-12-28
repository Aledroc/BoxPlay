extends Node
const INSPECT:=preload("res://tests/inspect_puzzle_driver.gd")
## Civilian paper inventory only; stop at transition into the later stage.
const WORLD:=preload("res://world/missions/mission_world.tscn")
func _ready()->void:_run.call_deferred()
func status_matches(w:MissionWorld,obj:MissionObjective,expected:String,description_part:String,point:Vector2)->bool:
	w._update_station_markers();w._update_minimap(1.)
	var row:Dictionary=w._hud.station_rows[obj.index]
	var target:Vector2=w._objective_map_data(obj.index,obj).pos
	var ok:bool=row.status.text.contains(expected) and w._hud.active_desc_label.text.contains(description_part) and target.distance_to(point)<.1 and absf(float(row.bar.value)-obj.progress_ratio()*100.)<=.51
	print("STOCK_GUIDE expected=",expected," row=",row.status.text," description=",w._hud.active_desc_label.text," target=",target," wanted=",point," difference=",target.distance_to(point)," progress=",row.bar.value," ok=",ok)
	return ok
func capture(w:MissionWorld,p:PlayerEntity,filename:String,point:Vector2)->void:
	if not OS.get_cmdline_user_args().has("--capture"):return
	var saved:=p.global_position
	p.global_position=point+Vector2(12.,20.)
	w._update_dispatch_prompt(p)
	w.camera.global_position=point;w.camera.reset_smoothing();w.camera.force_update_scroll()
	w._hud.command_surface.queue_redraw()
	for i in 4:await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("/tmp/lotus-stock/"+filename+".png")
	p.global_position=saved
func _run()->void:
	var seed_value:=-1
	for seed in range(1,81):
		if MissionGenerator.generate_summary(seed,2).stations.any(func(st):return st.objective.mode=="destroy"):seed_value=seed;break
	if seed_value<0:get_tree().quit(1);return
	var w:=WORLD.instantiate() as MissionWorld
	w.mission_seed=seed_value;w.difficulty_index=2;add_child(w)
	await get_tree().process_frame;await get_tree().physics_frame;await get_tree().physics_frame
	w.set_process(false);w.set_physics_process(false);w._end_intro();w.phase="station"
	var obj:MissionObjective
	for task in w.objectives:
		if task.mode=="destroy":obj=task;break
	if obj==null:get_tree().quit(1);return
	var p:=w._get_local_player();p.set_physics_process(false)
	w._hud.set_insertion_hud_alpha(1.);w._hud.command_surface.set_reveal(1.)
	p.global_position=obj.zone;w._tick_station(0.)
	var points:Array=obj.state.inventory_points
	p.global_position=points[0];obj.tick(5.1)
	var gate:bool=obj.state.inventory_confirmed==0 and status_matches(w,obj,"Раскладка [E]","распределите листы ведомости",obj.zone)
	p.global_position=obj.cargo[0].box.global_position;obj.tick(.1)
	var carry:bool=p.carrying_cargo and status_matches(w,obj,"Ведомость","Донесите ведомость",obj.dropoff)
	obj.put_down(p)
	p.global_position=obj.zone
	if not w._open_field_terminal(p):get_tree().quit(1);return
	var panel:Control=w._field_terminal
	var target:Array=panel.puzzle.target
	var packing:bool=panel.puzzle.kind=="pack"
	if not packing:get_tree().quit(1);return
	panel.command("confirm")
	var wrong:bool=panel.visible and not bool(obj.state.warehouse_terminal_started)
	panel._pack_select(0);panel._pack_assign(int(target[0]))
	var retained:Array=panel.puzzle.values.duplicate()
	w._close_field_terminal();w._open_field_terminal(p)
	var saved:bool=panel.puzzle.values==retained
	await capture(w,p,"stock-pack",obj.zone)
	for i in range(1,target.size()):panel._pack_select(i);panel._pack_assign(int(target[i]))
	panel.command("confirm")
	p.global_position=obj.zone+Vector2(120,120);obj.tick(.1)
	var box:Vector2=obj.cargo[0].box.global_position
	var pickup:bool=status_matches(w,obj,"Ведомость","партии",box)
	var a:bool=gate and carry and wrong and saved and pickup and not p.input_locked
	p.global_position=box;obj.tick(.1)
	p.global_position=obj.dropoff;obj.tick(.1);obj.tick(.1)
	var paper_delivered:bool=obj.stage==1 and obj.cargo.is_empty() and status_matches(w,obj,"0/3","партии",points[0])
	for i in [2,0]:
		p.global_position=points[i];obj.tick(5.1)
	var remaining:bool=obj.state.inventory_confirmed==2 and status_matches(w,obj,"2/3","партии",points[1])
	p.global_position=points[1];obj.tick(5.1)
	p.global_position=obj.zone;obj.tick(2.)
	var wait_gate:bool=obj.stage==2 and obj.stage_time==0. and status_matches(w,obj,"Осмотр [E]","осмотрите учётные предметы",obj.zone)
	var b:bool=paper_delivered and remaining and wait_gate
	await capture(w,p,"registry",obj.zone)
	if not INSPECT.open_e(w):get_tree().quit(1);return
	await capture(w,p,"stock-inspection",obj.zone)
	var inspection_partial:bool=INSPECT.partial(panel,true) and not bool(obj.state.get("warehouse_terminal_reading",false))
	var inspection_layout:Array=panel.puzzle.values.duplicate()
	w._close_field_terminal();INSPECT.open_e(w)
	var inspection_saved:bool=panel.puzzle.values==inspection_layout
	await capture(w,p,"stock-inspection-progress",obj.zone)
	var inspection_done:bool=INSPECT.solve(panel,true)
	p.global_position=obj.zone+Vector2(120,120);obj.tick(4.)
	var working:bool=obj.stage==2 and is_equal_approx(obj.stage_time,4.) and status_matches(w,obj,"Учёт 14с","можно отойти",obj.zone)
	await capture(w,p,"processing",obj.zone)
	obj.tick(14.1)
	var c:bool=inspection_partial and inspection_saved and inspection_done and working and obj.stage==3 and not obj.done and not panel.visible and not p.input_locked
	print("STOCK_GUIDANCE_RESULT seed=",seed_value," input_and_document=",a," inventory_and_registry=",b," processing=",c)
	get_tree().quit(0 if a and b and c else 1)
