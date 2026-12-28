extends Node
## Actual two-process peaceful game logistics and journal interaction.
const PORT:=18331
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
	print("CAPTURE_PREP_LAN ","HOST" if host else "CLIENT"," ",msg," ok=",ok)
	if not ok:failures+=1
func press_e()->void:
	var e:=InputEventKey.new();e.keycode=KEY_E;e.physical_keycode=KEY_E;e.pressed=true
	world._input(e)
func site_signature()->Array:
	var site:Dictionary=world.plan.get("mission_sites",{}).get(task.index,{})
	if site.is_empty():return []
	var result:Array=[Vector2(site.anchor),site.access_path,site.stage_points,world.current_room.elevation_at(site.anchor)]
	var roles:Array=["apron","ground"]
	for part in site.parts:roles.append(str(part.role))
	for role in roles:
		var found:=false
		for node in world.current_room._props_root.get_children():
			if node is Sprite2D and int(node.get_meta("mission_site_index",-1))==task.index and str(node.get_meta("mission_site_role",""))==role:
				result.append([role,node.global_position,node.texture.resource_path,node.scale]);found=true;break
		if not found:return []
	return result
func world_compound_signature()->Array:
	var result:Array=[]
	var indices:Array=world.plan.get("mission_sites",{}).keys();indices.sort()
	for idx in indices:
		var site:Dictionary=world.plan.mission_sites[idx]
		var item:Array=[idx,site.anchor,site.access_path,site.get("compound_bounds",Rect2()),site.get("border_count",0),world.current_room.elevation_at(site.anchor)]
		var roles:Array=["apron","ground"]
		for part in site.parts:roles.append(str(part.role))
		for role in roles:
			var found:=false
			for node in world.current_room._props_root.get_children():
				if node is Sprite2D and int(node.get_meta("mission_site_index",-1))==int(idx) and str(node.get_meta("mission_site_role",""))==role:
					item.append([role,node.global_position,node.texture.resource_path]);found=true;break
			if not found:return []
		result.append(item)
	var splat:Image=world.plan.get("noise_data",{}).get("splat")
	result.append(hash(splat.get_data()) if splat!=null else 0)
	return result
func publish(n:int)->void:
	world.mission_state["qa_capture_prep"]=n
	world.mission_state["qa_capture_site_signature"]=hash(site_signature())
	world.mission_state["qa_compound_world_signature"]=hash(world_compound_signature())
	world._publish_mission_state(task);world._refresh_net_registry();world._broadcast_world_snapshot()
func visual_at(point:Vector2,suffix:String)->bool:
	for node in world._get_network_props():
		if is_instance_valid(node) and node is Sprite2D and node.texture and node.texture.resource_path.ends_with(suffix) and node.global_position.distance_to(point)<1.:return true
	return false
