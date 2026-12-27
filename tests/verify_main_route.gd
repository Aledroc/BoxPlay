extends Node
const WORLD:=preload("res://world/missions/mission_world.tscn")
const BOARD:=preload("res://screens/screen_operation.tscn")
func _ready()->void:_run.call_deferred()
func entry(w:MissionWorld,i:int)->Vector2:
	return Vector2(w._objective_map_data(i,w.objectives[i]).pos)
func approach(w:MissionWorld,i:int)->Vector2:
	var target:=entry(w,i)
	for radius in [450.,500.,600.,700.]:
		for n in 24:
			var spot:Vector2=target+Vector2.RIGHT.rotated(TAU*n/24.)*float(radius)
			if not w.rescue_point_walkable(spot):continue
			var different:bool=true
			for j in w.objectives.size():
				if j!=i and spot.distance_to(entry(w,j))<radius+110.:different=false
				if spot.distance_to(w.objectives[j].zone)<=MissionWorld.STATION_HINT:different=false
			if different:return spot
	return Vector2.INF
func check_route(w:MissionWorld,p:PlayerEntity,i:int)->bool:
	w._update_minimap(1.);w._update_station_markers()
	var surf:Control=w._hud.command_surface
	var target:Vector2=surf._objective_target(p)
	var expected:=entry(w,i)
	var ok:=w.station_index==i and target.distance_to(expected)<.1 and str(w._hud.active_desc_label.text).contains(w._station_codename(i))
	print("MAIN_ROUTE index=",w.station_index," expected=",i," target=",target," expected_target=",expected," distance=",p.global_position.distance_to(target)," ok=",ok)
	return ok
func _run()->void:
	var seed_value:=431
	var level:=9
	var summary:=MissionGenerator.generate_summary(seed_value,level)
	if summary.station_count<2:get_tree().quit(1);return
	var board:=BOARD.instantiate() as ScreenOperation
	add_child(board);await get_tree().process_frame
	board.open_operation([{"name":"ТЕСТОВЫЙ РАЙОН","seed":seed_value,"difficulty":level,"difficulty_title":"ПОЛКОВНИК","stations":summary.station_count}],true)
	board.set_selected_mission(0);await get_tree().process_frame
	var text:String=board._op_briefing_label.text
	var a:bool=not text.contains("Первая задача") and text.contains("любом порядке") and text.contains("эвакуац")
	for st in summary.stations:
		a=a and board._op_tasks_label.text.contains(str(st.codename)) and board._op_tasks_label.text.contains(str(st.objective.title))
	print("MAIN_ROUTE_BRIEF ",text," ok=",a)
	if OS.get_cmdline_user_args().has("--capture"):
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("/tmp/lotus-route/briefing.png")
	board.queue_free();await get_tree().process_frame
	var w:=WORLD.instantiate() as MissionWorld
	w.mission_seed=seed_value;w.difficulty_index=level;add_child(w)
	await get_tree().process_frame;await get_tree().physics_frame;await get_tree().physics_frame
	w.set_process(false);w.set_physics_process(false);w._end_intro();w.phase="station";w.station_index=0
	await get_tree().create_timer(.3).timeout
	await get_tree().physics_frame;await get_tree().physics_frame
	var p:=w._get_local_player();p.set_physics_process(false)
	w._hud.set_insertion_hud_alpha(1.)
	w._hud.command_surface.set_reveal(1.)
	var second:=1
	var spot_b:=approach(w,second)
	var spot_a:=approach(w,0)
	if spot_a==Vector2.INF or spot_b==Vector2.INF:
		print("MAIN_ROUTE missing approach points ",spot_a," ",spot_b);get_tree().quit(1);return
	p.global_position=spot_b;w._tick_station(0)
	var toward_b:=check_route(w,p,second)
	if OS.get_cmdline_user_args().has("--capture"):
		w.camera.global_position=p.global_position;w.camera.reset_smoothing();w.camera.force_update_scroll()
		w._hud.command_surface.queue_redraw()
		for q in 5:await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("/tmp/lotus-route/route.png")
		var layout:Dictionary=w._hud.command_surface._last_layout
		toward_b=toward_b and int(layout.get("navigation_distance",-1))==roundi(p.global_position.distance_to(entry(w,second)))
	p.global_position=spot_a;w._tick_station(0)
	var toward_a:=check_route(w,p,0)
	var no_task:bool=not w.objectives.any(func(o):return bool(o.state.get("started",false)))
	var b:bool=toward_a and toward_b and no_task
	p.global_position=entry(w,second);w._tick_station(0)
	var started:bool=w.objectives[second].state.get("started",false) and w.station_index==second
	w._hud.set_tracked_side(0)
	p.global_position=spot_a;w._tick_station(0);w._update_minimap(1.)
	var sticky:bool=w.station_index==second and w._hud.tracked_side_index==0 and not w._hud.tracked_side().is_empty()
	# Inject completion as a fixture, leaving gameplay progression untouched.
	w.objectives[second].done=true
	w._tick_station(0);w._update_minimap(1.)
	var c:bool=started and sticky and w.station_index==0 and w._hud.tracked_side_index==0
	print("MAIN_ROUTE_RESULT brief=",a," free_approach=",b," active_and_completed=",c," started=",started," sticky=",sticky)
	get_tree().quit(0 if a and b and c else 1)
