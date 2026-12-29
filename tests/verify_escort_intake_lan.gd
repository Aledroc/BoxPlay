extends Node
## Actual guest submission against the host's physically loaded lot.
const PORT:=18359
var host:=true
var nm:Node
var world:MissionWorld
var task:MissionObjective
var begin:=0
var launched:=false
var step:=-1
var ack:=-2
var last_send:=0
var failures:=0
var finish_at:=0
func _ready()->void:
	process_mode=Node.PROCESS_MODE_ALWAYS
	host="--client" not in OS.get_cmdline_user_args()
	get_tree().current_scene=null;begin=Time.get_ticks_msec()
	nm=get_node("/root/NetworkManager")
	nm.client_ping_requested.connect(func(_peer,pos):
		if pos.x==-10000.:ack=maxi(ack,roundi(pos.y)))
	if host:assert(nm.host_game(PORT)==OK)
	else:assert(nm.join_game("127.0.0.1",PORT)==OK)
func check(ok:bool,msg:String)->void:
	print("INTAKE_LAN ","HOST" if host else "CLIENT"," ",msg," ok=",ok)
	if not ok:failures+=1
func publish(n:int)->void:
	world.mission_state["qa_intake"]=n
	world._publish_mission_state(task);world._refresh_net_registry();world._broadcast_world_snapshot()