func _process(_delta:float)->void:
	var now:=Time.get_ticks_msec()
	if now-begin>130000:push_error("CAPTURE_PREP_LAN timeout host="+str(host)+" step="+str(step)+" ack="+str(ack));get_tree().quit(1);return
	if finish_at>0:
		if now>=finish_at:get_tree().quit(0 if failures==0 else 1)
		return
	if host and not launched and nm.get_connected_peer_count()==1 and nm.players_info.size()==2:
		var seed_value:=-1
		for seed in range(1,81):
			if MissionGenerator.generate_summary(seed,LEVEL).stations.any(func(st):return st.objective.mode=="flag"):seed_value=seed;break
		if seed_value<0:get_tree().quit(1);return
		launched=true;nm.start_operation(seed_value,LEVEL,{})
	if not is_instance_valid(world):
		var candidate:=get_tree().current_scene as MissionWorld
		if not is_instance_valid(candidate) or candidate.phase!="station":return
		world=candidate;world.set_process(false);world.set_physics_process(false)
		for p in world.players:p.set_physics_process(false);p.input_locked=false
		for obj in world.objectives:
			if obj.mode=="flag":task=obj;break
		if not is_instance_valid(task):get_tree().quit(1);return
		if host and nm.client_ping_requested.is_connected(world._on_client_ping_requested):nm.client_ping_requested.disconnect(world._on_client_ping_requested)
		world._hud.set_insertion_hud_alpha(1.);world._hud.command_surface.set_reveal(1.)
		print("CAPTURE_PREP_LAN ready host=",host)
	var p:=world._get_local_player()
	if host:
		var guest:=world._get_player_by_index(2)
		if step==-1 and ack>=-1:
			p.global_position=task.zone;world._tick_station(0.)
			var site:Vector2=task.state.capture_site
			var sig:=site_signature()
			check(sig.size()>=10 and Vector2(sig[2][0]).distance_to(site)<.1 and Vector2(sig[2][1]).distance_to(task.cargo[0].box.global_position)<.1,"host authored capture site matches actual journal and banner")
			guest.global_position=site+Vector2(150,150)
			p.global_position=task.cargo[0].box.global_position;task.tick(.1)
			var guide:=world.capture_guidance(task,p)
			check(p.carrying_cargo and not task.state.capture_terminal_started and task.state.capture_site_time==0. and guide.title=="МАЧТА","host carries cloth before journal; local navigation follows delivery")
			step=0;publish(0)
		elif step==0 and ack>=0:
			check(not task.state.capture_terminal_started and p.carrying_cargo,"far guest journal request rejected")
			guest.global_position=Vector2(task.state.capture_site)
			step=1;publish(1)
		elif step==1 and bool(task.state.get("capture_terminal_started",false)):
			check(p.carrying_cargo and not task.state.capture_delivered and task.state.capture_site_marker.texture.resource_path.ends_with("route_marker_recording.svg"),"guest E opens real journal during host transport")
			for enemy in world.enemies():enemy.queue_free()
			guest.global_position=Vector2(task.state.capture_site)+Vector2(130,130)
			task.tick(4.)
			check(is_equal_approx(task.state.capture_site_time,4.) and p.carrying_cargo,"preparation runs without holding guest")
			step=2;publish(2)
		elif step==2 and ack>=2:
			p.global_position=task.zone;task.tick(.1)
			for enemy in world.enemies():enemy.queue_free()
			task.tick(float(task.route[0][3])+.1)
			guest.global_position=task.zone
			check(task.stage==2 and task.state.capture_delivered and task.state.capture_site_ready and task.field_terminal_offer().get("key","")=="capture_register","delivery and preparation independently enable original registry")
			step=3;publish(3)
		elif step==3 and bool(task.state.get("capture_terminal_verified",false)):
			check(task.stage==2 and not task.done,"original final registration still accepted")
			step=4;publish(4)
		elif step==4 and ack>=4:
			print("CAPTURE_PREP_LAN_RESULT host failures=",failures);finish_at=now+4000
		if now-last_send>=200:
			last_send=now
			if step<0:world._publish_mission_state(task)
			world._broadcast_world_snapshot()
		return
	if step<0 and now-last_send>=500:
		last_send=now;nm.send_client_ping(Vector2(-10000.,-1.))
	var seen:=int(world.mission_state.get("qa_capture_prep",-1))
	if seen<=step:return
	if seen==0:
		var offer:=world._capture_prepare_option(task)
		if offer.is_empty():return
		var sig:=site_signature()
		check(sig.size()>=10 and hash(sig)==int(world.mission_state.get("qa_capture_site_signature",0)) and Vector2(sig[2][0]).distance_to(Vector2(offer.pos))<.2,"guest sees identical native capture site and actual journal")
		var compounds:=world_compound_signature()
		check(compounds.size()>=3 and hash(compounds)==int(world.mission_state.get("qa_compound_world_signature",0)),"guest sees both identical built compounds and terrain material")
		var guide:=world.capture_guidance(task,p)
		check(guide.title=="ЖУРНАЛ" and Vector2(guide.target).distance_to(Vector2(offer.pos))<.2,"guest sees actual journal route while host carries")
		nm.send_client_context_action("capture_prepare",task.index)
		step=0;nm.send_client_ping(Vector2(-10000.,0.))
	elif seen==1:
		var offer:=world._capture_prepare_option(task)
		if offer.is_empty():return
		p.global_position=Vector2(offer.pos);p.input_locked=false
		world._update_dispatch_prompt(p)
		check(world._dispatch_prompt.visible and world._dispatch_prompt.text.contains("[E] ОТКРЫТЬ ЖУРНАЛ"),"actual E prompt")
		press_e();step=1
	elif seen==2:
		if not bool(task.state.get("capture_terminal_started",false)):return
		var site:=Vector2.ZERO
		for pin in world._capture_role_pins():
			if int(pin.role)==0:site=Vector2(pin.pos)
		if site==Vector2.ZERO or not visual_at(site,"route_marker_recording.svg"):return
		check(world._capture_prepare_option(task).is_empty() and not p.input_locked,"guest sees opened journal, no stale E and free movement")
		step=2;nm.send_client_ping(Vector2(-10000.,2.))
	elif seen==3:
		var offer:=world._available_field_terminal_offer(task)
		if offer.get("key","")!="capture_register":return
		p.global_position=Vector2(offer.pos);p.input_locked=false;press_e()
		var panel:Control=world._field_terminal
		var ok:bool=is_instance_valid(panel) and panel.visible and panel.puzzle.kind=="echo"
		check(ok,"original final registration opens after both roles")
		if not ok:get_tree().quit(1);return
		panel.command("confirm")
		for value in panel.puzzle.target:panel._echo_press(int(value))
		step=3
	elif seen==4:
		if not bool(task.state.get("capture_terminal_verified",false)):return
		check(not world._field_terminal.visible and not p.input_locked,"registry accepted and guest unlocked")
		step=4;nm.send_client_ping(Vector2(-10000.,4.))
		print("CAPTURE_PREP_LAN_RESULT client failures=",failures);finish_at=now+400
