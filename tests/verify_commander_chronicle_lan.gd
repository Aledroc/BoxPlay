extends Node
## One actual guest chronology interaction; no global network/progression audit.
const INSPECT:=preload("res://tests/inspect_puzzle_driver.gd")
const PORT:=18357
const LEVEL:=2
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
var raw:Array=[]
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
	print("CHRONICLE_LAN ","HOST" if host else "CLIENT"," ",msg," ok=",ok)
	if not ok:failures+=1
func press_e()->void:
	var e:=InputEventKey.new();e.keycode=KEY_E;e.physical_keycode=KEY_E;e.pressed=true
	world._input(e)
func archive_signature()->Array:
	var site:Dictionary=world.plan.get("mission_sites",{}).get(task.index,{})
	if site.is_empty():return []
	var result:Array=[site.anchor,site.access_path,site.stage_points,site.archive_points,world.current_room.elevation_at(site.anchor)]
	var roles:Array=["apron","ground"]
	for part in site.parts:roles.append(str(part.role))
	for role in roles:
		var found:=false
		for node in world.current_room._props_root.get_children():
			if node is Sprite2D and int(node.get_meta("mission_site_index",-1))==task.index and str(node.get_meta("mission_site_role",""))==role:
				result.append([role,node.global_position,node.texture.resource_path,node.scale]);found=true;break
		if not found:return []
	return result
func publish(n:int)->void:
	world.mission_state["qa_chronicle"]=n
	world.mission_state["qa_archive_site_signature"]=hash(archive_signature())
	world._publish_mission_state(task);world._refresh_net_registry();world._broadcast_world_snapshot()
func _process(_delta:float)->void:
	var now:=Time.get_ticks_msec()
	if now-begin>130000:push_error("CHRONICLE_LAN timeout host="+str(host)+" step="+str(step)+" ack="+str(ack));get_tree().quit(1);return
	if finish_at>0:
		if now>=finish_at:get_tree().quit(0 if failures==0 else 1)
		return
	if host and not launched and nm.get_connected_peer_count()==1 and nm.players_info.size()==2:
		var seed_value:=-1
		for seed in range(1,81):
			if MissionGenerator.generate_summary(seed,LEVEL).stations.any(func(st):return st.objective.mode=="boss"):seed_value=seed;break
		if seed_value<0:get_tree().quit(1);return
		launched=true;nm.start_operation(seed_value,LEVEL,{})
	if not is_instance_valid(world):
		var candidate:=get_tree().current_scene as MissionWorld
		if not is_instance_valid(candidate) or candidate.phase!="station":return
		world=candidate;world.set_process(false);world.set_physics_process(false)
		for p in world.players:p.set_physics_process(false);p.input_locked=false
		for obj in world.objectives:
			if obj.mode=="boss":task=obj;break
		if not is_instance_valid(task):get_tree().quit(1);return
		if host and nm.client_ping_requested.is_connected(world._on_client_ping_requested):nm.client_ping_requested.disconnect(world._on_client_ping_requested)
		world._hud.set_insertion_hud_alpha(1.);world._hud.command_surface.set_reveal(1.)
		print("CHRONICLE_LAN ready host=",host)
	var p:=world._get_local_player()
	if host:
		var guest:=world._get_player_by_index(2)
		if step==-1 and ack>=-1:
			p.global_position=task.zone;world._tick_station(0.)
			p.global_position=task.checkpoint
			var opened:=world._open_field_terminal(p)
			check(opened and INSPECT.solve(world._field_terminal),"host completes original inspection")
			task.tick(float(task.route[0][3])+.1)
			p.global_position=task.cargo[0].box.global_position;task.tick(.1)
			p.global_position=task.dropoff;task.tick(.1)
			var points:Array=task.state.archive_points
			var sig:=archive_signature()
			check(sig.size()>=12 and points==sig[3],"host uses three authored record positions")
			for i in [2,0,1]:
				p.global_position=points[i];task.tick(float(task.route[2][3])/3.+.01)
			guest.global_position=task.zone
			var offer:=task.field_terminal_offer();raw=offer.get("target",[])
			check(offer.get("key","")=="commander_chronicle" and task.state.archive_step==3 and raw==task.state.archive_record_ids,"actual three records, all physically read")
			step=0;publish(0)
		elif step==0 and ack>=0:
			check(not task.state.commander_terminal_verified and task.field_terminal_offer().get("key","")=="commander_chronicle","incorrect guest record rejected")
			step=1;publish(1)
		elif step==1 and bool(task.state.get("commander_terminal_verified",false)):
			check(task.stage==2 and task.state.archive_step==3,"guest confirmation matches current archive; original handoff remains ready")
			step=2;publish(2)
		elif step==2 and ack>=2:
			print("CHRONICLE_LAN_RESULT host failures=",failures);finish_at=now+4000
		if now-last_send>=200:
			last_send=now
			if step<0:world._publish_mission_state(task)
			world._broadcast_world_snapshot()
		return
	if step<0 and now-last_send>=500:
		last_send=now;nm.send_client_ping(Vector2(-10000.,-1.))
	var seen:=int(world.mission_state.get("qa_chronicle",-1))
	if seen<=step:return
	if seen==0:
		var offer:=world._available_field_terminal_offer(task)
		if str(offer.get("key",""))!="commander_chronicle":return
		raw=offer.target
		var sig:=archive_signature()
		check(sig.size()>=12 and hash(sig)==int(world.mission_state.get("qa_archive_site_signature",0)),"guest sees identical archive buildings and actual record anchors")
		p.global_position=Vector2(offer.pos);p.input_locked=false;press_e()
		var panel:Control=world._field_terminal
		var ok:bool=is_instance_valid(panel) and panel.visible and panel.puzzle.kind=="chronicle" and panel.puzzle.source==raw and raw.size()==3
		check(ok,"guest opens actual recovered archive on E")
		if not ok:get_tree().quit(1);return
		var wrong:Array=MissionObjective.CHRONICLE.chronological(raw);wrong.reverse()
		world._rpc_request_confirm_field_terminal.rpc_id(1,task.index,"commander_chronicle",wrong)
		step=0;nm.send_client_ping(Vector2(-10000.,0.))
	elif seen==1:
		var panel:Control=world._field_terminal
		check(panel.visible and not bool(task.state.get("commander_terminal_verified",false)),"wrong order leaves guest archive open")
		for id in MissionObjective.CHRONICLE.chronological(raw):panel._choose_chronicle(raw.find(id))
		panel.command("confirm")
		check(not panel.visible and not p.input_locked,"guest publishes canonical order")
		step=1
	elif seen==2:
		if not bool(task.state.get("commander_terminal_verified",false)):return
		check(not world._field_terminal.visible and not p.input_locked and world._available_field_terminal_offer(task).is_empty(),"guest receives confirmation without duplicate terminal")
		step=2;nm.send_client_ping(Vector2(-10000.,2.))
		print("CHRONICLE_LAN_RESULT client failures=",failures);finish_at=now+400
