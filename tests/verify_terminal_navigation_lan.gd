extends Node
## Three real ENet scenarios through actual missions: undiscovered and
## discovered optional terminal; search entry; carry and final receipt.
const RESTORE:=preload("res://tests/restore_puzzle_driver.gd")
const INSPECT:=preload("res://tests/inspect_puzzle_driver.gd")
const PORT:=18179
const LEVEL:=2
var host:=true
var nm:Node
var world:MissionWorld
var begin:=0
var launched:=false
var step:=-1
var ack:=-2
var expected:Dictionary={}
var failures:=0
var last_send:=0
var last_layout:=0
var busy:=false
var task:MissionObjective
var side:RefCounted
var side_idx:=-1
var seed_value:=-1
var finish_at:=0

func _ready()->void:
	host="--client" not in OS.get_cmdline_user_args()
	nm=get_node("/root/NetworkManager");get_tree().current_scene=null;begin=Time.get_ticks_msec()
	nm.client_ping_requested.connect(func(_peer,pos):
		if pos.x==-10000.:ack=maxi(ack,roundi(pos.y)))
	nm.world_event_received.connect(func(id,payload):
		if id=="qa_terminal_nav_expected":expected=payload.duplicate(true))
	if host:
		for candidate in range(1,151):
			var data:=MissionGenerator.generate_summary(candidate,LEVEL)
			if "side_sam" in data.side_types and "side_mia" in data.side_types and data.stations.any(func(st):return str(st.objective.mode)=="search"):
				seed_value=candidate;break
		if seed_value<0:push_error("no search/optional fixture");get_tree().quit(1);return
		assert(nm.host_game(PORT)==OK)
	else:assert(nm.join_game("127.0.0.1",PORT)==OK)

func _check(ok:bool,label:String)->void:
	print("TERMINAL_NAV ","HOST " if host else "CLIENT ",label," ok=",ok)
	if not ok:failures+=1

func _ack(n:int)->void:
	step=n;expected={};nm.send_client_ping(Vector2(-10000.,float(n)))

func _side_record()->Dictionary:
	for record in world._hud.tactical_map.objective_data:
		if int(record.get("side_index",-1))==side_idx:return record
	return {}

func _main_record()->Dictionary:
	return world._hud.tactical_map.objective_data[task.index]

func _offer(job:RefCounted,key:String)->bool:
	return str(world._available_field_terminal_offer(job).get("key",""))==key

func _near(point:Vector2)->bool:
	return world._get_local_player().global_position.distance_to(point)<6.

func _refresh()->void:
	world._update_minimap(1.0);world._hud.command_surface.queue_redraw()

func _match_main(caption:String,point:Vector2)->bool:
	_refresh()
	var row:=_main_record()
	var local:=world._get_local_player()
	var surf:Control=world._hud.command_surface
	return bool(row.get("terminal_ready",false)) and row.get("terminal_caption","")==caption and Vector2(row.pos).distance_to(point)<.3 and surf._objective_target(local).distance_to(point)<.3 and surf._navigation_title()=="Терминал · "+caption.capitalize()

func _capture_map()->void:
	if "--capture" not in OS.get_cmdline_user_args():return
	world._hud.toggle_tactical_map()
	for i in 6:await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("/tmp/lotus-terminal-nav/client-receipt-map.png")
	world._hud.toggle_tactical_map()

