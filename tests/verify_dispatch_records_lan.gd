extends Node
## Real two-process ENet, game-only logistics. Two players act independently.
const PORT:=18380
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
var last_debug:=0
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
	print("DISPATCH_RECORDS_LAN ","HOST" if host else "CLIENT"," ",msg," ok=",ok)
	if not ok:failures+=1
func press_e()->void:
	var e:=InputEventKey.new();e.keycode=KEY_E;e.physical_keycode=KEY_E;e.pressed=true
	world._input(e)
func site_signature()->Array:
	var site:Dictionary=world.plan.get("mission_sites",{}).get(task.index,{})
	if site.is_empty():return []
	var result:Array=[Vector2(site.anchor),site.access_path,world.current_room.elevation_at(site.anchor)]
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
	world.mission_state["qa_dispatch_records"]=n
	world.mission_state["qa_site_signature"]=hash(site_signature())
	world._publish_mission_state(task);world._refresh_net_registry();world._broadcast_world_snapshot()
func option(slot:int)->Dictionary:
	for item in world._dispatch_action_options(task):
		if int(item.slot)==slot:return item
	return {}
func _process(_delta:float)->void:
	var now:=Time.get_ticks_msec()
	if now-begin>130000:push_error("DISPATCH_RECORDS_LAN timeout host="+str(host)+" step="+str(step)+" ack="+str(ack));get_tree().quit(1);return
	if finish_at>0:
		if now>=finish_at:get_tree().quit(0 if failures==0 else 1)
		return
	if host and not launched and nm.get_connected_peer_count()==1 and nm.players_info.size()==2:
		var seed_value:=-1
		for seed in range(1,81):
			if MissionGenerator.generate_summary(seed,LEVEL).stations.any(func(st):return st.objective.mode=="deliver"):seed_value=seed;break
		if seed_value<0:get_tree().quit(1);return
		launched=true;nm.start_operation(seed_value,LEVEL,{})
	if not is_instance_valid(world):
		var candidate:=get_tree().current_scene as MissionWorld
		if not is_instance_valid(candidate) or candidate.phase!="station":return
		world=candidate;world.set_process(false);world.set_physics_process(false)
		for p in world.players:p.set_physics_process(false);p.input_locked=false
		for obj in world.objectives:
			if obj.mode=="deliver":task=obj;break
		if not is_instance_valid(task):get_tree().quit(1);return
		if host and nm.client_ping_requested.is_connected(world._on_client_ping_requested):nm.client_ping_requested.disconnect(world._on_client_ping_requested)
		world._hud.set_insertion_hud_alpha(1.);world._hud.command_surface.set_reveal(1.)
		print("DISPATCH_RECORDS_LAN ready host=",host)
	var p:=world._get_local_player()
	if host:
		var guest:=world._get_player_by_index(2)
		if step==-1 and ack>=-1:
			p.global_position=task.state.dispatch_base
			world._tick_station(0.)
			guest.global_position=Vector2(task.state.dispatch_points[0])+Vector2(200,200)
			check(world._dispatch_action_options(task).size()==4 and task.field_terminal_offer().is_empty(),"desk and three receipts available")
			check(site_signature().size()>12 and Vector2(site_signature()[0]).distance_to(task.state.dispatch_base)<.1,"host authored site surrounds actual desk")
			step=0;publish(0)
		elif step==0 and ack>=0:
			check(task.state.dispatch_count==0,"distant guest request rejected")
			p.global_position=task.state.dispatch_points[1]
			press_e()
			check(task.state.dispatch_found==[false,true,false] and not task.state.dispatch_terminal_started,"host takes water before journal")
			guest.global_position=task.state.dispatch_points[0]
			step=1;publish(1)
		elif step==1 and int(task.state.dispatch_count)==2:
			check(task.state.dispatch_found==[true,true,false] and not task.state.dispatch_terminal_started,"guest takes medical receipt independently")
			p.global_position=task.state.dispatch_base;press_e()
			check(task.state.dispatch_terminal_started and task.field_terminal_offer().is_empty(),"host opens journal without waiting for guest")
			guest.global_position=task.state.dispatch_points[2]
			step=2;publish(2)
		elif step==2 and int(task.state.dispatch_count)==3:
			check(task.field_terminal_offer().get("key","")=="dispatch_receipts" and task.state.dispatch_desk.texture==MissionObjective.DISPATCH_DESK_ART[3],"real three receipts unlock existing registry")
			guest.global_position=task.state.dispatch_base
			step=3;publish(3)
		elif step==3 and ack>=3:
			check(not task.state.dispatch_terminal_verified,"partial receipt evidence rejected")
			step=4;publish(4)
		elif step==4 and bool(task.state.get("dispatch_terminal_verified",false)):
			guest.global_position+=Vector2(120,120);p.global_position+=Vector2(-120,-120)
			task.tick(6.1)
			check(task.stage==1 and task.state.dispatch_verified and not task.done,"autonomous processing and next original stage")
			step=5;publish(5)
		elif step==5 and ack>=5:
			print("DISPATCH_RECORDS_LAN_RESULT host failures=",failures);finish_at=now+4000
		if now-last_send>=200:
			last_send=now
			if step<0:world._publish_mission_state(task)
			world._broadcast_world_snapshot()
		return
	if step<0 and now-last_send>=500:
		last_send=now;nm.send_client_ping(Vector2(-10000.,-1.))
	var seen:=int(world.mission_state.get("qa_dispatch_records",-1))
	if seen<=step:return
	if seen==0:
		if world._dispatch_action_options(task).size()!=4:
			if now-last_debug>3000:
				last_debug=now
				var received:Array=[]
				for node in world._get_network_props():
					if is_instance_valid(node) and node is Sprite2D and int(node.get_meta("mission_prop_objective",-1))==task.index:
						received.append([node.get_meta("mission_prop_variant",0),node.visible,node.texture.resource_path if node.texture else ""])
				print("DISPATCH_WAIT options=",world._dispatch_action_options(task)," props=",received," started=",task.state.get("started",false)," phase=",world.phase)
			return
		var signature:=site_signature()
		check(signature.size()>12 and hash(signature)==int(world.mission_state.get("qa_site_signature",0)) and not option(0).is_empty() and Vector2(option(0).pos).distance_to(Vector2(signature[0]))<.3,"guest sees identical native site and actual desk")
		nm.send_client_context_action("dispatch_record",task.index*4+1)
		step=0;nm.send_client_ping(Vector2(-10000.,0.))
	elif seen==1:
		var medical:=option(1)
		if medical.is_empty() or not option(2).is_empty():return
		p.global_position=Vector2(medical.pos);p.input_locked=false
		world._update_dispatch_prompt(p)
		check(world._dispatch_prompt.visible and world._dispatch_prompt.text.contains("[E] ЗАБРАТЬ · МЕДПУНКТ"),"guest sees actual named receipt and E")
		press_e();step=1
	elif seen==2:
		var ration:=option(3)
		if ration.is_empty() or world._dispatch_action_options(task).size()!=1 or not bool(task.state.get("dispatch_terminal_started",false)):return
		p.global_position=Vector2(ration.pos);p.input_locked=false
		check(world.dispatch_guidance(task,p).title=="ПАЙКИ","guest sees only remaining ration receipt")
		press_e();step=2
	elif seen==3:
		var offer:=world._available_field_terminal_offer(task)
		if offer.get("key","")!="dispatch_receipts" or not world._dispatch_action_options(task).is_empty():return
		p.global_position=Vector2(offer.pos);p.input_locked=false;press_e()
		var panel:Control=world._field_terminal
		var ok:bool=is_instance_valid(panel) and panel.visible and panel.puzzle.kind=="dispatch_receipts" and panel.puzzle.target==[0,1,2]
		check(ok,"guest opens original registry through real E")
		if not ok:get_tree().quit(1);return
		world._rpc_request_confirm_field_terminal.rpc_id(1,task.index,"dispatch_receipts",[0,2])
		step=3;nm.send_client_ping(Vector2(-10000.,3.))
	elif seen==4:
		var panel:Control=world._field_terminal
		check(panel.visible and not bool(task.state.get("dispatch_terminal_verified",false)),"partial receipt does not sign")
		panel.command("confirm");step=4
	elif seen==5:
		if not bool(task.state.get("dispatch_terminal_verified",false)):return
		check(not world._field_terminal.visible and not p.input_locked,"guest unlocked, no stale physical prompt")
		step=5;nm.send_client_ping(Vector2(-10000.,5.))
		print("DISPATCH_RECORDS_LAN_RESULT client failures=",failures);finish_at=now+400
