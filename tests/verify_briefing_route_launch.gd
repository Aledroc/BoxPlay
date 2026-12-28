extends Node
## Real lobby -> loadout -> briefing -> launch. The selected initial
## waypoint never forces an objective order.
const LOBBY:=preload("res://world/lobby_world.tscn")
const SEED:=431
const DIFFICULTY:=9
func _ready()->void:run.call_deferred()
func run()->void:
	get_window().size=Vector2i(800,600)
	var lobby:=LOBBY.instantiate() as LobbyWorld;add_child(lobby);await get_tree().process_frame
	get_tree().current_scene=null
	var summary:=MissionGenerator.generate_summary(SEED,DIFFICULTY)
	if summary.station_count<2:get_tree().quit(1);return
	var info:Dictionary={"seed":SEED,"difficulty":DIFFICULTY,"name":summary.name,"difficulty_title":MissionTypes.difficulty_by_index(DIFFICULTY).title}
	lobby.selected_difficulty=DIFFICULTY;lobby._operation_options=[info];lobby._selected_operation=0
	lobby._open_loadout_phase();await get_tree().process_frame
	var screen:=lobby._loadout_screen
	if not screen.visible:get_tree().quit(1);return
	screen._briefing_button.pressed.emit();await get_tree().process_frame
	var picked:int=summary.station_count-1
	var fallback:bool=screen._briefing_chart.landing_sites.size()==1 and screen._briefing_landing.disabled
	for i in 12:await get_tree().process_frame
	fallback=fallback and Rect2(Vector2.ZERO,get_viewport().get_visible_rect().size).encloses(screen._briefing_panel.get_global_rect()) and screen._briefing_panel.get_global_rect().grow(1.).encloses(screen._briefing_landing.get_global_rect())
	screen._select_landing_site(1)
	fallback=fallback and screen.planned_landing_site==0
	var click:=InputEventMouseButton.new();click.button_index=MOUSE_BUTTON_LEFT;click.pressed=true;click.position=screen._briefing_chart.goal_screen(picked)
	screen._briefing_chart._gui_input(click)
	var nm:=get_node("/root/NetworkManager")
	var a:bool=fallback and nm.operation_landing_site==0 and nm.operation_first_goal==picked and screen.planned_first_goal==picked
	screen._briefing_close.pressed.emit()
	screen._on_ready_pressed();await get_tree().process_frame
	lobby._on_operation_start_requested(0)
	for i in 4:await get_tree().process_frame
	var world:=get_tree().current_scene as MissionWorld
	if not is_instance_valid(world):print("BRIEFING_LAUNCH no world ready=",nm.operation_ready);get_tree().quit(1);return
	var b:bool=world.mission_seed==SEED and world.difficulty_index==DIFFICULTY and world.preferred_first_station==picked and world.landing_pos==summary.landing_pos and world.extract_pos==summary.extract_pos
	var start:=Time.get_ticks_msec()
	while world.phase=="landing" and Time.get_ticks_msec()-start<55000:await get_tree().process_frame
	var focus:bool=world.phase=="station" and world.station_index==picked
	world.set_process(false);world.set_physics_process(false)
	var player:=world._get_local_player();player.set_physics_process(false)
	var other:=0
	player.global_position=world._station_entry_position(world.objectives[other]);world._tick_station(.01)
	var c:bool=focus and world.station_index==other and bool(world.objectives[other].state.get("started",false)) and not world._preferred_focus_pending
	print("BRIEFING_ROUTE_LAUNCH choice=",a," same_plan=",b," alternate_goal_free=",c)
	get_tree().quit(0 if a and b and c else 1)
