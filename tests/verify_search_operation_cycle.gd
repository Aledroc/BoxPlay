extends Node
const AUDIT:=preload("res://tests/audit_puzzle_driver.gd")
const RESTORE:=preload("res://tests/restore_puzzle_driver.gd")
const BEARING:=preload("res://tests/search_bearing_driver.gd")
## One complete solo operation through the public start, real landing,
## fictional search/receipt stages, actual extraction and debrief.
## Controlled nav travel/accelerated objective ticks; no live combat claim.
var distance_total:=0.0
var leg_count:=0
func _ready()->void:
	process_mode=Node.PROCESS_MODE_ALWAYS
	_run.call_deferred()
func frames(n:int=1)->void:
	for i in n:await get_tree().process_frame
func check(ok:bool,label:String)->bool:
	print("OP_CYCLE ",label," ok=",ok)
	return ok
func visit(w:MissionWorld,p:PlayerEntity,dest:Vector2,label:String)->bool:
	var nav:RID=w.current_room.nav_region.get_navigation_map()
	var path:=NavigationServer2D.map_get_path(nav,p.global_position,dest,true)
	if p.global_position.distance_to(dest)<1.:
		path=PackedVector2Array([p.global_position,dest])
	var gap:=path[-1].distance_to(dest) if not path.is_empty() else INF
	var start_gap:=path[0].distance_to(p.global_position) if not path.is_empty() else INF
	var length:=0.0
	for i in range(1,path.size()):length+=path[i-1].distance_to(path[i])
	print("ROUTE ",label," legs=",path.size()," start_gap=",start_gap," end_gap=",gap," length=",length)
	if path.size()<2 or gap>25. or start_gap>25.:return false
	for point in path:p.global_position=point
	distance_total+=length;leg_count+=1
	return true
func solve(w:MissionWorld,p:PlayerEntity,kind:String)->bool:
	if not w._open_field_terminal(p):return false
	var panel:Control=w._field_terminal
	if panel.puzzle.kind!=kind:return false
	var target:Array=panel.puzzle.target
	match kind:
		"restore":return RESTORE.solve(panel) and not p.input_locked
		"audit":return AUDIT.solve(panel) and not p.input_locked
		"missing":
			for i in target.size():
				if int(panel.puzzle.values[i])<0:panel.cursor=int(target[i]);panel.command("confirm")
		"search_bearings":return BEARING.solve(panel)
		"ledger","roster":
			for v in target:panel.cursor=int(v);panel.command("confirm")
		"pack":
			for i in target.size():panel._pack_select(i);panel._pack_assign(int(target[i]))
			panel.command("confirm")
		"search_inventory":
			panel.command("confirm")
		"sort":
			var values:Array=panel.puzzle.values
			for i in values.size():panel._choose_sort_tile(i);panel._choose_sort_tile(values.find(target[i]))
			panel.command("confirm")
		_:return false
	return not panel.visible and not p.input_locked
func complete_diary(w:MissionWorld,p:PlayerEntity)->int:
	var diary:RefCounted
	for job in w.side_jobs:
		if job.id=="side_sam":diary=job;break
	if diary==null:return -1
	w._tick_side_objectives(.5)
	if not diary.ready or not visit(w,p,diary.zone,"optional weather desk"):return -1
	if not diary.perform_physical(0,p):return -1
	w._tick_side_objectives(diary.HOLD+.1)
	if diary.stage!=1 or not visit(w,p,diary.book_pos,"optional diary pickup"):return -1
	if not diary.perform_physical(1,p):return -1
	if diary.carrier!=p or not p.carrying_cargo:return -1
	if not visit(w,p,diary.receiver_pos,"optional diary delivery"):return -1
	if not diary.perform_physical(2,p):return -1
	if diary.stage!=2 or p.carrying_cargo:return -1
	w._tick_side_objectives(diary.CLOSE_HOLD+.1)
	if not diary.done or not is_equal_approx(diary.progress(),1.):return -1
	print("OP_CYCLE optional diary accepted bonus=",diary.bonus_xp," stage=",diary.stage)
	return int(diary.bonus_xp)
func fail(label:String)->void:
	print("OP_CYCLE_FAIL ",label)
	get_tree().quit(1)
