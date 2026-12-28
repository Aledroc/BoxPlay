extends Node
## Real ENet peers, actual E release and arrival, one controlled non-arrival.
## Host validates the exact intake evidence; no simulated combat.
const PORT:=18298
var seed_value:=-1
const LEVEL:=2
var nm:Node
var world:MissionWorld
var task:MissionObjective
var host:=true
var launched:=false
var begin:=0
var step:=-1
var ack:=-2
var last_send:=0
var fail:=0
var prepared:=false
var sent_bad:=false
var submitted:=false
var finish_at:=0
var actual:Array=[]
func _ready()->void:
	process_mode=Node.PROCESS_MODE_ALWAYS
	host="--client" not in OS.get_cmdline_user_args()
	get_tree().current_scene=null;begin=Time.get_ticks_msec()
	nm=get_node("/root/NetworkManager")
	for seed in range(1,81):
		if MissionGenerator.generate_summary(seed,LEVEL).stations.any(func(st):return st.objective.mode=="rescue"):
			seed_value=seed;break
	if seed_value<0:get_tree().quit(1);return
	nm.client_ping_requested.connect(func(_peer,pos):
		if pos.x==-10000.:ack=maxi(ack,roundi(pos.y)))
	if host:assert(nm.host_game(PORT)==OK)
	else:assert(nm.join_game("127.0.0.1",PORT)==OK)
func check(ok:bool,msg:String)->void:
	print("MANIFEST_LAN ","HOST" if host else "CLIENT"," ",msg," ok=",ok)
	if not ok:fail+=1
func press_e()->void:
	var e:=InputEventKey.new();e.keycode=KEY_E;e.physical_keycode=KEY_E;e.pressed=true
	world._input(e)
func rescue_signature()->Array:
	var site:Dictionary=world.plan.get("mission_sites",{}).get(task.index,{})
	if site.is_empty():return []
	var result:Array=[site.anchor,site.access_path,site.stage_points,site.rescue_prep_points,world.current_room.elevation_at(site.anchor)]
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
	world.mission_state["qa_manifest_step"]=n
	world.mission_state["qa_rescue_site_signature"]=hash(rescue_signature())
	world._publish_mission_state(task);world._refresh_net_registry();world._broadcast_world_snapshot()
func setup_rescue()->bool:
	var p:=world._get_local_player()
	if not bool(task.state.get("rescue_terminal_started",false)):return false
	for enemy in world.enemies():enemy.queue_free()
	p.global_position=task.checkpoint+Vector2(120,120);task.tick(float(task.route[0][3])+.1)
	p.global_position=task.checkpoint;task.tick(.1)
	p.global_position=task.zone;task.tick(2.1)
	if not bool(task.state.get("cage_opened",false)):return false
	var records:Array=task.state.prisoners
	if records.size()<2:return false
	p.global_position=records[0].node.global_position
	press_e()
	if int(records[0].owner)!=1:return false
	records[0].node.global_position=world.extract_pos
	for i in range(1,records.size()):
		records[i].dead=true
		if is_instance_valid(records[i].node):records[i].node.queue_free()
	p.global_position=world.extract_pos;task.tick(.1)
	var offer:=task.field_terminal_offer()
	actual=offer.get("target",[])
	return bool(task.state.get("rescue_receipt_pending",false)) and actual.size()==records.size() and actual.count(1)==1 and actual[0]==1
