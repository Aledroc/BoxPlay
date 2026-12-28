extends Node
## Three end-to-end ENet cases: reject a distant action, independent
## physical searches with duplicate protection, and final shared receipt.
const AUDIT:=preload("res://tests/audit_puzzle_driver.gd")
const PORT:=18340
const LEVEL:=4
var host:=true
var nm:Node
var world:MissionWorld
var camp:RefCounted
var camp_index:=-1
var launched:=false
var begin:=0
var step:=-1
var ack:=-2
var expected:Dictionary={}
var failures:=0
var last_send:=0
var finish_at:=0
var busy:=false

func _ready()->void:
	host="--client" not in OS.get_cmdline_user_args()
	nm=get_node("/root/NetworkManager")
	get_tree().current_scene=null
	begin=Time.get_ticks_msec()
	nm.client_ping_requested.connect(func(_peer,pos):
		if pos.x==-10000.:ack=maxi(ack,roundi(pos.y)))
	nm.world_event_received.connect(func(id,payload):
		if id=="qa_medical_expected":expected=payload.duplicate(true))
	if host:assert(nm.host_game(PORT)==OK)
	else:assert(nm.join_game("127.0.0.1",PORT)==OK)

func _check(ok:bool,label:String)->void:
	print("MEDICAL_LAN ","HOST " if host else "CLIENT ",label," ok=",ok)
	if not ok:failures+=1

func _press_e()->void:
	var e:=InputEventKey.new();e.keycode=KEY_E;e.pressed=true;world._input(e)

func _ack(n:int)->void:
	step=n;expected={};nm.send_client_ping(Vector2(-10000.,float(n)))

func _near(p:Vector2)->bool:
	return world._get_local_player().global_position.distance_to(p)<6.