func _process(_delta:float)->void:
	var now:=Time.get_ticks_msec()
	if now-begin>120000:push_error("TERMINAL_NAV timeout host="+str(host)+" step="+str(step)+" expected="+str(expected));get_tree().quit(1);return
	if busy:return
	if host and not launched and nm.get_connected_peer_count()==1 and nm.players_info.size()==2:
		launched=true;nm.start_operation(seed_value,LEVEL,{})
	if not is_instance_valid(world):
		world=get_tree().current_scene as MissionWorld
		if not is_instance_valid(world):return
		world.set_process(false);world.set_physics_process(false);world._end_intro();world.phase="station"
		for p in world.players:
			p.set_physics_process(false)
			if p.airlift_active:p.finish_airlift()
			p.input_locked=false
		for obj in world.objectives:
			if obj.mode=="search":task=obj
		if task==null:get_tree().quit(1);return
		world._hud.set_insertion_hud_alpha(1.);world._hud.command_surface.set_reveal(1.)
		if host and nm.client_ping_requested.is_connected(world._on_client_ping_requested):nm.client_ping_requested.disconnect(world._on_client_ping_requested)
		print("TERMINAL_NAV_READY host=",host," seed=",world.mission_seed," search=",task.index)
	if host:
		if side==null:
			if now-last_layout<500:return
			last_layout=now
			for i in world.side_jobs.size():
				var job:RefCounted=world.side_jobs[i]
				if job.id in ["side_sam","side_mia"] and not job.ready:job.tick(.5)
			world._refresh_side_intel()
			for i in world.side_jobs.size():
				var job:RefCounted=world.side_jobs[i]
				if job.id in ["side_sam","side_mia"] and job.ready and not world._side_intel_is_known(i):
					side=job;side_idx=i;break
			if side==null:return
		if ack==step and step<7:
			if step==1 and not side.field_terminal_offer().is_empty():return
			if step==3 and not bool(task.state.get("search_terminal_running",false)):return
			if step==6 and not bool(task.state.get("search_terminal_accepted",false)):return
			step+=1;_advance(step)
		elif ack==7 and step==7:
			if finish_at==0:finish_at=now
			elif now-finish_at>800:
				print("TERMINAL_NAV_HOST_RESULT failures=",failures," max_actual_wire=",nm.snapshot_max_wire_bytes);get_tree().quit(0 if failures==0 else 1);return
		if step>=0 and now-last_send>=200:
			last_send=now;world._publish_mission_state(null);world._broadcast_world_snapshot()
		return
	if step<0 and now-last_send>=400:
		last_send=now;nm.send_client_ping(Vector2(-10000.,-1.))
	if expected.is_empty():return
	var n:=int(expected.step)
	if n<=step:return
	side_idx=int(expected.side_idx);side=world.side_jobs[side_idx]
	var local:=world._get_local_player()
	var key:="field_pages" if side.id=="side_sam" else "mia_record"
	match n:
		0:
			if not side.ready or not _offer(side,key) or world._side_intel_is_known(side_idx):return
			_refresh();var row:=_side_record()
			_check(row.get("optional_area",false) and not bool(row.get("terminal_ready",false)) and int(row.reward)==-1 and Vector2(row.pos)==Vector2(world._side_intel_areas[side_idx]),"unknown district does not leak actual terminal")
		1:
			var offer:=world._available_field_terminal_offer(side)
			if offer.is_empty() or not world._side_intel_is_known(side_idx) or not _near(Vector2(offer.pos)):return
			_refresh();var row:=_side_record();world._hud.set_tracked_side(side_idx);world._update_dispatch_prompt(local)
			var caption:="ОЧИСТКА" if side.id=="side_sam" else "ОСМОТР"
			_check(bool(row.get("terminal_ready",false)) and row.terminal_caption==caption and Vector2(row.pos).distance_to(Vector2(offer.pos))<.3 and world._dispatch_prompt.visible and world._dispatch_prompt.text.begins_with("[E]"),"known district points to actual offered action")
			if not RESTORE.open_e(world):_check(false,"optional E");get_tree().quit(1);return
			var panel:Control=world._field_terminal
			var solved:bool=RESTORE.solve(panel) if side.id=="side_sam" else INSPECT.solve(panel)
			_check(solved and not local.input_locked,"guest solves optional terminal")
		2:
			if not world._available_field_terminal_offer(side).is_empty():return
			_refresh();var row:=_side_record()
			_check(not row.get("terminal_ready",false) and not row.done and not str(row.status).begins_with("E"),"processing removes optional terminal label")
			world._hud.set_tracked_side(-1)
		3:
			var offer:=world._available_field_terminal_offer(task)
			if str(offer.get("key",""))!="search_0" or not _near(Vector2(offer.pos)):return
			_check(_match_main("ОЧИСТКА",Vector2(offer.pos)),"main entry map and compass match actual restored document")
			if not RESTORE.open_e(world):_check(false,"main E");get_tree().quit(1);return
			_check(RESTORE.solve(world._field_terminal),"guest solves main entry")
		4:
			if not local.carrying_cargo or not is_instance_valid(local.cargo_texture) or not local.cargo_texture.resource_path.ends_with("search_cache.svg"):return
			_refresh();var row:=_main_record();var guide:=world.search_guidance(task,local)
			var delivery:Vector2=expected.delivery
			print("TERMINAL_NAV carrying route=",row.pos," authoritative=",delivery," local_dropoff=",task.dropoff," guide=",guide.get("title","")," compass=",world._hud.command_surface._navigation_title())
			_check(not row.get("terminal_ready",false) and bool(guide.get("carrying",false)) and Vector2(row.pos).distance_to(delivery)<1. and world._hud.command_surface._navigation_title().contains("маяк"),"carried package keeps delivery route, no terminal badge")
		5:
			var offer:=world._available_field_terminal_offer(task)
			if str(offer.get("key",""))!="search_receipt" or not _near(Vector2(expected.position)) or local.carrying_cargo:return
			var guide:=world.search_guidance(task,local)
			_check(_match_main("ПРИЁМКА",Vector2(offer.pos)) and bool(guide.get("receipt",false)) and guide.pins.is_empty() and not bool(guide.carrying),"guest final receipt map/compass never leads to stale beacon")
			busy=true;world.camera.global_position=local.global_position;world.camera.reset_smoothing();world.camera.force_update_scroll()
			await _capture_map();busy=false
		6:
			var offer:=world._available_field_terminal_offer(task)
			if str(offer.get("key",""))!="search_receipt" or not _near(Vector2(offer.pos)):return
			world._update_search_prompt(local);world._update_dispatch_prompt(local)
			_check((not is_instance_valid(world._search_prompt) or not world._search_prompt.visible) and world._dispatch_prompt.visible and world._dispatch_prompt.text.begins_with("[E]"),"receipt replaces pickup hint")
			if not RESTORE.open_e(world):_check(false,"receipt E");get_tree().quit(1);return
			var panel:Control=world._field_terminal
			for i in panel.puzzle.target.size():panel._pack_select(i);panel._pack_assign(int(panel.puzzle.target[i]))
			panel.command("confirm")
			_check(not local.input_locked and not panel.visible,"guest submits final receipt")
		7:
			if not task.done:return
			_refresh();var row:=_main_record()
			_check(row.done and not row.get("terminal_ready",false),"completed mission no longer advertises interaction")
	_ack(n)
	if n==7:
		print("TERMINAL_NAV_CLIENT_RESULT failures=",failures)
		busy=true;await get_tree().create_timer(.6).timeout
		get_tree().quit(0 if failures==0 else 1)

