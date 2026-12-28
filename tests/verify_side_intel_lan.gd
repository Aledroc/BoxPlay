extends Node
## Three two-process ENet scenarios using authoritative player positions.
## The last simulates a fresh presentation receiving a full snapshot, not
## the additional connection/admission flow of a newly joining peer.
const PORT:=18173
const SEED:=22
const LEVEL:=4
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
var qa_ready:=false
var busy:=false
var post
var post_index:=-1
var pick:=-1
var initial_mask:=0
var prior_mask:=0
var initial_areas:Dictionary={}
var _finish_at:=0

func _ready()->void:
	host="--client" not in OS.get_cmdline_user_args()
	nm=get_node("/root/NetworkManager")
	get_tree().current_scene=null
	begin=Time.get_ticks_msec()
	nm.client_ping_requested.connect(func(_peer,pos):
		if pos.x==-10000.:ack=maxi(ack,roundi(pos.y)))
	nm.world_event_received.connect(func(id,payload):
		if id=="qa_intel_expected":expected=payload.duplicate(true))
	if host:assert(nm.host_game(PORT)==OK)
	else:assert(nm.join_game("127.0.0.1",PORT)==OK)

func _check(ok:bool,label:String)->void:
	print("INTEL_LAN ", "HOST " if host else "CLIENT ",label," ok=",ok)
	if not ok:failures+=1

func _record(i:int)->Dictionary:
	for item in world._hud.tactical_map.objective_data:
		if int(item.get("side_index",-1))==i:return item
	return {}

func _map_matches(mask:int)->bool:
	world._update_minimap(1.)
	for i in world.side_jobs.size():
		var known:=bool(mask&(1<<i))
		var item:=_record(i)
		if item.is_empty() or world._side_intel_is_known(i)!=known:return false
		if known:
			if item.get("optional_area",false) or int(item.reward)!=world.side_jobs[i].bonus_xp:return false
		else:
			if not item.get("optional_area",false) or int(item.reward)!=-1 or Vector2(item.pos)!=Vector2(initial_areas[i]):return false
	return true

func _process(_delta:float)->void:
	var now:=Time.get_ticks_msec()
	if now-begin>120000:push_error("INTEL_LAN timeout host="+str(host)+" step="+str(step));get_tree().quit(1);return
	if busy:return
	if host and not launched and nm.get_connected_peer_count()==1 and nm.players_info.size()==2:
		launched=true;nm.start_operation(SEED,LEVEL,{})
	if not is_instance_valid(world):
		world=get_tree().current_scene as MissionWorld
		if not is_instance_valid(world):return
		world.set_process(false);world.set_physics_process(false);world._end_intro();world.phase="station"
		for p in world.players:
			p.set_physics_process(false)
			if p.airlift_active:p.finish_airlift()
			p.input_locked=false
		initial_areas=world._side_intel_areas.duplicate()
		for i in world.side_jobs.size():
			if world.side_jobs[i].id=="side_waypost":post=world.side_jobs[i];post_index=i
		if host and nm.client_ping_requested.is_connected(world._on_client_ping_requested):nm.client_ping_requested.disconnect(world._on_client_ping_requested)
		if not is_instance_valid(world._hud) or post_index<0:get_tree().quit(1);return
		print("INTEL_LAN_READY host=",host)
	if not host and not qa_ready and now-last_send>=500:
		last_send=now;nm.send_client_ping(Vector2(-10000.,-1.))
	if host:
		if ack==step and step<2:
			step+=1
			_advance(step)
		elif ack==2:
			if _finish_at==0:_finish_at=now
			elif now-_finish_at>600:
				print("INTEL_LAN_HOST_RESULT failures=",failures);get_tree().quit(0 if failures==0 else 1);return
		if step>=0 and now-last_send>200:
			last_send=now;world._broadcast_world_snapshot()
		return
	if expected.is_empty():return
	var n:=int(expected.step)
	var mask:=int(expected.mask)
	# Reliable expectation and ordinary snapshot can arrive in either order.
	if n<=step or int(world.mission_state.get("si",-1))!=mask:return
	if world._side_intel_mask()!=mask:return
	qa_ready=true;step=n
	var ok:=_map_matches(mask) and world._side_bonus()==int(expected.bonus)
	if n==0:
		initial_mask=mask;pick=int(expected.pick);prior_mask=mask
		var p:=world._get_local_player();var previous:=p.global_position
		p.global_position=world.side_jobs[pick].zone
		world._refresh_side_intel()
		ok=ok and world._side_intel_mask()==initial_mask and not world._side_intel_is_known(pick)
		p.global_position=previous
	elif n==1:
		ok=ok and bool(mask&(1<<pick)) and (mask&initial_mask)==initial_mask
		prior_mask=mask
		# Simulate a freshly created presentation cache. The next complete
		# ordinary snapshot must restore every previously discovered bit.
		world._side_intel_known.clear()
	else:
		ok=ok and (mask&prior_mask)==prior_mask and int(expected.newly)>0 and post.done and world._side_intel_is_known(post_index)
		if "--capture" in OS.get_cmdline_user_args():
			busy=true;world._hud.set_insertion_hud_alpha(1.);world._hud.command_surface.set_reveal(1.)
			world._hud.toggle_tactical_map()
			for i in 5:await get_tree().process_frame
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png("/tmp/lotus-intel-lan/client-shared.png")
			busy=false
	_check(ok,"scenario %d mask=%d bonus=%d"%[n,mask,world._side_bonus()])
	expected={}
	nm.send_client_ping(Vector2(-10000.,float(n)))
	if n==2:
		print("INTEL_LAN_CLIENT_RESULT failures=",failures)
		busy=true;await get_tree().create_timer(.6).timeout
		get_tree().quit(0 if failures==0 else 1)

