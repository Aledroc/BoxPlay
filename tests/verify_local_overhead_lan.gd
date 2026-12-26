extends Node
## Actual localhost ENet, lobby → operation → existing arrival → late
## operation join; only viewer-side labels and existing HP data observed.
const PORT:=18227
const LOBBY:=preload("res://world/lobby_world.tscn")
var nm:Node
var lobby:LobbyWorld
var mission:MissionWorld
var role:="host"
var t0:=0
var step:=0
var failures:=0
var acks:Dictionary={}
var flight_seen:=false
var late_placeholder_seen:=false
var late_diag_at:=0

func ck(ok:bool,label:String)->void:
	print("SELF_OVERHEAD_LAN ",role," ",label," = ",ok)
	if not ok:failures+=1

func _ready()->void:
	process_mode=Node.PROCESS_MODE_ALWAYS;get_tree().current_scene=null
	var args:=OS.get_cmdline_user_args()
	role="late" if "--late" in args else ("client" if "--client" in args else "host")
	nm=get_node("/root/NetworkManager")
	nm.register_player_profile("QA-"+role,"gijoe" if role=="host" else "boykisser")
	nm.join_rejected.connect(func(reason):print("SELF_OVERHEAD_LATE_REJECTION ",reason))
	nm.client_ping_requested.connect(func(_peer,pos):
		if pos.x==-15001.:acks[roundi(pos.y)]=true)
	t0=Time.get_ticks_msec()
	if role=="host":assert(nm.host_game(PORT)==OK)
	else:assert(nm.join_game("127.0.0.1",PORT)==OK)
	if role!="late":call_deferred("open_lobby")

func open_lobby()->void:
	lobby=LOBBY.instantiate() as LobbyWorld
	get_tree().root.add_child(lobby);get_tree().current_scene=lobby
	print("SELF_OVERHEAD_LAN_START ",role)

func test_view(actors:Array,label:String)->void:
	var local_slot:int=nm.get_local_player_index()
	var found_local:=false
	var okay:=true
	var remote_count:=0
	for p:PlayerEntity in actors:
		var self_view:=p.player_index==local_slot
		if self_view:found_local=true
		else:remote_count+=1
		var expected:=not self_view and not p.airlift_active
		okay=okay and p.is_local_view_avatar()==self_view and p.name_label.visible==expected and p.color_indicator.visible==expected and p.name_label.text==p.player_name
	ck(found_local and remote_count>0 and okay,label+" (local slot "+str(local_slot)+", remotes "+str(remote_count)+")")

func check_hp(label:String)->void:
	var local:=mission._get_local_player()
	var old_hp:float=local.health
	local._update_name_label()
	mission.hud.set_player_health(local.player_index,local.health,local.max_health)
	mission.hud._update_overhead_players()
	ck(is_equal_approx(local.health,old_hp) and is_equal_approx(float(mission.hud._player_healths[local.player_index]),old_hp),label+" HP preserved")

func _process(delta:float)->void:
	if Time.get_ticks_msec()-t0>145000:push_error("self overhead LAN timeout "+role+" step="+str(step));get_tree().quit(2);return
	if role!="late" and step==0 and is_instance_valid(lobby) and lobby.players.size()==2:
		if role=="host" and bool(acks.get(1,false)):
			test_view(lobby.players,"actual camp ownership")
			step=1;nm.start_operation(777,1,{})
		elif role=="client":
			test_view(lobby.players,"actual camp ownership")
			step=1;nm.send_client_ping(Vector2(-15001.,1.))
	if not is_instance_valid(mission):
		mission=get_tree().current_scene as MissionWorld
		if not is_instance_valid(mission):return
		mission.set_process(false)
		if role!="late":mission._end_intro();mission.phase="station"
		for node in mission.entities.get_children():
			if node is CreatureBase and not node is PlayerEntity:node.set_physics_process(false);node.set_process(false)
		if role=="late":print("SELF_OVERHEAD_LAN_START late")
	if mission.late_join_loading:
		if role=="late" and not late_placeholder_seen:
			var pending:=mission._get_local_player()
			if is_instance_valid(pending):
				late_placeholder_seen=true
				ck(not pending.name_label.visible and not pending.color_indicator.visible,"late bootstrap does not expose own name")
				if nm._late_join_client_nonce!=0:nm.rpc_late_join_ready.rpc_id(1,nm._late_join_client_nonce)
		return
	mission._tick_reinforcement_flight(delta)
	if role=="host":mission._publish_mission_state(mission.objectives[0])
	if role!="late" and step==1 and mission.players.size()==2:
		test_view(mission.players,"actual mission ownership initial")
		check_hp("initial")
		step=2
		if role=="client":nm.send_client_ping(Vector2(-15001.,2.))
	if role=="host":
		if step==4 and Time.get_ticks_msec()>late_diag_at:
			late_diag_at=Time.get_ticks_msec()+5000
			print("SELF_OVERHEAD_LATE_WAIT pending=",nm._late_join_pending.size()," players=",mission.players.size()," spot=",mission.late_join_spawn_position()," flight=",mission.reinforcement_in_flight()," reason=",mission.late_join_closed_reason()," acks=",acks)
		if step==2 and bool(acks.get(2,false)):
			var player:=mission._get_player_by_index(2)
			player.is_dead=true;player.health=0.
			ck(mission.revive_dead_players_at(mission.landing_pos)==1,"existing arrival begins for one remote avatar")
			step=3
		elif step==3 and bool(acks.get(3,false)) and not mission.reinforcement_in_flight():
			test_view(mission.players,"host after remote reinforcement arrival")
			check_hp("post arrival")
			var host_actor:=mission._get_local_player()
			host_actor.global_position=mission.landing_pos
			host_actor.grant_spawn_invulnerability(999.)
			step=4;print("SELF_OVERHEAD_LATE_READY")
		elif step==4 and mission.players.size()==3 and not mission.reinforcement_in_flight() and mission.players.all(func(p):return not p.is_dead and not p.airlift_active) and bool(acks.get(4,false)) and bool(acks.get(5,false)):
			test_view(mission.players,"host after actual third peer late join")
			check_hp("late join")
			step=5;await get_tree().create_timer(.7).timeout;finish()
	elif role=="client":
		if step==2 and mission.reinforcement_in_flight():
			flight_seen=true;step=3
		elif step==3 and flight_seen and not mission.reinforcement_in_flight() and not mission._get_local_player().is_dead:
			test_view(mission.players,"client after own reinforcement arrival")
			check_hp("post arrival")
			step=4;nm.send_client_ping(Vector2(-15001.,3.))
		elif step==4 and mission.players.size()==3 and not mission.reinforcement_in_flight() and mission.players.all(func(p):return not p.is_dead and not p.airlift_active):
			test_view(mission.players,"client after actual third peer late join")
			check_hp("late join")
			step=5;nm.send_client_ping(Vector2(-15001.,5.));await get_tree().create_timer(.6).timeout;finish()
	elif role=="late" and step==0 and mission.players.size()==3 and not mission.reinforcement_in_flight() and mission.players.all(func(p):return not p.is_dead and not p.airlift_active):
		if nm.get_local_player_index()!=3:return
		test_view(mission.players,"late player slot 3 sees both other nicknames, not own")
		check_hp("late join")
		step=5;nm.send_client_ping(Vector2(-15001.,4.));await get_tree().create_timer(.8).timeout;finish()

func finish()->void:
	print("SELF_OVERHEAD_LAN_RESULT ",role," failures=",failures)
	get_tree().quit(1 if failures else 0)
