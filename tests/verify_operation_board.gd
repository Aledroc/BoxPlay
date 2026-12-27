extends Node
const BOARD:=preload("res://screens/screen_operation.tscn")
var picked:=-1
var chosen:=-1
var rank_chosen:=-1
func _ready()->void:_run.call_deferred()
func _run()->void:
	var screen:=BOARD.instantiate() as ScreenOperation
	add_child(screen)
	await get_tree().process_frame
	var opts:Array=[]
	for seed in [12,13,14]:
		var data:=MissionGenerator.generate_summary(seed,4)
		opts.append({"seed":seed,"difficulty":4,"difficulty_title":"КАПИТАН","name":data.name,"stations":data.station_count})
	screen.mission_picked.connect(func(i:int):picked=i)
	screen.start_requested.connect(func(i:int):chosen=i)
	screen.difficulty_picked.connect(func(i:int):rank_chosen=i)
	screen.set_difficulty(4)
	screen.open_operation(opts,true)
	await get_tree().process_frame
	screen._on_pin_pressed(1)
	await get_tree().process_frame
	var briefing:=MissionGenerator.generate_summary(13,4)
	var actual:bool=screen.selected_index==1 and picked==1 and screen._op_stations_label.text.contains(str(briefing.side_objective_count))
	for station in briefing.stations:
		actual=actual and screen._op_tasks_label.text.contains(str(station.objective.title)) and screen._op_tasks_label.text.contains(str(station.codename))
	screen._on_start_pressed()
	var rank_visual:bool=screen._diff_label.text.contains("КАПИТАН") and screen._diff_meter.get_child_count()==10 and screen._sector_preview.texture!=null
	screen._diff_next.pressed.emit();rank_visual=rank_visual and rank_chosen==5 and screen._diff_label.text.contains("МАЙОР")
	screen._diff_previous.pressed.emit();rank_visual=rank_visual and rank_chosen==4 and screen._diff_label.text.contains("КАПИТАН")
	var a:bool=actual and chosen==1 and rank_visual
	screen.open_operation(opts,false);screen.set_selected_mission(2)
	screen._on_pin_pressed(0)
	var b:bool=screen.selected_index==2 and picked==1 and not screen._start_button.visible and screen._waiting_label.visible and screen._diff_previous.disabled and screen._diff_next.disabled
	screen.open_operation(opts,true);screen.set_selected_mission(1)
	await get_tree().process_frame
	screen._layout_map()
	var bounds:=Rect2(Vector2.ZERO,screen.size)
	var c:=bounds.encloses(screen._op_info_panel.get_global_rect()) and bounds.encloses(screen._diff_panel.get_global_rect())
	print("BOARD_RECTS ",bounds," info=",screen._op_info_panel.get_global_rect()," diff=",screen._diff_panel.get_global_rect()," art=",screen._board_art.get_global_rect())
	for pin in screen.operation_rows:print("PIN_RECT ",pin.get_global_rect());c=c and bounds.encloses(pin.get_global_rect()) and not pin.get_global_rect().intersects(screen._op_info_panel.get_global_rect())
	print("OPERATION_BOARD actual_briefing=",a," guest_readonly=",b," compact_layout=",c," size=",screen.size)
	if OS.get_cmdline_user_args().has("--capture"):
		await get_tree().process_frame;await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("/tmp/lotus-operation-board.png")
	screen.queue_free();await get_tree().process_frame
	get_tree().quit(0 if a and b and c else 1)