func _run()->void:
	var seed_value:=-1
	var level:=0
	var partial_timeout:=OS.get_cmdline_user_args().has("--partial-timeout")
	if partial_timeout:
		for candidate_level in [2,5,8]:
			level=candidate_level
			for seed in range(1,501):
				var summary:=MissionGenerator.generate_summary(seed,level)
				if summary.stations.size()==2 and summary.stations.any(func(st):return st.objective.mode=="deliver") and summary.stations.any(func(st):return st.objective.mode=="search"):
					seed_value=seed;break
			if seed_value>=0:break
	else:
		for seed in range(1,151):
			var summary:=MissionGenerator.generate_summary(seed,level)
			if summary.stations.size()==1 and summary.stations[0].objective.mode=="search" and "side_sam" in summary.side_types:
				seed_value=seed;break
		if seed_value<0:
			for seed in range(1,151):
				var summary:=MissionGenerator.generate_summary(seed,level)
				if summary.stations.size()==1 and summary.stations[0].objective.mode=="search":seed_value=seed;break
	if seed_value<0:fail("no matching search operation");return
	print("OP_CYCLE seed=",seed_value," level=",level+1)
	var sd:=get_node("/root/SaveData")
	var original_xp:int=sd.get_xp()
	var original_trophies:Dictionary={}
	for id in ["dogtag","intel","blackbox"]:original_trophies[id]=sd.get_trophy_count(id)
	get_tree().current_scene=null
	var gm:=get_node("/root/GameManager")
	gm.set_game_mode(GameManager.GameMode.SINGLE)
	gm.change_state(GameManager.State.INIT_WORLD)
	get_node("/root/NetworkManager").start_operation(seed_value,level,{1:["pistol"]})
	await frames(4)
	var w:=get_tree().current_scene as MissionWorld
	if not is_instance_valid(w):fail("launch");return
	var suspended:=false
	var began:=Time.get_ticks_msec()
	while w.phase=="landing" and Time.get_ticks_msec()-began<45000:
		var actor:=w._get_local_player()
		if is_instance_valid(actor) and actor.airlift_active and actor.visible:suspended=true
		await get_tree().process_frame
	await get_tree().create_timer(1.1).timeout
	var p:=w._get_local_player()
	var landed:=suspended and w.phase=="station" and not p.input_locked and not p.airlift_active and w._intro_hud_alpha>=.99
	if not landed:fail("real landing");return
	# Keep the rest deterministic: accelerate actual objective clocks and
	# traverse the real navigation route, without a live combat playthrough.
	w.set_process(false);w.set_physics_process(false);p.set_physics_process(false)
	var obj:MissionObjective
	var timeout_task:MissionObjective
	for task in w.objectives:
		if task.mode=="search":obj=task
		elif partial_timeout and task.mode=="deliver":timeout_task=task
	if obj==null:fail("no search task");return
	if partial_timeout:
		if timeout_task==null or not visit(w,p,w._station_entry_position(timeout_task),"first paper desk"):fail("first task path");return
		w._tick_station(0.)
		if not timeout_task.state.started or obj.state.get("started",false) or not w._open_field_terminal(p):fail("first task entry");return
		# Let the existing clock actually expire while the ordinary paper
		# interface is open. Do not assign success/failure flags.
		w._tick_station(timeout_task.time_limit+.1)
		w._tick_field_terminal()
		var expired:bool=timeout_task.failed and bool(timeout_task.state.get("timed_out",false))
		var remains:bool=w.phase=="station" and not w._finished and not obj.failed and not obj.done and not obj.state.get("started",false)
		var released:bool=not w._field_terminal.visible and not p.input_locked
		print("OP_CYCLE timeout elapsed=",timeout_task.elapsed," limit=",timeout_task.time_limit," expired=",expired," remaining=",remains," terminal_released=",released)
		if not expired or not remains or not released:fail("timeout continuation");return
	var with_diary:=OS.get_cmdline_user_args().has("--side-diary")
	var diary_bonus:=0
	if with_diary:
		diary_bonus=complete_diary(w,p)
		if diary_bonus<=0 or w._side_bonus()!=diary_bonus or obj.done:fail("optional diary");return
	if not visit(w,p,obj.zone,"route to beacon"):fail("entry route");return
	w._tick_station(0.);w._tick_station(0.)
	var a:=check(landed and obj.state.started and w.players.size()==1 and (not with_diary or diary_bonus>0),"landing and proximity activation")
	if not a:fail("phase A");return
	if not visit(w,p,obj.checkpoint,"beacon terminal") or not solve(w,p,"restore"):fail("first terminal");return
	w._tick_station(float(obj.route[0][3])+.1)
	if obj.stage!=1 or not visit(w,p,obj.checkpoint,"sector terminal") or not solve(w,p,"search_bearings"):fail("second terminal");return
	w._tick_station(float(obj.route[1][3])+.1)
	if obj.stage!=2 or obj.cargo.is_empty():fail("search stage");return
	var boxes:=obj.cargo.duplicate()
	for i in boxes.size():
		var item:Dictionary=boxes[i]
		if not visit(w,p,item.sector_center,"sector %d"%i):fail("sector path");return
		w._tick_station(.1)
		if not visit(w,p,item.box.global_position,"cache %d"%i):fail("cache path");return
		w._tick_station(.1);w._tick_station(.1)
		if not p.carrying_cargo:fail("cache pickup");return
		if not visit(w,p,obj.dropoff,"delivery %d"%i):fail("delivery path");return
		w._tick_station(.1)
	if not visit(w,p,obj.zone,"receipt") or not solve(w,p,"search_inventory"):fail("final receipt");return
	w._tick_station(.1);w._tick_station(.1)
	var b:=check(obj.done and int(obj.state.delivered)==boxes.size() and w.phase=="extraction" and w.extraction_state=="idle" and (not partial_timeout or (timeout_task.failed and not timeout_task.done)),"search completion opens extraction")
	if not b:fail("phase B");return
	# Pick up one actual naturally generated collectible if reachable.
	var collected_id:=""
	for t in w._trophies:
		if not is_instance_valid(t) or t.is_collected:continue
		if not visit(w,p,t.global_position,"generated trophy"):continue
		collected_id=t.trophy_type
		if not w._collect_nearest_trophy(p):collected_id=""
		if not collected_id.is_empty():break
	if not visit(w,p,w._extraction_console_position(),"evacuation console"):fail("console path");return
	w._update_extraction_terminal(p)
	var e:=InputEventKey.new();e.keycode=KEY_E;e.pressed=true
	w._input(e);w._tick_extraction(0.)
	if w.extraction_state!="holding":fail("console activation");return
	if not visit(w,p,w.extract_pos,"landing pad"):fail("pad path");return
	var finished_modifiers:=0
	for i in w.objectives.size():
		if w.objectives[i].done and str(w.station_modifier_states[i].state)=="cleared":finished_modifiers+=w.station_modifier_states[i].mods.size()
	var elapsed:=w.extraction_timer
	w._tick_extraction(elapsed+.1)
	for i in 45:
		if w.extraction_heli_touchdown():break
		w._tick_extraction(.05)
	if not w.extraction_heli_touchdown():fail("touchdown");return
	w._tick_extraction(.05)
	if not w._finished:fail("boarding");return
	await frames(8)
	var scene:=get_tree().current_scene as ScreenDebrief
	if not is_instance_valid(scene):fail("debrief");return
	var summary:Dictionary=scene.mission_summary
	var earned:int=int(summary.xp_breakdown.total_xp)
	var saved_once:bool=sd.get_xp()==original_xp+earned
	var trophy_ok:=true
	for id in original_trophies:
		trophy_ok=trophy_ok and sd.get_trophy_count(id)==int(original_trophies[id])+(1 if id==collected_id else 0)
	sd.load_data()
	for id in original_trophies:
		trophy_ok=trophy_ok and sd.get_trophy_count(id)==int(original_trophies[id])+(1 if id==collected_id else 0)
	var expected_side:bool=int(summary.xp_breakdown.side_bonus)==diary_bonus and int(summary.side_bonus_total)==diary_bonus and ("side_sam" in summary.side_completed if with_diary else summary.side_completed.is_empty())
	var expected_tasks:bool=int(summary.total_objectives)==(2 if partial_timeout else 1) and int(summary.xp_breakdown.objective_xp)==100+level*35
	if partial_timeout:
		var rows:Array=summary.objective_report
		expected_tasks=expected_tasks and rows.size()==2 and rows.any(func(r):return r.outcome=="failed") and rows.any(func(r):return r.outcome=="complete")
		# The report must exclusively credit the completed station.
		expected_tasks=expected_tasks and int(summary.modifier_count)==finished_modifiers and int(summary.xp_breakdown.modifier_bonus)==finished_modifiers*(40+level*15)
	var c:=check(expected_tasks and expected_side and bool(summary.success) and int(summary.completed_objectives)==1 and summary.evacuated_slots==[1] and earned>0 and saved_once and sd.get_xp()==original_xp+earned and trophy_ok and scene.score_label.text=="+%d XP"%earned,"extraction, actual debrief and saved XP")
	print("OP_CYCLE_RESULT seed=",seed_value," landing=",a," search=",b," reward=",c," legs=",leg_count," route_distance=",distance_total," trophy=",collected_id," xp=",earned," diary_bonus=",diary_bonus," partial_timeout=",partial_timeout)
	if OS.get_cmdline_user_args().has("--capture"):
		await frames(12);await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("/tmp/lotus-route/debrief.png")
	get_tree().quit(0 if a and b and c else 1)
