extends Node
## Actual three-peer ENet lobby -> operation; synthetic authoritative life
## state only. The test never fires or performs gameplay equipment actions.
const PORT:=18339
const LOBBY:=preload("res://world/lobby_world.tscn")
var nm:Node
var lobby:LobbyWorld
var world:MissionWorld
var role:="host"
var t0:=0
var step:=0
var checks:=0
var failures:=0
var acks:Dictionary={}
var snap_clock:=0.
var began:=false
var setup_done:=false

func ck(ok:bool,label:String)->void:
	checks+=1
	if not ok:failures+=1
	print("SPECTATOR_CAMERA ",role," ",label," = ",ok)

func _ready()->void:
	process_mode=Node.PROCESS_MODE_ALWAYS;get_tree().current_scene=null
	var args:=OS.get_cmdline_user_args()
	role="third" if "--third" in args else ("client" if "--client" in args else "host")
	nm=get_node("/root/NetworkManager")
	nm.register_player_profile("QA-"+role,"gijoe")
	nm.client_ping_requested.connect(func(_peer,pos):
		if pos.x==-15022.:acks[roundi(pos.y)]=true)
	t0=Time.get_ticks_msec()
	if role=="host":assert(nm.host_game(PORT)==OK)
	else:assert(nm.join_game("127.0.0.1",PORT)==OK)
	call_deferred("open_lobby")

func open_lobby()->void:
	lobby=LOBBY.instantiate() as LobbyWorld
	get_tree().root.add_child(lobby);get_tree().current_scene=lobby
	print("SPECTATOR_CAMERA_START ",role)

func prepare_view()->void:
	world.set_process(false);world.set_physics_process(false)
	world._end_intro();world.phase="station";world._set_intro_hud_alpha(1.)
	world.camera_look_duration=0.;world.camera_look_time=0.
	for node in world.entities.get_children():
		if node is CreatureBase:node.set_physics_process(false);node.set_process(false)
	for p in world.players:
		p.velocity=Vector2.ZERO;p.move_velocity=Vector2.ZERO
		p.global_position=Vector2(1400.+float(p.player_index)*700.,1700.+float(p.player_index)*350.)
	var slot:int=nm.get_local_player_index()
	ck(slot==1 if role=="host" else (slot==2 if role=="client" else slot==3),"actual viewer roster slot")
	setup_done=true
	if role!="host":nm.send_client_ping(Vector2(-15022.,float(10+slot)))

func fixture_life(slot:int,dead:bool)->void:
	var p:=world._get_player_by_index(slot)
	if is_instance_valid(p):
		p.is_dead=dead;p.health=0. if dead else p.max_health

func view_at(slot:int,label:String)->void:
	world._update_spectator_state();world._update_camera(.1,false)
	var watched:=world.spectator_target
	var expected:=world._get_player_by_index(slot)
	var okay:=is_instance_valid(expected) and is_instance_valid(watched) and watched==expected and not watched.is_dead and world.is_spectating()
	if okay:
		okay=world.camera.global_position.distance_to(world._clamp_camera_to_room(expected.global_position))<1. and world.hud.is_spectating_visible() and world.hud.spectator_label.text.contains(expected.player_name)
	ck(okay,label)

func seed_view(slot:int)->void:
	world.spectator_target=world._get_player_by_index(slot);world._update_spectator_state()

func send_key(logical:Key,physical:Key,echo:bool=false)->void:
	var ev:=InputEventKey.new();ev.keycode=logical;ev.physical_keycode=physical;ev.pressed=true;ev.echo=echo
	world.get_viewport().push_input(ev,true)
	await get_tree().process_frame

func send_click()->void:
	var ev:=InputEventMouseButton.new();ev.button_index=MOUSE_BUTTON_LEFT;ev.pressed=true;ev.position=world.get_viewport_rect().get_center()
	world.get_viewport().push_input(ev,true)
	await get_tree().process_frame

func return_view(label:String)->void:
	world._update_spectator_state();world._update_camera(.1,false)
	var local:=world._get_local_player()
	ck(is_instance_valid(local) and not local.is_dead and not world.is_spectating() and world.spectator_target==null and not world.hud.is_spectating_visible() and world.camera.global_position.distance_to(world._clamp_camera_to_room(local.global_position))<1.,label)

