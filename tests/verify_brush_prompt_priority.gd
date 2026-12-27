extends Node
## Three display-only scenarios on a generated ordinary receipt desk.
const SCENE:=preload("res://world/missions/mission_world.tscn")
func _ready()->void:_run.call_deferred()
func refresh(w:MissionWorld,p:PlayerEntity,forest:JungleThickets)->void:
	w._update_dispatch_prompt(p)
	forest._process(.2)
func capture(w:MissionWorld,p:PlayerEntity,name:String)->void:
	if not OS.get_cmdline_user_args().has("--capture"):return
	w.camera.global_position=p.global_position;w.camera.reset_smoothing();w.camera.force_update_scroll()
	for i in 4:await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("/tmp/lotus-prompt/"+name+".png")
func _run()->void:
	var seed_value:=-1
	for seed in range(1,81):
		if MissionGenerator.generate_summary(seed,2).stations.any(func(st):return st.objective.mode=="deliver"):seed_value=seed;break
	if seed_value<0:get_tree().quit(1);return
	var w:=SCENE.instantiate() as MissionWorld
	w.mission_seed=seed_value;w.difficulty_index=2;add_child(w)
	await get_tree().process_frame;await get_tree().physics_frame;await get_tree().physics_frame
	w.set_process(false);w.set_physics_process(false);w._end_intro();w.phase="station"
	var obj:MissionObjective
	for task in w.objectives:
		if task.mode=="deliver":obj=task;break
	if obj==null:get_tree().quit(1);return
	var p:=w._get_local_player();p.set_physics_process(false)
	w._hud.set_insertion_hud_alpha(1.);w._hud.command_surface.set_reveal(1.)
	var forest:JungleThickets=w.current_room._jungle_root
	forest.set_process(false)
	var desk:Vector2=obj.state.dispatch_base
	p.global_position=desk;w._tick_station(0.)
	# A controlled non-solid test patch next to the ordinary generated desk
	# reproduces the observed close-label case without altering map generation.
	var center:=forest.to_local(desk+Vector2(12.,-12.))
	var polygon:=PackedVector2Array([center+Vector2(-12,-12),center+Vector2(12,-12),center+Vector2(12,12),center+Vector2(-12,12)])
	var synthetic_id:int=1000000
	assert(not forest._gates.has(synthetic_id))
	forest.add_loose_brush([{"id":synthetic_id,"center":center,"polygon":polygon,"solid":false}])
	var close_point:=desk+Vector2(12.,20.)
	# Away from the desk, a normal generated brush must still be shown.
	var far_point:=Vector2.INF
	for gate in forest._gates.values():
		var point:=forest.to_global(gate.center)
		if not bool(gate.solid) and point.distance_to(desk)>600. and int(gate.progress)==0:
			p.global_position=point+Vector2(12.,18.)
			if not forest._nearest_gate(p,JungleThickets.CLEAR_REACH+18.).is_empty():
				far_point=p.global_position;break
	if far_point==Vector2.INF:get_tree().quit(2);return
	refresh(w,p,forest)
	var a:=forest._prompt.visible and (not is_instance_valid(w._dispatch_prompt) or not w._dispatch_prompt.visible)
	print("NORMAL_PROMPT=",a," pos=",far_point)
	w._hud.toggle_tactical_map();refresh(w,p,forest)
	var map_hidden:=p.map_open and not forest._prompt.visible
	w._hud.toggle_tactical_map();refresh(w,p,forest)
	var restored:=not p.map_open and forest._prompt.visible
	print("MAP hidden=",map_hidden," restored=",restored)
	p.global_position=close_point;refresh(w,p,forest)
	var b:=is_instance_valid(w._dispatch_prompt) and w._dispatch_prompt.visible and w._dispatch_prompt.text.begins_with("[E]") and not forest._prompt.visible
	print("DESK prompt=",w._dispatch_prompt.text," brush_visible=",forest._prompt.visible," position=",close_point," desk=",desk)
	await capture(w,p,"desk_prompt")
	if not w._open_field_terminal(p):get_tree().quit(1);return
	refresh(w,p,forest)
	var terminal_hidden:=w._field_terminal.visible and not forest._prompt.visible
	w._close_field_terminal();refresh(w,p,forest)
	var desk_restored:=not p.input_locked and w._dispatch_prompt.visible and not forest._prompt.visible
	p.global_position=far_point;refresh(w,p,forest)
	var c:=map_hidden and restored and terminal_hidden and desk_restored and forest._prompt.visible
	print("BRUSH_PROMPT_PRIORITY seed=",seed_value," normal=",a," desk=",b," modal_restore=",c," terminal_hidden=",terminal_hidden," desk_restored=",desk_restored)
	w.queue_free();await get_tree().process_frame
	get_tree().quit(0 if a and b and c else 1)