func _advance(n:int)->void:
	var local:=world._get_player_by_index(1)
	var remote:=world._get_player_by_index(2)
	local.global_position=world.landing_pos
	match n:
		0:
			remote.global_position=world.landing_pos
			_check(not world._side_intel_is_known(side_idx) and not side.field_terminal_offer().is_empty(),"host has unvisited but available side task")
		1:
			remote.global_position=Vector2(side.field_terminal_offer().pos);world._refresh_side_intel()
		2:
			_check(side.field_terminal_offer().is_empty() and not side.done,"host starts optional processing")
		3:
			remote.global_position=task.zone;world._tick_station(0.)
			remote.global_position=task.checkpoint
			_check(str(task.field_terminal_offer().get("key",""))=="search_0","host activates actual main entry")
		4:
			task.tick(float(task.route[0][3])+.1)
			local.global_position=task.checkpoint
			if not world._open_field_terminal(local):_check(false,"second terminal");get_tree().quit(1);return
			var panel:Control=world._field_terminal
			if not preload("res://tests/search_bearing_driver.gd").solve(panel):_check(false,"search bearings solved");get_tree().quit(1);return
			task.tick(float(task.route[1][3])+.1)
			if task.cargo.is_empty():_check(false,"generated search cargo");get_tree().quit(1);return
			remote.global_position=task.cargo[0].box.global_position;task.tick(.1);task.tick(.1)
			_check(remote.carrying_cargo,"host confirms guest carries evidence")
		5:
			remote.global_position=task.dropoff;task.tick(.1)
			var remaining:=task.cargo.duplicate()
			for item in remaining:
				if not is_instance_valid(item.box):continue
				local.global_position=item.box.global_position;task.tick(.1);task.tick(.1)
				local.global_position=task.dropoff;task.tick(.1)
			remote.global_position=task.zone+Vector2(180,0)
			_check(task.cargo.is_empty() and str(task.field_terminal_offer().get("key",""))=="search_receipt","host reaches genuine last receipt")
		6:
			remote.global_position=task.zone
		7:
			task.tick(.1)
			_check(task.done,"host completes search after receipt")
	world._apply_side_rows();world._publish_mission_state(null)
	nm.send_world_event("qa_terminal_nav_expected",{"step":n,"side_idx":side_idx,"delivery":task.dropoff,"position":remote.global_position})
	if n in [0,3,5]:
		# Measure the real same scene snapshot with/without just the
		# terminal codec; then send that exact snapshot through ENet.
		var snap:=world._build_world_snapshot()
		var raw_size:=var_to_bytes(snap).size()
		var before:Variant=nm.encode_snapshot_wire(snap,raw_size,false)
		var after:Variant=nm.encode_snapshot_wire(snap,raw_size,true)
		var before_bytes:=var_to_bytes(before).size();var after_bytes:=var_to_bytes(after).size()
		var decoded:Variant=nm.decode_snapshot_wire(after)
		_check(decoded is Dictionary and decoded.ms==snap.ms and after_bytes<before_bytes,"actual snapshot terminal data identical and smaller")
		print("TERMINAL_WIRE_ACTUAL step=",n," offers=",snap.ms.fto.size()," raw=",raw_size," before=",before_bytes," after=",after_bytes)
		nm.send_world_snapshot(snap)
	else:world._broadcast_world_snapshot()
