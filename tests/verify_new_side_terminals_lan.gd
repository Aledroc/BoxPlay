extends Node
## Three real ENet scenarios: restore/inspect/receipt. Controlled positions
## and mission ticks isolate terminal progression, not live navigation.
const RESTORE:=preload("res://tests/restore_puzzle_driver.gd")
const INSPECT:=preload("res://tests/inspect_puzzle_driver.gd")
const AUDIT:=preload("res://tests/audit_puzzle_driver.gd")
const PORT:=18176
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
var diary:RefCounted
var mia:RefCounted
var diary_idx:=-1
var mia_idx:=-1
var seed_value:=-1
var cache_tick:=-1
var finish_at:=0

func _ready()->void:
	host="--client" not in OS.get_cmdline_user_args()
	nm=get_node("/root/NetworkManager")
	get_tree().current_scene=null
	begin=Time.get_ticks_msec()
	nm.client_ping_requested.connect(func(_peer,pos):
		if pos.x==-10000.:ack=maxi(ack,roundi(pos.y)))
	nm.world_event_received.connect(func(id,payload):
		if id=="qa_new_terminal_expected":expected=payload.duplicate(true))
	if host:
		for candidate in range(1,81):
			var data:=MissionGenerator.generate_summary(candidate,LEVEL)
			if "side_sam" in data.side_types and "side_mia" in data.side_types:seed_value=candidate;break
		if seed_value<0:push_error("no diary/MIA fixture");get_tree().quit(1);return
		assert(nm.host_game(PORT)==OK)
	else:assert(nm.join_game("127.0.0.1",PORT)==OK)

func _check(ok:bool,label:String)->void:
	print("NEW_SIDE_LAN ","HOST " if host else "CLIENT ",label," ok=",ok)
	if not ok:failures+=1

func _row(job_idx:int)->Dictionary:return world._hud.optional_rows[job_idx]

func _ack(n:int)->void:
	step=n;expected={};cache_tick=-1
	nm.send_client_ping(Vector2(-10000.,float(n)))

func _offer(job:RefCounted,key:String)->bool:
	return str(world._available_field_terminal_offer(job).get("key",""))==key

func _near(point:Vector2)->bool:
	return world._get_local_player().global_position.distance_to(point)<6.

func _processing_cache(job:RefCounted,key:String,status_part:String,job_idx:int)->bool:
	# Erase the local presentation once, then require a later real
	# snapshot to restore it at the very same authoritative stage.
	if cache_tick<0:
		if not bool(job.state.get(key,false)):return false
		job.state.erase(key)
		cache_tick=world._last_applied_snapshot_tick
		return false
	if world._last_applied_snapshot_tick<=cache_tick:return false
	var row:=_row(job_idx)
	_check(bool(job.state.get(key,false)) and job.status().contains(status_part) and str(row.status.text).contains(status_part) and not row.done and world._available_field_terminal_offer(job).is_empty(),"full snapshot restores "+key+" / "+str(row.status.text))
	return true

