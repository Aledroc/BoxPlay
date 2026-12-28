extends Node
## Real ENet peers: finite fictional pacing reward is host-authoritative,
## restored through the ordinary compact optional-objective record.
const PORT:=18342
var host:=true
var nm:Node
var world:MissionWorld
var camp:RefCounted
var camp_index:=-1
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
	print("CAMP_REST_LAN ","HOST" if host else "CLIENT"," ",msg," ok=",ok)
	if not ok:failures+=1
func publish(n:int)->void:
	world.mission_state["qa_camp_rest"]=n
	world._refresh_side_intel();world._publish_mission_state(null)
	world._refresh_net_registry();world._broadcast_world_snapshot()
func _process(_delta:float)->void:
	var now:=Time.get_ticks_msec()
	if now-begin>130000:push_error("CAMP_REST_LAN timeout host="+str(host)+" step="+str(step)+" ack="+str(ack));get_tree().quit(1);return
	if finish_at>0:
		if now>=finish_at:get_tree().quit(0 if failures==0 else 1)
		return
	if host and not launched and nm.get_connected_peer_count()==1 and nm.players_info.size()==2:
		launched=true;nm.start_operation(1,4,{})
	if not is_instance_valid(world):
		var candidate:=get_tree().current_scene as MissionWorld
		if not is_instance_valid(candidate) or candidate.phase!="station":return
		world=candidate;world.set_process(false);world.set_physics_process(false)
		for p in world.players:p.set_physics_process(false);p.input_locked=false
		for i in world.side_jobs.size():
			if world.side_jobs[i].id=="side_infected_camp":camp=world.side_jobs[i];camp_index=i;break
		if not is_instance_valid(camp):get_tree().quit(1);return
		if host and nm.client_ping_requested.is_connected(world._on_client_ping_requested):nm.client_ping_requested.disconnect(world._on_client_ping_requested)
		world._hud.set_insertion_hud_alpha(1.);world._hud.command_surface.set_reveal(1.)
		var entry:Dictionary={}
		for candidate_entry in world.plan.side_objectives:
			if candidate_entry.id=="side_infected_camp" and Vector2(candidate_entry.pos)==camp.zone:entry=candidate_entry;break
		var site:Dictionary=world.plan.mission_side_sites.get(entry.get("index",-1),{})
		check(not site.is_empty() and camp.points==site.parcel_points,"actual camp landmarks")
		print("INFECTED_SITE_HASH ",hash([site.get("parts",[]),site.get("parcel_points",[])]))
		print("CAMP_REST_LAN ready host=",host)
	var p:=world._get_local_player()
	if host:
		var guest:=world._get_player_by_index(2)
		if step==-1 and ack>=-1:
			p.global_position=camp.zone+Vector2(0,125);guest.global_position=camp.zone+Vector2(45,115)
			check(not camp.rest_available() and not world.ambient_camp_rest_for_region([p.global_position,guest.global_position]),"no premature reward")
			step=0;publish(0)
		elif step==0 and ack>=0:
			for i in camp.points.size():
				for j in camp.GAME_HITS:camp.mark_growth(i)
			camp.tick(9.)
			check(camp.done and camp.rest_seconds()==26 and world.ambient_camp_rest_for_region([p.global_position,guest.global_position]),"actual camp state enables host-only temporary benefit")
			step=1;publish(1)
		elif step==1 and ack>=1:
			camp.tick(26.1)
			check(camp.done and camp.rest_seconds()==0 and not world.ambient_camp_rest_for_region([p.global_position,guest.global_position]) and world._side_bonus()==camp.bonus_xp,"timer expires, reward retained")
			step=2;publish(2)
		elif step==2 and ack>=2:
			print("CAMP_REST_LAN_RESULT host failures=",failures);finish_at=now+4000
		if now-last_send>=200:
			last_send=now
			if step<0:world._publish_mission_state(null)
			world._broadcast_world_snapshot()
		return
	if step<0 and now-last_send>=500:
		last_send=now;nm.send_client_ping(Vector2(-10000.,-1.))
	var seen:=int(world.mission_state.get("qa_camp_rest",-1))
	if seen<=step:return
	if seen==0:
		if not world._side_intel_is_known(camp_index):return
		check(not camp.rest_available() and not camp.rest_lamp.visible,"guest sees original infected camp")
		step=0;nm.send_client_ping(Vector2(-10000.,0.))
	elif seen==1:
		if not camp.done or camp.rest_seconds()!=26:return
		world._update_minimap(1.);world._hud.set_tracked_side(camp_index)
		var guide:=world._hud.tracked_side()
		check(camp.rest_lamp.visible and guide.get("resource_kind","")=="rest" and int(guide.get("resource_count",0))==26 and world._side_bonus()==camp.bonus_xp,"guest sees real lantern, shared remaining time and selectable map benefit")
		check(not world.ambient_camp_rest_for_region([p.global_position]),"guest does not own ambient director")
		step=1;nm.send_client_ping(Vector2(-10000.,1.))
	elif seen==2:
		if not camp.done or camp.rest_seconds()!=0:return
		world._update_minimap(1.)
		check(not camp.rest_lamp.visible and world._hud.tracked_side_index==-1 and world._side_bonus()==camp.bonus_xp,"same expiry, no stale route and original reward")
		step=2;nm.send_client_ping(Vector2(-10000.,2.))
		print("CAMP_REST_LAN_RESULT client failures=",failures);finish_at=now+400
