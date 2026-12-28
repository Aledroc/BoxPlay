extends Node
## Actual reliable preparation roster, selected briefing goal and
## shared operation launch; no gameplay loadout changes by this test.
const SCREEN:=preload("res://ui/loadout_screen.tscn")
const PORT:=18194
const SEED:=22
const LEVEL:=4
var host:=true
var nm:Node
var screen:LoadoutScreen
var begin:=0
var started:=false
var chosen:=-1
var chosen_verified:=false
var launched:=false
var finish_at:=0
var summary:Dictionary
var alt:Vector2
var roster:Dictionary={1:{"name":"ХОСТ","ready":false},2:{"name":"ГОСТЬ","ready":false}}
func _ready()->void:
	host="--client" not in OS.get_cmdline_user_args()
	nm=get_node("/root/NetworkManager");get_tree().current_scene=null;begin=Time.get_ticks_msec()
	summary=MissionGenerator.generate_summary(SEED,LEVEL);chosen=int(summary.station_count)-1
	var plan:=MissionGenerator.generate(SEED,LEVEL)
	if chosen<0 or plan.landing_sites.size()!=2:get_tree().quit(1);return
	alt=plan.landing_sites[1]
	screen=SCREEN.instantiate() as LoadoutScreen;add_child(screen)
	screen.set_mission_info({"seed":SEED,"difficulty":LEVEL,"name":summary.name})
	nm.loadout_phase_received.connect(func(r):
		screen.open_loadout(r,1 if host else 2);screen._briefing_button.pressed.emit())
	nm.loadout_roster_updated.connect(func(r):screen.set_roster(r))
	screen.first_goal_changed.connect(func(index):
		if not host:return
		if nm.set_operation_first_goal(index,SEED,LEVEL):nm.update_loadout_roster(roster))
	screen.landing_site_changed.connect(func(index):
		if host and nm.set_operation_landing_site(index,SEED,LEVEL):nm.update_loadout_roster(roster))
	if host:assert(nm.host_game(PORT)==OK)
	else:assert(nm.join_game("127.0.0.1",PORT)==OK)

func _process(_delta:float)->void:
	var now:=Time.get_ticks_msec()
	if now-begin>120000:push_error("BRIEFING_ROUTE_LAN timeout host="+str(host)+" verified="+str(chosen_verified));get_tree().quit(1);return
	if host and not started and nm.get_connected_peer_count()==1 and nm.players_info.size()==2:
		started=true;nm.open_loadout_phase(roster)
	if screen.visible and screen._briefing_overlay.visible and not chosen_verified:
		if host:
			var e:=InputEventMouseButton.new();e.button_index=MOUSE_BUTTON_LEFT;e.pressed=true;e.position=screen._briefing_chart.goal_screen(chosen)
			screen._briefing_chart._gui_input(e)
			if nm.operation_first_goal!=chosen:return
			screen._briefing_landing.pressed.emit()
			if nm.operation_landing_site!=1:return
		else:
			if screen.planned_first_goal!=chosen or screen.planned_landing_site!=1:return
			screen._select_first_goal(-1)
			screen._select_landing_site(0)
			if screen.planned_first_goal!=chosen or screen.planned_landing_site!=1 or screen._briefing_chart.selection_enabled:get_tree().quit(1);return
		chosen_verified=true
		print("BRIEFING_ROUTE_LAN ", "HOST" if host else "CLIENT"," shared_choice=",screen.planned_first_goal," chart=",screen._briefing_chart.picked)
		if "--capture" in OS.get_cmdline_user_args() and not host:
			await get_tree().process_frame;await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png("/tmp/lotus-brief-lan/client.png")
		screen._briefing_close.pressed.emit()
		nm.report_loadout_ready(1 if host else 2,true,screen.get_weapon_loadout(),screen.current_stratagems)
	if host and chosen_verified and not launched and nm.all_operation_ready():
		launched=true;nm.start_operation(SEED,LEVEL,{})
	var world:=get_tree().current_scene as MissionWorld
	if not is_instance_valid(world) or world.phase!="station":return
	if finish_at==0:
		var ok:bool=chosen_verified and world.preferred_first_station==chosen and world.station_index==chosen and world.landing_pos==alt and world.current_room.landing_pos==alt and world.archive_relay_reachable(alt,summary.landing_pos) and world.extract_pos==summary.extract_pos
		print("BRIEFING_ROUTE_LAN ", "HOST" if host else "CLIENT"," actual landing preferred=",world.preferred_first_station," focus=",world.station_index," ok=",ok)
		if not ok:get_tree().quit(1);return
		finish_at=now
	elif now-finish_at>(8000 if host else 300):get_tree().quit(0)
