extends Node
## Real ENet host/guest: separate physical archive cargo, release/recover,
## and the existing shared receipt. Positions/clock are controlled fixtures.
const PORT:=18191
const SEED:=3
const LEVEL:=2
var host:=true
var nm:Node
var world:MissionWorld
var job:RefCounted
var job_idx:=-1
var launched:=false
var begin:=0
var step:=-1
var ack:=-2
var expected:Dictionary={}
var failures:=0
var last_send:=0
var last_layout:=0
var finish_at:=0
var busy:=false
var route_revealed:=-1
var prior_intel:=0

func _ready()->void:
	host="--client" not in OS.get_cmdline_user_args()
	nm=get_node("/root/NetworkManager");get_tree().current_scene=null;begin=Time.get_ticks_msec()
	nm.client_ping_requested.connect(func(_peer,pos):
		if pos.x==-10000.:ack=maxi(ack,roundi(pos.y)))
	nm.world_event_received.connect(func(id,payload):
		if id=="qa_archive_expected":expected=payload.duplicate(true))
	if host:assert(nm.host_game(PORT)==OK)
	else:assert(nm.join_game("127.0.0.1",PORT)==OK)

func _check(ok:bool,label:String)->void:
	print("ARCHIVE_LAN ","HOST " if host else "CLIENT ",label," ok=",ok)
	if not ok:failures+=1
func _key(k:int)->void:
	var event:=InputEventKey.new();event.keycode=k;event.pressed=true
	if k==KEY_E:world._input(event)
	else:world._unhandled_input(event)
func _ack(n:int)->void:
	step=n;expected={};nm.send_client_ping(Vector2(-10000.,float(n)))
func _near(point:Vector2)->bool:
	return world._get_local_player().global_position.distance_to(point)<6.

func _process(_delta:float)->void:
	var now:=Time.get_ticks_msec()
	if now-begin>120000:push_error("ARCHIVE_LAN timeout host="+str(host)+" step="+str(step)+" expected="+str(expected));get_tree().quit(1);return
	if busy:return
	if host and not launched and nm.get_connected_peer_count()==1 and nm.players_info.size()==2:
		var seed_value:=-1
		for seed in range(1,81):
			if not "side_jammer" in MissionGenerator.generate_summary(seed,LEVEL).side_types:continue
			var plan:=MissionGenerator.generate(seed,LEVEL)
			if plan.side_objectives.any(func(entry):return entry.id=="side_jammer" and not plan.mission_side_sites.get(entry.index,{}).is_empty()):seed_value=seed;break
		if seed_value<0:get_tree().quit(1);return
		launched=true;nm.start_operation(seed_value,LEVEL,{})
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
			if world.side_jobs[i].id=="side_jammer":job=world.side_jobs[i];job_idx=i;break
		if job==null:get_tree().quit(1);return
		if host and nm.client_ping_requested.is_connected(world._on_client_ping_requested):nm.client_ping_requested.disconnect(world._on_client_ping_requested)
		var entry:Dictionary={}
		for candidate_entry in world.plan.side_objectives:
			if candidate_entry.id=="side_jammer" and Vector2(candidate_entry.pos).distance_to(job.zone)<100.:entry=candidate_entry;break
		var site:Dictionary=world.plan.mission_side_sites.get(entry.get("index",-1),{})
		_check(not site.is_empty() and job.authored_site,"actual side archive landmarks")
		print("TRANSCRIPT_SITE_HASH ",hash([site.get("parts",[]),site.get("parcel_points",[])]))
		print("ARCHIVE_LAN_READY host=",host," job=",job_idx)
	if host:
		if not job.ready:
			if now-last_layout>=500:last_layout=now;job.tick(.5)
			return
		if ack==step and step<6:
			if step==0 and not bool(job.state.get("transcript_terminal_started",false)):return
			if step==1 and job.ownership[0]!=2:return
			if step==2 and job.ownership[0]!=0:return
			if step==3 and job.ownership[0]!=2:return
			if step==5 and not bool(job.state.get("transcript_terminal_received",false)):return
			step+=1;_advance(step)
		elif ack==6 and step==6:
			if finish_at==0:finish_at=now
			elif now-finish_at>800:
				print("ARCHIVE_LAN_HOST_RESULT failures=",failures);get_tree().quit(0 if failures==0 else 1);return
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
			if not job.ready or not _near(job.zone):return
			_key(KEY_E)
			_check(not local.input_locked and not is_instance_valid(world._field_terminal),"guest reads physical journal without another geometry panel")
		1:
			if job.stage!=1 or not _near(job.points[0]) or job.ownership[1]!=1:return
			_key(KEY_E)
		2:
			if job.ownership!=[2,1,0] or not local.carrying_cargo or not is_instance_valid(local.cargo_texture):return
			var other:=world._get_player_by_index(1)
			if not is_instance_valid(other) or not other.carrying_cargo or not is_instance_valid(other.cargo_texture):return
			var guide:Dictionary=job.map_guidance(local.global_position)
			_check(local.cargo_texture.resource_path==job.record_art(0).resource_path and other.cargo_texture.resource_path==job.record_art(1).resource_path and not job.markers[0].visible and not job.markers[1].visible and job.markers[2].visible and Vector2(guide.pos).distance_to(job.zone)<.3,"two independent carried native papers, local route to desk")
			world._apply_side_rows();world.camera.global_position=job.zone;world.camera.reset_smoothing();world.camera.force_update_scroll()
			world._update_minimap(1.);world._markers.queue_redraw()
			var actual_route:Dictionary=world._hud.command_surface._tracked_optional()
			_check(bool(actual_route.get("delivery_active",false)) and Vector2(actual_route.get("pos",Vector2.ZERO)).distance_to(job.zone)<.3,"automatic delivery compass without changing selected job")
			if "--capture" in OS.get_cmdline_user_args():
				busy=true
				for i in 4:await get_tree().process_frame
				await RenderingServer.frame_post_draw
				get_viewport().get_texture().get_image().save_png("/tmp/lotus-archive-lan/client-carry.png")
				busy=false
			_key(KEY_G)
		3:
			if job.ownership[0]!=0 or local.carrying_cargo or not _near(job.points[0]):return
			_check(job.markers[0].visible and job.ownership[1]==job.DELIVERED and job.cursor==1,"dropped record restored while teammate files another")
			_key(KEY_E)
		4:
			if job.ownership[0]!=job.DELIVERED or job.ownership[2]!=1 or local.carrying_cargo:return
			_check(job.markers[0].visible and job.markers[1].visible and not job.markers[2].visible and job.cursor==2 and world._side_bonus()==0,"guest delivers without duplicating and sees last carried record")
		5:
			if job.stage!=2 or str(world._available_field_terminal_offer(job).get("key",""))!="transcript_receipt" or not _near(job.zone):return
			_key(KEY_E)
			var panel:Control=world._field_terminal
			if not is_instance_valid(panel) or not panel.visible:_check(false,"receipt E");get_tree().quit(1);return
			for v in panel.puzzle.target:
				while int(panel.puzzle.lane)<int(v):panel.command("down")
				while int(panel.puzzle.lane)>int(v):panel.command("up")
				panel.command("confirm")
			_check(not local.input_locked,"guest solves final archive")
		6:
			if not job.done:return
			var reported:=int(expected.get("revealed",-1))
			var mask:=int(expected.get("intel",-1))
			if world._side_intel_mask()!=mask:return
			world._update_minimap(1.)
			var exact:Dictionary={}
			for item in world._hud.tactical_map.objective_data:
				if int(item.get("side_index",-1))==reported:exact=item;break
			_check(reported>=0 and world._side_intel_is_known(reported) and not exact.is_empty() and not exact.get("optional_area",false) and str(exact.title)==world.side_jobs[reported].title,"guest receives actual return intel and exact map mark")
			_check(job.ownership==[5,5,5] and job.cursor==3 and world._side_bonus()==job.bonus_xp,"shared 180 XP only after receipt")
	_ack(n)
	if n==6:
		print("ARCHIVE_LAN_CLIENT_RESULT failures=",failures)
		busy=true;await get_tree().create_timer(.75).timeout
		get_tree().quit(0 if failures==0 else 1)

