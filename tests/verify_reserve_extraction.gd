extends Node
## Three controlled scenarios; main objective completion is a fixture.
func _ready()->void:_run.call_deferred()

func _world(seed_value:int,level:int)->MissionWorld:
	var w:=load("res://world/missions/mission_world.tscn").instantiate() as MissionWorld
	w.mission_seed=seed_value;w.difficulty_index=level;add_child(w)
	await get_tree().process_frame;await get_tree().physics_frame;await get_tree().physics_frame
	w.set_process(false);w.set_physics_process(false);w._end_intro();w.phase="station"
	var p:=w._get_local_player();p.set_physics_process(false)
	if p.airlift_active:p.finish_airlift()
	p.input_locked=false
	w._hud.set_insertion_hud_alpha(1.);w._hud.command_surface.set_reveal(1.)
	return w

func _post(w:MissionWorld)->bool:
	var post
	for job in w.side_jobs:
		if job.id=="side_waypost":post=job;break
	if post==null:return false
	var p:=w._get_local_player()
	p.global_position=post.map_pos
	if not w._open_field_terminal(p):return false
	var panel:Control=w._field_terminal
	for v in panel.puzzle.target:panel.cursor=int(v);panel.command("confirm")
	p.global_position=post.radio_pos
	post.tick(4.)
	if post.done:return false
	post.tick(6.1)
	return post.done

func _resolve(w:MissionWorld)->void:
	for obj in w.objectives:obj.done=true
	w._complete_station()
	w._update_extraction_terminal(w._get_local_player())
	w._update_minimap(1.)

func _call(w:MissionWorld,pos:Vector2)->void:
	var player:=w._get_local_player();player.global_position=pos
	w._update_extraction_terminal(player)
	var e:=InputEventKey.new();e.keycode=KEY_E;e.pressed=true
	w._input(e);w._tick_extraction(0.);w._update_extraction_terminal(player)

func _run()->void:
	var seed_value:=-1
	var level:=4
	for seed in [22,23,19,777,42,1,2,3,4,5,6,7,8,9,10]:
		var data:=MissionGenerator.generate_summary(seed,level)
		if "side_waypost" not in data.side_types:continue
		if data.stations.any(func(st):return st.objective.mode=="rescue"):continue
		seed_value=seed;break
	if seed_value<0:get_tree().quit(1);return
	var w:=await _world(seed_value,level)
	var p:=w._get_local_player()
	var initial:=not w.reserve_extraction_available()
	var post_done:=_post(w)
	w._refresh_reserve_extraction()
	var no_early:=not w.reserve_extraction_available()
	# Exercise the conservative rescue guard in a controlled resolved fixture.
	var mode:=w.objectives[0].mode
	w.objectives[0].mode="rescue"
	_resolve(w)
	var rescue_guard:=not w.reserve_extraction_available()
	w.objectives[0].mode=mode
	w._refresh_reserve_extraction();w._update_minimap(1.)
	var a:bool=initial and post_done and no_early and rescue_guard
	print("RESERVE gated=",a," post=",post_done," initial=",initial," before_main=",no_early," rescue_guard=",rescue_guard)
	var primary:=w.extract_pos
	var reserve:=w.landing_pos
	var mapped:=w._hud.tactical_map.objective_data.any(func(record):return bool(record.get("reserve_evac",false)) and Vector2(record.pos)==reserve)
	var open:=w.reserve_extraction_available()
	p.global_position=w._console_at_pad(reserve);w._update_extraction_terminal(p)
	var nearest:=w.extraction_navigation_pos(p)==w._console_at_pad(reserve)
	if OS.get_cmdline_user_args().has("--capture") and open:
		w._hud.toggle_tactical_map();w._update_minimap(1.);w._update_extraction_terminal(p)
		for i in 6:await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("/tmp/lotus-alt/choices.png")
		w._hud.toggle_tactical_map()
	_call(w,w._console_at_pad(primary))
	var b:bool=open and mapped and nearest and w.extraction_state=="holding" and w.extract_pos==primary and not w.reserve_extraction_available()
	print("RESERVE primary=",b," open=",open," mapped=",mapped," nearest=",nearest," primary=",primary," reserve=",reserve)
	w.queue_free();await get_tree().process_frame;await get_tree().physics_frame
	w=await _world(seed_value,level)
	var post2:=_post(w);_resolve(w)
	var primary2:=w.extract_pos
	var reserve2:=w.landing_pos
	var open2:=w.reserve_extraction_available()
	_call(w,w._console_at_pad(reserve2))
	var call_ok:=w.extraction_state=="holding" and w.extract_pos==reserve2 and w._reserve_extract_selected
	var remaining:=w.extraction_timer
	_call(w,w._console_at_pad(primary2))
	var fixed:=w.extraction_state=="holding" and w.extract_pos==reserve2 and is_equal_approx(remaining,w.extraction_timer)
	p=w._get_local_player();p.global_position=reserve2
	w.extraction_timer=.01;w._tick_extraction(.02)
	for i in 60:
		if w.extraction_heli_touchdown():break
		w._tick_extraction(.05)
	var landed:=w.extraction_heli_touchdown() and w._heli.position.distance_to(reserve2)<1.
	w._tick_extraction(.1)
	var summary:Dictionary=get_node("/root/GameManager").last_mission_summary
	var c:bool=post2 and open2 and call_ok and fixed and landed and w._finished and summary.get("success",false) and w._evacuated_slots.size()==1
	print("RESERVE alternate=",c," open=",open2," call=",call_ok," locked=",fixed," landed=",landed," finished=",w._finished," summary_success=",summary.get("success",false)," side=",summary.get("side_completed",[]))
	print("RESERVE_RESULT seed=",seed_value," gated=",a," primary=",b," alternate=",c)
	get_tree().quit(0 if a and b and c else 1)
