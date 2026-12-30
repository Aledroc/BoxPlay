extends Node
# Scenario 3: actual ENet host and guest using the standard E message.
const PORT:=18671
var host:=true
var nm:Node
var w:MissionWorld
var job:RefCounted
var idx:=-1
var launched:=false
var begin:=0
var step:=-1
var ack:=-2
var last_send:=0
var failed:=false
var finish_at:=0
func _ready()->void:
	process_mode=Node.PROCESS_MODE_ALWAYS
	host="--client" not in OS.get_cmdline_user_args()
	get_tree().current_scene=null;begin=Time.get_ticks_msec()
	nm=get_node("/root/NetworkManager")
	nm.client_ping_requested.connect(func(_peer,pos):
		if pos.x==-10000.:ack=maxi(ack,roundi(pos.y)))
	var result:int=nm.host_game(PORT) if host else nm.join_game("127.0.0.1",PORT)
	if result!=OK:get_tree().quit(1)
func ck(ok:bool,msg:String)->void:
	print("POSTAL_LAN ","HOST " if host else "CLIENT ",msg," ok=",ok)
	if not ok:failed=true
func press_e()->void:
	var event:=InputEventKey.new();event.keycode=KEY_E;event.pressed=true;w._input(event)
func publish(n:int)->void:
	w.mission_state["qa_postal"]=n
	w._refresh_side_intel();w._publish_mission_state(null);w._refresh_net_registry();w._broadcast_world_snapshot()
func _process(_delta:float)->void:
	var now:=Time.get_ticks_msec()
	if now-begin>150000:push_error("POSTAL_LAN timeout host="+str(host)+" step="+str(step)+" ack="+str(ack));get_tree().quit(1);return
	if finish_at>0:
		if now>=finish_at:get_tree().quit(1 if failed else 0)
		return
	if host and not launched and nm.get_connected_peer_count()==1 and nm.players_info.size()==2:
		launched=true
		var seed_value:=-1
		for raw_seed in range(1,21):
			var seed:=SovietFaction.mark_seed(raw_seed,true)
			if not "side_postal" in MissionGenerator.generate_summary(seed,2).side_types:continue
			var plan:=MissionGenerator.generate(seed,2)
			if plan.side_objectives.any(func(entry):return entry.id=="side_postal" and plan.mission_side_sites.get(entry.index,{}).get("parcel_points",[]).size()==4):seed_value=seed;break
		if seed_value<0:get_tree().quit(1);return
		nm.start_operation(seed_value,2,{})
	if not is_instance_valid(w):
		w=get_tree().current_scene as MissionWorld
		if not is_instance_valid(w):return
		w.set_process(false);w.set_physics_process(false);w._end_intro();w.phase="station"
		for p in w.players:
			p.set_physics_process(false)
			if p.airlift_active:p.finish_airlift()
			p.input_locked=false
		for i in w.side_jobs.size():
			if w.side_jobs[i].id=="side_postal":job=w.side_jobs[i];idx=i;break
		if job==null:get_tree().quit(1);return
		if host and nm.client_ping_requested.is_connected(w._on_client_ping_requested):nm.client_ping_requested.disconnect(w._on_client_ping_requested)
	var p:=w._get_local_player()
	if host:
		var guest:=w._get_player_by_index(2)
		if not job.ready:
			job.tick(.5)
			if not job.ready:return
		if step==-1 and ack>=-1:
			p.global_position=job.zone;press_e()
			p.global_position=job.points[0];press_e()
			guest.global_position=job.points[1]
			ck(job.stage==1 and job.ownership[0]==1,"host actual pickup")
			step=0;publish(0)
		elif step==0 and ack>=0 and job.ownership[1]==2:
			guest.global_position=job.bins[0];job.tick(.1)
			ck(job.ownership==[1,2],"two owners; wrong bin rejected")
			step=1;publish(1)
		elif step==1 and ack>=1:
			p.global_position=job.bins[0];guest.global_position=job.bins[1];job.tick(.1)
			ck(job.stage==2 and job.ownership==[5,5] and not p.carrying_cargo and not guest.carrying_cargo,"both correct bins accepted once")
			guest.global_position=job.zone;step=2;publish(2)
		elif step==2 and ack>=2 and job.done:
			ck(w._side_bonus()==job.bonus_xp and not w._perform_archive_action(guest,idx*4+3),"host rejects repeat seal")
			var rewards:Array=w._trophies.filter(func(t):return is_instance_valid(t) and t.trophy_id=="postal_receipt_%d"%job.site_index)
			ck(rewards.size()==1,"exactly one host trophy")
			step=3;publish(3)
		elif step==3 and ack>=3:
			print("POSTAL_LAN_RESULT host failed=",failed);finish_at=now+1200
		if now-last_send>=200:last_send=now;w._publish_mission_state(null);w._broadcast_world_snapshot()
		return
	if step<0 and now-last_send>=500:last_send=now;nm.send_client_ping(Vector2(-10000.,-1.))
	var seen:=int(w.mission_state.get("qa_postal",-1))
	if seen<=step:return
	if seen==0:
		if not job.ready or job.stage!=1 or job.ownership[0]!=1:return
		p.global_position=job.points[1];press_e()
	elif seen==1:
		if job.ownership!=[1,2] or not p.carrying_cargo or p.cargo_texture!=job.BAG_ART[1]:return
		var other:=w._get_player_by_index(1)
		if not is_instance_valid(other) or not other.carrying_cargo or other.cargo_texture!=job.BAG_ART[0]:return
		var guide:Dictionary=job.map_guidance(p.global_position)
		ck(Vector2(guide.pos).distance_to(job.bins[1])<.3 and bool(guide.delivery_active),"guest sees correct visual bag and private delivery location")
		ck(not job.perform_physical(3,p),"replica cannot mutate host state")
	elif seen==2:
		if job.stage!=2 or p.carrying_cargo:return
		p.global_position=job.zone;press_e()
	elif seen==3:
		if not job.done or w._side_bonus()!=job.bonus_xp:return
		var near_reward:=w._trophies.any(func(t):return is_instance_valid(t) and t.trophy_type=="intel" and t.global_position.distance_to(job.zone)<100.)
		if not near_reward:return
		ck(job.ownership==[5,5] and job.desk.texture==job.DESK_SEALED and job.markers[0].visible and job.markers[1].visible,"replica sees sealed desk and both deposited bags")
		ck(near_reward,"one actual replicated reward visual")
	step=seen;nm.send_client_ping(Vector2(-10000.,float(seen)))
	if seen==3:print("POSTAL_LAN_RESULT client failed=",failed);finish_at=now+600
