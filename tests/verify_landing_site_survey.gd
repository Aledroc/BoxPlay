extends Node
const LOBBY:=preload("res://world/lobby_world.tscn")
const SEED:=777
const LEVEL:=0
func _ready()->void:run.call_deferred()
func run()->void:
	var lobby:=LOBBY.instantiate() as LobbyWorld;add_child(lobby);await get_tree().process_frame
	get_tree().current_scene=null
	var original:=MissionGenerator.generate(SEED,LEVEL)
	if original.landing_sites.size()!=2:get_tree().quit(1);return
	var info:Dictionary={"seed":SEED,"difficulty":LEVEL,"name":original.name,"difficulty_title":MissionTypes.difficulty_by_index(LEVEL).title}
	lobby.selected_difficulty=LEVEL;lobby._operation_options=[info];lobby._selected_operation=0
	lobby._open_loadout_phase();await get_tree().process_frame
	var screen:=lobby._loadout_screen
	screen._briefing_button.pressed.emit();await get_tree().process_frame
	var click:=InputEventMouseButton.new();click.button_index=MOUSE_BUTTON_LEFT;click.pressed=true;click.position=screen._briefing_chart.landing_screen(1)
	screen._briefing_chart._gui_input(click)
	var nm:=get_node("/root/NetworkManager")
	var alt:Vector2=original.landing_sites[1]
	var a:bool=nm.operation_landing_site==1 and screen.planned_landing_site==1 and screen._briefing_chart.insertion==alt and screen._briefing_route.text.contains("АВТО")
	var target:Vector2=original.stations[0].pos
	a=a and screen._briefing_objectives.get_child(0).text.contains(str(roundi(alt.distance_to(target)))+" ед.")
	if "--capture" in OS.get_cmdline_user_args():
		await get_tree().process_frame;await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("/tmp/lotus-pad/briefing.png")
	screen._briefing_close.pressed.emit()
	screen._on_ready_pressed();await get_tree().process_frame
	lobby._on_operation_start_requested(0)
	for i in 4:await get_tree().process_frame
	var world:=get_tree().current_scene as MissionWorld
	if not is_instance_valid(world):get_tree().quit(1);return
	var start:=Time.get_ticks_msec()
	while world.phase=="landing" and Time.get_ticks_msec()-start<55000:await get_tree().process_frame
	var b:bool=world.phase=="station" and world.landing_pos==alt and world.current_room.landing_pos==alt and world.extract_pos==original.extract_pos
	b=b and world.plan.stations==original.stations and world.plan.side_objectives==original.side_objectives and world.plan.landing_sites==original.landing_sites
	b=b and world._get_local_player().global_position.distance_to(alt)<150.
	var c:bool=world.archive_relay_reachable(alt,original.landing_pos) and world.archive_relay_reachable(alt,world.extract_pos)
	var nav:=world.current_room.nav_region.get_navigation_map()
	for offset in world.INTRO_FEET:
		var point:=alt+offset
		c=c and world.is_spawn_pos_walkable(point,16.) and NavigationServer2D.map_get_closest_point(nav,point).distance_to(point)<2.5
	print("PAD_SURVEY_LAUNCH choice=",a," same_plan=",b," four_clear_spots_routes=",c," alt=",alt)
	if "--capture" in OS.get_cmdline_user_args():
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("/tmp/lotus-pad/landing.png")
	get_tree().quit(0 if a and b and c else 1)