func switch_checks()->void:
	var alive:=world.get_alive_players()
	ck(alive.size()==2 and world._get_local_player().is_dead,"two living teammates while local observer dead")
	if alive.size()!=2:return
	var first:=alive[0].player_index;var second:=alive[1].player_index
	world.spectator_target=null;view_at(first,"initial auto-follow alive teammate")
	seed_view(first);await send_key(KEY_E,KEY_NONE);view_at(second,"logical E switches camera and HUD once")
	seed_view(second);await send_key(KEY_NONE,KEY_Q);view_at(first,"physical Q switches back")
	seed_view(first);await send_key(KEY_NONE,KEY_RIGHT);view_at(second,"physical right arrow advances camera")
	seed_view(second);await send_key(KEY_LEFT,KEY_NONE);view_at(first,"logical left arrow returns camera")
	seed_view(first);await send_click();view_at(second,"LMB switches spectator view only")
	seed_view(second);await send_key(KEY_E,KEY_E);view_at(first,"cycle wraps from final living teammate")
	seed_view(second);await send_key(KEY_Q,KEY_Q,true);view_at(second,"keyboard echo does not switch")
	world.hud.is_paused=true;await send_key(KEY_Q,KEY_Q);world.hud.is_paused=false;view_at(second,"paused HUD does not switch camera")
	var local:=world._get_local_player();local.airlift_active=true
	await send_key(KEY_Q,KEY_Q);local.airlift_active=false
	view_at(second,"existing airlift presentation lock still blocks camera switch")

func _process(delta:float)->void:
	if Time.get_ticks_msec()-t0>125000:
		push_error("Spectator fixture timeout role=%s step=%d"%[role,step]);get_tree().quit(2);return
	if not began and is_instance_valid(lobby) and lobby.players.size()==3:
		began=true
		if role=="host":nm.start_operation(777,1,{})
	if not is_instance_valid(world):
		world=get_tree().current_scene as MissionWorld
		if not is_instance_valid(world):return
	if not world.is_inside_tree():return
	if not setup_done:
		if not world.is_node_ready() or world.players.size()!=3:return
		prepare_view()
	if role=="host":
		snap_clock+=delta
		if step>=1 and snap_clock>=.12:
			snap_clock=0.;world._publish_mission_state(world.objectives[0]);world._broadcast_world_snapshot()
		if step==0 and bool(acks.get(12,false)) and bool(acks.get(13,false)):
			fixture_life(2,true);step=1;world._broadcast_world_snapshot()
		elif step==1 and bool(acks.get(20,false)):
			fixture_life(2,false);fixture_life(1,true);step=2;world._broadcast_world_snapshot()
			await switch_checks()
			# In the fixed build, the previous tests exercised choosing both
			# slots. Leave the departing teammate selected for the next check.
			seed_view(3);view_at(3,"watching third peer before graceful disconnect")
			step=3
		elif step==3 and nm.get_connected_peer_count()==1 and world.players.size()==2 and not is_instance_valid(world._get_player_by_index(3)):
			world._update_spectator_state();view_at(2,"actual departure abandons freed spectator and follows remaining life")
			fixture_life(1,false);return_view("host return to living local camera and hidden observer banner")
			step=4;world._broadcast_world_snapshot()
		elif step==4 and bool(acks.get(21,false)) and bool(acks.get(22,false)):
			step=5;finish()
	elif role=="client":
		var local:=world._get_local_player()
		if step==0 and is_instance_valid(local) and local.is_dead:
			step=1;await switch_checks();step=2;nm.send_client_ping(Vector2(-15022.,20.))
		elif step==2 and is_instance_valid(local) and not local.is_dead and world._get_player_by_index(1).is_dead:
			return_view("actual authoritative revival restores client's own camera")
			step=3;nm.send_client_ping(Vector2(-15022.,21.))
		elif step==3 and world.players.size()==2 and not world._get_player_by_index(1).is_dead:
			return_view("actual third departure leaves living client view unchanged")
			step=4;nm.send_client_ping(Vector2(-15022.,22.));await get_tree().create_timer(.7).timeout;finish()
	elif role=="third" and step==0 and world._get_player_by_index(1).is_dead and not world._get_player_by_index(2).is_dead:
		step=1;ck(world.players.size()==3,"third actual connected view before departure")
		await get_tree().create_timer(6.).timeout
		nm.disconnect_network();print("SPECTATOR_CAMERA_THIRD_LEFT")
		await get_tree().create_timer(.4).timeout;finish()

func finish()->void:
	print("SPECTATOR_CAMERA_RESULT ",role," ",checks-failures,"/",checks)
	get_tree().quit(0 if failures==0 else 1)
