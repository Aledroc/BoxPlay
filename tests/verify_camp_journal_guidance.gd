extends Node
## Three fictional camp paper and lantern checks only.
const SCENE:=preload("res://world/missions/mission_world.tscn")
func _ready()->void:_run.call_deferred()
func status_matches(w:MissionWorld,obj:MissionObjective,expected:String,description_part:String,point:Vector2)->bool:
	w._update_station_markers();w._update_minimap(1.)
	var row:Dictionary=w._hud.station_rows[obj.index]
	var target:Vector2=w._objective_map_data(obj.index,obj).pos
	var ok:bool=row.status.text.contains(expected) and w._hud.active_desc_label.text.contains(description_part) and target.distance_to(point)<.1 and absf(float(row.bar.value)-obj.progress_ratio()*100.)<=.51
	print("JOURNAL_GUIDE expected=",expected," row=",row.status.text," description=",w._hud.active_desc_label.text," target=",target," wanted=",point," difference=",target.distance_to(point)," progress=",row.bar.value," ok=",ok)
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
	get_viewport().get_texture().get_image().save_png("/tmp/lotus-journal/"+filename+".png")
	p.global_position=saved
func _run()->void:
	var seed_value:=-1
	for seed in range(1,81):
		for st in MissionGenerator.generate_summary(seed,4).get("stations",[]):
			if str(st.get("objective",{}).get("mode",""))=="artillery_battery":seed_value=seed;break
		if seed_value>=0:break
	if seed_value<0:get_tree().quit(1);return
	var world:=SCENE.instantiate() as MissionWorld
	world.mission_seed=seed_value;world.difficulty_index=4
	add_child(world);await get_tree().process_frame;await get_tree().process_frame
	world.set_process(false);world.set_physics_process(false);world._end_intro();world.phase="station"
	var obj:MissionObjective
	for task in world.objectives:
		if task.mode=="artillery_battery":obj=task;break
	if obj==null:get_tree().quit(1);return
	var p:=world._get_local_player();p.set_physics_process(false)
	world._hud.set_insertion_hud_alpha(1.);world._hud.command_surface.set_reveal(1.)
	p.global_position=obj.zone;world._tick_station(0.0)
	var points:Array=obj.state.support_points
	p.global_position=points[0];obj.tick(8.1)
	var gate:bool=obj.state.support_times[0]==0.0
	var first_hint:=status_matches(world,obj,"Знаки [E]","сверка лагерных знаков",obj.state.support_base)
	p.global_position=obj.state.support_base
	if not world._open_field_terminal(p):get_tree().quit(1);return
	var panel:Control=world._field_terminal
	var target:Array=panel.puzzle.target
	panel.cursor=(int(target[0])+1)%4;panel.command("confirm")
	var wrong:bool=panel.puzzle.values[0]==-1
	panel.cursor=int(target[0]);panel.command("confirm")
	world._close_field_terminal();world._open_field_terminal(p)
	var saved:bool=panel.puzzle.values[0]==target[0]
	for i in [1,2]:panel.cursor=int(target[i]);panel.command("confirm")
	obj.tick(0.)
	var second_hint:=status_matches(world,obj,"0/2","любом порядке",points[0])
	var a:bool=gate and wrong and saved and obj.state.support_terminal_started and not p.input_locked and first_hint and second_hint
	var remaining:=false
	for i in [1,0]:
		p.global_position=points[i];obj.tick(8.1)
		if i==1:remaining=status_matches(world,obj,"1/2","любом порядке",points[0])
	var b:bool=obj.stage==0 and obj.state.support_acked==[true,true] and obj.state.support_count==2
	if not b:get_tree().quit(1);return
	p.global_position=obj.state.support_base;obj.tick(9.0)
	var pending:bool=obj.stage==0 and obj.state.support_hold==0.0
	var receipt:=status_matches(world,obj,"Журнал [E]","подпишите журнал",obj.state.support_base)
	await capture(world,p,"journal_receipt",obj.state.support_base)
	if not world._open_field_terminal(p):get_tree().quit(1);return
	for v in panel.puzzle.target:
		panel.cursor=int(v);panel.command("confirm")
	p.global_position+=Vector2(120,120);obj.tick(2.)
	var processing:=status_matches(world,obj,"Журнал 4с","можно отойти",obj.state.support_base) and is_equal_approx(obj.state.support_hold,2.)
	obj.tick(3.9)
	var c:bool=pending and receipt and processing and obj.stage==0 and is_equal_approx(obj.state.support_hold,5.9) and not obj.done and not panel.visible and not p.input_locked
	b=b and remaining
	print("JOURNAL_GUIDANCE_RESULT seed=",seed_value," entry_resume=",a," independent_lanterns=",b," journal_process=",c)
	obj.cleanup();obj=null;world.queue_free();await get_tree().process_frame
	get_tree().quit(0 if a and b and c else 1)
