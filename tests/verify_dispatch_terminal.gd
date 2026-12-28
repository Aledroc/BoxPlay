extends Node
## Three fictional paper-only scenarios. No final-device activity.
const SCENE:=preload("res://world/missions/mission_world.tscn")
func _ready()->void:_run.call_deferred()
func _run()->void:
	var picked:=-1
	for seed_value in range(1,81):
		var plan:=MissionGenerator.generate_summary(seed_value,2)
		if plan.stations.any(func(st):return str(st.objective.mode)=="deliver"):picked=seed_value;break
	if picked<0:print("DISPATCH_TERMINAL no deterministic fixture");get_tree().quit(1);return
	var world:=SCENE.instantiate() as MissionWorld
	world.mission_seed=picked;world.difficulty_index=2
	add_child(world);await get_tree().process_frame;await get_tree().process_frame
	world.set_process(false);world._end_intro();world.phase="station"
	var obj:MissionObjective
	for task in world.objectives:
		if task.mode=="deliver":obj=task;break
	if obj==null:
		print("DISPATCH_TERMINAL no objective");get_tree().quit(1);return
	var p:=world._get_local_player()
	var desk:Vector2=obj.state.dispatch_base
	var pre_mark:bool=Vector2(world._objective_map_data(obj.index,obj).pos).distance_to(desk)<.1
	p.global_position=desk;world._tick_station(0.0);world._update_dispatch_prompt(p)
	var direct_start:bool=obj.state.started and pre_mark and world._dispatch_prompt.visible and world._dispatch_prompt.text.contains("[E]") and Vector2(world._objective_map_data(obj.index,obj).pos).distance_to(desk)<.1
	world.camera.global_position=desk+Vector2(0,-12);world.camera.reset_physics_interpolation();world.camera.force_update_scroll()
	if OS.get_cmdline_user_args().has("--capture"):
		await get_tree().process_frame;await RenderingServer.frame_post_draw;get_viewport().get_texture().get_image().save_png("/tmp/lotus-dispatch-desk.png")
	var points:Array=obj.state.dispatch_points
	p.global_position=points[0];obj.tick(2.0)
	var gate:bool=obj.state.dispatch_count==0
	p.global_position=obj.state.dispatch_base
	var event:=InputEventKey.new();event.keycode=KEY_E;event.pressed=true;world._input(event)
	var opened:=is_instance_valid(world._field_terminal) and world._field_terminal.visible
	if not opened:print("DISPATCH_TERMINAL not opened from physical desk");get_tree().quit(1);return
	var panel:Control=world._field_terminal
	if OS.get_cmdline_user_args().has("--capture"):
		await get_tree().process_frame;await RenderingServer.frame_post_draw;get_viewport().get_texture().get_image().save_png("/tmp/lotus-dispatch-terminal.png")
	var target:Array=panel.puzzle.target
	panel.cursor=(int(target[0])+1)%3;panel.command("confirm")
	var wrong:bool=panel.puzzle.values[0]==-1
	panel.cursor=int(target[0]);panel.command("confirm")
	world._close_field_terminal();world._open_field_terminal(p)
	var saved:bool=panel.puzzle.values[0]==target[0]
	for i in [1,2]:panel.cursor=int(target[i]);panel.command("confirm")
	var a:bool=direct_start and gate and opened and wrong and saved and not p.input_locked
	for i in [2,0,1]:
		p.global_position=points[i];obj.tick(.1)
	p.global_position=obj.state.dispatch_base;obj.tick(2.0)
	world._update_dispatch_prompt(p)
	var b:bool=obj.stage==0 and obj.state.dispatch_count==3 and obj.state.dispatch_hold==0.0 and world._dispatch_prompt.visible and world._dispatch_prompt.text.contains("ПОДТВЕРДИТЬ")
	world._open_field_terminal(p)
	var stamps:bool=panel.puzzle.kind=="stamps"
	if not stamps:get_tree().quit(1);return
	for v in panel.puzzle.scramble.duplicate():panel._stamp_press(int(v))
	p.global_position+=Vector2(120,120);obj.tick(6.1)
	var c:bool=obj.stage==1 and obj.state.dispatch_verified and not obj.done and not panel.visible and not p.input_locked
	print("DISPATCH_TERMINAL entry_resume=",a," collect_then_gate=",b," verify_and_process=",c)
	obj.cleanup();obj=null;world.queue_free();await get_tree().process_frame
	get_tree().quit(0 if a and b and c else 1)