func _process(_delta:float)->void:
	var now:=Time.get_ticks_msec()
	if now-begin>120000:push_error("INTAKE_LAN timeout host="+str(host)+" step="+str(step)+" ack="+str(ack));get_tree().quit(1);return
	if finish_at>0:
		if now>=finish_at:get_tree().quit(0 if failures==0 else 1)
		return
	if host and not launched and nm.get_connected_peer_count()==1 and nm.players_info.size()==2:
		var seed_value:=-1
		for seed in range(1,81):
			if MissionGenerator.generate_summary(seed,1).stations.any(func(st):return st.objective.mode=="escort"):seed_value=seed;break
		if seed_value<0:get_tree().quit(1);return
		launched=true;nm.start_operation(seed_value,1,{})
	if not is_instance_valid(world):
		var candidate:=get_tree().current_scene as MissionWorld
		if not is_instance_valid(candidate) or candidate.phase!="station":return
		world=candidate;world.set_process(false);world.set_physics_process(false)
		for p in world.players:p.set_physics_process(false);p.input_locked=false
		for obj in world.objectives:
			if obj.mode=="escort":task=obj;break
		if not is_instance_valid(task):get_tree().quit(1);return
		if host and nm.client_ping_requested.is_connected(world._on_client_ping_requested):nm.client_ping_requested.disconnect(world._on_client_ping_requested)
		print("INTAKE_LAN ready host=",host)
	var p:=world._get_local_player()
	if host:
		var guest:=world._get_player_by_index(2)
		if step==-1 and ack>=-1:
			p.global_position=task.zone;world._tick_station(0.)
			guest.global_position=task.state.escort_check_pos
			var offer:=task.field_terminal_offer()
			check(offer.get("road",PackedVector2Array())==task.state.waypoints and offer.target==[hash(task.state.waypoints),0,1],"actual route offered before departure")
			step=0;publish(0)
		elif step==0 and ack>=0:
			check(not task.state.escort_terminal_started,"wrong route order rejected by host")
			step=1;publish(1)
		elif step==1 and bool(task.state.get("escort_terminal_started",false)):
			check(task.state.escort_check_time==0.0,"guest signed real route before original timer")
			p.global_position=task.cargo[0].box.global_position;task.tick(.1)
			p.global_position=task.dropoff;task.tick(.1)
			for enemy in world.enemies():enemy.get_parent().remove_child(enemy);enemy.queue_free()
			task.tick(float(task.route[1][3])+.1)
			check(task.stage==2 and int(task.state.escort_loaded_lots)==1,"one actual loaded package")
			if task.stage!=2:get_tree().quit(1);return
			var jeep:Node2D=task.state.jeep
			p.global_position=jeep.global_position;guest.global_position=jeep.global_position
			task._begin_escort_unload();task.tick(8.1)
			check(task.field_terminal_offer().get("target",[])==[1] and not task.done,"unloaded real lot offered")
			step=2;publish(2)
		elif step==2 and ack>=2:
			check(not task.state.escort_terminal_received and task.field_terminal_offer().get("key","")=="escort_intake","incorrect count rejected by host")
			step=3;publish(3)
		elif step==3 and bool(task.state.get("escort_terminal_received",false)):
			task.tick(.1)
			check(task.done and task.field_terminal_offer().is_empty(),"guest signs once; existing objective completes")
			step=4;publish(4)
		elif step==4 and ack>=4:
			print("INTAKE_LAN_RESULT host failures=",failures);finish_at=now+2000
		if now-last_send>=200:
			last_send=now
			if step<0:world._publish_mission_state(task)
			world._broadcast_world_snapshot()
		return
	if step<0 and now-last_send>=500:
		last_send=now;nm.send_client_ping(Vector2(-10000.,-1.))
	var seen:=int(world.mission_state.get("qa_intake",-1))
	if seen<=step:return
	if seen==0:
		var offer:=world._available_field_terminal_offer(task)
		if str(offer.get("key",""))!="escort_route_chart":return
		p.global_position=Vector2(offer.pos);p.input_locked=false
		var e:=InputEventKey.new();e.keycode=KEY_E;e.physical_keycode=KEY_E;e.pressed=true;world._input(e)
		var panel:Control=world._field_terminal
		var ok:bool=is_instance_valid(panel) and panel.visible and panel.puzzle.kind=="escort_route_chart" and panel.puzzle.road==offer.road and panel.puzzle.target==offer.target
		check(ok,"guest opens exact host waypoints on E")
		if not ok:get_tree().quit(1);return
		world._rpc_request_confirm_field_terminal.rpc_id(1,task.index,"escort_route_chart",[offer.target[0],1,0])
		step=0;nm.send_client_ping(Vector2(-10000.,0.))
	elif seen==1:
		var panel:Control=world._field_terminal
		check(panel.visible and not bool(task.state.get("escort_terminal_started",false)),"wrong ordered endpoints rejected")
		panel.command("left");panel.command("right");panel.command("confirm")
		check(not panel.visible and not p.input_locked,"guest signs correct route")
		step=1
	elif seen==2:
		var offer:=world._available_field_terminal_offer(task)
		if str(offer.get("key",""))!="escort_intake":return
		p.global_position=Vector2(offer.pos);p.input_locked=false
		var e:=InputEventKey.new();e.keycode=KEY_E;e.physical_keycode=KEY_E;e.pressed=true;world._input(e)
		var panel:Control=world._field_terminal
		var ok:bool=is_instance_valid(panel) and panel.visible and panel.puzzle.kind=="escort_intake" and panel.puzzle.target==[1]
		check(ok,"guest opens real cargo receipt on E")
		if not ok:get_tree().quit(1);return
		world._rpc_request_confirm_field_terminal.rpc_id(1,task.index,"escort_intake",[2])
		step=2;nm.send_client_ping(Vector2(-10000.,2.))
	elif seen==3:
		var panel:Control=world._field_terminal
		check(panel.visible and not bool(task.state.get("escort_terminal_received",false)),"wrong count leaves receipt open")
		panel.command("right");panel.command("confirm")
		check(not panel.visible and not p.input_locked,"guest submits exact count")
		step=3
	elif seen==4:
		if not bool(task.state.get("escort_terminal_received",false)):return
		check(not world._field_terminal.visible and not p.input_locked and world._available_field_terminal_offer(task).is_empty(),"guest receives confirmation without duplicate receipt")
		step=4;nm.send_client_ping(Vector2(-10000.,4.))
		print("INTAKE_LAN_RESULT client failures=",failures);finish_at=now+400
