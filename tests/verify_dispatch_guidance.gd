extends Node
## Actual local compass/prompt, preserved independent actors and native art.
const SCENE:=preload("res://world/missions/mission_world.tscn")
var failures:=0
func _ready()->void:_run.call_deferred()
func check(ok:bool,label:String)->void:
	print("DISPATCH_GUIDANCE ",label," ok=",ok)
	if not ok:failures+=1
func press_e(w:MissionWorld)->void:
	var e:=InputEventKey.new();e.keycode=KEY_E;e.physical_keycode=KEY_E;e.pressed=true;w._input(e)
func _run()->void:
	var w:=SCENE.instantiate() as MissionWorld
	var picked:=-1
	for sd in range(1,81):
		if MissionGenerator.generate_summary(sd,2).stations.any(func(st):return str(st.objective.mode)=="deliver"):picked=sd;break
	if picked<0:get_tree().quit(1);return
	w.mission_seed=picked;w.difficulty_index=2;add_child(w)
	var until:=Time.get_ticks_msec()+60000
	while w.phase!="station" and Time.get_ticks_msec()<until:await get_tree().process_frame
	if w.phase!="station":get_tree().quit(1);return
	w.set_process(false);w.set_physics_process(false)
	var obj:MissionObjective
	for task in w.objectives:
		if task.mode=="deliver":obj=task;break
	if not is_instance_valid(obj):get_tree().quit(1);return
	var p:=w._get_local_player();p.set_physics_process(false);p.input_locked=false
	var desk:Vector2=obj.state.dispatch_base
	var points:Array=obj.state.dispatch_points
	p.global_position=desk;w._tick_station(0.);w._update_dispatch_prompt(p)
	check(w._dispatch_prompt.visible and w._dispatch_prompt.text.contains("[E] ОТКРЫТЬ ЖУРНАЛ"),"native desk interaction cue is explicit")
	press_e(w)
	check(obj.state.dispatch_desk.texture==MissionObjective.DISPATCH_OPEN_ART and not p.input_locked,"opening actual ledger changes native desk art")
	var helper:=w._spawn_player_for_slot(2);helper.set_physics_process(false);helper.input_locked=false
	helper.global_position=Vector2(points[0])+Vector2(12.,9.);p.global_position=Vector2(points[1])+Vector2(12.,9.)
	var a:=w.dispatch_guidance(obj,p);var b:=w.dispatch_guidance(obj,helper)
	check(a.title=="ВОДА" and b.title=="МЕДПУНКТ" and a.target!=b.target,"two players see distinct nearest real receipt cues")
	w._update_station_markers();w._update_minimap(1.);w._update_dispatch_prompt(p)
	var marks:Array=w._hud.tactical_map.objective_data
	check(marks.any(func(m):return str(m.get("codename",""))=="МЕДПУНКТ") and marks.any(func(m):return str(m.get("codename",""))=="ПАЙКИ"),"actual independent receipt pins on field map")
	check(w._hud.active_desc_label.text.contains("заберите квитанции"),"updated instructions describe real actions")
	check(w._dispatch_prompt.visible and w._dispatch_prompt.text.contains("[E] ЗАБРАТЬ · ВОДА") and w._hud.command_surface._navigation_title().contains("вода"),"compass and E cue agree about actual paper")
	w.camera.global_position=desk;w.camera.reset_smoothing();w.camera.force_update_scroll()
	w._hud.set_insertion_hud_alpha(1.);w._hud.command_surface.set_reveal(1.)
	if OS.get_cmdline_user_args().has("--capture"):
		for i in 4:await get_tree().process_frame
		await RenderingServer.frame_post_draw
		var dest:=OS.get_environment("BL_CROWD_CAPTURE")
		if dest.is_empty():dest="/tmp/bl-dispatch/guidance.png"
		get_viewport().get_texture().get_image().save_png(dest)
	check(w._perform_dispatch_action(helper,obj.index*4+1),"second operative takes medical receipt")
	press_e(w)
	check(obj.state.dispatch_found==[true,true,false] and obj.state.dispatch_count==2 and obj.state.dispatch_desk.texture==MissionObjective.DISPATCH_DESK_ART[2],"independent cooperative receipt collection")
	p.global_position=points[2];press_e(w)
	check(obj.field_terminal_offer().get("key","")=="dispatch_registry" and w._dispatch_action_options(obj).is_empty(),"no stale receipt prompts after completion")
	print("DISPATCH_GUIDANCE_RESULT seed=",picked," failures=",failures)
	get_tree().quit(0 if failures==0 else 1)
