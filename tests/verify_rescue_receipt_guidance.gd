extends Node
## A real generated civilian rescue, including partial arrival and receipt.
const WORLD:=preload("res://world/missions/mission_world.tscn")
func _ready()->void:_run.call_deferred()
func status_matches(w:MissionWorld,obj:MissionObjective,expected:String,description_part:String,point:Vector2)->bool:
	w._update_station_markers();w._update_minimap(1.)
	var row:Dictionary=w._hud.station_rows[obj.index]
	var target:Vector2=w._objective_map_data(obj.index,obj).pos
	var ok:bool=row.status.text.contains(expected) and w._hud.active_desc_label.text.contains(description_part) and target.distance_to(point)<.1 and absf(float(row.bar.value)-obj.progress_ratio()*100.)<=.51
	print("RESCUE_GUIDE expected=",expected," row=",row.status.text," description=",w._hud.active_desc_label.text," target=",target," wanted=",point," progress=",row.bar.value," ok=",ok)
	return ok
func capture(w:MissionWorld,p:PlayerEntity,filename:String,point:Vector2)->void:
	if not OS.get_cmdline_user_args().has("--capture"):return
	var saved:=p.global_position
	p.global_position=point+Vector2(12.,20.)
	w._update_dispatch_prompt(p);w._update_rescue_prompt(p)
	w.camera.global_position=point;w.camera.reset_smoothing();w.camera.force_update_scroll()
	w._hud.command_surface.queue_redraw()
	for i in 4:await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("/tmp/lotus-rescue/"+filename+".png")
	p.global_position=saved
func _run()->void:
	var seed_value:=-1
	for seed in range(1,81):
		if MissionGenerator.generate_summary(seed,2).stations.any(func(st):return st.objective.mode=="rescue"):seed_value=seed;break
	if seed_value<0:print("NO RESCUE FIXTURE");get_tree().quit(1);return
	var w:=WORLD.instantiate() as MissionWorld
	w.mission_seed=seed_value;w.difficulty_index=2;add_child(w)
	await get_tree().process_frame;await get_tree().physics_frame;await get_tree().physics_frame
	w.set_process(false);w.set_physics_process(false);w._end_intro();w.phase="station"
	var obj:MissionObjective
	for task in w.objectives:
		if task.mode=="rescue":obj=task;break
	if obj==null:get_tree().quit(1);return
	var p:=w._get_local_player();p.set_physics_process(false)
	w._hud.set_insertion_hud_alpha(1.);w._hud.command_surface.set_reveal(1.)
	p.global_position=obj.zone;w._tick_station(0.)
	p.global_position=obj.checkpoint;obj.tick(2.)
	var gate:bool=obj.stage==0 and obj.stage_time==0. and status_matches(w,obj,"Табель [E]","табель поста спасения",obj.checkpoint)
	if not w._open_field_terminal(p):get_tree().quit(1);return
	var panel:Control=w._field_terminal
	var target:Array=panel.puzzle.target
	panel.cursor=(int(target[0])+1)%3;panel.command("confirm")
	var wrong:bool=panel.puzzle.values[0]==-1
	panel.cursor=int(target[0]);panel.command("confirm")
	panel.leave_requested.emit();w._open_field_terminal(p)
	var saved:bool=panel.puzzle.values[0]==target[0]
	for i in [1,2]:panel.cursor=int(target[i]);panel.command("confirm")
	p.global_position+=Vector2(120,120);obj.tick(4.)
	var working:bool=is_equal_approx(obj.stage_time,4.) and status_matches(w,obj,"Пост 24с","можно отойти",obj.checkpoint)
	var a:bool=gate and wrong and saved and working and not p.input_locked
	for enemy in w.enemies():enemy.queue_free()
	await get_tree().process_frame
	obj.tick(24.1)
	p.global_position=obj.checkpoint;obj.tick(.1)
	p.global_position=obj.zone;obj.tick(2.1)
	if not obj.state.cage_opened or obj.state.prisoners.is_empty():get_tree().quit(1);return
	var records:Array=obj.state.prisoners
	var guide:=w.rescue_guidance(obj,p)
	var waiting:bool=status_matches(w,obj,"4/4","E — возьмите",guide.target)
	var first:Dictionary=records[0]
	p.global_position=first.node.global_position
	var claimed:=w._claim_nearest_rescue(p)
	# Exercise the original arrival condition with a single delivered
	# civilian; remaining non-arrivals are existing state fixtures.
	first.node.global_position=w.extract_pos
	for i in range(1,records.size()):
		records[i].dead=true
		if is_instance_valid(records[i].node):records[i].node.queue_free()
	p.global_position=w.extract_pos;obj.tick(.1)
	var pending:bool=obj.state.rescue_receipt_pending and not obj.done and int(obj.state.rescued)==1 and status_matches(w,obj,"Учёт [E]","спасено 1/",w.extract_pos)
	var b:bool=waiting and claimed and pending and not w._finished
	await capture(w,p,"receipt",w.extract_pos)
	if not w._open_field_terminal(p):get_tree().quit(1);return
	for v in panel.puzzle.target:
		panel.cursor=int(v);panel.command("confirm")
	obj.tick(.1)
	w._evacuated_slots.append(p.player_index)
	var summary:=w.build_mission_summary(true,false)
	var report:Dictionary=summary.objective_report[obj.index]
	var expected_xp:=roundi(float(summary.xp_breakdown.base_per_objective)*.5)
	var c:bool=obj.done and obj.state.rescue_terminal_received and obj.state.rescue_partial and not panel.visible and not p.input_locked and int(summary.rescued_count)==1 and int(summary.xp_breakdown.rescue_bonus)==expected_xp and report.outcome=="partial" and bool(report.resolved)
	print("RESCUE_GUIDANCE_RESULT seed=",seed_value," input=",a," partial_receipt=",b," reward=",c," rescue_bonus=",summary.xp_breakdown.rescue_bonus," expected=",expected_xp," report=",report)
	get_tree().quit(0 if a and b and c else 1)