func _process(_delta:float)->void:
	var now:=Time.get_ticks_msec()
	if now-begin>120000:push_error("MEDICAL_LAN timeout host="+str(host)+" step="+str(step)+" expected="+str(expected));get_tree().quit(1);return
	if busy:return
	if host and not launched and nm.get_connected_peer_count()==1 and nm.players_info.size()==2:
		var seed_value:=-1
		var level_value:=LEVEL
		if "--compact" in OS.get_cmdline_user_args():seed_value=431;level_value=10
		else:
			for seed in range(1,81):
				if not "side_medical_camp" in MissionGenerator.generate_summary(seed,LEVEL).side_types:continue
				var plan:=MissionGenerator.generate(seed,LEVEL)
				if plan.side_objectives.any(func(entry):return entry.id=="side_medical_camp" and not plan.mission_side_sites.get(entry.index,{}).is_empty()):seed_value=seed;break
		if seed_value<0:get_tree().quit(1);return
		launched=true;nm.start_operation(seed_value,level_value,{})
	if not is_instance_valid(world):
		world=get_tree().current_scene as MissionWorld
		if not is_instance_valid(world):return
		world.set_process(false);world.set_physics_process(false);world._end_intro();world.phase="station"
		world._hud.set_insertion_hud_alpha(1.);world._hud.command_surface.set_reveal(1.)
		for p in world.players:
			p.set_physics_process(false)
			if p.airlift_active:p.finish_airlift()
			p.input_locked=false
		for i in world.side_jobs.size():
			if world.side_jobs[i].id=="side_medical_camp":camp=world.side_jobs[i];camp_index=i;break
		if camp==null:get_tree().quit(1);return
		if host and nm.client_ping_requested.is_connected(world._on_client_ping_requested):nm.client_ping_requested.disconnect(world._on_client_ping_requested)
		var entry:Dictionary={}
		for candidate_entry in world.plan.side_objectives:
			if candidate_entry.id=="side_medical_camp" and Vector2(candidate_entry.pos)==camp.zone:entry=candidate_entry;break
		var site:Dictionary=world.plan.mission_side_sites.get(entry.get("index",-1),{})
		_check(site.has("reception_center") and camp.points==site.parcel_points.slice(0,2) and camp.desk_pos==site.parcel_points[2],"authored infirmary cots and archive")
		print("MEDICAL_SITE_HASH ",hash([site.get("parts",[]),site.get("parcel_points",[]),site.get("ward_center"),site.get("reception_center"),site.get("reception_path")]))
		print("MEDICAL_LAN_READY host=",host," camp=",camp_index)
	if host:
		if ack==step and step<7:
			if step==1 and camp.search_step(1)!=1:return
			if step==2 and camp.search_step(1)!=2:return
			if step==3 and not bool(camp.state.get("record_sorted",false)):return
			if step==6 and camp.stock_left!=1:return
			step+=1;_advance(step)
		elif ack==7 and step==7:
			if finish_at==0:finish_at=now
			elif now-finish_at>4000:
				print("MEDICAL_LAN_HOST_RESULT failures=",failures);get_tree().quit(0 if failures==0 else 1);return
		if step>=0 and now-last_send>=200:
			last_send=now;world._publish_mission_state(null);world._broadcast_world_snapshot()
		return
	if step<0 and now-last_send>=400:
		last_send=now;nm.send_client_ping(Vector2(-10000.,-1.))
	if expected.is_empty():return
	var n:=int(expected.step)
	if n<=step:return
	var local:=world._get_local_player()
	match n:
		0:
			if local.global_position.distance_to(camp.search_position(1))<=camp.RADIUS:return
			nm.send_client_context_action("medical_search",camp_index*4+2)
			_check(camp.count()==0 and camp.search_step(1)==0,"distant guest has no record")
		1:
			if not _near(camp.search_position(1)) or camp.search_step(0)!=1:return
			_press_e();_press_e()
			_check(not local.input_locked and not is_instance_valid(world._field_terminal),"guest E is physical, no panel")
		2:
			if not _near(camp.search_position(1)) or camp.search_step(0)!=1 or camp.search_step(1)!=1:return
			# Restore the guest presentation from a real authoritative snapshot.
			_check(camp.found_papers[0].visible and camp.found_papers[1].visible and camp.count()==0 and world._side_bonus()==0,"both independently revealed, duplicate did not collect")
			world._refresh_side_intel();world.camera.global_position=camp.zone+Vector2(0,20);world.camera.reset_smoothing();world.camera.force_update_scroll()
			world._update_minimap(1.);world._update_dispatch_prompt(local);world._markers.queue_redraw()
			if "--capture" in OS.get_cmdline_user_args():
				busy=true
				for i in 4:await get_tree().process_frame
				await RenderingServer.frame_post_draw
				get_viewport().get_texture().get_image().save_png("/tmp/lotus-medical-lan/client-search.png")
				busy=false
			_press_e()
		3:
			if camp.stage!=1 or str(world._available_field_terminal_offer(camp).get("key",""))!="medical_records":return
			# Nearby ward furnishings are less than the normal client
			# teleport reconciliation threshold apart. In the actual game
			# the player walks locally; this fixture disables player physics.
			if not _near(camp.desk_pos) and local.global_position.distance_to(camp.desk_pos)<64.:
				local.global_position=camp.desk_pos;local.reset_physics_interpolation()
			if not _near(camp.desk_pos):return
			_check(camp.count()==2 and not camp.found_papers[0].visible and not camp.found_papers[1].visible and camp.filed_papers[0].visible and camp.filed_papers[1].visible and world._side_bonus()==0,"two collected documents arrive at archive, still no reward")
			_press_e()
			if not is_instance_valid(world._field_terminal) or not world._field_terminal.visible:_check(false,"receipt E");get_tree().quit(1);return
			var solved:bool=AUDIT.solve(world._field_terminal)
			_check(solved and not local.input_locked,"guest solves final archive")
		4:
			if not camp.done or camp.stock_left!=3 or local.medkits!=PlayerEntity.MAX_MEDKITS:return
			_check(world._side_bonus()==camp.bonus_xp and camp.desk.texture==camp.OPEN_DESK and not camp.filed_papers[0].visible and not camp.filed_papers[1].visible and camp.aid_rolls.all(func(roll):return roll.visible),"shared completion, three genuine supplies and exact reward")
			# Send directly to test host authority even with full inventory.
			nm.send_client_context_action("medical_stock",camp_index*4+3)
		5:
			if camp.stock_left!=2 or local.medkits!=PlayerEntity.MAX_MEDKITS-1 or _near(camp.desk_pos):return
			_check(not camp.aid_rolls[2].visible,"host consumption is visible to guest")
			nm.send_client_context_action("medical_stock",camp_index*4+2)
		6:
			if camp.stock_left!=2 or local.medkits!=PlayerEntity.MAX_MEDKITS-1 or not _near(camp.desk_pos):return
			world._refresh_side_intel();world._update_minimap(1.);world._hud.set_tracked_side(camp_index);world._update_dispatch_prompt(local)
			_check(world._hud.tracked_side().get("resource_available",false) and world._dispatch_prompt.visible and world._dispatch_prompt.text.contains("[E] АПТЕЧКА"),"guest sees actual reserve route, remaining stock and E")
			_press_e()
			nm.send_client_context_action("medical_stock",camp_index*4+2)
		7:
			if camp.stock_left!=0 or local.medkits!=PlayerEntity.MAX_MEDKITS:return
			world._update_minimap(1.)
			_check(camp.done and not camp.aid_rolls.any(func(roll):return roll.visible) and world._hud.tracked_side_index==-1 and world._side_bonus()==camp.bonus_xp,"guest received exactly one, reserve exhausted and route cleared")
	_ack(n)
	if n==7:
		print("MEDICAL_LAN_CLIENT_RESULT failures=",failures)
		busy=true;await get_tree().create_timer(.7).timeout
		get_tree().quit(0 if failures==0 else 1)