func _advance(n:int)->void:
	var p:=world._get_player_by_index(1)
	var remote:=world._get_player_by_index(2)
	p.global_position=world.landing_pos;remote.global_position=world.landing_pos+Vector2(45,0)
	var newly:=0
	if n==0:
		world._refresh_side_intel()
		initial_mask=world._side_intel_mask()
		var farthest:=-1.
		for i in world.side_jobs.size():
			if world._side_intel_is_known(i):continue
			var distance:=Vector2(world.side_jobs[i].zone).distance_squared_to(post.zone)
			if distance>farthest:farthest=distance;pick=i
		_check(pick>=0 and world._side_intel_is_known(post_index) and initial_mask!=0 and _map_matches(initial_mask),"initial shared chart")
	elif n==1:
		remote.global_position=world.side_jobs[pick].zone
		world._refresh_side_intel()
		var discovered:=world._side_intel_mask()
		remote.global_position=world.landing_pos+Vector2(45,0)
		world._refresh_side_intel()
		_check(bool(discovered&(1<<pick)) and world._side_intel_mask()==discovered and (discovered&initial_mask)==initial_mask and _map_matches(discovered),"remote squad member reveals and retains district")
	else:
		p.global_position=post.map_pos
		world._refresh_side_intel()
		var opened:=world._open_field_terminal(p)
		if not opened:_check(false,"waypost opens");get_tree().quit(1);return
		var panel:Control=world._field_terminal
		for v in panel.puzzle.target:panel.cursor=int(v);panel.command("confirm")
		p.global_position=post.radio_pos;world._refresh_side_intel()
		var before:=world._side_intel_mask()
		post.tick(4.);var waiting:bool=not post.done
		p.global_position=post.zone+Vector2(-160,120);post.tick(6.1);world._refresh_side_intel()
		var after:=world._side_intel_mask()
		for i in world.side_jobs.size():
			if (after&(1<<i)) and not (before&(1<<i)):newly+=1
		_check(waiting and post.done and newly>0 and world._side_bonus()==post.bonus_xp and _map_matches(after),"waypost grants new shared districts and ordinary reward")
	world._apply_side_rows()
	world._publish_mission_state(null)
	nm.send_world_event("qa_intel_expected",{"step":n,"mask":world._side_intel_mask(),"bonus":world._side_bonus(),"pick":pick,"newly":newly})
	world._broadcast_world_snapshot()