func _advance(n:int)->void:
	print("ARCHIVE_LAN_ADVANCE ",n)
	var local:=world._get_player_by_index(1)
	var remote:=world._get_player_by_index(2)
	match n:
		0:
			local.global_position=world.landing_pos;remote.global_position=job.zone
		1:
			job.tick(2.1)
			_check(job.stage==1 and job.ownership==[0,0,0],"host opens three physical records after guest reads journal")
			local.global_position=job.points[1];remote.global_position=job.points[0]
			_key(KEY_E)
		2:
			_check(job.ownership==[2,1,0] and job.cursor==0,"host owns two parallel cargo entries")
		3:
			_check(job.ownership[0]==0 and not remote.carrying_cargo and job.markers[0].visible,"host restores dropped guest paper")
			local.global_position=job.zone;job.tick(.1);remote.global_position=job.points[0]
		4:
			remote.global_position=job.zone;job.tick(.1)
			local.global_position=job.points[2];_key(KEY_E)
			_check(job.ownership==[5,5,1],"different routes produce independent deliveries")
		5:
			local.global_position=job.zone;job.tick(.1)
			_check(job.stage==2 and job.cursor==3 and world._side_bonus()==0,"three delivered, final receipt still outstanding")
		6:
			world._refresh_side_intel()
			prior_intel=world._side_intel_mask();route_revealed=world._radio_archive_return_index(job_idx)
			job.tick(job.CLOSE_HOLD+.1)
			world._refresh_side_intel()
			_check(route_revealed>=0 and world._side_intel_mask()==(prior_intel|(1<<route_revealed)),"one previously unknown task on real return route")
			_check(job.done and world._side_bonus()==180,"host final reward exactly once")
	world._refresh_side_intel();world._apply_side_rows()
	world._publish_mission_state(null);world._broadcast_world_snapshot()
	nm.send_world_event("qa_archive_expected",{"step":n,"revealed":route_revealed,"intel":world._side_intel_mask()})
