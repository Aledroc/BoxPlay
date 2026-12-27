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
	var lobby:=LobbyWorld.new()
	lobby.selected_difficulty=4
	var previous_biome:int=GameManager.last_operation_biome
	GameManager.last_operation_biome=MapNoise.Biome.ROCKS
	var opts:Array=lobby._roll_operation_options()
	var rerolled:Array=lobby._roll_operation_options()
	GameManager.last_operation_biome=previous_biome
	lobby.free()
	var biomes:Dictionary={};var seeds:Dictionary={}
	for opt in opts:
		biomes[MapNoise.dominant_for(int(opt.seed))]=true;seeds[int(opt.seed)]=true
	var fresh:=opts.size()==4 and biomes.size()==4 and rerolled.size()==4
	var next_biomes:Dictionary={}
	for opt in rerolled:
		next_biomes[MapNoise.dominant_for(int(opt.seed))]=true
		fresh=fresh and not seeds.has(int(opt.seed))
	fresh=fresh and next_biomes.size()==4
	screen.mission_picked.connect(func(i:int):picked=i)
	screen.start_requested.connect(func(i:int):chosen=i)
	screen.difficulty_picked.connect(func(i:int):rank_chosen=i)
	screen.set_difficulty(4)
	screen.open_operation(opts,true)
	await get_tree().process_frame
	screen._on_pin_pressed(3)
	await get_tree().process_frame
	var briefing:=MissionGenerator.generate_summary(int(opts[3].seed),4)
	var actual:bool=screen.selected_index==3 and picked==3 and screen._op_stations_label.text.contains(str(briefing.side_objective_count))
	for station in briefing.stations:
		actual=actual and screen._op_tasks_label.text.contains(str(station.objective.title)) and screen._op_tasks_label.text.contains(str(station.codename))
	screen._on_start_pressed()
	var rank_visual:bool=screen._diff_label.text.contains("КАПИТАН") and screen._diff_meter.get_child_count()==10 and screen._sector_preview.texture!=null
	screen._diff_next.pressed.emit();rank_visual=rank_visual and rank_chosen==5 and screen._diff_label.text.contains("МАЙОР")
	screen._diff_previous.pressed.emit();rank_visual=rank_visual and rank_chosen==4 and screen._diff_label.text.contains("КАПИТАН")
	var a:bool=fresh and actual and chosen==3 and rank_visual
	screen.open_operation(opts,false);screen.set_selected_mission(3)
	screen._on_pin_pressed(0)
	var b:bool=screen.selected_index==3 and picked==3 and not screen._start_button.visible and screen._waiting_label.visible and screen._diff_previous.disabled and screen._diff_next.disabled
	screen.open_operation(opts,true);screen.set_selected_mission(3)
	await get_tree().process_frame
	screen._layout_map()
	var bounds:=Rect2(Vector2.ZERO,screen.size)
	var c:=bounds.encloses(screen._op_info_panel.get_global_rect()) and bounds.encloses(screen._diff_panel.get_global_rect())
	print("BOARD_RECTS ",bounds," info=",screen._op_info_panel.get_global_rect()," diff=",screen._diff_panel.get_global_rect()," art=",screen._board_art.get_global_rect())
	for i in screen.operation_rows.size():
		var pin:Button=screen.operation_rows[i]
		print("PIN_RECT ",pin.get_global_rect())
		c=c and bounds.encloses(pin.get_global_rect()) and not pin.get_global_rect().intersects(screen._op_info_panel.get_global_rect())
		for j in range(i):c=c and not pin.get_global_rect().intersects(screen.operation_rows[j].get_global_rect())
	print("OPERATION_BOARD four_random_and_actual_briefing=",a," guest_readonly=",b," compact_layout=",c," size=",screen.size)
	if OS.get_cmdline_user_args().has("--capture"):
		await get_tree().process_frame;await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("/tmp/lotus-operation-board.png")
	screen.queue_free();await get_tree().process_frame
	get_tree().quit(0 if a and b and c else 1)