func _process(_delta:float)->void:
	var now:=Time.get_ticks_msec()
	if now-begin>120000:push_error("NEW_SIDE_LAN timeout host="+str(host)+" step="+str(step)+" expected="+str(expected));get_tree().quit(1);return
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
		for i in world.side_jobs.size():
			var job:RefCounted=world.side_jobs[i]
			if job.id=="side_sam":diary=job;diary_idx=i
			elif job.id=="side_mia":mia=job;mia_idx=i
		if diary==null or mia==null:get_tree().quit(1);return
		if host and nm.client_ping_requested.is_connected(world._on_client_ping_requested):nm.client_ping_requested.disconnect(world._on_client_ping_requested)
		print("NEW_SIDE_LAN_READY host=",host," seed=",world.mission_seed," diary=",diary_idx," mia=",mia_idx)
	if host:
		if not diary.ready or not mia.ready:
			if now-last_layout>=500:
				last_layout=now;diary.tick(.5);mia.tick(.5)
			return
		if ack==step and step<5:
			# The real RPC and the QA acknowledgement may arrive in
			# either order; don't advance until host accepted the input.
			if step==0 and not bool(diary.state.get("field_terminal_started",false)):return
			if step==2 and not bool(mia.state.get("mia_terminal_started",false)):return
			if step==4 and not bool(mia.state.get("mia_terminal_received",false)):return
			step+=1;_advance(step)
		elif ack==5 and step==5:
			if finish_at==0:finish_at=now
			elif now-finish_at>800:
				print("NEW_SIDE_LAN_HOST_RESULT failures=",failures);get_tree().quit(0 if failures==0 else 1);return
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
			if not diary.ready or not _offer(diary,"field_pages") or not _near(diary.zone):return
			var opened:bool=RESTORE.open_e(world)
			if not opened:_check(false,"diary E");get_tree().quit(1);return
			var panel:Control=world._field_terminal
			var restored_text:bool=panel.puzzle.record[0]=="ПОГОДНЫЙ ЖУРНАЛ · МУССОН" and panel.puzzle.record.size()==3
			var partial:bool=RESTORE.partial(panel)
			var solved:bool=RESTORE.solve(panel)
			_check(restored_text and partial and solved and not local.input_locked,"guest restores actual diary contents through E")
		1:
			if diary.stage!=0 or not world._available_field_terminal_offer(diary).is_empty() or not world.mission_state.has("ftb"):return
			if not _processing_cache(diary,"field_terminal_started","ОСМОТР",diary_idx):return
			_check(is_zero_approx(diary.elapsed),"zero-progress processing is authoritative")
		2:
			if diary.stage!=1 or not mia.ready or not _offer(mia,"mia_record") or not _near(mia.trace):return
			_check(diary.book.visible and not diary.done and diary.status()=="ПОДБОР","guest sees diary available to carry")
			var opened:bool=INSPECT.open_e(world)
			if not opened:_check(false,"patrol E");get_tree().quit(1);return
			var panel:Control=world._field_terminal
			busy=true
			for i in 4:await get_tree().process_frame
			var partial:bool=INSPECT.partial(panel,true)
			if "--capture" in OS.get_cmdline_user_args():
				world.camera.global_position=local.global_position;world.camera.reset_smoothing();world.camera.force_update_scroll()
				for i in 4:await get_tree().process_frame
				await RenderingServer.frame_post_draw
				get_viewport().get_texture().get_image().save_png("/tmp/lotus-new-side-lan/client-inspection.png")
			var profile_targets:Array=panel.puzzle.target.duplicate();profile_targets.sort()
			var solved:bool=INSPECT.solve(panel,true)
			_check(profile_targets==[0,2,4] and partial and solved and not local.input_locked,"guest inspects actual patrol profile and items")
			busy=false
		3:
			if mia.stage!=0 or not world._available_field_terminal_offer(mia).is_empty() or not world.mission_state.has("ftb"):return
			if not _processing_cache(mia,"mia_terminal_started","СЛЕД",mia_idx):return
			_check(not mia.scout.visible and is_zero_approx(mia.elapsed),"host still processing patrol lead")
		4:
			if mia.stage!=3 or not _offer(mia,"mia_receipt") or not _near(mia.meeting):return
			var row:=_row(mia_idx)
			_check(not mia.done and not row.done and world._side_bonus()==0 and mia.progress()<1. and mia.sign.texture==mia.IDLE_SIGN,"arrival is not completed/credited before receipt")
			var opened:bool=INSPECT.open_e(world)
			if not opened:_check(false,"receipt E");get_tree().quit(1);return
			var panel:Control=world._field_terminal
			var solved:bool=AUDIT.solve(panel)
			_check(solved and not local.input_locked,"guest submits audit receipt")
		5:
			if not mia.done or not bool(mia.state.get("mia_terminal_received",false)):return
			var row:=_row(mia_idx)
			_check(row.done and mia.sign.texture==mia.DONE_SIGN and world._side_bonus()==mia.bonus_xp and world._available_field_terminal_offer(mia).is_empty() and not local.input_locked,"guest sees completed receipt and exact shared bonus")
	_ack(n)
	if n==5:
		print("NEW_SIDE_LAN_CLIENT_RESULT failures=",failures)
		busy=true;await get_tree().create_timer(.6).timeout
		get_tree().quit(0 if failures==0 else 1)

func _advance(n:int)->void:
	var local:=world._get_player_by_index(1)
	var remote:=world._get_player_by_index(2)
	local.global_position=world.landing_pos
	match n:
		0:
			remote.global_position=diary.zone
		1:
			_check(bool(diary.state.get("field_terminal_started",false)) and diary.stage==0 and is_zero_approx(diary.elapsed),"host accepted restoration before timer starts")
		2:
			diary.tick(diary.HOLD+.1)
			_check(diary.stage==1 and diary.book.visible,"host reveals diary after processing")
			remote.global_position=mia.trace
		3:
			_check(bool(mia.state.get("mia_terminal_started",false)) and mia.stage==0 and is_zero_approx(mia.elapsed),"host accepted patrol inspection before timer starts")
		4:
			mia.tick(mia.HOLD+.1)
			_check(mia.stage==1 and mia.scout.visible,"host reveals survivor")
			local.global_position=mia.scout.global_position
			var claimed:bool=mia.claim(local)
			# Same controlled arrival fixture as the existing solo test.
			local.global_position=mia.meeting;mia.scout.global_position=mia.meeting;mia.tick(.1)
			_check(claimed and mia.stage==3 and not mia.done and world._side_bonus()==0,"host waits for receipt at safe meeting")
			remote.global_position=mia.meeting
		5:
			_check(bool(mia.state.get("mia_terminal_received",false)) and not mia.done,"host accepted receipt")
			mia.tick(.1)
			_check(mia.done and world._side_bonus()==mia.bonus_xp,"host completes once, exact optional reward")
	world._apply_side_rows();world._publish_mission_state(null)
	nm.send_world_event("qa_new_terminal_expected",{"step":n})
	world._broadcast_world_snapshot()
