extends Node
## Display-only context priority, actual generated diary and actual brush geometry.
const WORLD:=preload("res://world/missions/mission_world.tscn")
var failures:=0
func _ready()->void:_run.call_deferred()
func check(ok:bool,label:String)->void:
	print("BRUSH_HINT ",label," ok=",ok)
	if not ok:failures+=1
func refresh(w:MissionWorld,p:PlayerEntity,forest:JungleThickets)->void:
	w._apply_side_rows();w._update_dispatch_prompt(p);w._update_rescue_prompt(p);w._update_search_prompt(p);w._update_ally_aid_prompt(p)
	forest._process(.2)
func _run()->void:
	var w:=WORLD.instantiate() as MissionWorld
	w.mission_seed=3;w.difficulty_index=2;add_child(w)
	var deadline:=Time.get_ticks_msec()+30000
	while w.phase!="station" and Time.get_ticks_msec()<deadline:await get_tree().process_frame
	if w.phase!="station":get_tree().quit(1);return
	w.set_process(false);w.set_physics_process(false)
	var p:=w._get_local_player();p.set_physics_process(false)
	w._hud.set_insertion_hud_alpha(1.);w._hud.command_surface.set_reveal(1.)
	var forest:JungleThickets=w.current_room._jungle_root
	forest.set_process(false)
	var diary:RefCounted
	for job in w.side_jobs:
		if job.id=="side_sam":diary=job;break
	if diary==null:get_tree().quit(1);return
	diary.tick(.5)
	if not diary.ready:get_tree().quit(1);return
	# Ordinary actual brush, no competing action.
	var far_point:=Vector2.INF
	for gate in forest._gates.values():
		var point:=forest.to_global(gate.center)
		if bool(gate.solid) or point.distance_to(diary.zone)<600. or int(gate.progress)>0:continue
		p.global_position=point+Vector2(12.,18.)
		refresh(w,p,forest)
		if forest._prompt.visible:
			far_point=p.global_position;break
	if not far_point.is_finite():get_tree().quit(1);return
	check(forest._prompt.visible and not forest._nearest_gate(p,JungleThickets.CLEAR_REACH).is_empty(),"real ordinary brush within actual reach")
	p.is_sprinting=true;refresh(w,p,forest)
	check(not forest._prompt.visible,"sprint hides prompt")
	p.is_sprinting=false;p.is_healing=true;refresh(w,p,forest)
	check(not forest._prompt.visible,"healing hides prompt")
	p.is_healing=false;refresh(w,p,forest)
	check(forest._prompt.visible,"normal control restores prompt")
	w._hud.toggle_tactical_map();refresh(w,p,forest)
	check(p.map_open and not forest._prompt.visible,"map hides prompt")
	w._hud.toggle_tactical_map();refresh(w,p,forest)
	check(not p.map_open and forest._prompt.visible,"map close restores prompt")
	# Controlled extra brush adjacent to the real weather post if no
	# generated eligible brush is nearby. The actual E label is unchanged.
	p.global_position=diary.zone
	var center:=forest.to_local(p.global_position+Vector2(25,15))
	var poly:=PackedVector2Array([center+Vector2(-12,-12),center+Vector2(12,-12),center+Vector2(12,12),center+Vector2(-12,12)])
	forest.add_loose_brush([{"id":1000000,"center":center,"polygon":poly,"solid":false}])
	refresh(w,p,forest)
	check(w._dispatch_prompt.visible and w._dispatch_prompt.text.begins_with("[E]") and not forest._prompt.visible and not forest._nearest_gate(p,JungleThickets.CLEAR_REACH).is_empty(),"actual E suppresses V even at a valid brush")
	check(w.brush_prompt_obscured(Rect2(Vector2(-10000,-10000),Vector2(5,5)),p),"priority independent of label overlap")
	check(diary.perform_physical(0,p),"actual post opened")
	p.global_position+=Vector2(150,150);diary.tick(4.1)
	p.global_position=diary.book_pos
	check(diary.perform_physical(1,p) and p.carrying_cargo,"actual book acquired")
	p.global_position=far_point;refresh(w,p,forest)
	check(not forest._prompt.visible,"carrying hides V even without objective prompt")
	p.global_position=diary.receiver_pos+Vector2(0,34);refresh(w,p,forest)
	check(w._dispatch_prompt.visible and w._dispatch_prompt.text.contains("[E] ПЕРЕДАТЬ ЖУРНАЛ") and not forest._prompt.visible,"handoff E remains readable")
	if "--capture" in OS.get_cmdline_user_args():
		w.camera.global_position=diary.receiver_pos+Vector2(0,20);w.camera.reset_smoothing();w.camera.force_update_scroll()
		w._markers.queue_redraw()
		for i in 6:await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("/tmp/bl-brush/capture.png")
	check(diary.perform_physical(2,p),"handoff still works")
	p.global_position=far_point;refresh(w,p,forest)
	check(forest._prompt.visible and not p.carrying_cargo,"prompt returns only once interaction ends")
	# Test exact range rather than the old wider preview radius.
	var out_of_reach:=Vector2.INF
	for gate in forest._gates.values():
		var point:=forest.to_global(gate.center)
		if point.distance_to(diary.zone)<700.:continue
		for i in 8:
			p.global_position=point+Vector2.from_angle(float(i)*TAU/8.)*72.
			if forest._nearest_gate(p,JungleThickets.CLEAR_REACH).is_empty() and not forest._nearest_gate(p,JungleThickets.CLEAR_REACH+18.).is_empty():
				out_of_reach=p.global_position;break
		if out_of_reach.is_finite():break
	if out_of_reach.is_finite():
		refresh(w,p,forest)
		check(not forest._prompt.visible,"old extended-only range no longer advertises V")
	else:check(false,"missing range fixture")
	print("BRUSH_HINT_RESULT failures=",failures)
	w.queue_free();await get_tree().process_frame
	get_tree().quit(0 if failures==0 else 1)
