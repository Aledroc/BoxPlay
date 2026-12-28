extends Node
## Real guest interacts with map, host records background processing.
const PORT:=18380
const LEVEL:=4
var host:=true
var nm:Node
var w:MissionWorld
var job:RefCounted
var launched:=false
var begin:=0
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
	print("WAYPOST_SITE_LAN ", "HOST" if host else "CLIENT"," ",msg," ok=",ok)
	if not ok:failures+=1
func publish(n:int)->void:
	w.mission_state["qa_waypost_site"]=n
	w._refresh_side_intel();w._publish_mission_state(null)
	w._refresh_net_registry();w._broadcast_world_snapshot()
func press_e()->void:
	var event:=InputEventKey.new();event.keycode=KEY_E;event.pressed=true
	w._input(event)
func _process(_delta:float)->void:
	var now:=Time.get_ticks_msec()
	if now-begin>130000:push_error("WAYPOST_SITE_LAN timeout");get_tree().quit(1);return
	if finish_at>0:
		if now>=finish_at:get_tree().quit(0 if failures==0 else 1)
		return
	if host and not launched and nm.get_connected_peer_count()==1 and nm.players_info.size()==2:
		var seed_value:=-1
		for seed in range(1,81):
			if not "side_waypost" in MissionGenerator.generate_summary(seed,LEVEL).side_types:continue
			var plan:=MissionGenerator.generate(seed,LEVEL)
			if plan.side_objectives.any(func(entry):return entry.id=="side_waypost" and not plan.mission_side_sites.get(entry.index,{}).is_empty()):seed_value=seed;break
		if seed_value<0:get_tree().quit(1);return
		launched=true;nm.start_operation(seed_value,LEVEL,{})
	if not is_instance_valid(w):
		var candidate:=get_tree().current_scene as MissionWorld
		if not is_instance_valid(candidate) or candidate.phase!="station":return
		w=candidate;w.set_process(false);w.set_physics_process(false)
		for p in w.players:p.set_physics_process(false);p.input_locked=false
		for j in w.side_jobs:
			if j.id=="side_waypost":job=j;break
		if not is_instance_valid(job):get_tree().quit(1);return
		if host and nm.client_ping_requested.is_connected(w._on_client_ping_requested):nm.client_ping_requested.disconnect(w._on_client_ping_requested)
		var entry:Dictionary={}
		for candidate_entry in w.plan.side_objectives:
			if candidate_entry.id=="side_waypost" and Vector2(candidate_entry.pos)==job.zone:entry=candidate_entry;break
		var site:Dictionary=w.plan.mission_side_sites.get(entry.get("index",-1),{})
		check(not site.is_empty() and job.map_pos==site.parcel_points[0] and job.radio_pos==site.parcel_points[1],"physical map and radio")
		print("WAYPOST_SITE_HASH ",hash([site.get("parts",[]),site.get("parcel_points",[])]))
		w._hud.set_insertion_hud_alpha(1.);w._hud.command_surface.set_reveal(1.)
	var p:=w._get_local_player()
	if host:
		var guest:=w._get_player_by_index(2)
		if step==-1 and ack>=-1:
			guest.global_position=job.map_pos;step=0;publish(0)
		elif step==0 and job.stage==1:
			guest.global_position=job.radio_pos;job.tick(4.)
			check(job.background_processing() and job.rings().is_empty(),"recording began at physical bench")
			step=1;publish(1)
		elif step==1 and ack>=1:
			guest.global_position=job.zone+Vector2(200,190);p.global_position=guest.global_position+Vector2(20,0)
			job.tick(6.1)
			check(job.done and job.lamp.texture==job.LAMP_DONE and w._side_bonus()==job.bonus_xp,"background completion and one reward")
			step=2;publish(2)
		elif step==2 and ack>=2:
			print("WAYPOST_SITE_LAN_RESULT host failures=",failures);finish_at=now+4000
		if now-last_send>=200:
			last_send=now;w._publish_mission_state(null);w._broadcast_world_snapshot()
		return
	if step<0 and now-last_send>=500:
		last_send=now;nm.send_client_ping(Vector2(-10000.,-1.))
	var seen:=int(w.mission_state.get("qa_waypost_site",-1))
	if seen<=step:return
	if seen==0:
		if p.global_position.distance_to(job.map_pos)>6.:return
		press_e()
		var panel:Control=w._field_terminal
		var ok:bool=is_instance_valid(panel) and panel.visible and panel.puzzle.kind=="map"
		check(ok,"guest opens map")
		if not ok:get_tree().quit(1);return
		for v in panel.puzzle.target:panel.cursor=int(v);panel.command("confirm")
		step=0
	elif seen==1:
		if not job.background_processing():return
		check(not p.input_locked and job.rings().is_empty(),"guest sees recording in progress")
		step=1;nm.send_client_ping(Vector2(-10000.,1.))
	elif seen==2:
		if not job.done:return
		check(job.lamp.texture==job.LAMP_DONE and w._side_bonus()==job.bonus_xp,"guest sees completed lantern and reward")
		step=2;nm.send_client_ping(Vector2(-10000.,2.))
		print("WAYPOST_SITE_LAN_RESULT client failures=",failures);finish_at=now+400
