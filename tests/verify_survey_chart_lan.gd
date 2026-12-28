extends Node
## Real ENet, actual guest terminal, invalid and correct chart submissions.
const PORT:=18308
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
var actual:Array=[]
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
	print("SURVEY_CHART_LAN ","HOST" if host else "CLIENT"," ",msg," ok=",ok)
	if not ok:failures+=1
func press_e()->void:
	var e:=InputEventKey.new();e.keycode=KEY_E;e.physical_keycode=KEY_E;e.pressed=true
	world._input(e)
func village_signature()->Array:
	var site:Dictionary=world.plan.get("mission_sites",{}).get(task.index,{})
	if site.is_empty():return []
	var result:Array=[site.anchor,site.access_path,site.sector_paths,site.survey_points,world.current_room.elevation_at(site.anchor)]
	var roles:Array=["apron","ground"]
	for part in site.parts:
		roles.append(str(part.role));roles.append("village_ground_"+str(part.role))
	for role in roles:
		var found:=false
		for node in world.current_room._props_root.get_children():
			if node is Sprite2D and int(node.get_meta("mission_site_index",-1))==task.index and str(node.get_meta("mission_site_role",""))==role:
				result.append([role,node.global_position,node.texture.resource_path]);found=true;break
		if not found:return []
	return result
func publish(n:int)->void:
	world.mission_state["qa_survey_chart"]=n
	world.mission_state["qa_village_sig"]=hash(village_signature())
	world._publish_mission_state(task);world._refresh_net_registry();world._broadcast_world_snapshot()
func _process(_delta:float)->void:
	var now:=Time.get_ticks_msec()
	if now-begin>130000:push_error("SURVEY_CHART_LAN timeout host="+str(host)+" step="+str(step)+" ack="+str(ack));get_tree().quit(1);return
	if finish_at>0:
		if now>=finish_at:get_tree().quit(0 if failures==0 else 1)
		return
	if host and not launched and nm.get_connected_peer_count()==1 and nm.players_info.size()==2:
		var seed_value:=-1
		for seed in range(1,81):
			if MissionGenerator.generate_summary(seed,LEVEL).stations.any(func(st):return st.objective.mode=="clear"):seed_value=seed;break
		if seed_value<0:get_tree().quit(1);return
		launched=true;nm.start_operation(seed_value,LEVEL,{})
	if not is_instance_valid(world):
		var candidate:=get_tree().current_scene as MissionWorld
		if not is_instance_valid(candidate) or candidate.phase!="station":return
		world=candidate;world.set_process(false);world.set_physics_process(false)
		for p in world.players:p.set_physics_process(false);p.input_locked=false
		for obj in world.objectives:
			if obj.mode=="clear":task=obj;break
		if not is_instance_valid(task):get_tree().quit(1);return
		if host and nm.client_ping_requested.is_connected(world._on_client_ping_requested):nm.client_ping_requested.disconnect(world._on_client_ping_requested)
		world._hud.set_insertion_hud_alpha(1.);world._hud.command_surface.set_reveal(1.)
		print("SURVEY_CHART_LAN ready host=",host)
	if host:
		var guest:=world._get_player_by_index(2)
		if step==-1 and ack>=-1:
			var p:=world._get_local_player()
			p.global_position=task.zone;world._tick_station(0.)
			guest.global_position=task.zone
			var sig:=village_signature()
			check(sig.size()>=12 and sig[3]==task.state.survey_points,"host survey chart uses the actual village landmarks")
			for point in task.state.survey_points:
				var relative:Vector2=(Vector2(point)-task.zone+Vector2.ONE*450.)/100.
				actual.append(clampi(floori(relative.x),0,8)+9*clampi(floori(relative.y),0,8))
			check(task.field_terminal_offer().get("target",[])==actual and not task.state.survey_terminal_started,"actual survey points encode correct cells")
			step=0;publish(0)
		elif step==0 and ack>=0:
			check(not task.state.survey_terminal_started and task.field_terminal_offer().key=="survey_chart","wrong guest chart rejected")
			step=1;publish(1)
		elif step==1 and bool(task.state.get("survey_terminal_started",false)):
			check(task.field_terminal_offer().is_empty() and not task.done and task.stage==0 and int(task.state.survey_count)==0,"correct chart opens original field survey")
			step=2;publish(2)
		elif step==2 and ack>=2:
			print("SURVEY_CHART_LAN_RESULT host failures=",failures);finish_at=now+4000
		if now-last_send>=200:
			last_send=now
			if step<0:world._publish_mission_state(task)
			world._broadcast_world_snapshot()
		return
	if step<0 and now-last_send>=500:
		last_send=now;nm.send_client_ping(Vector2(-10000.,-1.))
	var seen:=int(world.mission_state.get("qa_survey_chart",-1))
	if seen<=step:return
	var p:=world._get_local_player()
	if seen==0:
		var offer:=world._available_field_terminal_offer(task)
		if str(offer.get("key",""))!="survey_chart":return
		actual=offer.target
		var sig:=village_signature()
		check(sig.size()>=12 and hash(sig)==int(world.mission_state.get("qa_village_sig",0)),"guest sees identical village, tracks and actual survey locations")
		p.global_position=Vector2(offer.pos);p.input_locked=false;press_e()
		var panel:Control=world._field_terminal
		var ok:bool=is_instance_valid(panel) and panel.visible and panel.puzzle.kind=="survey_chart" and panel.puzzle.target==actual and actual.size()==3 and panel._survey_chart.configured
		check(ok,"guest opens real chart on E")
		if not ok:get_tree().quit(1);return
		var wrong:=actual.duplicate();wrong[0]=(int(wrong[0])+1)%81
		world._rpc_request_confirm_field_terminal.rpc_id(1,task.index,"survey_chart",wrong)
		step=0;nm.send_client_ping(Vector2(-10000.,0.))
	elif seen==1:
		var panel:Control=world._field_terminal
		check(panel.visible and not bool(task.state.get("survey_terminal_started",false)),"guest still charting after invalid report")
		for value in actual:panel._survey_select(int(value));panel.command("confirm")
		check(panel.visible and not bool(task.state.get("survey_terminal_started",false)),"three marks still need final confirmation")
		panel.command("confirm");step=1
	elif seen==2:
		if not bool(task.state.get("survey_terminal_started",false)):return
		check(not world._field_terminal.visible and not p.input_locked and world._available_field_terminal_offer(task).is_empty(),"guest sees field stage and unlocked controls")
		step=2;nm.send_client_ping(Vector2(-10000.,2.))
		print("SURVEY_CHART_LAN_RESULT client failures=",failures);finish_at=now+400