func _process(_delta:float)->void:
	var now:=Time.get_ticks_msec()
	if now-begin>130000:push_error("MANIFEST_LAN timeout host="+str(host)+" step="+str(step)+" ack="+str(ack));get_tree().quit(1);return
	if finish_at>0:
		if now>=finish_at:get_tree().quit(0 if fail==0 else 1)
		return
	if host and not launched and nm.get_connected_peer_count()==1 and nm.players_info.size()==2:
		launched=true;nm.start_operation(seed_value,LEVEL,{})
	if not is_instance_valid(world):
		var candidate:=get_tree().current_scene as MissionWorld
		if not is_instance_valid(candidate) or candidate.phase!="station":return
		world=candidate;world.set_process(false);world.set_physics_process(false)
		for p in world.players:p.set_physics_process(false);p.input_locked=false
		for obj in world.objectives:
			if obj.mode=="rescue":task=obj;break
		if not is_instance_valid(task):get_tree().quit(1);return
		if host and nm.client_ping_requested.is_connected(world._on_client_ping_requested):nm.client_ping_requested.disconnect(world._on_client_ping_requested)
		world._hud.set_insertion_hud_alpha(1.);world._hud.command_surface.set_reveal(1.)
		print("MANIFEST_LAN ready host=",host)
	if host:
		var guest:=world._get_player_by_index(2)
		if step==-1 and ack>=-1:
			var p:=world._get_local_player()
			p.global_position=task.zone;world._tick_station(0.)
			var first:=task.rescue_prep_offer(0);var second:=task.rescue_prep_offer(1)
			var sig:=rescue_signature()
			check(sig.size()>=12 and Vector2(sig[3][0]).distance_to(Vector2(first.pos))<.1 and Vector2(sig[3][1]).distance_to(Vector2(second.pos))<.1,"host authored journal and route positions")
			p.global_position=Vector2(second.pos)+Vector2(150.,150.);guest.global_position=Vector2(second.pos)
			check(not world._perform_rescue_prepare(p,task.index*2+1),"reject distant preparation")
			p.global_position=Vector2(first.pos);press_e()
			check(int(task.state.rescue_prep_count)==1 and not task.state.rescue_terminal_started,"host checks journal only")
			step=-3;publish(-2)
		elif step==-3 and bool(task.state.get("rescue_terminal_started",false)):
			check(int(task.state.rescue_prep_count)==2,"guest independently checks route marker")
			prepared=setup_rescue()
			check(prepared,"actual release/claim/arrival fixture, receipt pending")
			if not prepared:get_tree().quit(1);return
			guest.global_position=world.extract_pos;step=0;publish(0)
		elif step==0 and ack>=0:
			# The guest sent a wrong receipt as a direct RPC. A position
			# check alone must not permit the incorrect count.
			var rings:=world._collect_objective_rings()
			var desk:bool=rings.any(func(r):return Vector2(r.x,r.y).distance_to(world.extract_pos)<.01 and is_equal_approx(r.z,50.))
			var old_ring:bool=rings.any(func(r):return Vector2(r.x,r.y).distance_to(world.extract_pos)<.01 and is_equal_approx(r.z,140.))
			check(not bool(task.state.get("rescue_terminal_received",false)) and not task.done and desk and not old_ring,"wrong proof rejected and safe desk marker after NPCs removed")
			step=1;publish(1)
		elif step==1 and bool(task.state.get("rescue_terminal_received",false)):
			task.tick(.1)
			check(task.done and not task.failed and bool(task.state.get("rescue_partial",false)) and int(task.state.rescued)==1,"correct guest manifest resolves actual partial result")
			step=2;publish(2)
		elif step==2 and ack>=2:
			print("MANIFEST_LAN_RESULT host failures=",fail);finish_at=now+4000
		if now-last_send>=200:
			last_send=now
			if step<0:world._publish_mission_state(task)
			world._broadcast_world_snapshot()
		return
	if step<0 and now-last_send>=500:
		last_send=now;nm.send_client_ping(Vector2(-10000.,-1.))
	var seen:=int(world.mission_state.get("qa_manifest_step",-1))
	var p:=world._get_local_player()
	if seen==-2 and not sent_bad:
		var options:=world._rescue_prepare_options(task)
		if options.size()!=1 or int(options[0].token)!=task.index*2+1:return
		p.global_position=Vector2(options[0].pos);p.input_locked=false
		check(options[0].caption.contains("ПУТЕВУЮ"),"guest sees actual unchecked route marker")
		var sig:=rescue_signature()
		check(sig.size()>=12 and hash(sig)==int(world.mission_state.get("qa_rescue_site_signature",0)) and Vector2(sig[3][1]).distance_to(Vector2(options[0].pos))<.3,"guest sees identical rescue compound and actual route marker")
		press_e();sent_bad=true
		return
	if seen<=step:return
	if seen==0:
		var offer:=world._available_field_terminal_offer(task)
		if str(offer.get("key",""))!="rescue_manifest":return
		actual=offer.target
		p.global_position=world.extract_pos;p.input_locked=false
		press_e()
		var panel:Control=world._field_terminal
		var ok:bool=is_instance_valid(panel) and panel.visible and panel.puzzle.kind=="rescue_manifest" and panel.puzzle.target==actual and actual.count(1)==1
		check(ok,"actual host record decoded and opened with guest E")
		if not ok:get_tree().quit(1);return
		var wrong:Array=[];wrong.resize(actual.size());wrong.fill(0)
		world._rpc_request_confirm_field_terminal.rpc_id(1,task.index,"rescue_manifest",wrong)
		step=0;nm.send_client_ping(Vector2(-10000.,0.))
	elif seen==1:
		var panel:Control=world._field_terminal
		check(panel.visible and not task.done,"guest still at unconfirmed intake")
		for i in actual.size():panel._manifest_select(i,int(actual[i]))
		panel.command("confirm")
		step=1
	elif seen==2:
		if not task.done:return
		check(not world._field_terminal.visible and not p.input_locked,"accepted receipt closes UI and unlocks guest")
		step=2;nm.send_client_ping(Vector2(-10000.,2.))
		print("MANIFEST_LAN_RESULT client failures=",fail);finish_at=now+400
