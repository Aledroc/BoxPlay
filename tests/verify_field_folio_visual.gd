extends Node
const AUDIT:=preload("res://tests/audit_puzzle_driver.gd")
## Three actual side-task interactions; no changes to puzzle state or rules.
const WORLD:=preload("res://world/missions/mission_world.tscn")
func _ready()->void:_run.call_deferred()

func _capture(w:MissionWorld,actor:PlayerEntity,file_name:String)->void:
	w.camera.global_position=actor.global_position;w.camera.reset_smoothing();w.camera.force_update_scroll()
	actor.reset_physics_interpolation()
	for i in 5:await get_tree().process_frame
	if OS.get_cmdline_user_args().has("--capture"):
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("/tmp/lotus-paper/"+file_name+".png")

func _view_ok(panel:Control,kind:String)->bool:
	var rect:Rect2=panel._panel.get_global_rect()
	var viewport_rect:=get_viewport().get_visible_rect()
	var style:StyleBoxFlat=panel._screen.get_theme_stylebox("panel")
	return panel.visible and panel.puzzle.kind==kind and panel._paper_mode and panel._header_art.visible and panel._header_art.texture!=null and style.bg_color==Color("#e1c892") and viewport_rect.encloses(rect) and panel._tiles.get_child_count()>0

func _run()->void:
	var seed_value:=-1
	var level:=4
	for seed in range(1,51):
		var data:=MissionGenerator.generate_summary(seed,level)
		if "side_waypost" in data.side_types and "side_sam" in data.side_types:seed_value=seed;break
	if seed_value<0:get_tree().quit(1);return
	var w:=WORLD.instantiate() as MissionWorld
	w.mission_seed=seed_value;w.difficulty_index=level;add_child(w)
	await get_tree().process_frame;await get_tree().physics_frame;await get_tree().physics_frame
	w.set_process(false);w.set_physics_process(false);w._end_intro();w.phase="station"
	var p:=w._get_local_player();p.set_physics_process(false)
	if p.airlift_active:p.finish_airlift()
	p.input_locked=false
	w._hud.set_insertion_hud_alpha(1.);w._hud.command_surface.set_reveal(1.)
	var post
	var journal
	for job in w.side_jobs:
		if job.id=="side_waypost":post=job
		elif job.id=="side_sam":journal=job
	if post==null or journal==null:get_tree().quit(1);return
	p.global_position=post.map_pos
	if not w._open_field_terminal(p):get_tree().quit(1);return
	var panel:Control=w._field_terminal
	await _capture(w,p,"route")
	var map_visual:bool=_view_ok(panel,"map") and panel._header_art.texture==panel.ROUTE_ART
	for v in panel.puzzle.target:panel.cursor=int(v);panel.command("confirm")
	p.global_position=post.radio_pos;post.tick(10.1)
	var a:bool=map_visual and post.done and not p.input_locked
	print("FOLIO route=",a)
	journal.tick(.5)
	if not journal.ready:get_tree().quit(1);return
	p.global_position=journal.zone
	if not w._open_field_terminal(p):get_tree().quit(1);return
	await _capture(w,p,"sort")
	var sort_visual:bool=_view_ok(panel,"sort") and panel._header_art.texture==panel.FOLIO_ART
	var values:Array=panel.puzzle.values
	var target:Array=panel.puzzle.target
	for i in values.size():
		var j:=values.find(target[i])
		panel._choose_sort_tile(i);panel._choose_sort_tile(j)
	panel.command("confirm")
	p.global_position+=Vector2(120,120);journal.tick(4.1)
	var b:bool=sort_visual and journal.stage==1 and journal.book.visible and not p.input_locked
	print("FOLIO journal_sort=",b)
	if not b:get_tree().quit(1);return
	p.global_position=journal.book_pos;journal.tick(.1)
	p.global_position=journal.receiver_pos;journal.tick(.1)
	if not w._open_field_terminal(p):get_tree().quit(1);return
	await _capture(w,p,"receipt")
	var roster_visual:=_view_ok(panel,"audit")
	var audit_solved:bool=AUDIT.solve(panel,true)
	p.global_position+=Vector2(120,120);journal.tick(2.1)
	var c:bool=roster_visual and audit_solved and journal.done and not p.input_locked and w._side_bonus()>=post.bonus_xp+journal.bonus_xp
	print("FIELD_FOLIO_RESULT seed=",seed_value," map=",a," sort=",b," receipt=",c)
	get_tree().quit(0 if a and b and c else 1)
