extends Node
## A real guest uses E at the side cache and a later paper register.
## Controlled positions and wait times keep unrelated gameplay out of this check.
const PORT:=18175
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
var busy:=false
var cache
var task:MissionObjective
var cache_idx:=-1
var task_idx:=-1
var seed_value:=-1
var client_wait:=false
var received_at:=0

func _ready()->void:
	host="--client" not in OS.get_cmdline_user_args()
	nm=get_node("/root/NetworkManager")
	get_tree().current_scene=null
	begin=Time.get_ticks_msec()
	nm.client_ping_requested.connect(func(_peer,pos):
		if pos.x==-10000.:ack=maxi(ack,roundi(pos.y)))
	nm.world_event_received.connect(func(id,payload):
		if id=="qa_terminal_expected":expected=payload.duplicate(true))
	if host:
		for candidate in range(1,81):
			var data:=MissionGenerator.generate_summary(candidate,LEVEL)
			if "side_cache" in data.side_types and data.stations.any(func(st):return str(st.objective.mode)=="deliver"):
				seed_value=candidate;break
		if seed_value<0:get_tree().quit(1);return
		assert(nm.host_game(PORT)==OK)
	else:assert(nm.join_game("127.0.0.1",PORT)==OK)

func _check(ok:bool,label:String)->void:
	print("TERMINAL_LAN ","HOST " if host else "CLIENT ",label," ok=",ok)
	if not ok:failures+=1

func _e()->void:
	var event:=InputEventKey.new()
	event.keycode=KEY_E;event.pressed=true
	world._input(event)

func _process(_delta:float)->void:
	var now:=Time.get_ticks_msec()
	if now-begin>120000:push_error("TERMINAL_LAN timeout host="+str(host)+" step="+str(step));get_tree().quit(1);return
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
		for j in world.side_jobs:
			if j.id=="side_cache":cache=j
		for obj in world.objectives:
			if obj.mode=="deliver":task=obj
		if cache==null or task==null:get_tree().quit(1);return
		cache_idx=world._field_terminal_target_index(cache);task_idx=task.index
		if host and nm.client_ping_requested.is_connected(world._on_client_ping_requested):nm.client_ping_requested.disconnect(world._on_client_ping_requested)
		print("TERMINAL_LAN_READY host=",host," seed=",world.mission_seed," cache=",cache_idx," dispatch=",task_idx)
	if host:
		if ack==step and step<2:
			step+=1
			_advance(step)
		elif ack==2 and step==2:
			_check(bool(task.state.get("dispatch_terminal_verified",false)),"guest accepted register")
			task.tick(6.1)
			_check(task.stage==1 and bool(task.state.get("dispatch_verified",false)),"processing advances to next stage")
			world._publish_mission_state(task);world._broadcast_world_snapshot()
			nm.send_world_event("qa_terminal_expected",{"step":3})
			step=3;received_at=now
		elif step==3 and now-received_at>1000:
			print("TERMINAL_LAN_HOST_RESULT failures=",failures);get_tree().quit(0 if failures==0 else 1);return
		if step>=0 and now-last_send>=200:
			last_send=now;world._publish_mission_state(task if step>=2 else null);world._broadcast_world_snapshot()
		return
	if step<0 and now-last_send>=400:
		last_send=now;nm.send_client_ping(Vector2(-10000.,-1.))
	if expected.is_empty():return
	var n:=int(expected.step)
	var local:=world._get_local_player()
	if n==3:
		if task.stage!=1:return
		_check(not local.input_locked and world._available_field_terminal_offer(task).is_empty(),"client observes next stage")
		print("TERMINAL_LAN_CLIENT_RESULT failures=",failures);get_tree().quit(0 if failures==0 else 1);return
	if n<=step:return
	var target:Variant=cache if n<2 else task
	var offer:=world._available_field_terminal_offer(target)
	if offer.is_empty() or str(offer.key)!=str(expected.key):return
	if local.global_position.distance_to(Vector2(expected.pos))>5.:return
	step=n
	if n==0:
		_check(local.global_position.distance_to(cache.zone)>60.,"guest far from cache")
		world._rpc_request_confirm_field_terminal.rpc_id(1,cache_idx,"cache_labels")
		await get_tree().create_timer(.6).timeout
		_check(not bool(cache.state.get("cache_terminal_started",false)),"far submission not applied")
	else:
		local.input_locked=false;world._update_dispatch_prompt(local)
		_e()
		var panel:Control=world._field_terminal
		var ok:bool=is_instance_valid(panel) and panel.visible and local.input_locked and panel.puzzle.kind==("pack" if n==1 else "stamps")
		_check(ok,"E opens "+str(offer.key))
		if not ok:get_tree().quit(1);return
		if n==1:
			for i in panel.puzzle.target.size():
				panel._pack_select(i);panel._pack_assign(int(panel.puzzle.target[i]))
			panel.command("confirm")
		else:
			if "--capture" in OS.get_cmdline_user_args():
				busy=true
				world.camera.global_position=local.global_position;world.camera.reset_smoothing();world.camera.force_update_scroll()
				for i in 5:await get_tree().process_frame
				await RenderingServer.frame_post_draw
				get_viewport().get_texture().get_image().save_png("/tmp/lotus-terminal-lan/client-stamps.png")
				busy=false
			for i in panel.puzzle.scramble.duplicate():panel._stamp_press(int(i))
		_check(not panel.visible and not local.input_locked,"guest regains control")
	nm.send_client_ping(Vector2(-10000.,float(n)))

func _advance(n:int)->void:
	var local:=world._get_player_by_index(1)
	var remote:=world._get_player_by_index(2)
	local.global_position=world.landing_pos
	var key:="cache_labels"
	if n==0:
		remote.global_position=cache.zone+Vector2(120.,120.)
	elif n==1:
		_check(not bool(cache.state.get("cache_terminal_started",false)),"host rejected distant confirmation")
		remote.global_position=cache.zone
	else:
		_check(bool(cache.state.get("cache_terminal_started",false)),"guest valid cache confirmation")
		cache.tick(4.1)
		_check(bool(cache.flags&1) and cache.parcels[0].visible and cache.parcels[1].visible,"normal automatic cache opening")
		var desk:Vector2=task.state.dispatch_base
		local.global_position=desk;remote.global_position=world.landing_pos
		world._tick_station(0.)
		if not world._perform_dispatch_action(local,task.index*4):_check(false,"opened actual dispatch journal");get_tree().quit(1);return
		for i in 3:
			local.global_position=task.state.dispatch_points[i]
			if not world._perform_dispatch_action(local,task.index*4+i+1):_check(false,"actual dispatch receipt");get_tree().quit(1);return
		_check(int(task.state.dispatch_count)==3,"host completes preparatory receipts")
		local.global_position=world.landing_pos;remote.global_position=desk
		key="dispatch_registry"
	world._publish_mission_state(task if n==2 else null)
	nm.send_world_event("qa_terminal_expected",{"step":n,"key":key,"pos":remote.global_position})
	world._broadcast_world_snapshot()
