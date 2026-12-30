extends Node
const Solo:=preload("res://tests/verify_delta_drying.gd")
const PORT:=18679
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
	process_mode=Node.PROCESS_MODE_ALWAYS;host="--client" not in OS.get_cmdline_user_args()
	get_tree().current_scene=null;begin=Time.get_ticks_msec();nm=get_node("/root/NetworkManager")
	nm.client_ping_requested.connect(func(_peer,pos):
		if pos.x==-10000.:ack=maxi(ack,roundi(pos.y)))
	var result:int=nm.host_game(PORT) if host else nm.join_game("127.0.0.1",PORT)
	if result!=OK:get_tree().quit(1)
func ck(ok:bool,msg:String)->void:
	print("DRY_LAN ","HOST " if host else "CLIENT ",msg," ok=",ok)
	if not ok:failed=true
func press_e()->void:
	var event:=InputEventKey.new();event.keycode=KEY_E;event.pressed=true;w._input(event)
func publish(n:int)->void:
	w.mission_state["qa_drying"]=n
	w._refresh_side_intel();w._publish_mission_state(null);w._refresh_net_registry();w._broadcast_world_snapshot()
func _process(_delta:float)->void:
	var now:=Time.get_ticks_msec()
	if now-begin>150000:push_error("DRY_LAN timeout host="+str(host)+" step="+str(step)+" ack="+str(ack));get_tree().quit(1);return
	if finish_at>0:
		if now>=finish_at:get_tree().quit(1 if failed else 0)
		return
	if host and not launched and nm.get_connected_peer_count()==1 and nm.players_info.size()==2:
		launched=true
		var seed_value:int=Solo.regional_seed()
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
			if w.side_jobs[i].id=="side_delta_drying":job=w.side_jobs[i];idx=i;break
		if job==null:get_tree().quit(1);return
		if host and nm.client_ping_requested.is_connected(w._on_client_ping_requested):nm.client_ping_requested.disconnect(w._on_client_ping_requested)
	var p:=w._get_local_player()
	if host:
		var guest:=w._get_player_by_index(2)
		if not job.ready:
			job.tick(.5)
			if not job.ready:return
		if step==-1 and ack>=-1:
			p.global_position=job.points[0];press_e();guest.global_position=job.points[1]
			ck(job.phases==[1,0],"host starts tray");step=0;publish(0)
		elif step==0 and ack>=0 and job.phases==[1,1]:
			job.tick(8.);p.global_position=job.points[0];press_e();guest.global_position=job.points[1]
			ck(job.phases==[3,2],"host turns own tray");step=1;publish(1)
		elif step==1 and ack>=1 and job.phases==[3,3]:
			job.tick(8.);p.global_position=job.points[0];press_e();guest.global_position=job.points[1]
			ck(job.phases==[5,4],"host collects own tray");step=2;publish(2)
		elif step==2 and ack>=2 and job.phases==[5,5]:
			p.global_position=job.points[2];press_e()
			var rewards:Array=w._trophies.filter(func(t):return is_instance_valid(t) and t.trophy_id=="delta_sample_%d"%job.site_index)
			ck(job.done and rewards.size()==1 and not w._perform_archive_action(guest,idx*4+2),"one host award")
			step=3;publish(3)
		elif step==3 and ack>=3:
			print("DRY_LAN_RESULT host failed=",failed);finish_at=now+1200
		if now-last_send>=200:last_send=now;w._publish_mission_state(null);w._broadcast_world_snapshot()
		return
	if step<0 and now-last_send>=500:last_send=now;nm.send_client_ping(Vector2(-10000.,-1.))
	var seen:=int(w.mission_state.get("qa_drying",-1))
	if seen<=step:return
	if seen==0:
		if not job.ready or job.phases!=[1,0]:return
		p.global_position=job.points[1];press_e()
	elif seen==1:
		if job.phases!=[3,2]:return
		p.global_position=job.points[1];press_e()
	elif seen==2:
		if job.phases!=[5,4]:return
		p.global_position=job.points[1]
		ck(not job.perform_physical(1,p),"replica cannot mutate");press_e()
	elif seen==3:
		if not job.done or w._side_bonus()!=job.bonus_xp:return
		var reward:bool=w._trophies.any(func(t):return is_instance_valid(t) and t.trophy_type=="intel" and t.global_position.distance_to(job.points[2])<100.)
		if not reward:return
		ck(job.phases==[5,5] and job.notes[2].text=="ЖУРНАЛ СДАН","guest sees both completed and actual reward")
	step=seen;nm.send_client_ping(Vector2(-10000.,float(seen)))
	if seen==3:print("DRY_LAN_RESULT client failed=",failed);finish_at=now+600
