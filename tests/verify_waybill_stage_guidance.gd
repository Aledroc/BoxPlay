extends Node
## Three fictional waybill and paper delivery checks; do not enter final combat.
const SCENE:=preload("res://world/missions/mission_world.tscn")
func _ready()->void:_run.call_deferred()
func status_matches(w:MissionWorld,obj:MissionObjective,expected:String,description_part:String,point:Vector2)->bool:
	w._update_station_markers();w._update_minimap(1.)
	var row:Dictionary=w._hud.station_rows[obj.index]
	var target:Vector2=w._objective_map_data(obj.index,obj).pos
	var ok:bool=row.status.text.contains(expected) and w._hud.active_desc_label.text.contains(description_part) and target.distance_to(point)<.1 and absf(float(row.bar.value)-obj.progress_ratio()*100.)<=.51
	print("WAYBILL_GUIDE expected=",expected," row=",row.status.text," description=",w._hud.active_desc_label.text," target=",target," wanted=",point," difference=",target.distance_to(point)," progress=",row.bar.value," ok=",ok)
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
	get_viewport().get_texture().get_image().save_png("/tmp/lotus-waybill/"+filename+".png")
	p.global_position=saved
func _run()->void:
	var seed_value:=-1
	for seed in range(1,81):
		if MissionGenerator.generate_summary(seed,2).stations.any(func(st):return st.objective.mode=="breach"):seed_value=seed;break
	if seed_value<0:get_tree().quit(1);return
	var world:=SCENE.instantiate() as MissionWorld
	world.mission_seed=seed_value;world.difficulty_index=2
	add_child(world);await get_tree().process_frame;await get_tree().process_frame
	world.set_process(false);world.set_physics_process(false);world._end_intro();world.phase="station"
	var obj:MissionObjective
	for task in world.objectives:
		if task.mode=="breach":obj=task;break
	if obj==null:get_tree().quit(1);return
	var p:=world._get_local_player();p.set_physics_process(false)
	world._hud.set_insertion_hud_alpha(1.);world._hud.command_surface.set_reveal(1.)
	p.global_position=obj.zone;world._tick_station(0.0)
	var points:Array=obj.state.route_points
	p.global_position=points[0];obj.tick(18.1)
	var gate:bool=obj.state.route_times[0]==0.0 and status_matches(world,obj,"Лист [E]","сверка путевого листа",points[0])
	var opened:=world._open_field_terminal(p)
	if not opened:get_tree().quit(1);return
	var panel:Control=world._field_terminal
	var start:int=panel.puzzle.values[0]
	var end:int=panel.puzzle.target[0]
	panel.command("confirm")
	var wrong:bool=panel.visible and not bool(panel.puzzle.solved)
	# Solve the abstract maze through its normal input callbacks.
	var frontier:Array[int]=[start]
	var previous:Dictionary={start:-1}
	while not frontier.is_empty() and not previous.has(end):
		var at:int=frontier.pop_front()
		for n in [at-1,at+1,at-5,at+5]:
			if n<0 or n>=25 or absi(n%5-at%5)+absi(floori(n/5.0)-floori(at/5.0))!=1 or n in panel.puzzle.blocked or previous.has(n):continue
			previous[n]=at;frontier.append(n)
	if not previous.has(end):get_tree().quit(1);return
	var steps:Array[int]=[]
	var back:=end
	while back!=start:
		steps.push_front(back);back=previous[back]
	panel._path_step(steps[0])
	world._close_field_terminal();world._open_field_terminal(p)
	var saved:bool=panel.puzzle.values==[start,steps[0]]
	for i in range(1,steps.size()):panel._path_step(steps[i])
	panel.command("confirm")
	obj.tick(0.)
	var a:bool=gate and wrong and saved and obj.state.route_terminal_started and not p.input_locked and status_matches(world,obj,"0/2","в любом порядке",points[0])
	var remaining:=false
	for i in [1,0]:
		for enemy in world.enemies():enemy.queue_free()
		await get_tree().process_frame
		p.global_position=points[i];obj.tick(18.1)
		for enemy in world.enemies():enemy.queue_free()
		await get_tree().process_frame
		obj.tick(.1)
		if i==1:remaining=status_matches(world,obj,"1/2","в любом порядке",points[0])
	var b:bool=obj.stage==2 and obj.state.route_checked==[true,true] and obj.cargo.size()==1 and obj.cargo[0].box.visible
	if not b:print("BREACH_TERMINAL failed markers ",obj.stage);get_tree().quit(1);return
	var box:Vector2=obj.cargo[0].box.global_position
	b=b and remaining and status_matches(world,obj,"Схема · забрать","Заберите",box)
	p.global_position=box;obj.tick(.1)
	var carried:bool=p.carrying_cargo and status_matches(world,obj,"Схема · нести","Принесите",obj.dropoff)
	p.global_position=obj.dropoff;obj.tick(.1)
	var pending:bool=obj.stage==2 and obj.state.route_sheet_delivered and not p.carrying_cargo and status_matches(world,obj,"Приём [E]","печати приёмки листа",obj.zone)
	await capture(world,p,"receipt",obj.zone)
	var final_open:=world._open_field_terminal(p)
	if not final_open:get_tree().quit(1);return
	var stamps:bool=panel.puzzle.kind=="stamps"
	if not stamps:get_tree().quit(1);return
	for v in panel.puzzle.scramble.duplicate():panel._stamp_press(int(v))
	obj.tick(.1)
	var c:bool=carried and pending and obj.stage==3 and obj.state.route_terminal_received and not obj.done and not panel.visible and not p.input_locked
	print("WAYBILL_GUIDANCE_RESULT seed=",seed_value," input=",a," independent_markers=",b," paper_receipt=",c)
	obj.cleanup();obj=null;world.queue_free();await get_tree().process_frame
	get_tree().quit(0 if a and b and c else 1)
