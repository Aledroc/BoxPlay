extends Node
## One actual guest notebook interaction; no global network/progression audit.
const RESTORE:=preload("res://tests/restore_puzzle_driver.gd")
const BEARING:=preload("res://tests/search_bearing_driver.gd")
const PORT:=18353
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
	print("SEARCH_BEARING_LAN ","HOST" if host else "CLIENT"," ",msg," ok=",ok)
	if not ok:failures+=1
func press_e()->void:
	var e:=InputEventKey.new();e.keycode=KEY_E;e.physical_keycode=KEY_E;e.pressed=true
	world._input(e)
func publish(n:int)->void:
	world.mission_state["qa_search_bearing"]=n
	world._publish_mission_state(task);world._refresh_net_registry();world._broadcast_world_snapshot()
func _process(_delta:float)->void:
	var now:=Time.get_ticks_msec()
	if now-begin>130000:push_error("SEARCH_BEARING_LAN timeout host="+str(host)+" step="+str(step)+" ack="+str(ack));get_tree().quit(1);return
	if finish_at>0:
		if now>=finish_at:get_tree().quit(0 if failures==0 else 1)
		return
	if host and not launched and nm.get_connected_peer_count()==1 and nm.players_info.size()==2:
		var seed_value:=-1
		for seed in range(1,81):
			if not MissionGenerator.generate_summary(seed,LEVEL).stations.any(func(st):return st.objective.mode=="search"):continue
			var plan:=MissionGenerator.generate(seed,LEVEL)
			if plan.stations.any(func(st):return st.objective.mode=="search" and not plan.mission_sites.get(st.index,{}).is_empty()):seed_value=seed;break
		if seed_value<0:get_tree().quit(1);return
		launched=true;nm.start_operation(seed_value,LEVEL,{})
	if not is_instance_valid(world):
		var candidate:=get_tree().current_scene as MissionWorld
		if not is_instance_valid(candidate) or candidate.phase!="station":return
		world=candidate;world.set_process(false);world.set_physics_process(false)
		for p in world.players:p.set_physics_process(false);p.input_locked=false
		for obj in world.objectives:
			if obj.mode=="search":task=obj;break
		if not is_instance_valid(task):get_tree().quit(1);return
		var site:Dictionary=world.plan.mission_sites.get(task.index,{})
		check(not site.is_empty() and site.stage_points.size()==2 and site.parts.size()==2 and site.border_count==0,"actual search relay and board generated")
		print("SEARCH_SITE_HASH ", hash([site.parts,site.stage_points,site.access_path]))
		if host and nm.client_ping_requested.is_connected(world._on_client_ping_requested):nm.client_ping_requested.disconnect(world._on_client_ping_requested)
		world._hud.set_insertion_hud_alpha(1.);world._hud.command_surface.set_reveal(1.)
		print("SEARCH_BEARING_LAN ready host=",host)
	var p:=world._get_local_player()
	if host:
		var guest:=world._get_player_by_index(2)
		if step==-1 and ack>=-1:
			p.global_position=task.zone;world._tick_station(0.)
			p.global_position=task.checkpoint
			var opened:=world._open_field_terminal(p)
			check(opened and RESTORE.solve(world._field_terminal),"host completes original first page")
			task.tick(float(task.route[0][3])+.1)
			guest.global_position=task.checkpoint
			var offer:=task.field_terminal_offer();raw=offer.get("target",[])
			check(offer.get("key","")=="search_bearings" and task.cargo.is_empty() and not raw.is_empty() and raw==MissionObjective.SEARCH_RECORD.encode(task.state.search_record_centers,task.zone),"actual coarse record, no active cargo")
			step=0;publish(0)
		elif step==0 and ack>=0:
			check(not task.state.search_terminal_running and task.field_terminal_offer().get("key","")=="search_bearings","incorrect guest record rejected")
			step=1;publish(1)
		elif step==1 and bool(task.state.get("search_terminal_running",false)):
			guest.global_position=task.checkpoint+Vector2(120,120)
			task.tick(float(task.route[1][3])+.1)
			var centers:Array=[]
			var hidden:=true
			for item in task.cargo:
				centers.append(item.sector_center)
				hidden=hidden and not item.box.visible and not bool(item.revealed)
			check(task.stage==2 and centers.size()==int(task.params.count) and MissionObjective.SEARCH_RECORD.encode(centers,task.zone)==raw and hidden,"confirmed coarse readings match actual hidden search sectors")
			step=2;publish(2)
		elif step==2 and ack>=2:
			print("SEARCH_BEARING_LAN_RESULT host failures=",failures);finish_at=now+4000
		if now-last_send>=200:
			last_send=now
			if step<0:world._publish_mission_state(task)
			world._broadcast_world_snapshot()
		return
	if step<0 and now-last_send>=500:
		last_send=now;nm.send_client_ping(Vector2(-10000.,-1.))
	var seen:=int(world.mission_state.get("qa_search_bearing",-1))
	if seen<=step:return
	if seen==0:
		var offer:=world._available_field_terminal_offer(task)
		if str(offer.get("key",""))!="search_bearings":return
		raw=offer.target
		p.global_position=Vector2(offer.pos);p.input_locked=false;press_e()
		var panel:Control=world._field_terminal
		var ok:bool=is_instance_valid(panel) and panel.visible and panel.puzzle.kind=="search_bearings" and panel.puzzle.source==raw and raw.size()%2==0
		check(ok,"guest opens actual coarse record on E")
		if not ok:get_tree().quit(1);return
		var wrong:Array=[]
		for i in (raw.size()>>1):wrong.append(BEARING.answer(raw,i))
		wrong[0]=(int(wrong[0])+1)%45
		world._rpc_request_confirm_field_terminal.rpc_id(1,task.index,"search_bearings",wrong)
		step=0;nm.send_client_ping(Vector2(-10000.,0.))
	elif seen==1:
		var panel:Control=world._field_terminal
		check(panel.visible and not bool(task.state.get("search_terminal_running",false)),"wrong report leaves guest notebook open")
		check(BEARING.solve(panel),"guest finishes accurate report")
		step=1
	elif seen==2:
		if task.stage!=2:return
		var guide:=world.search_guidance(task,p)
		var pin_count:int=guide.get("pins",[]).size()
		check(not world._field_terminal.visible and not p.input_locked and guide.get("area",false) and pin_count==(raw.size()>>1),"guest sees coarse areas, not exact finds")
		step=2;nm.send_client_ping(Vector2(-10000.,2.))
		print("SEARCH_BEARING_LAN_RESULT client failures=",failures);finish_at=now+400
