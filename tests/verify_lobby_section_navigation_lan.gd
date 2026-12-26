extends Node
## Existing real NetworkManager lobby route permissions. No mission is
## launched and no gameplay actions are performed.
const PORT:=18195
const LOBBY:=preload("res://world/lobby_world.tscn")
var net:Node
var lobby:LobbyWorld
var host:=true
var step:=0
var ack:=0
var failures:=0
var begin:=0

func ck(ok:bool,label:String)->void:
	print("CAMP_NAV_LAN ", "host" if host else "client"," ",label," = ",ok)
	if not ok:failures+=1

func _ready()->void:
	get_tree().current_scene=null
	host="--client" not in OS.get_cmdline_user_args()
	net=get_node("/root/NetworkManager")
	net.client_ping_requested.connect(func(_peer,pos):if pos.x==-15000.0:ack=maxi(ack,roundi(pos.y)))
	begin=Time.get_ticks_msec()
	var result:int=net.host_game(PORT) if host else net.join_game("127.0.0.1",PORT)
	if result!=OK:push_error(error_string(result));get_tree().quit(2);return
	call_deferred("open_lobby")

func open_lobby()->void:
	lobby=LOBBY.instantiate() as LobbyWorld
	get_tree().root.add_child(lobby);get_tree().current_scene=lobby
	print("CAMP_NAV_LAN_START ","host" if host else "client")

func _process(_delta:float)->void:
	if Time.get_ticks_msec()-begin>90000:push_error("camp nav LAN timeout %d"%step);get_tree().quit(2);return
	if not is_instance_valid(lobby) or lobby.players.size()<2:return
	var nav=lobby._section_navigation
	if host and step==0:
		step=1;lobby._open_skin_modal();nav.refresh();nav.buttons.operations.pressed.emit()
	elif host and step==1 and lobby._operation_screen.visible:
		lobby._on_operation_picked(1)
		ck(lobby._selected_operation==1 and nav._panel.visible,"host can open map/select operation")
		step=2
	elif not host and step==0 and lobby._operation_screen.visible and lobby._selected_operation==1:
		step=1;call_deferred("client_routes")
	elif host and step==2 and ack>=1:
		ck(lobby._operation_screen.visible and lobby._selected_operation==1,"client switching doesn't change host menu or choice")
		ck(not net.operation_preparing,"local routes did not start shared preparation")
		print("CAMP_NAV_LAN_RESULT host failures=",failures)
		get_tree().quit(0 if failures==0 else 1)

func frames()->void:
	for i in 6:await get_tree().process_frame

func client_routes()->void:
	var nav=lobby._section_navigation
	nav.refresh()
	var seed:=int(lobby._operation_options[1].seed)
	nav.buttons.difficulty.pressed.emit();await frames();nav.refresh()
	ck(lobby._difficulty_screen.visible and not lobby._difficulty_screen.is_host,"difficulty remains view only")
	nav.buttons.skin.pressed.emit();await frames();nav.refresh()
	ck(lobby._skin_panel.visible and lobby._get_local_player().input_locked,"character menu local")
	ck(nav._selected_group=="squad" and nav.buttons.skin.visible and nav.buttons.camp_loadout.visible and not nav.buttons.operations.visible,"client only sees active group submenus")
	var forward:=InputEventKey.new();forward.pressed=true;forward.physical_keycode=KEY_E
	var back:=InputEventKey.new();back.pressed=true;back.physical_keycode=KEY_Q
	ck(nav.handle_section_key(forward),"E accepted only in active client menu")
	await frames();nav.refresh()
	ck(lobby._armory_screen.visible and lobby._get_local_player().input_locked,"armory local")
	ck(nav.handle_section_key(back),"Q accepted only in active client menu")
	await frames();nav.refresh()
	ck(lobby._skin_panel.visible and nav._selected_group=="squad","Q restores remembered operative screen")
	nav.buttons.camp_loadout.pressed.emit();await frames();nav.refresh()
	ck(lobby._loadout_screen.visible and lobby._loadout_screen.camp_mode and not lobby._loadout_screen.is_ready,"personal equipment not collective READY")
	nav.buttons.operations.pressed.emit();await frames();nav.refresh()
	ck(lobby._operation_screen.visible and not lobby._operation_screen.is_host and lobby._selected_operation==1 and int(lobby._operation_options[1].seed)==seed,"cached host map selection unchanged")
	lobby._close_modals();nav.refresh();await frames()
	ck(not nav._panel.visible and not lobby._get_local_player().input_locked,"client returns to ordinary controls")
	net.send_client_ping(Vector2(-15000.0,1.0))
	print("CAMP_NAV_LAN_RESULT client failures=",failures)
	step=2
	await get_tree().create_timer(1.0).timeout
	get_tree().quit(0 if failures==0 else 1)