func _advance(n:int)->void:
	print("MEDICAL_LAN_ADVANCE ",n)
	var local:=world._get_player_by_index(1)
	var remote:=world._get_player_by_index(2)
	match n:
		0:
			local.global_position=world.landing_pos;remote.global_position=world.landing_pos
		1:
			_check(camp.search_step(1)==0 and camp.count()==0,"host rejects distant record action")
			local.global_position=camp.search_position(0);remote.global_position=camp.search_position(1)
			_press_e()
		2:
			_check(camp.search_step(0)==1 and camp.search_step(1)==1 and camp.count()==0,"both actors reveal distinct records without automatic pickup")
		3:
			_check(camp.search_step(1)==2 and camp.search_step(0)==1,"guest collects only its own record")
			_press_e();remote.global_position=camp.desk_pos
			_check(camp.stage==1 and camp.count()==2 and world._side_bonus()==0,"host collects other record and opens archive")
		4:
			camp.tick(camp.FINAL_HOLD+.1)
			remote.medkits=PlayerEntity.MAX_MEDKITS
			remote.global_position=camp.desk_pos
			_check(camp.done and world._side_bonus()==camp.bonus_xp and camp.stock_left==3,"host completes after accepted receipt; finite resource available")
		5:
			_check(camp.stock_left==3,"host rejects full guest inventory without stock loss")
			local.medkits=PlayerEntity.MAX_MEDKITS-2;local.global_position=camp.desk_pos
			_press_e()
			_check(camp.stock_left==2 and local.medkits==PlayerEntity.MAX_MEDKITS-1,"host gets one standard kit")
			remote.medkits=PlayerEntity.MAX_MEDKITS-1;remote.global_position=camp.desk_pos+Vector2(150,150)
		6:
			_check(camp.stock_left==2 and remote.medkits==PlayerEntity.MAX_MEDKITS-1,"host rejects distant stock action")
			remote.global_position=camp.desk_pos
		7:
			_check(camp.stock_left==1 and remote.medkits==PlayerEntity.MAX_MEDKITS,"guest real E accepted once, count shared")
			local.global_position=camp.desk_pos;_press_e()
			_check(camp.stock_left==0 and local.medkits==PlayerEntity.MAX_MEDKITS and world._side_bonus()==camp.bonus_xp,"host takes last; XP unchanged")
	world._refresh_side_intel();world._apply_side_rows()
	world._publish_mission_state(null);world._broadcast_world_snapshot()
	nm.send_world_event("qa_medical_expected",{"step":n})
